`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01/27/2026 04:52:30 PM
// Design Name: 
// Module Name: Mirror_Buffer_Test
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


module Mirror_Buffer_Test  #(parameter delay = 32'd100) (
    // FPGA clk & rst
    input clk,
    input rst_n,
    // ADC Pins 
    output ADC_Mode,
    output ADC_B_Clk,
    input [7:0] ADC_B_In,
    // Gain Configuration
    output Relay3,
    output Relay4,
    output Mux_2_S0,
    output Mux_2_S1,
    output Mux_2_1_S0,
    output Mux_2_1_S1,
    // CY Fx3 pins
    output [7:0] FPGA_FX3_Out
    );
    
    // ADC Mode 1 -> Data Align Enabled    0 -> Normal Operation  (Data Align Disabled).
    assign ADC_Mode = 0;  
    
    // Gain Configuration
    assign Relay3 = 1;
    assign Relay4 = 1;
    assign Mux_2_S0 = 0;
    assign Mux_2_S1 = 1;
    assign Mux_2_1_S0 = 0;
    assign Mux_2_1_S1 = 0;
    
    // Buffer the ADC in and out on FX3 pins
    assign FPGA_FX3_Out = ADC_B_In;
    //assign FPGA_FX3_Out = 8'b0;
    
    
    // This "forwards" the internal FPGA clock to the physical ADC pin
    ODDR #(
        .DDR_CLK_EDGE("OPPOSITE_EDGE"), 
        .INIT(1'b0), 
        .SRTYPE("SYNC")
    ) u_adc_clk_forward (
        .Q(ADC_B_Clk), // Connected to AD9288 ENCODE pin
        .C(clk),   // Your internal 100MHz clock
        .CE(1'b1),
        .D1(1'b1),          // High on rising edge
        .D2(1'b0),          // Low on falling edge
        .R(1'b0),
        .S(1'b0)
    );
    
    /*
    reg [7:0] Counter;
    
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n)begin
            ADC_B_Clk <= 0;
            Counter <= 8'b0;
        end else begin
            Counter <= Counter + 1;
            if (Counter == 0) begin
                ADC_B_Clk <= ~ADC_B_Clk;
            end
        end
    end
    */
    /*
    reg [31:0] counter_reg;
    
    always @(posedge clk or negedge rst_n) begin    
     if(!rst_n) begin
        ADC_B_Clk <= 0;
        counter_reg <= 0;
     end else begin
        if(counter_reg > delay) begin
            ADC_B_Clk  <= ~ADC_B_Clk;
            counter_reg <= 0;
        end else begin
            counter_reg <= counter_reg + 1;
        end    
     end
    end
    */
endmodule
