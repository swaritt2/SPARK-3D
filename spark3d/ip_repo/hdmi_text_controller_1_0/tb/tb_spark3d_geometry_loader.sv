`timescale 1ns / 1ps

// =============================================================================
// SPARK-3D / ECE 385 - Geometry Loader Testbench
// AI-GENERATED TESTBENCH: Created with ChatGPT assistance (November 2026).
// Testbench only; not intended for synthesis into FPGA hardware.
//
// Tests spark3d_geometry_loader with the student's 8-vertex cube ROM and
// 12-triangle index ROM. Verifies ordered vertex fetches, RGB444 color,
// completion latency, one-cycle load_done pulse, and repeated requests.
// =============================================================================

module tb_spark3d_geometry_loader;
    localparam int CLOCK_PERIOD_NS = 10;  // 100 MHz

    logic clk = 1'b0;
    always #(CLOCK_PERIOD_NS / 2) clk = ~clk;

    logic rst = 1'b1;
    logic load_start = 1'b0;
    logic [3:0] triangle_index = 4'd0;
    logic load_done;
    logic [47:0] vertex0_out, vertex1_out, vertex2_out;
    logic [11:0] triangle_color_out;

    spark3d_geometry_loader dut (
        .clk(clk),
        .rst(rst),
        .load_start(load_start),
        .triangle_index(triangle_index),
        .load_done(load_done),
        .vertex0_out(vertex0_out),
        .vertex1_out(vertex1_out),
        .vertex2_out(vertex2_out),
        .triangle_color_out(triangle_color_out)
    );

    // Vertex coordinates are 16-bit signed Q8.8: +1.0 = +256, -1.0 = -256.
    localparam logic signed [15:0] POS_ONE = 16'sd256;
    localparam logic signed [15:0] NEG_ONE = -16'sd256;

    // Packed vertex format: {X[15:0], Y[15:0], Z[15:0]} = 48 bits.
    localparam logic [47:0] V0 = {NEG_ONE, NEG_ONE, NEG_ONE};
    localparam logic [47:0] V1 = {POS_ONE, NEG_ONE, NEG_ONE};
    localparam logic [47:0] V2 = {POS_ONE, POS_ONE, NEG_ONE};
    localparam logic [47:0] V3 = {NEG_ONE, POS_ONE, NEG_ONE};
    localparam logic [47:0] V4 = {NEG_ONE, NEG_ONE, POS_ONE};
    localparam logic [47:0] V5 = {POS_ONE, NEG_ONE, POS_ONE};
    localparam logic [47:0] V6 = {POS_ONE, POS_ONE, POS_ONE};
    localparam logic [47:0] V7 = {NEG_ONE, POS_ONE, POS_ONE};

    int passed = 0;

    task automatic run_triangle_test(
        input logic [3:0] idx,
        input logic [47:0] expected_v0,
        input logic [47:0] expected_v1,
        input logic [47:0] expected_v2,
        input logic [11:0] expected_color
    );
        int wait_cycles;
        begin
            // Drive synchronous inputs on falling edges, away from DUT sampling.
            @(negedge clk);
            if (load_done !== 1'b0)
                $fatal(1, "load_done unexpectedly high before triangle %0d", idx);

            triangle_index = idx;
            load_start = 1'b1;

            // The intervening rising edge accepts the request in IDLE.
            @(negedge clk);
            load_start = 1'b0;

            // Wait for FINISHED. The current 6-state FSM has four clock edges
            // from START to FINISHED (START -> LOAD0 -> LOAD1 -> LOAD2 -> FINISHED).
            wait_cycles = 0;
            while ((load_done !== 1'b1) && (wait_cycles < 12)) begin
                @(negedge clk);
                wait_cycles++;
            end

            if (load_done !== 1'b1)
                $fatal(1, "TIMEOUT: triangle %0d never asserted load_done", idx);
            if (wait_cycles != 4)
                $fatal(1, "Triangle %0d finished in %0d clocks; expected 4", idx, wait_cycles);

            if (vertex0_out !== expected_v0)
                $fatal(1, "Triangle %0d V0 mismatch: got %012h expected %012h", idx, vertex0_out, expected_v0);
            if (vertex1_out !== expected_v1)
                $fatal(1, "Triangle %0d V1 mismatch: got %012h expected %012h", idx, vertex1_out, expected_v1);
            if (vertex2_out !== expected_v2)
                $fatal(1, "Triangle %0d V2 mismatch: got %012h expected %012h", idx, vertex2_out, expected_v2);
            if (triangle_color_out !== expected_color)
                $fatal(1, "Triangle %0d color mismatch: got %03h expected %03h", idx, triangle_color_out, expected_color);

            $display("PASS triangle %0d: V0=%012h V1=%012h V2=%012h color=%03h",
                     idx, vertex0_out, vertex1_out, vertex2_out, triangle_color_out);
            passed++;

            // FINISHED must return to IDLE and drop load_done after one cycle.
            @(negedge clk);
            if (load_done !== 1'b0)
                $fatal(1, "Triangle %0d: load_done did not deassert after one cycle", idx);

            // Hold the results after completion until a new request loads data.
            if (vertex0_out !== expected_v0 ||
                vertex1_out !== expected_v1 ||
                vertex2_out !== expected_v2 ||
                triangle_color_out !== expected_color)
                $fatal(1, "Triangle %0d: outputs changed unexpectedly after completion", idx);
        end
    endtask

    initial begin
        // Reset the FSM. Vertex registers are intentionally uninitialized
        // before the first completed load; we do not check them until load_done.
        repeat (3) @(negedge clk);
        rst = 1'b0;
        @(negedge clk);
        if (load_done !== 1'b0)
            $fatal(1, "load_done should be low in IDLE");

        // Based on the cube triangle entries developed in this project:
        // triangle 0 = (0,2,1), red; triangle 1 = (0,3,2), red.
        run_triangle_test(4'd0, V0, V2, V1, 12'hF00);
        run_triangle_test(4'd1, V0, V3, V2, 12'hF00);

        // Y=+1 face: triangle 10 = (6,3,7); triangle 11 = (6,2,3).
        // Omit or adjust these calls if your index ROM uses different entries.
        run_triangle_test(4'd10, V6, V3, V7, 12'h00F);
        run_triangle_test(4'd11, V6, V2, V3, 12'h00F);

        $display("GEOMETRY LOADER TEST PASSED: %0d triangles verified", passed);
        $finish;
    end

    // Safety timeout for a stalled simulation.
    initial begin
        #100000;
        $fatal(1, "GLOBAL TIMEOUT: geometry loader simulation did not finish");
    end
endmodule
