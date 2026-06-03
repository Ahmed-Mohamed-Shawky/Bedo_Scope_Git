`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/04/2026 11:13:52 AM
// Design Name: 
// Module Name: adc_simulator
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


 module adc_simulator (
    input  wire        clk_100mhz,
    input  wire        reset_n,
    
    // Output to FIFO 1 (Address 00)
    output reg  [15:0] fifo1_data,
    output reg         fifo1_wr_en,
    
    // Output to FIFO 2 (Address 01)
    output reg  [15:0] fifo2_data,
    output reg         fifo2_wr_en
);

    // 5MHz Clock Divider (100MHz / 20 = 5MHz)
    reg [4:0] clk_div_cnt;
    wire      tick_5mhz = (clk_div_cnt == 5'd19);

    // Data Generators
    reg [7:0] phase_cnt;
    reg [7:0] ramp_up;
    reg [7:0] ramp_down;

    // Look-Up Tables
    reg [7:0] sine_lut [0:255]; 
    reg [7:0] cos_lut  [0:255]; 

    integer i;
    initial begin
        for (i = 0; i < 256; i = i + 1) begin
            sine_lut[i] = $rtoi(127.5 + 127.5 * $sin(2.0 * 3.14159265 * i / 256.0));
            cos_lut[i]  = $rtoi(127.5 + 127.5 * $cos(2.0 * 3.14159265 * i / 256.0));
        end
    end

    always @(posedge clk_100mhz or negedge reset_n) begin
        if (!reset_n) begin
            clk_div_cnt <= 5'd0;
            phase_cnt   <= 8'd0;
            ramp_up     <= 8'd0;
            ramp_down   <= 8'hFF;
            fifo1_wr_en <= 1'b0;
            fifo2_wr_en <= 1'b0;
            fifo1_data  <= 16'd0;
            fifo2_data  <= 16'd0;
        end else begin
            // Default de-assert
            fifo1_wr_en <= 1'b0;
            fifo2_wr_en <= 1'b0;

            if (tick_5mhz) begin
                clk_div_cnt <= 5'd0;
                
                // Pack Buffer 1 (Sine and Cosine)
                fifo1_data  <= {cos_lut[phase_cnt], sine_lut[phase_cnt]};
                fifo1_wr_en <= 1'b1;
                
                // Pack Buffer 2 (Up and Down Ramps)
                fifo2_data  <= {ramp_down, ramp_up};
                fifo2_wr_en <= 1'b1;
                
                // Increment counters
                phase_cnt <= phase_cnt + 1'b1;
                ramp_up   <= ramp_up + 1'b1;
                ramp_down <= ramp_down - 1'b1;
                
            end else begin
                clk_div_cnt <= clk_div_cnt + 1'b1;
            end
        end
    end
endmodule