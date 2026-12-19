// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_rasterizer_shader;

    localparam int WIDTH = 320;
    localparam int HEIGHT = 240;
    localparam int PIXELS = WIDTH*HEIGHT;
    localparam int ADDR_W = $clog2(PIXELS);

    logic clk = 0;
    logic rst;
    logic start;
    logic clear_first;
    logic fb_ready;

    logic [9:0] x0, y0, x1, y1, x2, y2;

    logic [11:0] triangle_color;
    logic [11:0] background_color;

    logic busy, done;
    logic fb_we;
    logic [ADDR_W-1:0] fb_addr;
    logic [11:0] fb_wdata;
    logic [31:0] render_cycles;

    integer passed = 0;

    always #5 clk = ~clk;

    spark3d_rasterizer #(
        .WIDTH(WIDTH),
        .HEIGHT(HEIGHT),
        .ADDR_W(ADDR_W)
    ) dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .clear_first(clear_first),
        .fb_ready(fb_ready),

        .x0(x0), .y0(y0),
        .x1(x1), .y1(y1),
        .x2(x2), .y2(y2),

        .triangle_color(triangle_color),
        .background_color(background_color),

        .busy(busy),
        .done(done),

        .fb_we(fb_we),
        .fb_addr(fb_addr),
        .fb_wdata(fb_wdata),

        .render_cycles(render_cycles)
    );

    // Independent edge-function reference.
    function automatic integer edge_ref(
        input integer ax, ay,
        input integer bx, by,
        input integer x, y
    );

        return (x-ax)*(by-ay) -
               (y-ay)*(bx-ax);

    endfunction

    // Reference triangle coverage.
    // Matches the rasterizer's inclusive edges.
    function automatic bit inside_ref(
        input integer address,
        input integer ax, ay,
        input integer bx, by,
        input integer cx, cy
    );

        integer x, y;
        integer e0, e1, e2;

        x = address % WIDTH;
        y = address / WIDTH;

        e0 = edge_ref(ax, ay, bx, by, x, y);
        e1 = edge_ref(bx, by, cx, cy, x, y);
        e2 = edge_ref(cx, cy, ax, ay, x, y);

        return (e0 >= 0) &&
               (e1 >= 0) &&
               (e2 >= 0);

    endfunction

    // Reference pixel shader.
    function automatic logic [11:0] shade_ref(
        input integer address,
        input logic [11:0] color
    );

        integer x, y;
        integer dx, dy;
        integer distance_squared;
        integer attenuation;
        integer r, g, b;

        x = address % WIDTH;
        y = address / WIDTH;

        dx = x - 64;
        dy = y - 48;

        distance_squared = dx*dx + dy*dy;

        attenuation = 256 -
                      distance_squared/512;

        if (attenuation < 160)
            attenuation = 160;

        r = (color[11:8]*attenuation + 128)/256;
        g = (color[7:4] *attenuation + 128)/256;
        b = (color[3:0] *attenuation + 128)/256;

        return {r[3:0], g[3:0], b[3:0]};

    endfunction

    task automatic test_triangle(
        input string test_name,

        input integer ax, ay,
        input integer bx, by,
        input integer cx, cy,

        input logic [11:0] material,
        input logic [11:0] background,

        input bit do_clear,
        input bit expect_draw
    );

        integer clear_count;
        integer draw_count;
        integer next_draw;
        integer cycles;

        integer clear_stalls;
        integer draw_stalls;

        integer expected_address;
        integer expected_cycles;

        logic [11:0] expected_color;

        bit held;
        bit clearing;

        logic [ADDR_W-1:0] held_addr;
        logic [11:0] held_data;

        clear_count = 0;
        draw_count = 0;
        next_draw = 0;
        cycles = 0;

        clear_stalls = 0;
        draw_stalls = 0;

        held = 0;

        $display("\n--- TEST: %s ---", test_name);

        // Locate the first expected triangle pixel.
        if (expect_draw) begin
            while (next_draw < PIXELS &&
                   !inside_ref(
                       next_draw,
                       ax, ay, bx, by, cx, cy
                   ))
                next_draw++;
        end

        // Submit triangle.
        @(negedge clk);

        x0 = ax;
        y0 = ay;
        x1 = bx;
        y1 = by;
        x2 = cx;
        y2 = cy;

        triangle_color = material;
        background_color = background;

        clear_first = do_clear;
        fb_ready = 1;
        start = 1;

        @(posedge clk);
        #1;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(1,
                "FAIL: %s - Startup handshake",
                test_name
            );

        @(negedge clk);
        start = 0;

        // Change external colors after acceptance.
        // Rasterizer should continue using latched colors.
        triangle_color = ~material;
        background_color = ~background;

        while (done !== 1'b1) begin

            // Simulate periodic DDR3 backpressure.
            // Two consecutive stalled cycles out of seven.
            fb_ready = ((cycles % 7) != 2) &&
                       ((cycles % 7) != 3);

            @(posedge clk);

            // Sample framebuffer interface before
            // sequential registers update.

            // A previously stalled write must remain stable.
            if (held) begin

                if (fb_we !== 1'b1 ||
                    fb_addr !== held_addr ||
                    fb_wdata !== held_data)
                    $fatal(1,
                        "FAIL: %s - Write changed during backpressure",
                        test_name
                    );

            end

            if (fb_we === 1'b1) begin

                clearing = do_clear &&
                           (clear_count < PIXELS);

                if (clearing) begin

                    // Clearing must use the original background
                    // color without applying the shader.
                    expected_address = clear_count;
                    expected_color = background;

                end
                else begin

                    if (!expect_draw)
                        $fatal(1,
                            "FAIL: %s - Unexpected triangle write",
                            test_name
                        );

                    if (next_draw >= PIXELS)
                        $fatal(1,
                            "FAIL: %s - Extra triangle pixel",
                            test_name
                        );

                    expected_address = next_draw;

                    expected_color = shade_ref(
                        next_draw, material
                    );

                end

                // Verify exact write address.
                if (fb_addr !== expected_address[ADDR_W-1:0])
                    $fatal(1,
                        "FAIL: %s - Address expected=%0d actual=%0d",
                        test_name,
                        expected_address,
                        fb_addr
                    );

                // Verify exact RGB444 output.
                if (fb_wdata !== expected_color)
                    $fatal(1,
                        "FAIL: %s - Address=%0d expected=%h actual=%h",
                        test_name,
                        fb_addr,
                        expected_color,
                        fb_wdata
                    );

                if (fb_ready) begin

                    // Advance scoreboard only after
                    // a successful write handshake.
                    if (clearing) begin
                        clear_count++;
                    end
                    else begin

                        draw_count++;
                        next_draw++;

                        // Find the next covered pixel.
                        while (next_draw < PIXELS &&
                               !inside_ref(
                                   next_draw,
                                   ax, ay,
                                   bx, by,
                                   cx, cy
                               ))
                            next_draw++;

                    end

                end
                else begin

                    if (clearing)
                        clear_stalls++;
                    else
                        draw_stalls++;

                end

            end
            else if (fb_we !== 1'b0) begin

                $fatal(1,
                    "FAIL: %s - Unknown framebuffer valid",
                    test_name
                );

            end

            // Remember an unaccepted transaction.
            held = fb_we && !fb_ready;

            if (held) begin
                held_addr = fb_addr;
                held_data = fb_wdata;
            end

            #1;

            cycles++;

            if (cycles > 500000)
                $fatal(1,
                    "FAIL: %s - Rasterizer timeout",
                    test_name
                );

            if (done === 1'b1) begin
                if (dut.shader_empty !== 1'b1)
                    $fatal(1, "FAIL: Rasterizer completed before shader drained");
                if (held)
                    $fatal(1,
                        "FAIL: %s - Done with outstanding write",
                        test_name
                    );

                if (busy !== 1'b0 ||
                    fb_we !== 1'b0)
                    $fatal(1,
                        "FAIL: %s - Invalid completion state",
                        test_name
                    );

            end

            @(negedge clk);

        end

        // Verify that no framebuffer writes were lost.

        if (clear_count != (do_clear ? PIXELS : 0))
            $fatal(1,
                "FAIL: %s - Incorrect clear count",
                test_name
            );

        if (expect_draw && next_draw != PIXELS)
            $fatal(1,
                "FAIL: %s - Missing triangle pixels",
                test_name
            );

        if (!expect_draw && draw_count != 0)
            $fatal(1,
                "FAIL: %s - Culled triangle was drawn",
                test_name
            );

        // Ensure backpressure was actually exercised.
        if (do_clear && clear_stalls == 0)
            $fatal(1,
                "FAIL: No clear stalls tested"
            );

        if (expect_draw && draw_stalls == 0)
            $fatal(1,
                "FAIL: No drawing stalls tested"
            );

        // Current render_cycles counts raster scan
        // progression, excluding stalled cycles.
        expected_cycles =
            (do_clear ? PIXELS : 0) +
            (expect_draw ? PIXELS : 0);

        if (render_cycles !== expected_cycles)
            $fatal(1,
                "FAIL: %s - Render cycle count expected=%0d actual=%0d",
                test_name,
                expected_cycles,
                render_cycles
            );

        passed++;

        $display(
            "PASS: %s",
            test_name
        );

        $display(
            "  Background writes: %0d",
            clear_count
        );

        $display(
            "  Shaded pixel writes: %0d",
            draw_count
        );

        $display(
            "  Clear stalls: %0d",
            clear_stalls
        );

        $display(
            "  Draw stalls: %0d",
            draw_stalls
        );

    endtask

    initial begin

        rst = 1;
        start = 0;
        clear_first = 0;
        fb_ready = 0;

        x0 = 0; y0 = 0;
        x1 = 0; y1 = 0;
        x2 = 0; y2 = 0;

        triangle_color = 0;
        background_color = 0;

        repeat (4) @(negedge clk);
        rst = 0;

        // Positive signed area.
        test_triangle(
            "Front-facing with clear",
            32, 32,
            32, 208,
            288, 32,
            12'hF84,
            12'hABC,
            1, 1
        );

        // Includes framebuffer boundary pixels.
        test_triangle(
            "Front-facing without clear",
            0, 0,
            0, 239,
            319, 239,
            12'h8DF,
            12'h024,
            0, 1
        );

        // Reverse vertex winding.
        test_triangle(
            "Backface culling",
            32, 32,
            288, 32,
            32, 208,
            12'hFFF,
            12'h024,
            0, 0
        );

        // First triangle is culled, but framebuffer
        // must still be cleared.
        test_triangle(
            "Backface with clear",
            32, 32,
            288, 32,
            32, 208,
            12'hFFF,
            12'hABC,
            1, 0
        );

        // Three collinear vertices.
        test_triangle(
            "Degenerate triangle",
            40, 40,
            80, 80,
            120, 120,
            12'hFFF,
            12'h024,
            0, 0
        );

        $display(
            "\nALL %0d RASTERIZER SHADER TESTS PASSED",
            passed
        );

        $finish;

    end

    initial begin
        #10000000;
        $fatal(1, "FAIL: Global simulation timeout");
    end

endmodule