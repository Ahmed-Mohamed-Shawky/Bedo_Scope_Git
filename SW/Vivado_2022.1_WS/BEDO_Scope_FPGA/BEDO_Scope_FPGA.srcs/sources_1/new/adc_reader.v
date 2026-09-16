
`timescale 1ns / 1ps

module adc_reader (
    input  wire        clk_50mhz,     // The 50MHz clock from MMCM
    input  wire        reset_n,
    
    // Physical ADC Input (AD9288)
    input  wire [7:0]  adc_A_data_in,
    input  wire [7:0]  adc_B_data_in,
    
    // --- Output to FIFO 1 (faddr 00 -> EP 0x81) ---
    // Packs {adc_B_data_in, adc_A_data_in} into a 16-bit word.
    // Python splits the received bytes back out as Upper (ADC B) and Lower (ADC A).
    input  wire        fifo1_full,    
    output reg  [15:0] fifo1_data,
    output reg         fifo1_wr_en,
    
    // --- Output to FIFO 2 (faddr 01 -> EP 0x82) ---
    // NOTE: This FIFO is currently unused. fifo2_rden is held LOW in
    // fx3_fifo_controller, so EP 0x82 carries the DAC loopback from BRAM
    // instead of ADC B data. This module still writes ramp data into FIFO 2
    // until fifo2_full asserts, after which writes stop and the FIFO stalls.
    // Re-enable the fifo2_rden path in fx3_fifo_controller when ADC B
    // streaming is needed.
    input  wire        fifo2_full,    
    output reg  [15:0] fifo2_data,
    output reg         fifo2_wr_en
);

    // Ramp generators for FIFO 2 (currently stalled / unused path)
    reg [7:0] ramp_up;
    reg [7:0] ramp_down;

    // Recovery delay counter: Xilinx FIFO generator requires >= 60 cycles
    // after reset deassertion before wr_en can be safely asserted
    reg [6:0] rst_delay_cnt;

    always @(posedge clk_50mhz) begin
        if (!reset_n) begin
            rst_delay_cnt <= 7'd0;
            ramp_up       <= 8'd0;
            ramp_down     <= 8'hFF;
            fifo1_wr_en   <= 1'b0;
            fifo2_wr_en   <= 1'b0;
            fifo1_data    <= 16'd0;
            fifo2_data    <= 16'd0;
        end else begin
            
            // Default: do not write this cycle
            fifo1_wr_en <= 1'b0;
            fifo2_wr_en <= 1'b0;
            
            if (rst_delay_cnt < 7'd64) begin
                rst_delay_cnt <= rst_delay_cnt + 1'b1;
            end else begin
                // FIFO 1 (ADC A + B packed): write only when there is space.
                // Checking fifo1_full prevents overflow if the FX3 controller
                // cannot drain the FIFO fast enough (e.g. during USB stalls).
                if (!fifo1_full) begin
                    fifo1_data  <= {adc_B_data_in, adc_A_data_in};
                    fifo1_wr_en <= 1'b1;
                end
                
                // FIFO 2 (ramp data): write only when there is space.
                // This FIFO fills once and stalls because fifo2_rden=0 in the
                // controller. The full check prevents synthesis warnings and
                // avoids undefined write-while-full behaviour in simulation.
                if (!fifo2_full) begin
                    fifo2_data  <= {ramp_down, ramp_up};
                    fifo2_wr_en <= 1'b1;
                    
                    ramp_up   <= ramp_up   + 1'b1;
                    ramp_down <= ramp_down - 1'b1;
                end
            end
        end
    end
endmodule

//`timescale 1ns / 1ps

//module adc_reader (
//    input  wire        clk_50mhz,     // The 50MHz clock from MMCM
//    input  wire        reset_n,
    
//    // Physical ADC Input (Ignored for this test)
//    input  wire [7:0]  adc_A_data_in,
//    input  wire [7:0]  adc_B_data_in,
    
//    // --- Output to FIFO 1 (Address 00) ---
//    input  wire        fifo1_full,    
//    output reg  [15:0] fifo1_data,
//    output reg         fifo1_wr_en,
    
//    // --- Output to FIFO 2 (Address 01) ---
//    input  wire        fifo2_full,    
//    output reg  [15:0] fifo2_data,
//    output reg         fifo2_wr_en
//);

//    // Speed throttle to match the Simulator's 5MHz rate
////    reg [3:0] decimate_cnt; 

//    // Ramp Generators
//    reg [7:0] ramp_up;
//    reg [7:0] ramp_down;

//    always @(posedge clk_50mhz) begin
//        if (!reset_n) begin
////            decimate_cnt <= 4'd0;
//            ramp_up      <= 8'd0;
//            ramp_down    <= 8'hFF;
//            fifo1_wr_en  <= 1'b0;
//            fifo2_wr_en  <= 1'b0;
//            fifo1_data   <= 16'd0;
//            fifo2_data   <= 16'd0;
//        end else begin
            
//            // Default: Do not write
//            fifo1_wr_en <= 1'b0;
//            fifo2_wr_en <= 1'b0;
            
//            // Throttle: Only execute logic every 10th clock cycle (50MHz / 5 = 10MHz)
////            if (decimate_cnt == 4'd4) begin
////                decimate_cnt <= 4'd0;
                
//                // ---------------------------------------------------------
//                // DIFFERENCE 1: "THE BLIND WRITE"
//                // We no longer check `if (!fifo_full)`. We force the data in!
//                // ---------------------------------------------------------
                
//                if (!fifo1_full) begin
//                    // Pack Buffer 1 (Dummy Square Wave Data)                    
////                    fifo1_data  <= 16'h5AA5;
//                    fifo1_data  <= {adc_B_data_in, adc_A_data_in};
//                    fifo1_wr_en <= 1'b1;
//                end
                
//                if (!fifo2_full) begin
//                    // Pack Buffer 2 (Up and Down Ramps)
//                    fifo2_data  <= {ramp_down, ramp_up};
//                    fifo2_wr_en <= 1'b1;
                    
//                    // Increment counters
//                    ramp_up   <= ramp_up + 1'b1;
//                    ramp_down <= ramp_down - 1'b1;
//                end
////            end else begin
////                decimate_cnt <= decimate_cnt + 1'b1;
////            end
//        end
//    end
//endmodule