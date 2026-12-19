// AI GENERATED - Scanout startup reset coordination
`timescale 1ns / 1ps

module spark3d_scanout_reset (
    input wire pix_clk,
    input wire mig_clk,

    input wire pix_reset_req,
    input wire mig_reset_req,
    input wire mig_calib_done,

    output reg pix_reset = 1'b1,
    output reg mig_reset = 1'b1
);

    wire reset_req;
    wire pix_reset_sync;
    wire mig_reset_sync;

    assign reset_req = pix_reset_req ||
                       mig_reset_req ||
                       !mig_calib_done;

    xpm_cdc_async_rst #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .RST_ACTIVE_HIGH(1)
    ) u_pix_reset (
        .src_arst(reset_req),
        .dest_clk(pix_clk),
        .dest_arst(pix_reset_sync)
    );

    xpm_cdc_async_rst #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .RST_ACTIVE_HIGH(1)
    ) u_mig_reset (
        .src_arst(reset_req),
        .dest_clk(mig_clk),
        .dest_arst(mig_reset_sync)
    );

    // Registered resets for the synchronous XPM FIFO
    // reset inputs and the local controllers.
    always @(posedge pix_clk)
        pix_reset <= pix_reset_sync;

    always @(posedge mig_clk)
        mig_reset <= mig_reset_sync;

endmodule