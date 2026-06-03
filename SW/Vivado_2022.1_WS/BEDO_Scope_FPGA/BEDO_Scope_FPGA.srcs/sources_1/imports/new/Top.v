`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01/22/2026 01:15:30 PM
// Design Name: 
// Module Name: Top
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

module top_adc_to_usb (
    input  wire       adc_clk,    // E.g., 100MHz
    input  wire       usb_clk,    // E.g., 200MHz
    input  wire       reset_n,    // Active low reset
    // ADC Physical Pins
    input  wire [7:0] adc_data_in,
    output wire       adc_cs_n,
    // USB Physical Pins
    output wire [7:0] usb_data_out,
    input  wire       usb_buffer_ready, // High if USB chip can take data
    output wire       usb_write_en      // Signal to USB chip to grab data
);

    // Internal Signals
    wire [7:0] fifo_wdata;
    wire       fifo_wr_en;
    wire       fifo_full;
    wire [7:0] fifo_rdata;
    wire       fifo_rd_en;
    wire       fifo_empty;

    // 1. ADC Controller Instance
    // This module runs on the slow adc_clk
    adc_interface u_adc (
        .clk      (adc_clk),
        .rst_n    (reset_n),
        .adc_pins (adc_data_in),
        .data_out (fifo_wdata),    // 8-bit sample
        .valid    (fifo_wr_en),    // Pulsed high when a sample is ready
        .busy     ()               // Optional
    );

    // 2. FIFO IP Instance (Instantiated from your Vendor Tool)
    // Note: We use the 'full' flag to prevent writing if the buffer is backed up
    async_fifo_8x1024 u_fifo (
        // Write Domain (ADC)
        .wr_clk   (adc_clk),
        .wr_en    (fifo_wr_en && !fifo_full), // Only write if not full!
        .din      (fifo_wdata),
        .full     (fifo_full),

        // Read Domain (USB)
        .rd_clk   (usb_clk),
        .rd_en    (fifo_rd_en),
        .dout     (fifo_rdata),
        .empty    (fifo_empty),
        
        .rst      (!reset_n) // FIFOs usually take active-high reset
    );

    // 3. USB Side Flow Control
    // Logic: If the FIFO has data AND the USB chip is ready, we move data.
    assign fifo_rd_en    = !fifo_empty && usb_buffer_ready;
    assign usb_data_out  = fifo_rdata;
    assign usb_write_en  = fifo_rd_en; // Tell USB chip data is valid on this cycle

endmodule