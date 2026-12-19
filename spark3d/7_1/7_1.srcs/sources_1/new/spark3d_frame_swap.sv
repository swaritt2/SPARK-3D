// AI ASSISTED - Double framebuffer ownership controller
`timescale 1ns / 1ps

module spark3d_frame_swap (

    // GPU clock domain
    input logic gpu_clk,
    input logic gpu_rst,

    output logic [31:0] render_base,
    output logic swap_ready,
    output logic swap_done,
    output logic swap_error,

    // MIG clock domain
    input logic mig_clk,
    input logic mig_rst,

    input logic frame_commit,
    input logic frame_commit_error,

    // Pixel clock domain
    input logic pix_clk,
    input logic pix_rst,

    input logic swap_safe,

    output logic [31:0] scanout_base,
    output logic scanout_enable

);

    localparam logic [31:0] FB_A = 32'h80000000;
    localparam logic [31:0] FB_B = 32'h80040000;

    // MIG domain
    logic commit_bank;
    logic ack_mig;
    logic error_q;
    logic mig_online;

    // Pixel domain
    logic commit_pix;
    logic front_bank;
    logic front_valid;
    logic swap_apply;
    logic pix_online;

    // GPU domain
    logic ack_gpu;
    logic ack_gpu_q;
    logic mig_online_gpu;
    logic pix_online_gpu;
    logic error_gpu;


    // ============================================
    // MIG DOMAIN
    // Accept completed frames from AXI writer
    // ============================================

    always_ff @(posedge mig_clk) begin

        if (mig_rst) begin

            commit_bank <= 1'b0;
            error_q     <= 1'b0;
            mig_online  <= 1'b0;

        end
        else begin

            mig_online <= 1'b1;

            if (frame_commit && !error_q) begin

                if (frame_commit_error) begin

                    // Never display a failed frame
                    error_q <= 1'b1;

                end
                else if (commit_bank != ack_mig) begin

                    // Previous frame has not been acknowledged
                    error_q <= 1'b1;

                end
                else begin

                    // A completed back buffer is available
                    commit_bank <= ~commit_bank;

                end

            end
        end
    end


    // ============================================
    // PIXEL DOMAIN
    // Swap only at a safe frame boundary
    // ============================================

    assign swap_apply =
        swap_safe &&
        !pix_rst &&
        (commit_pix != front_bank);

    always_ff @(posedge pix_clk) begin

        if (pix_rst) begin

            front_bank  <= 1'b0;
            front_valid <= 1'b0;
            pix_online  <= 1'b0;

        end
        else begin

            pix_online <= 1'b1;

            if (swap_apply) begin

                front_bank  <= commit_pix;
                front_valid <= 1'b1;

            end
        end
    end

    // Present the new base address on the same edge
    // that the scanout controller captures it.

    assign scanout_base =
        (swap_apply ? commit_pix : front_bank)
        ? FB_B : FB_A;

    // Keep display disabled until the first valid frame.
    assign scanout_enable =
        !pix_rst && (front_valid || swap_apply);


    // ============================================
    // GPU DOMAIN
    // Acknowledge the completed buffer swap
    // ============================================

    always_ff @(posedge gpu_clk) begin

        if (gpu_rst) begin

            ack_gpu_q <= 1'b0;
            swap_done <= 1'b0;

        end
        else begin

            swap_done <= 1'b0;

            if (ack_gpu != ack_gpu_q) begin

                ack_gpu_q <= ack_gpu;
                swap_done <= 1'b1;

            end
        end
    end

    // Renderer always uses the opposite buffer.
    assign render_base = ack_gpu_q ? FB_A : FB_B;

    assign swap_error = error_gpu;

    // Startup readiness, not a per-frame handshake.
    assign swap_ready =
        mig_online_gpu &&
        pix_online_gpu &&
        !gpu_rst &&
        !error_gpu;


    // ============================================
    // CLOCK DOMAIN CROSSINGS
    // ============================================

    // Completed frame request: MIG -> Pixel
    xpm_cdc_single #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .SIM_ASSERT_CHK(1),
        .SRC_INPUT_REG(0)
    ) u_commit_to_pix (
        .src_clk(mig_clk),
        .src_in(commit_bank),
        .dest_clk(pix_clk),
        .dest_out(commit_pix)
    );

    // Swap acknowledgement: Pixel -> MIG
    xpm_cdc_single #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .SIM_ASSERT_CHK(1),
        .SRC_INPUT_REG(0)
    ) u_ack_to_mig (
        .src_clk(pix_clk),
        .src_in(front_bank),
        .dest_clk(mig_clk),
        .dest_out(ack_mig)
    );

    // Swap acknowledgement: Pixel -> GPU
    xpm_cdc_single #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .SIM_ASSERT_CHK(1),
        .SRC_INPUT_REG(0)
    ) u_ack_to_gpu (
        .src_clk(pix_clk),
        .src_in(front_bank),
        .dest_clk(gpu_clk),
        .dest_out(ack_gpu)
    );

    // MIG readiness: MIG -> GPU
    xpm_cdc_single #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .SIM_ASSERT_CHK(1),
        .SRC_INPUT_REG(0)
    ) u_mig_online (
        .src_clk(mig_clk),
        .src_in(mig_online),
        .dest_clk(gpu_clk),
        .dest_out(mig_online_gpu)
    );

    // Pixel readiness: Pixel -> GPU
    xpm_cdc_single #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .SIM_ASSERT_CHK(1),
        .SRC_INPUT_REG(0)
    ) u_pix_online (
        .src_clk(pix_clk),
        .src_in(pix_online),
        .dest_clk(gpu_clk),
        .dest_out(pix_online_gpu)
    );

    // Sticky frame error: MIG -> GPU
    xpm_cdc_single #(
        .DEST_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .SIM_ASSERT_CHK(1),
        .SRC_INPUT_REG(0)
    ) u_error_to_gpu (
        .src_clk(mig_clk),
        .src_in(error_q),
        .dest_clk(gpu_clk),
        .dest_out(error_gpu)
    );

endmodule