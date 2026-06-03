`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/22/2026 10:51:05 AM
// Design Name: 
// Module Name: CLK_Out_Test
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


module CLK_Out_Test(
    input  wire clk_in,         // 100MHz Input Pin
//    input  wire reset,          // System Reset
    output wire clk_out_200,    // 200MHz Output
    output wire locked          // Status signal: '1' when clock is stable
);

    wire clk_fb;
    wire clk_200_unbuffered;
    
    wire reset;
    assign reset = 0;

    // MMCM Primitive
    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"),
        .CLKIN1_PERIOD(10.0),      // 100MHz = 10ns period
        .CLKFBOUT_MULT_F(12.0),    // 100MHz * 12 = 1200MHz VCO
        .CLKOUT0_DIVIDE_F(24.0),    // 1200MHz / 6 = 200MHz
        .DIVCLK_DIVIDE(1),
        .STARTUP_WAIT("FALSE")
    ) mmcm_doubler_inst (
        .CLKIN1(clk_in),
        .CLKOUT0(clk_200_unbuffered),
        .CLKFBOUT(clk_fb),
        .CLKFBIN(clk_fb),
        .RST(reset),
        .LOCKED(locked),
        .PWRDWN(1'b0)
    );

    // Promote the 200MHz signal to a Global Clock Lane
    BUFG clk_out_bufg (
        .I(clk_200_unbuffered),
        .O(clk_out_200)
    );
    
endmodule
