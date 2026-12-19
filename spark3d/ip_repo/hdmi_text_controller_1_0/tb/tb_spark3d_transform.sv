
`timescale 1ns / 1ps
// =============================================================================
// SPARK-3D / ECE 385 - 3-Axis Transform Testbench
// AI-GENERATED TESTBENCH (ChatGPT, November 2026)
// Simulation only.
// Verifies Y -> X -> Z rotation, Q8.8 arithmetic,
// pipeline latency, and transform FSM completion.
// =============================================================================

module tb_spark3d_transform;

    logic clk = 1'b0;
    always #5 clk = ~clk;  // 100 MHz

    logic rst = 1'b1;
    logic transform_start = 1'b0;

    logic [3:0] angle_y = 4'd0;
    logic [3:0] angle_x = 4'd0;
    logic [3:0] angle_z = 4'd0;

    logic [47:0] vertex0_in, vertex1_in, vertex2_in;
    logic [47:0] vertex0_out, vertex1_out, vertex2_out;
    logic transform_done;

    int tests_passed = 0;

    spark3d_transform dut (
        .clk(clk),
        .rst(rst),
        .transform_start(transform_start),

        .angle_y(angle_y),
        .angle_x(angle_x),
        .angle_z(angle_z),

        .vertex0_in(vertex0_in),
        .vertex1_in(vertex1_in),
        .vertex2_in(vertex2_in),

        .vertex0_out(vertex0_out),
        .vertex1_out(vertex1_out),
        .vertex2_out(vertex2_out),

        .transform_done(transform_done)
    );

    // Q8.8: 256 = 1.0
    localparam logic signed [15:0] POS =  16'sd256;
    localparam logic signed [15:0] NEG = -16'sd256;

    localparam logic [47:0] V0 = {NEG, NEG, NEG};
    localparam logic [47:0] V1 = {POS, POS, NEG};
    localparam logic [47:0] V2 = {POS, NEG, NEG};

    function automatic logic [47:0] pack_xyz(
        input integer x, y, z
    );
        pack_xyz = {16'(x), 16'(y), 16'(z)};
    endfunction

    task automatic check_vertex(
        input string label,
        input logic [47:0] actual,
        input logic [47:0] expected
    );
        if (actual !== expected)
            $fatal(1,
                "%s mismatch: got (%0d,%0d,%0d), expected (%0d,%0d,%0d)",
                label,
                $signed(actual[47:32]),
                $signed(actual[31:16]),
                $signed(actual[15:0]),
                $signed(expected[47:32]),
                $signed(expected[31:16]),
                $signed(expected[15:0])
            );
    endtask

    task automatic run_rotation(
        input logic [3:0] y_index,
        input logic [3:0] x_index,
        input logic [3:0] z_index,
        input logic [47:0] exp0,
        input logic [47:0] exp1,
        input logic [47:0] exp2
    );

        int wait_cycles;

        begin
            @(negedge clk);

            if (transform_done !== 1'b0)
                $fatal(1, "transform_done HIGH before test");

            angle_y = y_index;
            angle_x = x_index;
            angle_z = z_index;

            vertex0_in = V0;
            vertex1_in = V1;
            vertex2_in = V2;

            transform_start = 1'b1;

            @(negedge clk);
            transform_start = 1'b0;

            wait_cycles = 0;

            while ((transform_done !== 1'b1) &&
                   (wait_cycles < 40)) begin
                @(negedge clk);
                wait_cycles++;
            end

            if (transform_done !== 1'b1)
                $fatal(1,
                    "TIMEOUT: Y=%0d X=%0d Z=%0d",
                    y_index, x_index, z_index
                );

            // Pipeline:
            // Y = 2 stages
            // X = 1 stage
            // Z = 2 stages
            // FSM capture = 1 additional cycle
            // 3 vertices * 6 cycles = 18 cycles

            if (wait_cycles != 18)
                $fatal(1,
                    "Wrong latency: Y=%0d X=%0d Z=%0d got %0d expected 18",
                    y_index, x_index, z_index,
                    wait_cycles
                );

            check_vertex("V0", vertex0_out, exp0);
            check_vertex("V1", vertex1_out, exp1);
            check_vertex("V2", vertex2_out, exp2);

            $display(
                "PASS Y=%0d X=%0d Z=%0d | V0=%012h V1=%012h V2=%012h | cycles=%0d",
                y_index, x_index, z_index,
                vertex0_out, vertex1_out, vertex2_out,
                wait_cycles
            );

            tests_passed++;

            // Verify transform_done is a one-cycle pulse
            @(negedge clk);

            if (transform_done !== 1'b0)
                $fatal(1, "transform_done remained HIGH");

            // Verify output registers retain their values
            check_vertex("V0 held", vertex0_out, exp0);
            check_vertex("V1 held", vertex1_out, exp1);
            check_vertex("V2 held", vertex2_out, exp2);
        end
    endtask

    initial begin
        vertex0_in = V0;
        vertex1_in = V1;
        vertex2_in = V2;

        repeat (3) @(negedge clk);
        rst = 1'b0;

        // =================================================
        // ORIGINAL X/Y REGRESSION TESTS (Z = 0)
        // =================================================

        // TEST 1: Identity
        run_rotation(4'd0, 4'd0, 4'd0,
            V0, V1, V2
        );

        // TEST 2: Y = 90 degrees
        run_rotation(4'd4, 4'd0, 4'd0,
            pack_xyz(-256, -256,  256),
            pack_xyz(-256,  256, -256),
            pack_xyz(-256, -256, -256)
        );

        // TEST 3: Y = 180 degrees
        run_rotation(4'd8, 4'd0, 4'd0,
            pack_xyz( 256, -256, 256),
            pack_xyz(-256,  256, 256),
            pack_xyz(-256, -256, 256)
        );

        // TEST 4: Y = 270 degrees
        run_rotation(4'd12, 4'd0, 4'd0,
            pack_xyz(256, -256, -256),
            pack_xyz(256,  256,  256),
            pack_xyz(256, -256,  256)
        );

        // TEST 5: Y = 45 degrees
        run_rotation(4'd2, 4'd0, 4'd0,
            pack_xyz(-363, -256,    0),
            pack_xyz(   0,  256, -363),
            pack_xyz(   0, -256, -363)
        );

        // TEST 6: X = 90 degrees
        run_rotation(4'd0, 4'd4, 4'd0,
            pack_xyz(-256, 256, -256),
            pack_xyz( 256, 256,  256),
            pack_xyz( 256, 256, -256)
        );

        // TEST 7: Y = 90, X = 90
        run_rotation(4'd4, 4'd4, 4'd0,
            pack_xyz(-256, -256, -256),
            pack_xyz(-256,  256,  256),
            pack_xyz(-256,  256, -256)
        );

        // TEST 8: Y = 45, X = 45
        run_rotation(4'd2, 4'd2, 4'd0,
            pack_xyz(-363, -182, -182),
            pack_xyz(   0,  437,  -76),
            pack_xyz(   0,   75, -438)
        );

        // =================================================
        // NEW Z-AXIS ROTATION TESTS
        // =================================================

        // TEST 9: Z = 90 degrees
        run_rotation(4'd0, 4'd0, 4'd4,
            pack_xyz( 256, -256, -256),
            pack_xyz(-256,  256, -256),
            pack_xyz( 256,  256, -256)
        );

        // TEST 10: Z = 45 degrees
        // Includes negative fixed-point rounding
        run_rotation(4'd0, 4'd0, 4'd2,
            pack_xyz(   0, -363, -256),
            pack_xyz(   0,  362, -256),
            pack_xyz( 362,    0, -256)
        );

        // TEST 11: Z = 180 degrees
        run_rotation(4'd0, 4'd0, 4'd8,
            pack_xyz( 256,  256, -256),
            pack_xyz(-256, -256, -256),
            pack_xyz(-256,  256, -256)
        );

        // TEST 12: Z = 270 degrees
        run_rotation(4'd0, 4'd0, 4'd12,
            pack_xyz(-256,  256, -256),
            pack_xyz( 256, -256, -256),
            pack_xyz(-256, -256, -256)
        );

        // =================================================
        // COMBINED THREE-AXIS ROTATION TESTS
        // Rotation order: Y -> X -> Z
        // =================================================

        // TEST 13: Y = 90, X = 90, Z = 90
        run_rotation(4'd4, 4'd4, 4'd4,
            pack_xyz( 256, -256, -256),
            pack_xyz(-256, -256,  256),
            pack_xyz(-256, -256, -256)
        );

        // TEST 14: Y = 45, X = 45, Z = 45
        // Tests cumulative fixed-point rounding
        run_rotation(4'd2, 4'd2, 4'd2,
            pack_xyz(-128, -386, -182),
            pack_xyz(-309,  308,  -76),
            pack_xyz( -54,   53, -438)
        );

        // TEST 15: Y = 45, X = 45, Z = 90
        run_rotation(4'd2, 4'd2, 4'd4,
            pack_xyz( 182, -363, -182),
            pack_xyz(-437,    0,  -76),
            pack_xyz( -75,    0, -438)
        );

        $display("======================================");
        $display("ALL 3-AXIS TRANSFORM TESTS PASSED");
        $display("Total scenarios: %0d", tests_passed);
        $display("Total vertices checked: %0d", tests_passed * 3);
        $display("======================================");

        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "GLOBAL TIMEOUT: Transform stalled");
    end

endmodule
