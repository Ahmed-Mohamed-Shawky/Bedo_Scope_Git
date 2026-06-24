`timescale 1ns / 1ps

// =============================================================================
// Dedicated True Dual-Port Block RAM for Waveform Storage
// =============================================================================
module waveform_bram (
    input  wire        clk,
    input  wire        we,
    input  wire [11:0] wr_addr,
    input  wire [15:0] din,
    input  wire [11:0] rd_addr,
    output reg  [15:0] dout
);
    // Force Vivado to use physical Block RAM silicon, not distributed logic!
    (* ram_style = "block" *) reg [15:0] ram [0:4095];
    
    always @(posedge clk) begin
        if (we) begin
            ram[wr_addr] <= din;
        end
        // Synchronous read (1 clock cycle latency)
        dout <= ram[rd_addr]; 
    end
endmodule


// =============================================================================
// FX3 Slave FIFO Controller
// =============================================================================
module fx3_fifo_controller (
    input  wire        clk,           // Internal 100MHz
    input  wire        reset_n,
    input  wire        stream_en,     

    input  wire        fifo1_empty,
    input  wire [15:0] fifo1_rdata,
    output wire        fifo1_rden,

    input  wire        fifo2_empty,
    input  wire [15:0] fifo2_rdata,
    output wire        fifo2_rden,
    
    input  wire        dac_fifo_full, 
    output reg  [15:0] dac_data_out,
    output reg         dac_wr_en,

    input  wire [15:0] fdata_in,
    output reg  [15:0] fdata_out,         
    output reg  [1:0]  faddr,      
    
    output wire        slcs_n,
    output reg         slwr_n,        
    output reg         sloe_n,        
    output reg         slrd_n,        
    output reg         pktend_n,      
    input  wire        flag_ready     // SINGLE FLAG: DMA_Ready (Active High)
);

    // -------------------------------------------------------------------------
    // BRAM INSTANTIATION
    // -------------------------------------------------------------------------
    reg  [11:0] wr_ptr; 
    reg  [11:0] rd_ptr;
    wire [15:0] bram_dout;
    reg         bram_we;
    reg         bram_valid;

    wire [11:0] next_rd_ptr = rd_ptr + 12'd1;
    waveform_bram u_loopback_mem (
        .clk     (clk),
        .we      (bram_we),
        .wr_addr (wr_ptr),
        .din     (fdata_in),
        .rd_addr (do_read_2 ? next_rd_ptr : rd_ptr),
        .dout    (bram_dout)
    );

    // -------------------------------------------------------------------------
    // FSM STATES
    // -------------------------------------------------------------------------
    localparam ST_IDLE         = 4'd0;
    localparam ST_WAIT_FLG     = 4'd1;  
    localparam ST_CHECK_FLAG   = 4'd2;
    localparam ST_WRITE        = 4'd3;
    localparam ST_PKTEND       = 4'd4;
    localparam ST_PKTEND_WAIT  = 4'd5;  
    localparam ST_SWITCH       = 4'd6;
    
    localparam ST_READ_OE      = 4'd7;
    localparam ST_READ_PULSE   = 4'd8;
    localparam ST_READ_CAPTURE = 4'd9;
    localparam ST_READ_SAVE    = 4'd10;
    localparam ST_READ_CHECK   = 4'd11;
    localparam ST_READ_END     = 4'd12;

    assign slcs_n     = 1'b0; 
    assign fifo2_rden = 1'b0; 
    
    // -------------------------------------------------------------------------
    // FLAG_READY 2-FF SYNCHRONIZER
    // Prevents race condition where FPGA samples stale flag_ready value
    // and writes into a full FX3 DMA buffer, crashing the DMA engine.
    // -------------------------------------------------------------------------
    reg flag_ready_meta;
    reg flag_ready_sync;
    always @(posedge clk) begin
        if (!reset_n) begin
            flag_ready_meta <= 1'b0;
            flag_ready_sync <= 1'b0;
        end else begin
            flag_ready_meta <= flag_ready;
            flag_ready_sync <= flag_ready_meta;
        end
    end

    reg [3:0]  state;
    reg        wrote_data;               
    reg [2:0]  flag_wait_cnt;            
    reg [1:0]  read_wait_cnt;
    reg [10:0] write_budget;  // 11-bit counter: max 2048 words per round-robin slot
    reg [10:0] read_budget;   // max 512 words per read slot
    
    localparam WRITE_BUDGET_MAX = 11'd2048;
    
    wire can_write_1 = (flag_ready_sync == 1'b1) && (state == ST_WRITE) && (faddr == 2'b00);
    wire can_write_2 = (flag_ready_sync == 1'b1) && (state == ST_WRITE) && (faddr == 2'b01);
    
    wire do_read_1 = can_write_1 && (!fifo1_empty);
    wire do_read_2 = can_write_2 && bram_valid; 

    assign fifo1_rden = do_read_1;

    always @(posedge clk) begin
        if (!reset_n) begin
            state         <= ST_IDLE;
            faddr         <= 2'b00;
            sloe_n        <= 1'b1; 
            slrd_n        <= 1'b1; 
            slwr_n        <= 1'b1;
            pktend_n      <= 1'b1;
            fdata_out     <= 16'h0000;
            dac_data_out  <= 16'h0000;
            dac_wr_en     <= 1'b0;
            wrote_data    <= 1'b0;
            flag_wait_cnt <= 3'd0;
            read_wait_cnt <= 2'd0;
            write_budget  <= 11'd0;
            read_budget   <= 11'd0;
            wr_ptr        <= 12'd0;
            rd_ptr        <= 12'd0;
            bram_valid    <= 1'b0;
            bram_we       <= 1'b0;      
        end else begin
            
            slwr_n  <= ~(do_read_1 | do_read_2);
            pktend_n<= 1'b1;
            bram_we <= 1'b0; // Default to not writing memory
            dac_wr_en <= 1'b0; // Default to not writing to DAC FIFO

            // Pipeline: Write data to FX3
            if (do_read_1) begin
                fdata_out <= fifo1_rdata;
            end
            
            if (do_read_2) begin
                fdata_out <= bram_dout; // Pull from our dedicated BRAM
                rd_ptr    <= rd_ptr + 12'd1; 
            end

            case (state)
                ST_IDLE: begin
                    if (stream_en) state <= ST_WAIT_FLG;
                end

                ST_WAIT_FLG: begin
                    if (flag_wait_cnt == 3'd7) begin
                        state <= ST_CHECK_FLAG;
                    end else begin
                        flag_wait_cnt <= flag_wait_cnt + 1'b1;
                    end
                end

                ST_CHECK_FLAG: begin
                    wrote_data   <= 1'b0; 
                    write_budget <= 11'd0;  // Reset budget for this slot
                    
                    if (faddr == 2'b10) begin
                        if (flag_ready_sync == 1'b1) state <= ST_READ_OE;
                        else                         state <= ST_SWITCH;
                        
                    end else if (faddr == 2'b01) begin
                        if (flag_ready_sync == 1'b1) state <= ST_WRITE;
                        else                         state <= ST_SWITCH;
                        
                    end else begin
                        if (flag_ready_sync == 1'b1 && !fifo1_empty) state <= ST_WRITE;
                        else                                         state <= ST_SWITCH;
                    end
                end

                ST_WRITE: begin
                    if (do_read_1 || do_read_2) begin
                        wrote_data   <= 1'b1;
                        write_budget <= write_budget + 11'd1;
                    end

                    // Budget exhausted — force switch to next endpoint
                    // Using 2048 words to allow massive continuous bursts.
                    // The Watermark Flag will safely abort the burst before the FX3 buffer overflows.
                    if (write_budget == 11'd2047) begin
                        state <= ST_SWITCH;
                    end else if (faddr == 2'b00) begin
                        if (!flag_ready_sync) begin
                            state <= ST_SWITCH;
                        end else if (fifo1_empty) begin
                            state <= wrote_data ? ST_PKTEND : ST_SWITCH;
                        end
                    end else if (faddr == 2'b01) begin
                        if (!flag_ready_sync) begin
                            state <= ST_SWITCH;
                        end else if (!bram_valid) begin
                            state <= wrote_data ? ST_PKTEND : ST_SWITCH;
                        end
                    end
                end

                ST_PKTEND: begin
                    pktend_n <= 1'b0;
                    state    <= ST_PKTEND_WAIT;
                end

                ST_PKTEND_WAIT: begin
                    state <= ST_SWITCH;
                end

                // --- PIPELINED READ CYCLE (DAC EP 0x03) ---
                
                ST_READ_OE: begin
                    sloe_n <= 1'b0; 
                    read_wait_cnt <= read_wait_cnt + 1'b1;
                    if (read_wait_cnt == 2'd2) begin 
                        read_wait_cnt <= 2'd0;
                        read_budget   <= 11'd0; // Reset budget on new burst
                        state <= ST_READ_PULSE;
                    end
                end
                
                // STEP 1: Pulse SLRD_N to fetch data
                ST_READ_PULSE: begin
                    slrd_n <= 1'b0; 
                    state  <= ST_READ_CAPTURE;
                end
                
                // STEP 2: Stop pulsing and assert BRAM WE.
                // FX3 sees slrd_n=0 at Edge 1, data is valid at Edge 2!
                ST_READ_CAPTURE: begin
                    slrd_n  <= 1'b1; 
                    bram_we <= 1'b1; // BRAM will sample fdata_in at Edge 2!
                    state   <= ST_READ_SAVE; 
                end
                
                // STEP 3: Data is valid on fdata_in. Sample it for DAC!
                ST_READ_SAVE: begin
                    bram_we      <= 1'b0;
                    dac_data_out <= fdata_in; // Sample stable data at Edge 2!
                    dac_wr_en    <= 1'b1;     // Pulse DAC FIFO WE
                    read_budget  <= read_budget + 11'd1;
                    
                    // Unblock loopback once 4096 words (8192 bytes) arrive
                    if (wr_ptr == 12'd4095) begin
                        bram_valid <= 1'b1;
                    end
                    
                    wr_ptr <= wr_ptr + 12'd1; 
                    state  <= ST_READ_CHECK;
                end
                
                ST_READ_CHECK: begin
                    if (read_budget == 11'd512) state <= ST_READ_END; // Prevent FX3 crash from empty buffer read!
                    else if (flag_ready_sync == 1'b1) state <= ST_READ_PULSE;
                    else                         state <= ST_READ_END;
                end
                
                ST_READ_END: begin
                    sloe_n <= 1'b1; 
                    state  <= ST_SWITCH;
                end

                ST_SWITCH: begin
                    if      (faddr == 2'b00) faddr <= 2'b01; 
                    else if (faddr == 2'b01) faddr <= 2'b10; 
                    else                     faddr <= 2'b00; 
                    
                    flag_wait_cnt <= 3'd0; 
                    state <= ST_WAIT_FLG;  
                end

                default: state <= ST_IDLE;
            endcase
        end
    end
endmodule



//`timescale 1ns / 1ps

//// =============================================================================
//// FX3 Slave FIFO Controller
//// =============================================================================

//module fx3_fifo_controller (
//    input  wire        clk,           // Internal 100MHz
//    input  wire        reset_n,
//    input  wire        stream_en,     

//    // --- 16-Bit FIFO 1 Interface (ADC A - faddr 00) ---
//    input  wire        fifo1_empty,
//    input  wire [15:0] fifo1_rdata,
//    output wire        fifo1_rden,

//    // --- 16-Bit FIFO 2 Interface (ADC B - faddr 01) ---
//    // Intentionally disabled for loopback phase
//    input  wire        fifo2_empty,
//    input  wire [15:0] fifo2_rdata,
//    output wire        fifo2_rden,
    
//    // --- DAC FIFO Interface (DAC - faddr 10) ---
//    input  wire        dac_fifo_full, 
//    output reg  [15:0] dac_data_out,
//    output reg         dac_wr_en,

//    // --- FX3 Slave FIFO Physical Interface ---
//    input  wire [15:0] fdata_in,
//    output reg  [15:0] fdata_out,         
//    output reg  [1:0]  faddr,      
    
//    output wire        slcs_n,
//    output reg         slwr_n,        
//    output reg         sloe_n,        
//    output reg         slrd_n,        
//    output reg         pktend_n,      
//    input  wire        flag_ready     // SINGLE FLAG: DMA_Ready/Watermark (Active High)
//);

//    // -------------------------------------------------------------------------
//    // CIRCULAR WAVEFORM BUFFER (4096 words deep)
//    // -------------------------------------------------------------------------
//    reg [15:0] loop_fifo [0:4095];
    
//    reg [11:0] wr_ptr; 
//    reg [11:0] rd_ptr;
//    reg bram_valid;

//    // -------------------------------------------------------------------------
//    // FSM STATES
//    // -------------------------------------------------------------------------
//    localparam ST_IDLE         = 4'd0;
//    localparam ST_WAIT_FLG     = 4'd1;  
//    localparam ST_CHECK_FLAG   = 4'd2;
//    localparam ST_WRITE        = 4'd3;
//    localparam ST_PKTEND       = 4'd4;
//    localparam ST_PKTEND_WAIT  = 4'd5;  
//    localparam ST_SWITCH       = 4'd6;
    
//    // New Burst-Read States
//    localparam ST_READ_OE      = 4'd7;
//    localparam ST_READ_CAPTURE = 4'd8;
//    localparam ST_READ_ADVANCE = 4'd9;
//    localparam ST_READ_WAIT1   = 4'd10;
//    localparam ST_READ_WAIT2   = 4'd11;
//    localparam ST_READ_CHECK   = 4'd12;
//    localparam ST_READ_END     = 4'd13;

//    assign slcs_n     = 1'b0; 
//    assign fifo2_rden = 1'b0; 
    
//    reg [3:0] state;
//    reg       wrote_data;               
//    reg [2:0] flag_wait_cnt;            
//    reg [1:0] read_wait_cnt;
    
//    // -------------------------------------------------------------------------
//    // COMBINATORIAL PIPELINE
//    // -------------------------------------------------------------------------
//    wire can_write_1 = (flag_ready == 1'b1) && (state == ST_WRITE) && (faddr == 2'b00);
//    wire can_write_2 = (flag_ready == 1'b1) && (state == ST_WRITE) && (faddr == 2'b01);
    
//    wire do_read_1 = can_write_1 && (!fifo1_empty);
//    wire do_read_2 = can_write_2 && bram_valid; 

//    assign fifo1_rden = do_read_1;

//    always @(posedge clk) begin
//        if (!reset_n) begin
//            state         <= ST_IDLE;
//            faddr         <= 2'b00;
//            sloe_n        <= 1'b1; 
//            slrd_n        <= 1'b1; 
//            slwr_n        <= 1'b1;
//            pktend_n      <= 1'b1;
//            fdata_out     <= 16'h0000;
//            dac_data_out  <= 16'h0000;
//            dac_wr_en     <= 1'b0;
//            wrote_data    <= 1'b0;
//            flag_wait_cnt <= 3'd0;
//            read_wait_cnt <= 2'd0;
//            wr_ptr        <= 12'd0;
//            rd_ptr        <= 12'd0;
//            bram_valid    <= 1'b0;      
//        end else begin
            
//            slwr_n    <= ~(do_read_1 | do_read_2);
//            pktend_n  <= 1'b1;
//            dac_wr_en <= 1'b0;  

//            // Pipeline: place data on fdata_out one cycle before slwr_n asserts
//            if (do_read_1) begin
//                fdata_out <= fifo1_rdata;
//            end
            
//            // BRAM Loopback: read from circular buffer
//            if (do_read_2) begin
//                fdata_out <= loop_fifo[rd_ptr];
//                rd_ptr    <= rd_ptr + 12'd1; // Auto-wraps at 4095
//            end

//            case (state)
//                ST_IDLE: begin
//                    if (stream_en) state <= ST_WAIT_FLG;
//                end

//                ST_WAIT_FLG: begin
//                    if (flag_wait_cnt == 3'd7) begin
//                        state <= ST_CHECK_FLAG;
//                    end else begin
//                        flag_wait_cnt <= flag_wait_cnt + 1'b1;
//                    end
//                end

//                ST_CHECK_FLAG: begin
//                    wrote_data <= 1'b0; 
                    
//                    if (faddr == 2'b10) begin
//                        // DAC READ (EP 0x03)
//                        if (flag_ready == 1'b1) state <= ST_READ_OE;
//                        else                    state <= ST_SWITCH;
                        
//                    end else if (faddr == 2'b01) begin
//                        // BRAM LOOPBACK WRITE (EP 0x82) 
//                        if (flag_ready == 1'b1) state <= ST_WRITE;
//                        else                    state <= ST_SWITCH;
                        
//                    end else begin
//                        // ADC A WRITE (EP 0x81) 
//                        if (flag_ready == 1'b1 && !fifo1_empty) state <= ST_WRITE;
//                        else                                    state <= ST_SWITCH;
//                    end
//                end

//                // --- BURST WRITE CYCLE ---
//                ST_WRITE: begin
//                    if (do_read_1 || do_read_2) wrote_data <= 1'b1;

//                    if      (faddr == 2'b00 && !do_read_1) state <= wrote_data ? ST_PKTEND : ST_SWITCH;
//                    else if (faddr == 2'b01 && !do_read_2) state <= wrote_data ? ST_PKTEND : ST_SWITCH;
//                end

//                ST_PKTEND: begin
//                    pktend_n <= 1'b0;
//                    state    <= ST_PKTEND_WAIT;
//                end

//                ST_PKTEND_WAIT: begin
//                    state <= ST_SWITCH;
//                end

//                // --- CONTINUOUS BURST READ CYCLE (DAC EP 0x03) ---
                
//                // Assert OE once and wait 3 cycles for the FIRST word to fall through
//                ST_READ_OE: begin
//                    sloe_n <= 1'b0; 
//                    read_wait_cnt <= read_wait_cnt + 1'b1;
//                    if (read_wait_cnt == 2'd2) begin 
//                        read_wait_cnt <= 2'd0;
//                        state <= ST_READ_CAPTURE;
//                    end
//                end
                
//                // Capture FIRST, Advance AFTER. 
//                ST_READ_CAPTURE: begin
//                    loop_fifo[wr_ptr] <= fdata_in;
//                    wr_ptr            <= wr_ptr + 12'd1; 
//                    bram_valid        <= 1'b1; // Trigger playback immediately on first valid word!
//                    state             <= ST_READ_ADVANCE;
//                end
                
//                // Pulse SLRD_N to tell FX3 to fetch the NEXT word
//                ST_READ_ADVANCE: begin
//                    slrd_n <= 1'b0; 
//                    state  <= ST_READ_WAIT1;
//                end
                
//                // Deassert SLRD_N
//                ST_READ_WAIT1: begin
//                    slrd_n <= 1'b1; 
//                    state  <= ST_READ_WAIT2;
//                end
                
//                // Let the next word settle on the bus, and let the flag update
//                ST_READ_WAIT2: begin
//                    state  <= ST_READ_CHECK; 
//                end
                
//                // Loop back to capture if data is still available, otherwise exit cleanly
//                ST_READ_CHECK: begin
//                    if (flag_ready == 1'b1) state <= ST_READ_CAPTURE;
//                    else                    state <= ST_READ_END;
//                end
                
//                // Deassert OE only when the burst is completely finished
//                ST_READ_END: begin
//                    sloe_n <= 1'b1; 
//                    state  <= ST_SWITCH;
//                end

//                // --- ROUND ROBIN ARBITRATION ---
//                ST_SWITCH: begin
//                    if      (faddr == 2'b00) faddr <= 2'b01; 
//                    else if (faddr == 2'b01) faddr <= 2'b10; 
//                    else                     faddr <= 2'b00; 
                    
//                    flag_wait_cnt <= 3'd0; 
//                    state <= ST_WAIT_FLG;  
//                end

//                default: state <= ST_IDLE;
//            endcase
//        end
//    end
//endmodule




//`timescale 1ns / 1ps

//// =============================================================================
//// FX3 Slave FIFO Controller
//// =============================================================================
//// Round-robin arbitration across three GPIF addresses:
////   faddr = 00 : EP 0x81 - ADC A data (FPGA -> PC)
////   faddr = 01 : EP 0x82 - DAC loopback from BRAM (FPGA -> PC)
////   faddr = 10 : EP 0x03 - DAC waveform receive (PC -> FPGA)
////
//// Circular Buffer Design Note (faddr 01 / faddr 10):
////   The 4096-word BRAM acts as a circular replay buffer, NOT a FIFO.
////   Intent: PC sends one waveform burst ? FPGA stores it ? replays it
////   continuously to EP 0x82 for loopback verification.
////
////   wr_ptr advances only when a new word arrives from EP 0x03.
////   rd_ptr advances every time a word is sent to EP 0x82 (wraps at 4095).
////   These run at independent rates by design. A future enhancement would
////   add double-buffering (ping-pong) to guarantee glitch-free waveform
////   transitions when the PC updates the buffer mid-playback.
////
////   BRAM Valid Guard: rd_ptr is gated by 'bram_valid'. This register is
////   cleared on reset and set the first time EP 0x03 writes any word into
////   the BRAM. This prevents EP 0x82 from sending uninitialized BRAM
////   content to the PC before any waveform has been received.
////
//// FIFO 2 Note:
////   fifo2_rden is permanently held LOW. The adc_reader fills FIFO 2 with
////   ramp data but this path is currently disabled pending future use.
////   adc_reader's fifo2_full check prevents it from overflowing; FIFO 2
////   simply stays full and stalled, consuming no dynamic power.
//// =============================================================================

//module fx3_fifo_controller (
//    input  wire        clk,           // Internal 100MHz
//    input  wire        reset_n,
//    input  wire        stream_en,     

//    // --- 16-Bit FIFO 1 Interface (ADC A - faddr 00) ---
//    input  wire        fifo1_empty,
//    input  wire [15:0] fifo1_rdata,
//    output wire        fifo1_rden,

//    // --- 16-Bit FIFO 2 Interface (ADC B - faddr 01) ---
//    // Intentionally disabled: fifo2_rden is held LOW.
//    // adc_reader continues to write until fifo2_full, then stalls safely.
//    // Re-enable this path when ADC B streaming is needed.
//    input  wire        fifo2_empty,
//    input  wire [15:0] fifo2_rdata,
//    output wire        fifo2_rden,
    
//    // --- DAC FIFO Interface (DAC - faddr 10) ---
//    // NOTE: dac_fifo_full and dac_wr_en/dac_data_out are wired but not
//    // actively used in this loopback phase. The DAC receive path writes
//    // directly into loop_fifo (BRAM). These ports are preserved so that
//    // the top_module connections remain intact for future integration.
//    input  wire        dac_fifo_full, 
//    output reg  [15:0] dac_data_out,
//    output reg         dac_wr_en,

//    // --- FX3 Slave FIFO Physical Interface ---
//    input  wire [15:0] fdata_in,
//    output reg  [15:0] fdata_out,         
//    output reg  [1:0]  faddr,      
    
//    output wire        slcs_n,
//    output reg         slwr_n,        
//    output reg         sloe_n,        
//    output reg         slrd_n,        
//    output reg         pktend_n,      
//    input  wire        flag_ready     // SINGLE FLAG: Current_Thread_DMA_Watermark (Active High)
//);

//    // -------------------------------------------------------------------------
//    // CIRCULAR WAVEFORM BUFFER (4096 words deep)
//    // -------------------------------------------------------------------------
//    // True Dual-Port Block RAM inferred by Vivado.
//    // 12-bit pointers wrap naturally from 4095 back to 0.
//    // -------------------------------------------------------------------------
//    reg [15:0] loop_fifo [0:4095];
    
//    reg [11:0] wr_ptr; 
//    reg [11:0] rd_ptr;

//    // -------------------------------------------------------------------------
//    // BRAM VALID GUARD
//    // -------------------------------------------------------------------------
//    // Cleared on reset. Set permanently after the first word is written into
//    // loop_fifo from EP 0x03. Gates do_read_2 to prevent sending uninitialised
//    // BRAM content to the PC on EP 0x82 before any waveform has been received.
//    // -------------------------------------------------------------------------
//    reg bram_valid;

//    // -------------------------------------------------------------------------
//    // FSM STATES
//    // -------------------------------------------------------------------------
//    localparam ST_IDLE         = 4'd0;
//    localparam ST_WAIT_FLG     = 4'd1;  
//    localparam ST_CHECK_FLAG   = 4'd2;
//    localparam ST_WRITE        = 4'd3;
//    localparam ST_PKTEND       = 4'd4;
//    localparam ST_PKTEND_WAIT  = 4'd5;  
//    localparam ST_SWITCH       = 4'd6;
//    localparam ST_READ_OE      = 4'd7;
//    localparam ST_READ_PULSE   = 4'd8;
//    localparam ST_READ_WAIT1   = 4'd9;
//    localparam ST_READ_WAIT2   = 4'd10;
//    localparam ST_READ_CAPTURE = 4'd11;
//    localparam ST_READ_END     = 4'd12;

//    assign slcs_n   = 1'b0; 

//    // FIFO 2 read enable is permanently disabled (see module header comment).
//    assign fifo2_rden = 1'b0;
    
//    reg [3:0] state;
//    reg       wrote_data;               
//    reg [2:0] flag_wait_cnt;            
//    reg [1:0] read_wait_cnt;
    
//    // -------------------------------------------------------------------------
//    // COMBINATORIAL PIPELINE
//    // -------------------------------------------------------------------------

//    // Write conditions: FX3 flag is high AND FSM is in the WRITE state
//    wire can_write_1 = (flag_ready == 1'b1) && (state == ST_WRITE) && (faddr == 2'b00);
//    wire can_write_2 = (flag_ready == 1'b1) && (state == ST_WRITE) && (faddr == 2'b01);
    
//    // ADC A: only write if the source FIFO is not empty
//    wire do_read_1 = can_write_1 && (!fifo1_empty);
    
//    // BRAM Loopback: only send if BRAM has been initialised with valid data.
//    // Once bram_valid is set, always send (buffer is always full of waveform).
//    wire do_read_2 = can_write_2 && bram_valid;

//    assign fifo1_rden = do_read_1;

//    // -------------------------------------------------------------------------
//    // MAIN FSM
//    // -------------------------------------------------------------------------
//    always @(posedge clk) begin
//        if (!reset_n) begin
//            state         <= ST_IDLE;
//            faddr         <= 2'b00;
//            sloe_n        <= 1'b1; 
//            slrd_n        <= 1'b1; 
//            slwr_n        <= 1'b1;
//            pktend_n      <= 1'b1;
//            fdata_out     <= 16'h0000;
//            dac_data_out  <= 16'h0000;
//            dac_wr_en     <= 1'b0;
//            wrote_data    <= 1'b0;
//            flag_wait_cnt <= 3'd0;
//            read_wait_cnt <= 2'd0;
//            wr_ptr        <= 12'd0;
//            rd_ptr        <= 12'd0;
//            bram_valid    <= 1'b0;      // Guard: no valid data until first EP 0x03 write
//        end else begin
            
//            // Write strobe is combinatorial for correct setup/hold timing
//            slwr_n   <= ~(do_read_1 | do_read_2);
//            pktend_n <= 1'b1;
//            dac_wr_en <= 1'b0;  // Default de-asserted; set in ST_READ_CAPTURE when DAC FIFO is used

//            // Pipeline: place data on fdata_out one cycle before slwr_n asserts
//            if (do_read_1) begin
//                fdata_out <= fifo1_rdata;
//            end
            
//            // BRAM Loopback: read from circular buffer and advance rd_ptr
//            if (do_read_2) begin
//                fdata_out <= loop_fifo[rd_ptr];
//                rd_ptr    <= rd_ptr + 12'd1; // Auto-wraps at 4095 due to 12-bit width
//            end

//            case (state)
//                ST_IDLE: begin
//                    if (stream_en) state <= ST_WAIT_FLG;
//                end

//                // Wait 8 clocks for FLAG A to settle after an faddr switch.
//                // The FX3 has internal pipeline latency updating the flag to
//                // reflect the newly selected socket; reading it early gives
//                // stale data from the previous address.
//                ST_WAIT_FLG: begin
//                    if (flag_wait_cnt == 3'd7) begin
//                        state <= ST_CHECK_FLAG;
//                    end else begin
//                        flag_wait_cnt <= flag_wait_cnt + 1'b1;
//                    end
//                end

//                ST_CHECK_FLAG: begin
//                    wrote_data <= 1'b0; 
                    
//                    if (faddr == 2'b10) begin
//                        // DAC READ (EP 0x03) - read if FX3 has data available
//                        if (flag_ready == 1'b1) state <= ST_READ_OE;
//                        else                    state <= ST_SWITCH;
                        
//                    end else if (faddr == 2'b01) begin
//                        // BRAM LOOPBACK WRITE (EP 0x82) - write if FX3 has space
//                        // do_read_2 is additionally gated by bram_valid so no data
//                        // is sent until the first waveform has been received.
//                        if (flag_ready == 1'b1) state <= ST_WRITE;
//                        else                    state <= ST_SWITCH;
                        
//                    end else begin
//                        // ADC A WRITE (EP 0x81) - write if FX3 has space and FIFO not empty
//                        if (flag_ready == 1'b1 && !fifo1_empty) state <= ST_WRITE;
//                        else                                    state <= ST_SWITCH;
//                    end
//                end

//                ST_WRITE: begin
//                    if (do_read_1 || do_read_2) wrote_data <= 1'b1;

//                    if      (faddr == 2'b00 && !do_read_1) state <= wrote_data ? ST_PKTEND : ST_SWITCH;
//                    else if (faddr == 2'b01 && !do_read_2) state <= wrote_data ? ST_PKTEND : ST_SWITCH;
//                end

//                ST_PKTEND: begin
//                    pktend_n <= 1'b0;
//                    state    <= ST_PKTEND_WAIT;
//                end

//                // One-cycle hold after PKTEND before switching faddr.
//                // Required to prevent an FX3 silicon crash where the DMA engine
//                // sees an address change while still processing the short packet.
//                ST_PKTEND_WAIT: begin
//                    state <= ST_SWITCH;
//                end

//                // --- READ CYCLE (DAC EP 0x03) ---

//                // Assert OE and wait 3 cycles for bus to be driven by FX3
//                ST_READ_OE: begin
//                    sloe_n <= 1'b0; 
//                    read_wait_cnt <= read_wait_cnt + 1'b1;
//                    if (read_wait_cnt == 2'd2) begin 
//                        read_wait_cnt <= 2'd0;
//                        state <= ST_READ_PULSE;
//                    end
//                end
                
//                // Assert SLRD for one cycle to request one word from FX3
//                ST_READ_PULSE: begin
//                    slrd_n <= 1'b0; 
//                    state  <= ST_READ_WAIT1;
//                end
                
//                // Deassert SLRD; data will appear on bus after two more cycles
//                ST_READ_WAIT1: begin
//                    slrd_n <= 1'b1; 
//                    state  <= ST_READ_WAIT2;
//                end
                
//                // Let data settle on the bus (pipeline delay)
//                ST_READ_WAIT2: begin
//                    state  <= ST_READ_CAPTURE; 
//                end
                
//                // Latch fdata_in into the circular BRAM buffer.
//                // bram_valid is set here on the first ever write, unblocking
//                // EP 0x82 from sending data on the next round-robin pass.
//                ST_READ_CAPTURE: begin
//                    loop_fifo[wr_ptr] <= fdata_in;
//                    wr_ptr     <= wr_ptr + 12'd1; // Auto-wraps at 4095
//                    bram_valid <= 1'b1;            // Mark BRAM as holding valid data
//                    state      <= ST_READ_END;
//                end
                
//                ST_READ_END: begin
//                    sloe_n <= 1'b1; 
//                    state  <= ST_SWITCH;
//                end

//                // Round-robin: 00 -> 01 -> 10 -> 00
//                ST_SWITCH: begin
//                    if      (faddr == 2'b00) faddr <= 2'b01; 
//                    else if (faddr == 2'b01) faddr <= 2'b10; 
//                    else                     faddr <= 2'b00; 
                    
//                    flag_wait_cnt <= 3'd0; 
//                    state <= ST_WAIT_FLG;  
//                end

//                default: state <= ST_IDLE;
//            endcase
//        end
//    end
//endmodule
