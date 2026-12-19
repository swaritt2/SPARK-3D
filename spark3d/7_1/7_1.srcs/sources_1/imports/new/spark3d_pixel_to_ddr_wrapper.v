
`timescale 1ns / 1ps

// ============================================================================
// SPARK-3D Pixel-to-DDR Adapter - Verilog Block Design Wrapper
// AI-GENERATED WRAPPER (ChatGPT, December 2026)
// ============================================================================

module spark3d_pixel_to_ddr_wrapper (

    // Rasterizer interface
    input  wire        fb_we,
    input  wire [16:0] fb_addr,
    input  wire [11:0] fb_wdata,
    input  wire [31:0] fb_base_addr,
    output wire        fb_ready,

    // DDR3 write FIFO interface
    output wire        fifo_in_valid,
    output wire [31:0] fifo_in_addr,
    output wire [63:0] fifo_in_data,
    output wire [7:0]  fifo_in_strb,
    input  wire        fifo_in_ready,
    input wire frame_marker_valid,
    output wire frame_marker_ready
);

    spark3d_pixel_to_ddr u_pixel_to_ddr (
        .fb_we         (fb_we),
        .fb_addr       (fb_addr),
        .fb_wdata      (fb_wdata),
        .fb_base_addr  (fb_base_addr),
        .fb_ready      (fb_ready),

        .fifo_in_valid (fifo_in_valid),
        .fifo_in_addr  (fifo_in_addr),
        .fifo_in_data  (fifo_in_data),
        .fifo_in_strb  (fifo_in_strb),
        .frame_marker_valid (frame_marker_valid),
        .frame_marker_ready (frame_marker_ready),
        .fifo_in_ready (fifo_in_ready)
    );

endmodule
