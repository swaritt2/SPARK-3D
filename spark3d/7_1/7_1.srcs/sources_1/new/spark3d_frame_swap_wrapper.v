// AI ASSISTED - Frame swap block design wrapper
`timescale 1ns / 1ps

module spark3d_frame_swap_wrapper (
    input wire gpu_clk,
    input wire gpu_rst,

    output wire [31:0] render_base,
    output wire swap_ready,
    output wire swap_done,
    output wire swap_error,

    input wire mig_clk,
    input wire mig_rst,

    input wire frame_commit,
    input wire frame_commit_error,

    input wire pix_clk,
    input wire pix_rst,

    input wire swap_safe,

    output wire [31:0] scanout_base,
    output wire scanout_enable
);

    spark3d_frame_swap u_swap (
        .gpu_clk            (gpu_clk),
        .gpu_rst            (gpu_rst),

        .render_base        (render_base),
        .swap_ready         (swap_ready),
        .swap_done          (swap_done),
        .swap_error         (swap_error),

        .mig_clk            (mig_clk),
        .mig_rst            (mig_rst),

        .frame_commit       (frame_commit),
        .frame_commit_error (frame_commit_error),

        .pix_clk            (pix_clk),
        .pix_rst            (pix_rst),

        .swap_safe          (swap_safe),

        .scanout_base       (scanout_base),
        .scanout_enable     (scanout_enable)
    );

endmodule