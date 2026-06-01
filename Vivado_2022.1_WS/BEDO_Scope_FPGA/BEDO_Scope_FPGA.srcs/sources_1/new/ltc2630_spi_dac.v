`timescale 1ns / 1ps

module ltc2630_spi_dac (
    input  wire        clk,        // Should be ~25 MHz to 50 MHz max
    input  wire        reset_n,
    
    // Interface from FPGA FIFO
    input  wire [15:0] dac_data_in,
    input  wire        dac_data_valid, // High when data is available
    output reg         dac_ready,      // Tells FIFO it can read next word
    
    // Physical DAC Pins
    output reg         dac_cs_n,
    output reg         dac_sck,
    output reg         dac_sdi
);

    // LTC2630 specific command formatting
    localparam CMD_WRITE_UPDATE = 4'b0011;
    localparam DAC_ADDRESS      = 4'b0000;
    
    reg [23:0] shift_reg;
    reg [4:0]  bit_cnt;
    reg [1:0]  state;
    
    localparam ST_IDLE  = 2'd0;
    localparam ST_SHIFT = 2'd1;
    localparam ST_SYNC  = 2'd2;

    always @(posedge clk) begin
        if (!reset_n) begin
            dac_cs_n  <= 1'b1;
            dac_sck   <= 1'b0;
            dac_sdi   <= 1'b0;
            dac_ready <= 1'b1;
            bit_cnt   <= 5'd23;
            state     <= ST_IDLE;
        end else begin
            case (state)
                ST_IDLE: begin
                    dac_cs_n <= 1'b1;
                    dac_sck  <= 1'b0;
                    
                    if (dac_data_valid) begin
                        dac_ready <= 1'b0;
                        // Assemble the 24-bit frame: [CMD] [ADDR] [DATA 11:0] [XXXX]
                        // Note: Python sends uint16, so the 12-bit data is natively in dac_data_in[11:0]
                        shift_reg <= {CMD_WRITE_UPDATE, DAC_ADDRESS, dac_data_in[11:0], 4'b0000};
                        bit_cnt   <= 5'd23;
                        state     <= ST_SHIFT;
                    end else begin
                        dac_ready <= 1'b1;
                    end
                end
                
                ST_SHIFT: begin
                    dac_cs_n <= 1'b0;
                    
                    // Toggle SCK (SPI Mode 0: sample on rising, setup on falling)
                    dac_sck <= ~dac_sck;
                    
                    if (dac_sck == 1'b0) begin
                        // Falling edge: Setup Data
                        dac_sdi   <= shift_reg[bit_cnt];
                    end else begin
                        // Rising edge: Data is sampled by DAC. Move to next bit.
                        if (bit_cnt == 0) begin
                            state <= ST_SYNC;
                        end else begin
                            bit_cnt <= bit_cnt - 1'b1;
                        end
                    end
                end
                
                ST_SYNC: begin
                    // Pull CS high to latch the DAC and output the new analog voltage
                    dac_sck  <= 1'b0;
                    dac_cs_n <= 1'b1;
                    state    <= ST_IDLE;
                end
            endcase
        end
    end
endmodule