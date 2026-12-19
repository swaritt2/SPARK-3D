
`timescale 1ns / 1ps
// =============================================================================
// SPARK-3D / ECE 385 - Z-Axis Rotation Testbench
// AI-GENERATED TESTBENCH (ChatGPT, November 2026)
// Simulation only - verifies spark3d_rotate_z
// =============================================================================

module tb_spark3d_rotate_z;

    logic clk = 1'b0;
    always #5 clk = ~clk;  // 100 MHz

    logic rst = 1'b1;
    logic valid_in = 1'b0;
    logic [3:0] angle_index = 4'd0;

    logic signed [15:0] x_in, y_in, z_in;
    logic signed [15:0] x_out, y_out, z_out;
    logic valid_out;

    int tests_passed = 0;

    spark3d_rotate_z dut (
        .clk(clk),
        .rst(rst),
        .valid_in(valid_in),
        .angle_index(angle_index),

        .x_in(x_in),
        .y_in(y_in),
        .z_in(z_in),

        .valid_out(valid_out),
        .x_out(x_out),
        .y_out(y_out),
        .z_out(z_out)
    );

    // Check one output against expected coordinates
    task automatic check_output(
        input logic signed [15:0] ex, ey, ez
    );
        if (valid_out !== 1'b1)
            $fatal(1, "FAIL: valid_out was not asserted");

        if (x_out !== ex || y_out !== ey || z_out !== ez)
            $fatal(1,
                "FAIL: got (%0d,%0d,%0d), expected (%0d,%0d,%0d)",
                x_out, y_out, z_out, ex, ey, ez);
    endtask

    // Test a single input vertex
    task automatic run_test(
        input logic signed [15:0] tx, ty, tz,
        input logic [3:0] angle,
        input logic signed [15:0] ex, ey, ez
    );
        begin
            @(negedge clk);

            x_in = tx;
            y_in = ty;
            z_in = tz;
            angle_index = angle;
            valid_in = 1'b1;

            // Stage 1: multiplication registers
            @(posedge clk);
            #1;

            if (valid_out !== 1'b0)
                $fatal(1, "FAIL: valid_out asserted too early");

            // Deassert input after first stage
            @(negedge clk);
            valid_in = 1'b0;

            // Stage 2: final rotated output
            @(posedge clk);
            #1;

            check_output(ex, ey, ez);

            $display(
                "PASS angle=%0d input=(%0d,%0d,%0d) output=(%0d,%0d,%0d)",
                angle, tx, ty, tz, x_out, y_out, z_out
            );

            tests_passed++;

            // Valid output must return LOW
            @(posedge clk);
            #1;

            if (valid_out !== 1'b0)
                $fatal(1, "FAIL: valid_out stayed HIGH");

        end
    endtask

    // Verify pipeline can process consecutive inputs
    task automatic test_back_to_back;
        begin
            @(negedge clk);

            // Vertex A: (256,0,0) rotated 90 degrees
            x_in = 16'sd256;
            y_in = 16'sd0;
            z_in = 16'sd0;
            angle_index = 4'd4;
            valid_in = 1'b1;

            @(posedge clk);
            #1;

            if (valid_out !== 1'b0)
                $fatal(1, "FAIL: early valid in back-to-back test");

            @(negedge clk);

            // Vertex B: (0,256,128) rotated 90 degrees
            x_in = 16'sd0;
            y_in = 16'sd256;
            z_in = 16'sd128;
            angle_index = 4'd4;
            valid_in = 1'b1;

            @(posedge clk);
            #1;

            // First result should be available
            check_output(16'sd0, 16'sd256, 16'sd0);

            @(negedge clk);
            valid_in = 1'b0;

            @(posedge clk);
            #1;

            // Second result should be available
            check_output(-16'sd256, 16'sd0, 16'sd128);

            @(posedge clk);
            #1;

            if (valid_out !== 1'b0)
                $fatal(1, "FAIL: valid_out did not clear");

            $display("PASS back-to-back pipeline test");
            tests_passed++;
        end
    endtask

    initial begin
        x_in = '0;
        y_in = '0;
        z_in = '0;

        repeat (4) @(negedge clk);
        rst = 1'b0;

        // Test 1: Identity, 0 degrees
        run_test(
            16'sd256, -16'sd256, 16'sd128,
            4'd0,
            16'sd256, -16'sd256, 16'sd128
        );

        // Test 2: +90 degrees, X -> Y
        run_test(
            16'sd256, 16'sd0, 16'sd0,
            4'd4,
            16'sd0, 16'sd256, 16'sd0
        );

        // Test 3: +90 degrees, Y -> -X
        run_test(
            16'sd0, 16'sd256, 16'sd0,
            4'd4,
            -16'sd256, 16'sd0, 16'sd0
        );

        // Test 4: 180 degrees
        run_test(
            16'sd256, -16'sd256, 16'sd128,
            4'd8,
            -16'sd256, 16'sd256, 16'sd128
        );

        // Test 5: 270 degrees
        run_test(
            16'sd256, 16'sd0, 16'sd0,
            4'd12,
            16'sd0, -16'sd256, 16'sd0
        );

        // Test 6: +45 degrees
        run_test(
            16'sd256, 16'sd0, 16'sd128,
            4'd2,
            16'sd181, 16'sd181, 16'sd128
        );

        // Test 7: +45 degrees, negative result
        // Arithmetic right shift rounds negative
        // fractional results toward negative infinity.
        run_test(
            16'sd0, 16'sd256, -16'sd256,
            4'd2,
            -16'sd182, 16'sd181, -16'sd256
        );

        // Test 8: Consecutive valid inputs
        test_back_to_back();

        $display("======================================");
        $display("ALL ROTATE_Z TESTS PASSED");
        $display("Total test scenarios: %0d", tests_passed);
        $display("======================================");

        $finish;
    end

    // Timeout protection
    initial begin
        #100000;
        $fatal(1, "GLOBAL TIMEOUT: rotate_z simulation stalled");
    end

endmodule
