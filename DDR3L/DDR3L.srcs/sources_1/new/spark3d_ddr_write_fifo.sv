`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/30/2026 08:41:51 PM
// Design Name: 
// Module Name: spark3d_ddr_write_fifo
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



module spark3d_ddr_write_fifo (

    // Rasterizer clock domain
    input  logic        wr_clk,

    // AXI / MIG clock domain
    input  logic        rd_clk,

    // Active-high FIFO reset
    input  logic        rst,

    // Incoming write request
    input  logic        in_valid,
    input  logic [31:0] in_addr,
    input  logic [63:0] in_data,
    input  logic [7:0]  in_strb,
    output logic        in_ready,

    // Outgoing write request
    output logic        out_valid,
    output logic [31:0] out_addr,
    output logic [63:0] out_data,
    output logic [7:0]  out_strb,
    input  logic        out_ready
);
    logic [103:0] fifo_din, fifo_dout;
    
    logic fifo_full, fifo_empty;
    logic wr_rst_busy, rd_rst_busy;
    
    logic fifo_wr_en, fifo_rd_en;
    
    assign in_ready = !fifo_full && !wr_rst_busy && !rst;
    assign fifo_wr_en = in_valid && in_ready;
    
    assign out_valid = !fifo_empty && !rd_rst_busy && !rst;
    assign fifo_rd_en = out_valid && out_ready;
    
    assign fifo_din = {in_addr, in_data, in_strb};
    assign {out_addr, out_data, out_strb} = fifo_dout;
    //AI: 
    xpm_fifo_async #(
        .FIFO_MEMORY_TYPE  ("block"),
        .FIFO_WRITE_DEPTH  (256),
        .WRITE_DATA_WIDTH  (104),
        .READ_DATA_WIDTH   (104),
    
        .READ_MODE         ("fwft"),
        .FIFO_READ_LATENCY (0),
    
        .CDC_SYNC_STAGES   (2),
        .RELATED_CLOCKS    (0),
        .ECC_MODE          ("no_ecc"),
    
        .WR_DATA_COUNT_WIDTH (9),
        .RD_DATA_COUNT_WIDTH (9),
    
        .SIM_ASSERT_CHK    (1)
    ) u_write_fifo (
    
        // Clocks and reset
        .wr_clk       (wr_clk),
        .rd_clk       (rd_clk),
        .rst          (rst),
    
        // Write interface
        .din          (fifo_din),
        .wr_en        (fifo_wr_en),
        .full         (fifo_full),
        .wr_rst_busy  (wr_rst_busy),
    
        // Read interface
        .dout         (fifo_dout),
        .rd_en        (fifo_rd_en),
        .empty        (fifo_empty),
        .rd_rst_busy  (rd_rst_busy),
    
        // Additional inputs
        .sleep        (1'b0),
        .injectsbiterr(1'b0),
        .injectdbiterr(1'b0)
    );
endmodule

