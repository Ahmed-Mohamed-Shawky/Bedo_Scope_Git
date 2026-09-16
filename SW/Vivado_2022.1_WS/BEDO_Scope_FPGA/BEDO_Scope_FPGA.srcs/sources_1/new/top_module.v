`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/22/2026 05:11:50 PM
// Design Name: 
// Module Name: top_module
// Project Name: Bedo_Scope
// Target Devices: Spartan-7 (xc7s25ftgb196)
// Description: Top level for bidirectional DAQ with AD9288 and LTC2630 DAC
//              * Uses Unified FLAG A (Current_Thread_DMA_Ready)
//              * Tri-State Bidirectional 16-bit Data Bus
// 
//////////////////////////////////////////////////////////////////////////////////

module top_module (
    // System Clocks
    input  wire        sys_clk_p,   
//    input  wire        sys_clk_n,   
    
    // FX3 Slave FIFO Physical Interface
    output wire        fx3_pclk,
    inout  wire [15:0] fx3_fdata,     // <--- CHANGED: Now bidirectional (inout)
    output wire [1:0]  fx3_faddr,
    output wire        fx3_slcs_n,
    output wire        fx3_slwr_n,
    output wire        fx3_sloe_n,
    output wire        fx3_slrd_n,
    output wire        fx3_pktend_n,
    input  wire        fx3_flagA,     // <--- CHANGED: Single dynamic flag from FX3
 
    // Physical ADC Interface (AD9288)
    output wire        ADC_A_Clk,
    input  wire [7:0]  ADC_A_In,
    output wire        ADC_B_Clk,
    input  wire [7:0]  ADC_B_In,
    
    // Physical DAC Interface (LTC2630)
    output wire        dac_cs_n,
    output wire        dac_sck,
    output wire        dac_sdi,
    
    // Analog Front End: Gain & Mux Configuration
    output wire        Relay1,
    output wire        Relay2,
    output wire        Relay3,
    output wire        Relay4,
    output wire        Mux_1_S0,
    output wire        Mux_1_S1,
    output wire        Mux_1_1_S0,
    output wire        Mux_1_1_S1,
    output wire        Mux_2_S0,
    output wire        Mux_2_S1,
    output wire        Mux_2_1_S0,
    output wire        Mux_2_1_S1
);

    // ---------------------------------------------------------
    // STATIC HARDWARE ASSIGNMENTS
    // ---------------------------------------------------------
    wire reset_pb = 1'b1; 
    
    assign Relay1     = 1'b1;
    assign Relay2     = 1'b1;
    assign Relay3     = 1'b1;
    assign Relay4     = 1'b1;
    
    assign Mux_1_S0   = 1'b0;
    assign Mux_1_S1   = 1'b1;
    assign Mux_1_1_S0 = 1'b0;
    assign Mux_1_1_S1 = 1'b0;
    
    assign Mux_2_S0   = 1'b0;
    assign Mux_2_S1   = 1'b1;
    assign Mux_2_1_S0 = 1'b0;
    assign Mux_2_1_S1 = 1'b0;

    // ---------------------------------------------------------
    // CLOCK MANAGEMENT (MMCM)
    // ---------------------------------------------------------
    wire clk_100mhz;
    wire clk_50mhz;
    wire locked;

    // Vivado IP: clk_wiz_0
    clk_wiz_0 clk_gen (
        .clk_out1 (clk_100mhz),    // 100MHz for FX3 Slave FIFO
        .clk_out2 (clk_50mhz),     // 50MHz for ADC/DAC logic
        .resetn   (reset_pb),         
        .locked   (locked),           
        .clk_in1  (sys_clk_p)        
    );

    // ---------------------------------------------------------
    // CLOCK FORWARDING (ODDR PRIMITIVES)
    // ---------------------------------------------------------
    // Forward 50MHz to physical ADC ENCA pin
    ODDR #(.DDR_CLK_EDGE("OPPOSITE_EDGE"), .INIT(1'b0), .SRTYPE("SYNC")) u_adc_A_clk_forward (
        .Q(ADC_A_Clk), 
        .C(clk_50mhz),
        .CE(1'b1), .D1(1'b1), .D2(1'b0), .R(1'b0), .S(1'b0)
    );

    // Forward 50MHz to physical ADC ENCB pin
    ODDR #(.DDR_CLK_EDGE("OPPOSITE_EDGE"), .INIT(1'b0), .SRTYPE("SYNC")) u_adc_B_clk_forward (
        .Q(ADC_B_Clk), 
        .C(clk_50mhz),
        .CE(1'b1), .D1(1'b1), .D2(1'b0), .R(1'b0), .S(1'b0)
    );

    // Forward 100MHz to physical FX3 PCLK pin
    ODDR #(.DDR_CLK_EDGE("OPPOSITE_EDGE"), .INIT(1'b0), .SRTYPE("SYNC")) pclk_oddr (
        .Q(fx3_pclk),
        .C(clk_100mhz),
        .CE(1'b1), .D1(1'b0), .D2(1'b1), .R(1'b0), .S(1'b0)
    );

    // ---------------------------------------------------------
    // FX3 TRI-STATE BUS LOGIC
    // ---------------------------------------------------------
    wire [15:0] fx3_fdata_out;
    wire [15:0] fx3_fdata_in = fx3_fdata; 
    
    // Tri-State Control:
    // If OE_N is High (Inactive), the FPGA drives the bus (Write to PC).
    // If OE_N is Low (Active), the FPGA sets its pins to High-Z (16'hZZZZ) so the FX3 can drive it (Read from PC).
    assign fx3_fdata = (fx3_sloe_n == 1'b1) ? fx3_fdata_out : 16'hZZZZ;

    // ---------------------------------------------------------
    // ADC READER & FIFOS (FPGA -> PC)
    // ---------------------------------------------------------
    wire fifo_reset = ~locked;

    wire [15:0] reader_fifo1_data;
    wire        reader_fifo1_wr_en;
    wire        fifo1_full;
    wire        fifo1_empty;
    wire [15:0] fifo1_rdata;
    wire        fifo1_rden;

    wire [15:0] reader_fifo2_data;
    wire        reader_fifo2_wr_en;
    wire        fifo2_full;
    wire        fifo2_empty;
    wire [15:0] fifo2_rdata;
    wire        fifo2_rden;

    adc_reader u_adc_reader (
        .clk_50mhz      (clk_50mhz),
        .reset_n        (locked),
        .adc_A_data_in  (ADC_A_In),
        .adc_B_data_in  (ADC_B_In),
        
        .fifo1_full     (fifo1_full),
        .fifo1_data     (reader_fifo1_data),
        .fifo1_wr_en    (reader_fifo1_wr_en),
        
        .fifo2_full     (fifo2_full),
        .fifo2_data     (reader_fifo2_data),
        .fifo2_wr_en    (reader_fifo2_wr_en)
    );

    // Vivado IP: fifo_generator_0 (Independent Clocks, FWFT, 16-bit)
    fifo_generator_0 u_fifo_1 (
        .rst     (fifo_reset),
        .wr_clk  (clk_50mhz),
        .rd_clk  (clk_100mhz),
        .din     (reader_fifo1_data),
        .wr_en   (reader_fifo1_wr_en),
        .dout    (fifo1_rdata),
        .rd_en   (fifo1_rden),
        .empty   (fifo1_empty),
        .full    (fifo1_full),
        .wr_rst_busy(),
        .rd_rst_busy()
    );

    fifo_generator_0 u_fifo_2 (
        .rst     (fifo_reset),
        .wr_clk  (clk_50mhz),
        .rd_clk  (clk_100mhz),
        .din     (reader_fifo2_data),
        .wr_en   (reader_fifo2_wr_en),
        .dout    (fifo2_rdata),
        .rd_en   (fifo2_rden),
        .empty   (fifo2_empty),
        .full    (fifo2_full),
        .wr_rst_busy(),
        .rd_rst_busy()
    );

    // ---------------------------------------------------------
    // DAC FIFO & SPI CONTROLLER (PC -> FPGA)
    // ---------------------------------------------------------
    wire [15:0] dac_fifo_data_in;
    wire        dac_fifo_wr_en;
    wire        dac_fifo_empty;
    wire        dac_fifo_full;
    wire [15:0] dac_fifo_data_out;
    wire        dac_fifo_rd_en;
    wire        dac_ready;

    // Vivado IP: fifo_generator_dac (Independent Clocks, FWFT, 16-bit)
    fifo_generator_0 u_dac_fifo (
        .rst     (fifo_reset),
        .wr_clk  (clk_100mhz),        // FX3 writes at 100MHz
        .rd_clk  (clk_50mhz),         // DAC reads at 50MHz
        .din     (dac_fifo_data_in),
        .wr_en   (dac_fifo_wr_en),
        .dout    (dac_fifo_data_out),
        .rd_en   (dac_fifo_rd_en),
        .empty   (dac_fifo_empty),
        .full    (dac_fifo_full),
        .wr_rst_busy(),
        .rd_rst_busy()                   
    );

    // Pull from DAC FIFO only when the SPI controller is ready for a new word
    assign dac_fifo_rd_en = ~dac_fifo_empty & dac_ready;

    ltc2630_spi_dac u_dac (
        .clk            (clk_50mhz), 
        .reset_n        (locked),
        .dac_data_in    (dac_fifo_data_out),
        .dac_data_valid (~dac_fifo_empty), 
        .dac_ready      (dac_ready),
        .dac_cs_n       (dac_cs_n),
        .dac_sck        (dac_sck),
        .dac_sdi        (dac_sdi)
    );

    // ---------------------------------------------------------
    // FX3 SLAVE FIFO ARBITER
    // ---------------------------------------------------------
    fx3_fifo_controller u_fx3_ctrl (
        .clk            (clk_100mhz),
        .reset_n        (locked),      
        .stream_en      (1'b1),
        
        // ADC IN Links (PC Reads)
        .fifo1_empty    (fifo1_empty),
        .fifo1_rdata    (fifo1_rdata),
        .fifo1_rden     (fifo1_rden),
        
        .fifo2_empty    (fifo2_empty),
        .fifo2_rdata    (fifo2_rdata),
        .fifo2_rden     (fifo2_rden), 
        
        // DAC OUT Link (PC Writes)
        .dac_fifo_full  (dac_fifo_full),
        .dac_data_out   (dac_fifo_data_in),
        .dac_wr_en      (dac_fifo_wr_en),

        // Physical FX3 Signals
        .fdata_in       (fx3_fdata_in),
        .fdata_out      (fx3_fdata_out),
        .faddr          (fx3_faddr),
        .slcs_n         (fx3_slcs_n),
        .slwr_n         (fx3_slwr_n),
        .sloe_n         (fx3_sloe_n),
        .slrd_n         (fx3_slrd_n),
        .pktend_n       (fx3_pktend_n),
        .flag_ready     (fx3_flagA)
    );

    // ---------------------------------------------------------
    // DEBUG CORES (Commented out until hardware JTAG debugger is attached)
    // Note: Always use clk_100mhz for ILA clock, NEVER fx3_pclk (ODDR output)
    // ---------------------------------------------------------
    /*
    FX3_ILA u_fx3_ila (
        .clk    (clk_100mhz),
        .probe0 (fx3_fdata),
        .probe1 (fx3_faddr),
        .probe2 (fx3_slcs_n),
        .probe3 (fx3_slwr_n),
        .probe4 (fx3_sloe_n),
        .probe5 (fx3_slrd_n),
        .probe6 (fx3_pktend_n),
        .probe7 (fx3_flagA)
    );
    */

endmodule