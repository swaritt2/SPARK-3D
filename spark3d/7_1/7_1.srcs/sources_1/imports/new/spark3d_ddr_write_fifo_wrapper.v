`timescale 1ns / 1ps

// ============================================================================
// SPARK-3D DDR3 Write FIFO - Vivado Block Design Verilog Wrapper
// AI-GENERATED WRAPPER (ChatGPT, December 2026)
//
// Structural wrapper for spark3d_ddr_write_fifo.sv.
// No FIFO logic is implemented here; the existing SystemVerilog module
// contains the XPM asynchronous FIFO and VALID/READY handshakes.
// ============================================================================

module spark3d_ddr_write_fifo_wrapper (

    // FIFO write clock domain (GPU side)
(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 wr_clk CLK" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME wr_clk, ASSOCIATED_RESET gpu_rst" *)
input wire wr_clk,

// Active-high GPU-domain reset
(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 gpu_rst RST" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME gpu_rst, POLARITY ACTIVE_HIGH" *)
input wire gpu_rst,

// FIFO read clock domain (MIG side)
(* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 rd_clk CLK" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME rd_clk, ASSOCIATED_RESET rst" *)
input wire rd_clk,

// Active-high MIG-domain reset
(* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 rst RST" *)
(* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME rst, POLARITY ACTIVE_HIGH" *)
input wire rst,

// DDR3 calibration status (MIG domain)
input wire calib_done,

    // Producer input: enqueue one 104-bit write request on handshake
    input  wire        in_valid,
    input  wire [31:0] in_addr,
    input  wire [63:0] in_data,
    input  wire [7:0]  in_strb,
    output wire        in_ready,

    // Consumer output: dequeue one 104-bit write request on handshake
    output wire        out_valid,
    output wire [31:0] out_addr,
    output wire [63:0] out_data,
    output wire [7:0]  out_strb,
    input  wire        out_ready
);

    spark3d_ddr_write_fifo u_fifo (
        .wr_clk    (wr_clk),
        .rd_clk    (rd_clk),
        .rst       (rst),
        .gpu_rst    (gpu_rst),
        .calib_done (calib_done),
        .in_valid  (in_valid),
        .in_addr   (in_addr),
        .in_data   (in_data),
        .in_strb   (in_strb),
        .in_ready  (in_ready),

        .out_valid (out_valid),
        .out_addr  (out_addr),
        .out_data  (out_data),
        .out_strb  (out_strb),
        .out_ready (out_ready)
    );

endmodule
