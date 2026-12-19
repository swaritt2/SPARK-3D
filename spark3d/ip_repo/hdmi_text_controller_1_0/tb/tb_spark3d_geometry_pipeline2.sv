// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_geometry_pipeline2;

    logic clk = 0;
    logic rst;
    logic [3:0] triangle_index;
    logic load_start, transform_start;
    logic [3:0] angle_y, angle_x, angle_z;

    logic load_done, transform_done;
    logic [11:0] triangle_color;
    logic [9:0] x0, y0, x1, y1, x2, y2;

    integer passed = 0;

    always #5 clk = ~clk;

    spark3d_geometry_pipeline dut (
        .clk(clk),
        .rst(rst),
        .triangle_index(triangle_index),
        .load_start(load_start),
        .transform_start(transform_start),
        .angle_y(angle_y),
        .angle_x(angle_x),
        .angle_z(angle_z),
        .load_done(load_done),
        .transform_done(transform_done),
        .triangle_color(triangle_color),
        .x0(x0), .y0(y0),
        .x1(x1), .y1(y1),
        .x2(x2), .y2(y2)
    );

    // Pack three signed Q8 components.
    function automatic logic [47:0] pack_vec(
        input integer x, y, z
    );
        return {x[15:0], y[15:0], z[15:0]};
    endfunction

    // Reference cube vertices.
    function automatic logic [47:0] vertex_ref(
        input integer index
    );
        case (index)
            0: return pack_vec(-256, -256, -256);
            1: return pack_vec( 256, -256, -256);
            2: return pack_vec( 256,  256, -256);
            3: return pack_vec(-256,  256, -256);
            4: return pack_vec(-256, -256,  256);
            5: return pack_vec( 256, -256,  256);
            6: return pack_vec( 256,  256,  256);
            7: return pack_vec(-256,  256,  256);
            default: return 48'b0;
        endcase
    endfunction

    // Reference triangle indices.
    function automatic logic [8:0] indices_ref(
        input integer index
    );
        case (index)
             0: return {3'd0, 3'd2, 3'd1};
             1: return {3'd0, 3'd3, 3'd2};
             2: return {3'd4, 3'd5, 3'd6};
             3: return {3'd4, 3'd6, 3'd7};
             4: return {3'd0, 3'd7, 3'd3};
             5: return {3'd0, 3'd4, 3'd7};
             6: return {3'd1, 3'd2, 3'd5};
             7: return {3'd2, 3'd6, 3'd5};
             8: return {3'd0, 3'd5, 3'd4};
             9: return {3'd0, 3'd1, 3'd5};
            10: return {3'd6, 3'd3, 3'd7};
            11: return {3'd6, 3'd2, 3'd3};
            default: return 9'b0;
        endcase
    endfunction

    function automatic logic [47:0] normal_ref(
        input integer index
    );
        case (index / 2)
            0: return pack_vec(0, 0, -256);
            1: return pack_vec(0, 0,  256);
            2: return pack_vec(-256, 0, 0);
            3: return pack_vec( 256, 0, 0);
            4: return pack_vec(0, -256, 0);
            5: return pack_vec(0,  256, 0);
            default: return 48'b0;
        endcase
    endfunction

    function automatic logic [11:0] color_ref(
        input integer index
    );
        case (index / 2)
            0, 2, 4: return 12'hF00;
            1, 3:    return 12'h00F;
            5:       return 12'h0F0;
            default: return 12'h000;
        endcase
    endfunction

    // Q14 coefficients for the tested angles.
    function automatic integer sin_ref(input integer a);
        case (a)
             0: return 0;
             1: return 6270;
             2: return 11585;
             4: return 16384;
            12: return -16384;
            default: begin
                $fatal(1, "Unsupported reference angle");
                return 0;
            end
        endcase
    endfunction

    function automatic integer cos_ref(input integer a);
        case (a)
             0: return 16384;
             1: return 15137;
             2: return 11585;
             4: return 0;
            12: return 0;
            default: begin
                $fatal(1, "Unsupported reference angle");
                return 0;
            end
        endcase
    endfunction

    // Reference rotation: Y -> X -> Z.
    function automatic logic [47:0] rotate_ref(
        input logic [47:0] v,
        input integer ay, ax, az
    );
        integer x, y, z;
        integer x1, y1, z1;
        integer x2, y2, z2;
        integer x3, y3, z3;

        x = $signed(v[47:32]);
        y = $signed(v[31:16]);
        z = $signed(v[15:0]);

        // Y rotation
        x1 = (x*cos_ref(ay) + z*sin_ref(ay)) >>> 14;
        y1 = y;
        z1 = (z*cos_ref(ay) - x*sin_ref(ay)) >>> 14;

        // X rotation
        x2 = x1;
        y2 = (y1*cos_ref(ax) - z1*sin_ref(ax)) >>> 14;
        z2 = (z1*cos_ref(ax) + y1*sin_ref(ax)) >>> 14;

        // Z rotation
        x3 = (x2*cos_ref(az) - y2*sin_ref(az)) >>> 14;
        y3 = (y2*cos_ref(az) + x2*sin_ref(az)) >>> 14;
        z3 = z2;

        return pack_vec(x3, y3, z3);
    endfunction

    // Reference orthographic projection.
    function automatic logic [19:0] project_ref(
        input logic [47:0] v
    );
        integer wx, wy;
        integer sx, sy;

        wx = $signed(v[47:32]);
        wy = $signed(v[31:16]);

        sx = 160 + ((wx * 64) >>> 8);
        sy = 120 - ((wy * 64) >>> 8);

        return {sx[9:0], sy[9:0]};
    endfunction

    // Reference lighting calculation.
    function automatic logic [11:0] shade_ref(
        input logic [47:0] n,
        input logic [11:0] color
    );
        integer nx, ny, nz;
        integer d, intensity;
        integer r, g, b;

        nx = $signed(n[47:32]);
        ny = $signed(n[31:16]);
        nz = $signed(n[15:0]);

        d = (nx*128 + ny*128 - nz*181) >>> 8;

        if (d < 0)
            d = 0;
        else if (d > 256)
            d = 256;

        intensity = 64 + (3*d)/4;

        r = (color[11:8] * intensity) >> 8;
        g = (color[7:4]  * intensity) >> 8;
        b = (color[3:0]  * intensity) >> 8;

        return {r[3:0], g[3:0], b[3:0]};
    endfunction

    task automatic check_triangle(
        input integer t, ay, ax, az
    );
        logic [8:0] indices;
        logic [47:0] v0, v1, v2, n;
        logic [47:0] rv0, rv1, rv2, rn;
        logic [11:0] base, expected_color;

        integer cycles;
        integer rotation_cycle;

        // Calculate expected outputs.
        indices = indices_ref(t);

        v0 = vertex_ref(indices[8:6]);
        v1 = vertex_ref(indices[5:3]);
        v2 = vertex_ref(indices[2:0]);

        n = normal_ref(t);
        base = color_ref(t);

        rv0 = rotate_ref(v0, ay, ax, az);
        rv1 = rotate_ref(v1, ay, ax, az);
        rv2 = rotate_ref(v2, ay, ax, az);
        rn  = rotate_ref(n,  ay, ax, az);

        expected_color = shade_ref(rn, base);

        // Start geometry loader.
        @(negedge clk);
        triangle_index = t;
        angle_y = ay;
        angle_x = ax;
        angle_z = az;
        load_start = 1'b1;

        @(negedge clk);
        load_start = 1'b0;

        cycles = 0;

        while (load_done !== 1'b1) begin
            @(posedge clk);
            #1;
            cycles++;

            if (cycles > 20)
                $fatal(1, "FAIL: Loader timeout");
        end

        // Check loaded vertices.
        if ({dut.loaded_v0,
             dut.loaded_v1,
             dut.loaded_v2} !== {v0, v1, v2})
            $fatal(1, "FAIL: Loaded vertices, triangle %0d", t);

        // Check normal ROM and loader.
        if (dut.loaded_normal !== n)
            $fatal(1, "FAIL: Loaded normal, triangle %0d", t);

        if (dut.base_color !== base)
            $fatal(1, "FAIL: Base color, triangle %0d", t);

        // Start transformation.
        @(negedge clk);
        transform_start = 1'b1;

        @(negedge clk);
        transform_start = 1'b0;

        cycles = 0;
        rotation_cycle = -1;

        while (transform_done !== 1'b1) begin
            @(posedge clk);
            #1;
            cycles++;

            if (dut.rotation_done === 1'b1)
                rotation_cycle = cycles;

            if (cycles > 100)
                $fatal(1, "FAIL: Transform/lighting timeout");
        end

        // Lighting must complete four clocks after
        // rotation_done becomes asserted.
        if (rotation_cycle == -1 ||
            cycles - rotation_cycle != 4)
            $fatal(1, "FAIL: Rotation-to-lighting handshake");

        // Check transformed vertices.
        if ({dut.rotated_v0,
             dut.rotated_v1,
             dut.rotated_v2} !== {rv0, rv1, rv2})
            $fatal(1, "FAIL: Rotated vertices, triangle %0d", t);

        // Check rotated normal.
        if (dut.rotated_normal !== rn)
            $fatal(1,
                "FAIL: Rotated normal, triangle %0d. Expected %h, got %h",
                t, rn, dut.rotated_normal
            );

        // Check projected screen coordinates.
        if ({x0, y0} !== project_ref(rv0) ||
            {x1, y1} !== project_ref(rv1) ||
            {x2, y2} !== project_ref(rv2))
            $fatal(1, "FAIL: Projection, triangle %0d", t);

        // Check final shaded color.
        if (triangle_color !== expected_color)
            $fatal(1,
                "FAIL: Triangle %0d, angles (%0d,%0d,%0d). Expected %h, got %h",
                t, ay, ax, az,
                expected_color, triangle_color
            );

        // Verify single-cycle completion pulse.
        @(posedge clk);
        #1;

        if (transform_done !== 1'b0)
            $fatal(1, "FAIL: transform_done pulse width");

        if (triangle_color !== expected_color)
            $fatal(1, "FAIL: Shaded color stability");

        passed++;

        $display(
            "PASS: Triangle %0d | Y=%0d X=%0d Z=%0d | Normal (%0d,%0d,%0d) | Color %h -> %h",
            t, ay, ax, az,
            $signed(rn[47:32]),
            $signed(rn[31:16]),
            $signed(rn[15:0]),
            base, triangle_color
        );

    endtask

    task automatic check_cube(
        input integer ay, ax, az
    );
        $display(
            "\n--- Testing cube: Y=%0d X=%0d Z=%0d ---",
            ay, ax, az
        );

        for (integer t = 0; t < 12; t++)
            check_triangle(t, ay, ax, az);
    endtask

    initial begin

        rst = 1'b1;
        load_start = 1'b0;
        transform_start = 1'b0;
        triangle_index = 0;

        angle_y = 0;
        angle_x = 0;
        angle_z = 0;

        repeat (4) @(negedge clk);
        rst = 1'b0;

        check_cube(0, 0, 0);   // Identity
        check_cube(4, 0, 0);   // Y +90 degrees
        check_cube(0, 4, 0);   // X +90 degrees
        check_cube(0, 0, 4);   // Z +90 degrees
        check_cube(12, 0, 0);  // Y -90 degrees
        check_cube(2, 2, 1);   // Combined rotation

        $display("\nALL %0d GEOMETRY PIPELINE TESTS PASSED",
                 passed);

        $finish;
    end

    initial begin
        #1000000;
        $fatal(1, "FAIL: Global simulation timeout");
    end

endmodule