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
    input logic gpu_rst,
    input logic calib_done,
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
    logic mig_not_ready;
    logic mig_not_ready_wr;
    logic fifo_rst = 1'b1;
    logic fifo_rst_rd;

    assign mig_not_ready = rst || !calib_done;
    assign in_ready = !fifo_full &&
                  !wr_rst_busy &&
                  !fifo_rst &&
                  !gpu_rst;

    assign fifo_wr_en = in_valid && in_ready;
    
    assign out_valid = !fifo_empty &&
                       !rd_rst_busy &&
                       !fifo_rst_rd &&
                       !mig_not_ready;
    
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
        .rst          (fifo_rst),
    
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
    xpm_cdc_sync_rst #(
        .DEST_SYNC_FF(4),
        .INIT(1),
        .INIT_SYNC_FF(1)
    ) u_reset_sync (
        .src_rst(mig_not_ready_q),
        .dest_clk (wr_clk),
        .dest_rst (mig_not_ready_wr)
    );
    
    always_ff @(posedge wr_clk) begin
        fifo_rst <= gpu_rst || mig_not_ready_wr;
    end
    xpm_cdc_sync_rst #(
        .DEST_SYNC_FF(4),
        .INIT(1),
        .INIT_SYNC_FF(1)
    ) u_read_reset_sync (
        .src_rst  (fifo_rst),
        .dest_clk (rd_clk),
        .dest_rst (fifo_rst_rd)
    );
    logic mig_not_ready_q = 1'b1;

    always_ff @(posedge rd_clk) begin
        mig_not_ready_q <= mig_not_ready;
    end
endmodule

