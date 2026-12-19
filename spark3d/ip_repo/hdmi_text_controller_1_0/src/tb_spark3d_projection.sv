`timescale 1ns / 1ps
// -----------------------------------------------------------------------------
// AI-GENERATED TESTBENCH (ChatGPT assistance, November 2026)
// ECE 385 / SPARK-3D: functional checks for spark3d_projection.sv
// Verification-only source; not part of the synthesized graphics datapath.
// The designer should review the test cases and cite AI assistance as required
// by the course's final-project policy.
// -----------------------------------------------------------------------------

module tb_spark3d_projection;

    // Each packed vertex has {X[15:0], Y[15:0], Z[15:0]} in signed Q8.8.
    logic [47:0] vertex0_in, vertex1_in, vertex2_in;
    logic [9:0] x0, x1, x2, y0, y1, y2;

    // Design under test: purely combinational, so no clock is necessary.
    spark3d_projection dut (
        .vertex0_in(vertex0_in),
        .vertex1_in(vertex1_in),
        .vertex2_in(vertex2_in),
        .x0(x0), .y0(y0),
        .x1(x1), .y1(y1),
        .x2(x2), .y2(y2)
    );

    // Bundle signed 16-bit fixed-point coordinates into one 48-bit vertex.
    function automatic logic [47:0] pack_vertex(
        input logic signed [15:0] x,
        input logic signed [15:0] y,
        input logic signed [15:0] z
    );
        return {x, y, z};
    endfunction

    // Wait for combinational propagation, then check all 6 output coordinates.
    task automatic check_projection(
        input string test_name,
        input logic [9:0] exp_x0, exp_y0,
        input logic [9:0] exp_x1, exp_y1,
        input logic [9:0] exp_x2, exp_y2
    );
        begin
            #2;
            if (x0 !== exp_x0 || y0 !== exp_y0 ||
                x1 !== exp_x1 || y1 !== exp_y1 ||
                x2 !== exp_x2 || y2 !== exp_y2) begin
                $display("FAIL %s", test_name);
                $display("  V0 got (%0d,%0d), expected (%0d,%0d)",
                         x0, y0, exp_x0, exp_y0);
                $display("  V1 got (%0d,%0d), expected (%0d,%0d)",
                         x1, y1, exp_x1, exp_y1);
                $display("  V2 got (%0d,%0d), expected (%0d,%0d)",
                         x2, y2, exp_x2, exp_y2);
                $fatal(1, "Projection assertion failed");
            end
            $display("PASS %s: V0=(%0d,%0d) V1=(%0d,%0d) V2=(%0d,%0d)",
                     test_name, x0, y0, x1, y1, x2, y2);
        end
    endtask

    initial begin
        // Test 1: Center of display and +/-1 world-coordinate extremes.
        // Screen = (160 + 64*X/256, 120 - 64*Y/256).
        vertex0_in = pack_vertex(16'sd0,    16'sd0,    16'sd0);
        vertex1_in = pack_vertex(16'sd256,  16'sd256, -16'sd256);
        vertex2_in = pack_vertex(-16'sd256, -16'sd256, 16'sd256);
        check_projection("origin and +/-1", 10'd160,10'd120,
                                               10'd224,10'd56,
                                               10'd96, 10'd184);

        // Test 2: +/-0.5 in Q8.8 (128/256 = 0.5).
        vertex0_in = pack_vertex(-16'sd128, 16'sd128, 16'sd0);
        vertex1_in = pack_vertex(16'sd128, -16'sd128, 16'sd0);
        vertex2_in = pack_vertex(16'sd256,  16'sd0,   16'sd0);
        check_projection("fractional +/-0.5", 10'd128,10'd88,
                                                   10'd192,10'd152,
                                                   10'd224,10'd120);

        // Test 3: Exactly on framebuffer borders (all coordinates valid).
        vertex0_in = pack_vertex(-16'sd640, 16'sd480,  16'sd0);
        vertex1_in = pack_vertex(16'sd636, -16'sd476, 16'sd0);
        vertex2_in = pack_vertex(16'sd0,    16'sd0,   16'sd0);
        check_projection("image boundaries", 10'd0,  10'd0,
                                               10'd319,10'd239,
                                               10'd160,10'd120);

        // Test 4: Orthographic XY projection ignores Z.
        vertex0_in = pack_vertex(-16'sd128, 16'sd128, -16'sd256);
        vertex1_in = pack_vertex(-16'sd128, 16'sd128,  16'sd0);
        vertex2_in = pack_vertex(-16'sd128, 16'sd128,  16'sd256);
        check_projection("Z does not change XY", 10'd128,10'd88,
                                                 10'd128,10'd88,
                                                 10'd128,10'd88);

        // Test 5: Small signed values verify arithmetic-right-shift behavior.
        // -10*64 >>> 8 = -3 (rounds toward negative infinity).
        vertex0_in = pack_vertex(-16'sd10, 16'sd10, 16'sd0);
        vertex1_in = pack_vertex(16'sd10, -16'sd10, 16'sd0);
        vertex2_in = pack_vertex(16'sd0, 16'sd0, 16'sd0);
        check_projection("signed shift", 10'd157,10'd118,
                                         10'd162,10'd123,
                                         10'd160,10'd120);

        $display("SPARK3D PROJECTION TEST PASSED: 5 cases x 3 vertices");
        $finish;
    end

endmodule
