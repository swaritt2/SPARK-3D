`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/26/2026 11:41:22 PM
// Design Name: 
// Module Name: mb_hdmi_top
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


module mb_hdmi_top(
    input logic Clk,
    input logic reset_rtl_0,
   //UART
   
   input logic uart_rtl_0_rxd,
   output logic uart_rtl_0_txd,
   
   //HDMI
   output logic hdmi_tmds_clk_n,
   output logic hdmi_tmds_clk_p,
   output logic [2:0] hdmi_tmds_data_n,
   output logic [2:0] hdmi_tmds_data_p,
   // USB host controller signals
    input logic [0:0] gpio_usb_int_tri_i,
    output logic gpio_usb_rst_tri_o,
    
    input logic usb_spi_miso,
    output logic usb_spi_mosi,
    output logic usb_spi_sclk,
    output logic usb_spi_ss,
       // DDR3 physical interface
    output wire [12:0] DDR3_0_0_addr,
    output wire [2:0]  DDR3_0_0_ba,
    output wire        DDR3_0_0_cas_n,
    output wire [0:0]  DDR3_0_0_ck_n,
    output wire [0:0]  DDR3_0_0_ck_p,
    output wire [0:0]  DDR3_0_0_cke,
    output wire [1:0]  DDR3_0_0_dm,
    inout  wire [15:0] DDR3_0_0_dq,
    inout  wire [1:0]  DDR3_0_0_dqs_n,
    inout  wire [1:0]  DDR3_0_0_dqs_p,
    output wire [0:0]  DDR3_0_0_odt,
    output wire        DDR3_0_0_ras_n,
    output wire        DDR3_0_0_reset_n,
    output wire        DDR3_0_0_we_n
    );
    
    logic reset_n;
    assign reset_n = ~reset_rtl_0;
    wire clk_ibuf;
    wire clk_buffered;
    
    IBUF board_clk_ibuf (
        .I(Clk),
        .O(clk_ibuf)
    );
    
    BUFG board_clk_bufg (
        .I(clk_ibuf),
        .O(clk_buffered)
    );
    mb_block_wrapper mb_block_inst (.clk_100MHz(clk_buffered),
                    .reset_rtl_0(reset_n),
                    .uart_rtl_0_rxd(uart_rtl_0_rxd),
                    .uart_rtl_0_txd(uart_rtl_0_txd),
                    
                    .HDMI_0_tmds_clk_n (hdmi_tmds_clk_n),
                    .HDMI_0_tmds_clk_p  (hdmi_tmds_clk_p),
                    .HDMI_0_tmds_data_n (hdmi_tmds_data_n),
                    .HDMI_0_tmds_data_p (hdmi_tmds_data_p),
                    // DDR3 connections
                    .DDR3_0_0_addr    (DDR3_0_0_addr),
                    .DDR3_0_0_ba      (DDR3_0_0_ba),
                    .DDR3_0_0_cas_n   (DDR3_0_0_cas_n),
                    .DDR3_0_0_ck_n    (DDR3_0_0_ck_n),
                    .DDR3_0_0_ck_p    (DDR3_0_0_ck_p),
                    .DDR3_0_0_cke     (DDR3_0_0_cke),
                    .DDR3_0_0_dm      (DDR3_0_0_dm),
                    .DDR3_0_0_dq      (DDR3_0_0_dq),
                    .DDR3_0_0_dqs_n   (DDR3_0_0_dqs_n),
                    .DDR3_0_0_dqs_p   (DDR3_0_0_dqs_p),
                    .DDR3_0_0_odt     (DDR3_0_0_odt),
                    .DDR3_0_0_ras_n   (DDR3_0_0_ras_n),
                    .DDR3_0_0_reset_n (DDR3_0_0_reset_n),
                    .DDR3_0_0_we_n    (DDR3_0_0_we_n),
                    // USB host controller connections
                    .gpio_usb_int_tri_i (gpio_usb_int_tri_i),
                    .gpio_usb_rst_tri_o (gpio_usb_rst_tri_o),
                    .usb_spi_miso       (usb_spi_miso),
                    .usb_spi_mosi       (usb_spi_mosi),
                    .usb_spi_sclk       (usb_spi_sclk),
                    .usb_spi_ss         (usb_spi_ss)
    );
endmodule
