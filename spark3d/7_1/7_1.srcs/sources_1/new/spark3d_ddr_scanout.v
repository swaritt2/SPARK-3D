// AI GENERATED - System integration
`timescale 1ns / 1ps

module spark3d_ddr_scanout (

    // Pixel clock domain
    input wire pix_clk,
    input wire pix_rst,
    input wire scanout_enable,
    output wire swap_safe,
    // MIG clock domain
    input wire mig_clk,
    input wire mig_rst,

    // Raw VGA timing signals
    input wire [9:0] draw_x,
    input wire [9:0] draw_y,
    input wire video_active,

    input wire [31:0] framebuffer_base,

    // AXI reader request interface
    output wire [31:0] rd_addr,
    output wire [7:0] rd_len,
    output wire rd_valid,
    input wire rd_ready,

    // AXI reader response interface
    input wire [63:0] rd_data,
    input wire rd_data_valid,
    input wire rd_data_last,
    input wire rd_error,
    output wire rd_data_ready,

    // HDMI pixel output
    output wire [11:0] pixel_rgb,
    output wire underflow
);

    // ========================================
    // DISPLAY TIMING
    // ========================================

    wire frame_begin;
    wire row_start;
    wire row_end;
    wire [7:0] display_row;

    reg frame_seen;

    assign frame_begin = (draw_x == 10'd0) &&
                         (draw_y == 10'd480);

    // Avoid reporting underflow before our
    // first opportunity to prefetch a frame.
    always @(posedge pix_clk) begin
        if(pix_rst)
            frame_seen <= 1'b0;
        else if(frame_begin)
            frame_seen <= 1'b1;
    end

    assign row_start = frame_seen &&
                       video_active &&
                       (draw_x == 10'd0) &&
                       !draw_y[0];

    assign row_end = frame_seen &&
                     video_active &&
                     (draw_x == 10'd639) &&
                     draw_y[0];

    assign display_row = draw_y[8:1];

    // ========================================
    // INTERNAL SIGNALS
    // ========================================

    wire fill_req_valid;
    wire fill_req_ready;
    wire fill_req_bank;
    wire [7:0] fill_req_row;
    wire [31:0] fill_req_base;

    wire fill_rsp_valid;
    wire fill_rsp_ready;
    wire fill_rsp_error;

    wire fill_start;
    wire fill_bank;
    wire [7:0] fill_row;
    wire [31:0] fill_base;

    wire fill_busy;
    wire fill_done;
    wire fill_error;

    wire line_start;
    wire [31:0] line_addr;
    wire line_busy;
    wire line_done;
    wire line_error;

    wire lb_we;
    wire [6:0] lb_wr_addr;
    wire [63:0] lb_wr_data;

    wire lb_a_we;
    wire lb_b_we;

    wire display_bank;
    wire display_valid;

    wire [6:0] lb_rd_addr;
    wire lb_a_rd_en;
    wire lb_b_rd_en;

    wire [63:0] lb_a_rd_data;
    wire [63:0] lb_b_rd_data;

    // ========================================
    // SCANOUT CONTROLLER
    // ========================================

    spark3d_scanout_controller u_scanout (
        .clk(pix_clk),
        .rst(pix_rst),
        .scanout_enable (scanout_enable),
        .swap_safe      (swap_safe),
        .frame_begin(frame_begin),
        .row_start(row_start),
        .row_end(row_end),
        .video_active(video_active),
        .display_row(display_row),

        .framebuffer_base(framebuffer_base),

        .fill_req_valid(fill_req_valid),
        .fill_req_ready(fill_req_ready),
        .fill_req_bank(fill_req_bank),
        .fill_req_row(fill_req_row),
        .fill_req_base(fill_req_base),

        .fill_rsp_valid(fill_rsp_valid),
        .fill_rsp_ready(fill_rsp_ready),
        .fill_rsp_error(fill_rsp_error),

        .display_bank(display_bank),
        .display_valid(display_valid),

        .underflow(underflow)
    );

    // ========================================
    // CDC BRIDGE
    // ========================================

    spark3d_scanout_cdc u_cdc (
        .pix_clk(pix_clk),
        .pix_rst(pix_rst),

        .mig_clk(mig_clk),
        .mig_rst(mig_rst),

        .fill_req_valid(fill_req_valid),
        .fill_req_ready(fill_req_ready),
        .fill_req_bank(fill_req_bank),
        .fill_req_row(fill_req_row),
        .fill_req_base(fill_req_base),

        .fill_rsp_valid(fill_rsp_valid),
        .fill_rsp_ready(fill_rsp_ready),
        .fill_rsp_error(fill_rsp_error),

        .fill_start(fill_start),
        .fill_bank(fill_bank),
        .fill_row(fill_row),
        .framebuffer_base(fill_base),

        .fill_busy(fill_busy),
        .fill_done(fill_done),
        .fill_error(fill_error)
    );

    // ========================================
    // LINE FILL CONTROLLER
    // ========================================

    spark3d_line_fill_controller u_fill (
        .clk(mig_clk),
        .rst(mig_rst),

        .fill_start(fill_start),
        .fill_bank(fill_bank),
        .fill_row(fill_row),
        .framebuffer_base(fill_base),

        .fill_busy(fill_busy),
        .fill_done(fill_done),
        .fill_error(fill_error),

        .line_start(line_start),
        .line_addr(line_addr),

        .line_busy(line_busy),
        .line_done(line_done),
        .line_error(line_error),

        .lb_we(lb_we),
        .lb_a_we(lb_a_we),
        .lb_b_we(lb_b_we)
    );

    // ========================================
    // LINE FETCHER
    // ========================================

    spark3d_line_fetcher u_fetcher (
        .clk(mig_clk),
        .rst(mig_rst),

        .line_start(line_start),
        .line_addr(line_addr),

        .line_busy(line_busy),
        .line_done(line_done),
        .line_error(line_error),

        .rd_addr(rd_addr),
        .rd_len(rd_len),
        .rd_valid(rd_valid),
        .rd_ready(rd_ready),

        .rd_data(rd_data),
        .rd_data_valid(rd_data_valid),
        .rd_data_last(rd_data_last),
        .rd_error(rd_error),
        .rd_data_ready(rd_data_ready),

        .lb_we(lb_we),
        .lb_wr_addr(lb_wr_addr),
        .lb_wr_data(lb_wr_data)
    );

    // ========================================
    // LINE BUFFER A
    // ========================================

    spark3d_line_buffer u_bank_a (
        .wr_clk(mig_clk),
        .rd_clk(pix_clk),

        .wr_en(lb_a_we),
        .wr_addr(lb_wr_addr),
        .wr_data(lb_wr_data),

        .rd_en(lb_a_rd_en),
        .rd_addr(lb_rd_addr),
        .rd_data(lb_a_rd_data)
    );

    // ========================================
    // LINE BUFFER B
    // ========================================

    spark3d_line_buffer u_bank_b (
        .wr_clk(mig_clk),
        .rd_clk(pix_clk),

        .wr_en(lb_b_we),
        .wr_addr(lb_wr_addr),
        .wr_data(lb_wr_data),

        .rd_en(lb_b_rd_en),
        .rd_addr(lb_rd_addr),
        .rd_data(lb_b_rd_data)
    );

    // ========================================
    // PIXEL UNPACKER
    // ========================================

    spark3d_pixel_unpacker u_unpacker (
        .clk(pix_clk),
        .rst(pix_rst),

        .draw_x(draw_x),
        .display_bank(display_bank),
        .display_valid(display_valid),

        .lb_rd_addr(lb_rd_addr),
        .lb_a_rd_en(lb_a_rd_en),
        .lb_b_rd_en(lb_b_rd_en),

        .lb_a_rd_data(lb_a_rd_data),
        .lb_b_rd_data(lb_b_rd_data),

        .pixel_rgb(pixel_rgb)
    );

endmodule