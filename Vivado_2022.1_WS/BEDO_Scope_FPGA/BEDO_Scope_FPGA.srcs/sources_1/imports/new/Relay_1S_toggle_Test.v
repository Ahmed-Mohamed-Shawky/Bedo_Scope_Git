`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/30/2025 04:45:25 PM
// Design Name: 
// Module Name: Relay_1S_toggle_Test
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


module Relay_1S_toggle_Test #(parameter delay = 32'd100_000_000) (
    input clk,
    input rst_n,
    output reg Relay3
    );
    
    /*
    wire [31:0] counter_reg = 0;
    
    assign relay = (counter_reg > delay) ? ~relay : relay;
    assign counter_reg = (counter_reg > delay) ? counter_reg+1 : 32'd0 ;
    */
    
    reg [31:0] counter_reg;
    
    always @(posedge clk or negedge rst_n) begin    
     if(!rst_n) begin
        Relay3 <= 0;
        counter_reg <= 0;
     end else begin
        if(counter_reg > delay) begin
            Relay3  <= ~Relay3;
            counter_reg <= 0;
        end else begin
            counter_reg <= counter_reg + 1;
        end    
     end
    end
    
endmodule
