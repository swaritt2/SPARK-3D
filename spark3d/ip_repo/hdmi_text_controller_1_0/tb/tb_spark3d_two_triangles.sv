`timescale 1ns / 1ps
// ============================================================================
// AI-GENERATED VERIFICATION CODE (ChatGPT, November 2026)
// ECE 385 SPARK-3D: Controller + REAL rasterizer + framebuffer testbench.
// Requires you to add clear_first to the rasterizer interface and IDLE path.
// Not part of the synthesizable GPU or the Vivado top-level.
// ============================================================================

module tb_spark3d_two_triangles;
    // Smaller test image to make simulation fast, while preserving the
    // actual FSM, edge-function math and BRAM read/write logic.
    localparam int WIDTH  = 64;
    localparam int HEIGHT = 48;
    localparam int ADDR_W = $clog2(WIDTH * HEIGHT);
    localparam int COUNT_W = $clog2(2 + 1);

    logic clk = 1'b0;
    always #5 clk = ~clk;  // 100 MHz
    logic rst = 1'b1;
    logic frame_start = 1'b0;

    logic rasterizer_start, clear_first;
    logic rasterizer_busy, rasterizer_done;
    logic [COUNT_W-1:0] triangle_index;
    logic frame_busy, frame_done;
    logic [9:0] x0, y0, x1, y1, x2, y2;
    logic [11:0] triangle_color;
    logic [11:0] background_color = 12'h024;

    logic fb_we;
    logic [ADDR_W-1:0] fb_addr;
    logic [11:0] fb_wdata;
    logic [31:0] render_cycles;
    logic [ADDR_W-1:0] rd_addr = '0;
    logic [11:0] rd_data;

    spark3d_controller #(.NUM_TRIANGLES(2)) controller (
        .clk(clk), .rst(rst), .frame_start(frame_start),
        .rasterizer_busy(rasterizer_busy), .rasterizer_done(rasterizer_done),
        .rasterizer_start(rasterizer_start), .clear_first(clear_first),
        .triangle_index(triangle_index),
        .frame_busy(frame_busy), .frame_done(frame_done)
    );

    // Temporary two-entry combinational triangle ROM. Different locations
    // and colors allow the test to verify that triangle 0 survives triangle 1.
    always_comb begin
        x0 = 10'd5;  y0 = 10'd5;
        x1 = 10'd25; y1 = 10'd5;
        x2 = 10'd15; y2 = 10'd25;
        triangle_color = 12'hF40; // orange
        if (triangle_index == COUNT_W'(1)) begin
            x0 = 10'd36; y0 = 10'd8;
            x1 = 10'd56; y1 = 10'd8;
            x2 = 10'd46; y2 = 10'd28;
            triangle_color = 12'h0AF; // cyan-blue
        end
    end

    // This is the REAL rasterizer, not a fake busy/done model.
    spark3d_rasterizer #(.WIDTH(WIDTH), .HEIGHT(HEIGHT)) rasterizer (
        .clk(clk), .rst(rst), .start(rasterizer_start),
        .clear_first(clear_first), // Your planned addition to spark3d_rasterizer.sv
        .x0(x0), .y0(y0), .x1(x1), .y1(y1), .x2(x2), .y2(y2),
        .triangle_color(triangle_color), .background_color(background_color),
        .busy(rasterizer_busy), .done(rasterizer_done),
        .fb_we(fb_we), .fb_addr(fb_addr), .fb_wdata(fb_wdata),
        .render_cycles(render_cycles)
    );

    spark3d_framebuffer #(.WIDTH(WIDTH), .HEIGHT(HEIGHT)) framebuffer (
        .wr_clk(clk), .wr_en(fb_we), .wr_addr(fb_addr), .wr_data(fb_wdata),
        .rd_clk(clk), .rd_addr(rd_addr), .rd_data(rd_data)
    );

    integer starts = 0;
    always @(posedge clk) begin
        if (rst) begin
            starts = 0;
        end else if (rasterizer_start) begin
            if (starts >= 2)
                $fatal(1, "Controller issued too many starts");
            if (triangle_index !== COUNT_W'(starts))
                $fatal(1, "Wrong triangle index on start %0d", starts);
            if (clear_first !== (starts == 0))
                $fatal(1, "Wrong clear_first on start %0d", starts);
            $display("Starting triangle %0d, clear_first=%b", starts, clear_first);
            starts = starts + 1;
        end
    end

    task automatic expect_pixel(
        input int px, input int py, input logic [11:0] expected_color
    );
        begin
            @(negedge clk);
            rd_addr = ADDR_W'(py * WIDTH + px);
            @(posedge clk);
            #1; // synchronous framebuffer read; sample after nonblocking update
            if (rd_data !== expected_color)
                $fatal(1, "Pixel (%0d,%0d): got %03h, expected %03h",
                       px, py, rd_data, expected_color);
            $display("PASS pixel (%0d,%0d) = %03h", px, py, rd_data);
        end
    endtask

    initial begin
        repeat (4) @(negedge clk);
        rst = 1'b0;
        @(negedge clk);
        frame_start = 1'b1;
        @(negedge clk);
        frame_start = 1'b0;

        wait (frame_done == 1'b1);
        @(negedge clk);
        if (starts != 2)
            $fatal(1, "Expected 2 triangle render starts, got %0d", starts);

        // Both triangles must remain after the second one finishes.
        expect_pixel(15, 10, 12'hF40);  // inside first triangle
        expect_pixel(46, 13, 12'h0AF);  // inside second triangle
        expect_pixel(0, 0, 12'h024);   // background
        expect_pixel(63, 47, 12'h024); // background
        expect_pixel(31, 30, 12'h024); // between the two triangles

        $display("TWO-TRIANGLE INTEGRATION TEST PASSED");
        $finish;
    end

    initial begin
        #1_000_000; // 1 ms watchdog; small 64x48 test needs ~0.1 ms
        $fatal(1, "TWO-TRIANGLE TEST TIMEOUT");
    end
endmodule
