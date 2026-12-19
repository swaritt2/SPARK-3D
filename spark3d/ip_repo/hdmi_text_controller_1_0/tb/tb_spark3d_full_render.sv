// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_full_render;

    localparam int WIDTH = 320;
    localparam int HEIGHT = 240;
    localparam int PIXELS = WIDTH * HEIGHT;

    localparam logic [11:0] BACKGROUND = 12'h024;

    // Current directional lighting parameters.
    localparam int LIGHT_X = -128;
    localparam int LIGHT_Y = 64;
    localparam int LIGHT_Z = 212;

    logic clk = 0;
    logic pixel_clk = 0;
    logic rst;

    always #5 clk = ~clk;
    always #20 pixel_clk = ~pixel_clk;

    // Frame control
    logic frame_start, frame_busy, frame_done;
    logic rasterizer_start, rasterizer_busy, rasterizer_done;
    logic clear_first;

    // Geometry control
    logic load_start, load_done;
    logic transform_start, transform_done;

    logic [3:0] triangle_index;

    logic [7:0] angle_x, angle_y, angle_z;

    logic signed [15:0] translate_x;
    logic signed [15:0] translate_y;
    logic signed [15:0] translate_z;

    logic [9:0] focal_length;

    // Geometry pipeline outputs
    logic signed [11:0] projected_x0, projected_y0;
    logic signed [11:0] projected_x1, projected_y1;
    logic signed [11:0] projected_x2, projected_y2;

    logic [11:0] projected_color;

    // Registered coordinates, matching HDMI top
    logic signed [11:0] x0, y0;
    logic signed [11:0] x1, y1;
    logic signed [11:0] x2, y2;

    logic [11:0] triangle_color;

    // Framebuffer interface
    logic fb_we, fb_ready;
    logic [16:0] fb_addr;
    logic [11:0] fb_wdata;

    logic [31:0] render_cycles;

    integer triangles_passed = 0;
    integer frames_passed = 0;

    integer total_clear = 0;
    integer total_draw = 0;
    integer total_stalls = 0;

    integer frame_clear;
    integer frame_draw;
    integer frame_errors;

    bit saw_negative;
    bit saw_right_bottom;

    // ==========================================
    // DUT: GPU CONTROLLER
    // ==========================================

    spark3d_controller #(
        .NUM_TRIANGLES(12),
        .COUNT_W(4)
    ) controller (
        .clk(clk),
        .rst(rst),

        .frame_start(frame_start),
        .frame_busy(frame_busy),
        .frame_done(frame_done),

        .rasterizer_start(rasterizer_start),
        .rasterizer_busy(rasterizer_busy),
        .rasterizer_done(rasterizer_done),

        .triangle_index(triangle_index),
        .clear_first(clear_first),

        .load_start(load_start),
        .load_done(load_done),

        .transform_start(transform_start),
        .transform_done(transform_done)
    );

    // ==========================================
    // DUT: GEOMETRY PIPELINE
    // ==========================================

    spark3d_geometry_pipeline geom (
        .clk(clk),
        .rst(rst),

        .triangle_index(triangle_index),

        .load_start(load_start),
        .load_done(load_done),

        .transform_start(transform_start),
        .transform_done(transform_done),

        .angle_x(angle_x),
        .angle_y(angle_y),
        .angle_z(angle_z),

        .translate_x(translate_x),
        .translate_y(translate_y),
        .translate_z(translate_z),

        .focal_length(focal_length),

        .triangle_color(projected_color),

        .x0(projected_x0),
        .y0(projected_y0),

        .x1(projected_x1),
        .y1(projected_y1),

        .x2(projected_x2),
        .y2(projected_y2)
    );

    // Replicate the HDMI controller's
    // geometry output register stage.
    always_ff @(posedge clk) begin
        if (rst) begin

            {x0, y0, x1, y1, x2, y2} <= '0;
            triangle_color <= '0;

        end
        else if (transform_done) begin

            {x0, y0, x1, y1, x2, y2} <= {
                projected_x0, projected_y0,
                projected_x1, projected_y1,
                projected_x2, projected_y2
            };

            triangle_color <= projected_color;

        end
    end

    // ==========================================
    // DUT: PIXEL PIPELINE
    // ==========================================

    spark3d_pixel_pipeline gpu (
        .axi_clk(clk),
        .axi_rst(rst),
        .pixel_clk(pixel_clk),

        .start(rasterizer_start),
        .clear_first(clear_first),

        .x0(x0), .y0(y0),
        .x1(x1), .y1(y1),
        .x2(x2), .y2(y2),

        .triangle_color(triangle_color),
        .background_color(BACKGROUND),

        // HDMI scanout is not under test.
        .DrawX(10'd0),
        .DrawY(10'd0),
        .active_video(1'b0),
        .hsync_in(1'b0),
        .vsync_in(1'b0),

        .rgb_to_hdmi(),
        .hsync_to_hdmi(),
        .vsync_to_hdmi(),
        .active_video_to_hdmi(),

        .busy(rasterizer_busy),
        .done(rasterizer_done),

        .render_cycles(render_cycles),

        .gpu_fb_we(fb_we),
        .gpu_fb_addr(fb_addr),
        .gpu_fb_wdata(fb_wdata),
        .gpu_fb_ready(fb_ready)
    );

    // ==========================================
    // REFERENCE GEOMETRY
    // ==========================================

    function automatic logic [47:0] pack_vec(
        input integer x, y, z
    );
        return {x[15:0], y[15:0], z[15:0]};
    endfunction

    function automatic logic [47:0] vertex_ref(
        input integer index
    );
        case (index)
            0: return pack_vec(-256,-256,-256);
            1: return pack_vec( 256,-256,-256);
            2: return pack_vec( 256, 256,-256);
            3: return pack_vec(-256, 256,-256);
            4: return pack_vec(-256,-256, 256);
            5: return pack_vec( 256,-256, 256);
            6: return pack_vec( 256, 256, 256);
            7: return pack_vec(-256, 256, 256);
            default: return 48'b0;
        endcase
    endfunction

    function automatic logic [8:0] indices_ref(
        input integer index
    );
        case (index)
             0: return {3'd0,3'd2,3'd1};
             1: return {3'd0,3'd3,3'd2};
             2: return {3'd4,3'd5,3'd6};
             3: return {3'd4,3'd6,3'd7};
             4: return {3'd0,3'd7,3'd3};
             5: return {3'd0,3'd4,3'd7};
             6: return {3'd1,3'd2,3'd5};
             7: return {3'd2,3'd6,3'd5};
             8: return {3'd0,3'd5,3'd4};
             9: return {3'd0,3'd1,3'd5};
            10: return {3'd6,3'd3,3'd7};
            11: return {3'd6,3'd2,3'd3};
            default: return 9'b0;
        endcase
    endfunction

    function automatic logic [47:0] normal_ref(
        input integer index
    );
        case (index/2)
            0: return pack_vec(0,0,-256);
            1: return pack_vec(0,0,256);
            2: return pack_vec(-256,0,0);
            3: return pack_vec(256,0,0);
            4: return pack_vec(0,-256,0);
            5: return pack_vec(0,256,0);
            default: return 48'b0;
        endcase
    endfunction

    function automatic logic [11:0] material_ref(
        input integer index
    );
        case (index/2)
            0, 2, 4: return 12'hF00;
            1, 3:    return 12'h00F;
            5:       return 12'h0F0;
            default: return 12'h000;
        endcase
    endfunction

    // ==========================================
    // REFERENCE ROTATION
    // ==========================================

    function automatic integer trig_ref(
        input integer angle,
        input bit sine
    );
        real theta;
        real scaled;

        theta = 6.283185307179586 * angle / 256.0;

        if (sine)
            scaled = 16384.0 * $sin(theta);
        else
            scaled = 16384.0 * $cos(theta);

        if (scaled < 0.0)
            return $rtoi(scaled - 0.5);
        else
            return $rtoi(scaled + 0.5);
    endfunction

    function automatic logic [47:0] rotate_ref(
        input logic [47:0] v,
        input integer ay, ax, az
    );
        integer x, y, z;
        integer x1, y1, z1;
        integer x2, y2, z2;
        integer x3, y3, z3;

        integer sy, cy, sx, cx, sz, cz;

        x = $signed(v[47:32]);
        y = $signed(v[31:16]);
        z = $signed(v[15:0]);

        sy = trig_ref(ay,1);
        cy = trig_ref(ay,0);

        sx = trig_ref(ax,1);
        cx = trig_ref(ax,0);

        sz = trig_ref(az,1);
        cz = trig_ref(az,0);

        // Y rotation
        x1 = (x*cy + z*sy) >>> 14;
        y1 = y;
        z1 = (z*cy - x*sy) >>> 14;

        // X rotation
        x2 = x1;
        y2 = (y1*cx - z1*sx) >>> 14;
        z2 = (z1*cx + y1*sx) >>> 14;

        // Z rotation
        x3 = (x2*cz - y2*sz) >>> 14;
        y3 = (y2*cz + x2*sz) >>> 14;
        z3 = z2;

        return pack_vec(x3,y3,z3);
    endfunction

    // ==========================================
    // REFERENCE PERSPECTIVE PROJECTION
    // ==========================================

    // Return format:
    // {error, signed screen X, signed screen Y}

    function automatic logic [24:0] project_ref(
        input logic [47:0] v,
        input integer tx, ty, tz,
        input integer focal
    );
        integer wx, wy, wz;
        integer depth;
        integer sx, sy;

        wx = $signed(v[47:32]);
        wy = $signed(v[31:16]);
        wz = $signed(v[15:0]);

        wx = wx + tx;
        wy = wy + ty;
        wz = wz + tz;

        depth = 1536 - wz;

        if (depth <= 0 || depth > 65535)
            return {1'b1,24'b0};

        sx = 160 + (focal*wx)/depth;
        sy = 120 - (focal*wy)/depth;

        if (sx < -2048 || sx > 2047 ||
            sy < -2048 || sy > 2047)
            return {1'b1,24'b0};

        return {1'b0,sx[11:0],sy[11:0]};
    endfunction

    // ==========================================
    // REFERENCE DIRECTIONAL LIGHTING
    // ==========================================

    function automatic logic [11:0] lighting_ref(
        input logic [47:0] n,
        input logic [11:0] color
    );

        integer nx, ny, nz;
        integer diffuse;
        integer intensity;
        integer r, g, b;

        nx = $signed(n[47:32]);
        ny = $signed(n[31:16]);
        nz = $signed(n[15:0]);

        diffuse = (
            nx*LIGHT_X +
            ny*LIGHT_Y +
            nz*LIGHT_Z
        ) >>> 8;

        if (diffuse < 0)
            diffuse = 0;
        else if (diffuse > 256)
            diffuse = 256;

        intensity = 96 + diffuse*5/8;

        r = (color[11:8]*intensity) >> 8;
        g = (color[7:4]*intensity) >> 8;
        b = (color[3:0]*intensity) >> 8;

        return {r[3:0],g[3:0],b[3:0]};

    endfunction

    // ==========================================
    // REFERENCE PIXEL SHADER
    // ==========================================

    function automatic logic [11:0] pixel_ref(
        input integer address,
        input logic [11:0] color
    );

        integer px, py;
        integer dx, dy;
        integer dist_sq;
        integer attenuation;
        integer r, g, b;

        px = address % WIDTH;
        py = address / WIDTH;

        dx = px - 64;
        dy = py - 48;

        dist_sq = dx*dx + dy*dy;

        attenuation = 256 - dist_sq/512;

        if (attenuation < 160)
            attenuation = 160;

        r = (color[11:8]*attenuation + 128)/256;
        g = (color[7:4]*attenuation + 128)/256;
        b = (color[3:0]*attenuation + 128)/256;

        return {r[3:0],g[3:0],b[3:0]};

    endfunction

    // ==========================================
    // REFERENCE TRIANGLE COVERAGE
    // ==========================================

    function automatic integer edge_ref(
        input integer ax, ay,
        input integer bx, by,
        input integer px, py
    );
        return (px-ax)*(by-ay) -
               (py-ay)*(bx-ax);
    endfunction

    function automatic bit inside_ref(
        input integer address,
        input integer ax, ay,
        input integer bx, by,
        input integer cx, cy
    );

        integer px, py;

        px = address % WIDTH;
        py = address / WIDTH;

        return
            (edge_ref(ax,ay,bx,by,px,py) >= 0) &&
            (edge_ref(bx,by,cx,cy,px,py) >= 0) &&
            (edge_ref(cx,cy,ax,ay,px,py) >= 0);

    endfunction

    // ==========================================
    // CHECK ONE TRIANGLE AND ALL ITS WRITES
    // ==========================================

    task automatic check_triangle(
        input integer t
    );

        logic [8:0] indices;

        logic [47:0] rv0, rv1, rv2, rn;

        logic [24:0] p0, p1, p2;
        logic [11:0] expected_color;

        integer ax, ay, bx, by, cx, cy;
        integer area;

        bit invalid;
        bit front_facing;
        bit do_clear;

        integer clear_count;
        integer draw_count;
        integer next_draw;

        integer expected_addr;
        logic [11:0] expected_pixel;

        integer expected_cycles;
        integer cycles;
        integer timeout;

        bit held;
        bit clearing;

        logic [16:0] held_addr;
        logic [11:0] held_data;

        // Calculate reference vertices.
        indices = indices_ref(t);

        rv0 = rotate_ref(
            vertex_ref(indices[8:6]),
            angle_y,angle_x,angle_z
        );

        rv1 = rotate_ref(
            vertex_ref(indices[5:3]),
            angle_y,angle_x,angle_z
        );

        rv2 = rotate_ref(
            vertex_ref(indices[2:0]),
            angle_y,angle_x,angle_z
        );

        rn = rotate_ref(
            normal_ref(t),
            angle_y,angle_x,angle_z
        );

        // Perspective projection.
        p0 = project_ref(
            rv0,translate_x,translate_y,
            translate_z,focal_length
        );

        p1 = project_ref(
            rv1,translate_x,translate_y,
            translate_z,focal_length
        );

        p2 = project_ref(
            rv2,translate_x,translate_y,
            translate_z,focal_length
        );

        invalid = p0[24] || p1[24] || p2[24];

        if (invalid) begin
            p0 = '0;
            p1 = '0;
            p2 = '0;
            frame_errors++;
        end

        // Preserve signed screen coordinates.
        ax = $signed(p0[23:12]);
        ay = $signed(p0[11:0]);

        bx = $signed(p1[23:12]);
        by = $signed(p1[11:0]);

        cx = $signed(p2[23:12]);
        cy = $signed(p2[11:0]);

        if (ax < 0 || ay < 0 ||
            bx < 0 || by < 0 ||
            cx < 0 || cy < 0)
            saw_negative = 1;

        if (ax >= WIDTH || bx >= WIDTH ||
            cx >= WIDTH ||
            ay >= HEIGHT || by >= HEIGHT ||
            cy >= HEIGHT)
            saw_right_bottom = 1;

        expected_color = lighting_ref(
            rn,material_ref(t)
        );

        area = edge_ref(ax,ay,bx,by,cx,cy);

        front_facing = (area > 0);
        do_clear = (t == 0);

        clear_count = 0;
        draw_count = 0;
        cycles = 0;
        timeout = 0;
        next_draw = 0;
        held = 0;

        // Locate first covered framebuffer pixel.
        if (front_facing) begin

            while (next_draw < PIXELS &&
                   !inside_ref(
                       next_draw,
                       ax,ay,bx,by,cx,cy
                   ))
                next_draw++;

        end

        // Wait for the actual GPU controller
        // to complete geometry processing.
        while (rasterizer_start !== 1'b1) begin

            @(negedge clk);
            timeout++;

            if (timeout > 1000)
                $fatal(1,
                    "FAIL: Geometry timeout T=%0d",t
                );

        end

        if (triangle_index !== t[3:0])
            $fatal(1, "FAIL: Triangle ordering");

        if (clear_first !== do_clear)
            $fatal(1, "FAIL: Clear-first control");

        // Verify signed coordinate propagation.
        if ({x0,y0,x1,y1,x2,y2} !== {
            p0[23:0],p1[23:0],p2[23:0]
        }) begin

            $display("FAIL: Triangle %0d",t);

            $display(
                "Expected: (%0d,%0d) (%0d,%0d) (%0d,%0d)",
                ax,ay,bx,by,cx,cy
            );

            $display(
                "Actual:   (%0d,%0d) (%0d,%0d) (%0d,%0d)",
                x0,y0,x1,y1,x2,y2
            );

            $fatal(1, "Projection or width mismatch");

        end

        if (geom.projection_error !== invalid)
            $fatal(1, "FAIL: Projection error flag");

        if (triangle_color !== expected_color)
            $fatal(1,
                "FAIL: T=%0d expected color=%h actual=%h",
                t,expected_color,triangle_color
            );

        // Rasterizer accepts triangle.
        @(posedge clk);
        #1;

        if (rasterizer_busy !== 1'b1 ||
            rasterizer_done !== 1'b0)
            $fatal(1, "FAIL: Rasterizer startup");

        // ======================================
        // VERIFY FRAMEBUFFER TRANSACTIONS
        // ======================================

        while (rasterizer_done !== 1'b1) begin

            // Artificial DDR3 backpressure.
            fb_ready = ((cycles % 7) != 2) &&
                       ((cycles % 7) != 3);

            @(posedge clk);

            // Sample before sequential NBA updates.

            if (held) begin

                if (fb_we !== 1'b1 ||
                    fb_addr !== held_addr ||
                    fb_wdata !== held_data)
                    $fatal(1,
                        "FAIL: Unstable stalled pixel"
                    );

            end

            if (fb_we === 1'b1) begin

                if (fb_addr >= PIXELS)
                    $fatal(1,
                        "FAIL: Out-of-range framebuffer address"
                    );

                clearing =
                    do_clear && clear_count < PIXELS;

                if (clearing) begin

                    expected_addr = clear_count;
                    expected_pixel = BACKGROUND;

                end
                else begin

                    if (!front_facing)
                        $fatal(1,
                            "FAIL: Culled triangle drawn"
                        );

                    if (next_draw >= PIXELS)
                        $fatal(1,
                            "FAIL: Unexpected extra pixel"
                        );

                    expected_addr = next_draw;

                    expected_pixel = pixel_ref(
                        next_draw,expected_color
                    );

                end

                if (fb_addr !== expected_addr[16:0])
                    $fatal(1,
                        "FAIL: T=%0d expected addr=%0d actual=%0d",
                        t,expected_addr,fb_addr
                    );

                if (fb_wdata !== expected_pixel)
                    $fatal(1,
                        "FAIL: T=%0d addr=%0d expected=%h actual=%h",
                        t,fb_addr,expected_pixel,fb_wdata
                    );

                if (fb_ready) begin

                    if (clearing) begin

                        clear_count++;

                    end
                    else begin

                        draw_count++;
                        next_draw++;

                        while (next_draw < PIXELS &&
                               !inside_ref(
                                   next_draw,
                                   ax,ay,bx,by,cx,cy
                               ))
                            next_draw++;

                    end

                end
                else begin

                    total_stalls++;

                end

            end
            else if (fb_we !== 1'b0) begin

                $fatal(1, "FAIL: Unknown write valid");

            end

            held = fb_we && !fb_ready;

            if (held) begin
                held_addr = fb_addr;
                held_data = fb_wdata;
            end

            #1;
            cycles++;

            if (cycles > 500000)
                $fatal(1, "FAIL: Rasterizer timeout");

            if (rasterizer_done === 1'b1) begin

                if (held || fb_we !== 1'b0)
                    $fatal(1,
                        "FAIL: Completed with pending write"
                    );

                if (gpu.rasterizer.shader_empty !== 1'b1)
                    $fatal(1,
                        "FAIL: Shader not drained"
                    );

                if (rasterizer_busy !== 1'b0)
                    $fatal(1,
                        "FAIL: Busy asserted at completion"
                    );

            end

        end

        // Verify no writes were lost.
        if (clear_count != (do_clear ? PIXELS : 0))
            $fatal(1, "FAIL: Background clear count");

        if (front_facing && next_draw != PIXELS)
            $fatal(1, "FAIL: Missing triangle pixels");

        if (!front_facing && draw_count != 0)
            $fatal(1, "FAIL: Backface culling");

        // Existing full-frame raster scan count.
        expected_cycles =
            (do_clear ? PIXELS : 0) +
            (front_facing ? PIXELS : 0);

        if (render_cycles !== expected_cycles)
            $fatal(1,
                "FAIL: Scan cycles expected=%0d actual=%0d",
                expected_cycles,render_cycles
            );

        fb_ready = 1;

        triangles_passed++;

        frame_clear += clear_count;
        frame_draw += draw_count;

        total_clear += clear_count;
        total_draw += draw_count;

        $display(
            "PASS: T=%0d | Clear=%0d Draw=%0d | Projection error=%b",
            t,clear_count,draw_count,invalid
        );

    endtask

    // ==========================================
    // RENDER AND VERIFY COMPLETE CUBE FRAME
    // ==========================================

    task automatic check_frame(
        input string name,

        input integer ax, ay, az,
        input integer tx, ty, tz,
        input integer focal,

        input bit require_negative,
        input bit require_right_bottom,
        input bit expect_rejection
    );

        integer timeout;

        $display("\n==================================");
        $display("FRAME: %s",name);
        $display("==================================");

        frame_clear = 0;
        frame_draw = 0;
        frame_errors = 0;

        saw_negative = 0;
        saw_right_bottom = 0;

        @(negedge clk);

        angle_x = ax;
        angle_y = ay;
        angle_z = az;

        translate_x = tx;
        translate_y = ty;
        translate_z = tz;

        focal_length = focal;

        frame_start = 1;

        @(negedge clk);
        frame_start = 0;

        for (integer t = 0; t < 12; t++)
            check_triangle(t);

        // Verify full frame completion.
        timeout = 0;

        while (frame_done !== 1'b1) begin

            @(negedge clk);
            timeout++;

            if (timeout > 20)
                $fatal(1, "FAIL: Frame completion timeout");

        end

        if (frame_clear != PIXELS)
            $fatal(1, "FAIL: Frame not cleared exactly once");

        if (require_negative && !saw_negative)
            $fatal(1, "FAIL: Negative clipping not exercised");

        if (require_right_bottom && !saw_right_bottom)
            $fatal(1, "FAIL: Right/bottom clipping not exercised");

        if (expect_rejection) begin

            if (frame_errors != 12 || frame_draw != 0)
                $fatal(1, "FAIL: Invalid geometry rejection");

        end
        else begin

            if (frame_errors != 0 || frame_draw == 0)
                $fatal(1, "FAIL: Valid frame rendering");

        end

        frames_passed++;

        $display(
            "PASS FRAME: %s | Clear=%0d Draw=%0d",
            name,frame_clear,frame_draw
        );

        @(negedge clk);

        if (frame_done !== 1'b0)
            $fatal(1, "FAIL: Frame done pulse width");

    endtask

    // ==========================================
    // MAIN TEST SEQUENCE
    // ==========================================

    initial begin

        rst = 1;
        frame_start = 0;
        fb_ready = 1;

        angle_x = 0;
        angle_y = 0;
        angle_z = 0;

        translate_x = 0;
        translate_y = 0;
        translate_z = 0;

        focal_length = 384;

        repeat (4) @(negedge clk);
        rst = 0;

        // 1. Basic perspective projection
        check_frame(
            "Unrotated cube",
            0,0,0,
            0,0,0,
            384,
            0,0,0
        );

        // 2. Default startup orientation
        check_frame(
            "Default rotated cube",
            32,32,16,
            0,0,0,
            384,
            0,0,0
        );

        // 3. Move closer, up and left.
        // Exercise negative screen coordinates.
        check_frame(
            "Upper-left clipping",
            32,32,16,
            -384,256,512,
            512,
            1,0,0
        );

        // 4. Move closer, down and right.
        // Exercise right and bottom clipping.
        check_frame(
            "Lower-right clipping",
            32,32,16,
            384,-256,512,
            512,
            0,1,0
        );

        // 5. Deliberately exceed normal movement
        // limits to exercise projection rejection.
        check_frame(
            "Cube behind camera",
            0,0,0,
            0,0,2000,
            384,
            0,0,1
        );

        if (total_stalls == 0)
            $fatal(1, "FAIL: No backpressure exercised");

        $display("\n==================================");
        $display("FINAL REGRESSION RESULTS");
        $display("==================================");

        $display("Frames passed: %0d",frames_passed);
        $display("Triangles passed: %0d",triangles_passed);
        $display("Background writes: %0d",total_clear);
        $display("Shaded pixel writes: %0d",total_draw);
        $display("Stalled write cycles: %0d",total_stalls);

        $display("ALL FULL RENDER PIPELINE TESTS PASSED");

        $finish;

    end

    initial begin

        #50000000;
        $fatal(1, "FAIL: Global simulation timeout");

    end

endmodule