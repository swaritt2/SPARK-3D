`timescale 1ns / 1ps
// =============================================================================
// SPARK-3D / ECE 385 - Transform Sequencer Testbench
// AI-GENERATED TESTBENCH (ChatGPT, November 2026). Simulation only.
// Verifies the student's spark3d_transform together with spark3d_rotate_y.
// No source edits to the student's synthesizable modules are made here.
// =============================================================================

module tb_spark3d_transform;
    // 100 MHz clock (10 ns period; toggle every 5 ns).
    logic clk = 1'b0;
    always #5 clk = ~clk;

    logic rst = 1'b1;
    logic transform_start = 1'b0;
    logic [3:0] angle_y = 4'd0;
    logic [47:0] vertex0_in, vertex1_in, vertex2_in;
    logic [47:0] vertex0_out, vertex1_out, vertex2_out;
    logic transform_done;

    spark3d_transform dut (
        .clk(clk),
        .rst(rst),
        .transform_start(transform_start),
        .angle_y(angle_y),
        .vertex0_in(vertex0_in),
        .vertex1_in(vertex1_in),
        .vertex2_in(vertex2_in),
        .vertex0_out(vertex0_out),
        .vertex1_out(vertex1_out),
        .vertex2_out(vertex2_out),
        .transform_done(transform_done)
    );

    // Cube coordinates in signed Q8.8 (1.0 = 256, -1.0 = -256).
    localparam logic signed [15:0] POS =  16'sd256;
    localparam logic signed [15:0] NEG = -16'sd256;
    localparam logic signed [15:0] ZERO = 16'sd0;
    localparam logic signed [15:0] NEG_45_DIAG = -16'sd363;

    // Test triangle (0,2,1) from the student's cube index ROM.
    localparam logic [47:0] V0 = {NEG, NEG, NEG};
    localparam logic [47:0] V1 = {POS, POS, NEG};
    localparam logic [47:0] V2 = {POS, NEG, NEG};

    // 90-degree Y rotation: (x,y,z) -> (z,y,-x).
    localparam logic [47:0] V0_90 = {NEG, NEG, POS};
    localparam logic [47:0] V1_90 = {NEG, POS, NEG};
    localparam logic [47:0] V2_90 = {NEG, NEG, NEG};

    // 180-degree Y rotation: (x,y,z) -> (-x,y,-z).
    localparam logic [47:0] V0_180 = {POS, NEG, POS};
    localparam logic [47:0] V1_180 = {NEG, POS, POS};
    localparam logic [47:0] V2_180 = {NEG, NEG, POS};

    // 270-degree Y rotation: (x,y,z) -> (-z,y,x).
    localparam logic [47:0] V0_270 = {POS, NEG, NEG};
    localparam logic [47:0] V1_270 = {POS, POS, POS};
    localparam logic [47:0] V2_270 = {POS, NEG, POS};

    // 45-degree index 2: cos = sin = 11585 / 16384.
    // The arithmetic right shift rounds negative values down, so
    // (-2 * 256 * 11585) >>> 14 = -363 (Q8.8), not -362.
    localparam logic [47:0] V0_45 = {NEG_45_DIAG, NEG, ZERO};
    localparam logic [47:0] V1_45 = {ZERO, POS, NEG_45_DIAG};
    localparam logic [47:0] V2_45 = {ZERO, NEG, NEG_45_DIAG};

    int tests_passed = 0;

    task automatic check_vertex(
        input string label,
        input logic [47:0] actual,
        input logic [47:0] expected
    );
        if (actual !== expected)
            $fatal(1, "%s mismatch: got %012h, expected %012h", label, actual, expected);
    endtask

    task automatic run_rotation(
        input logic [3:0] angle_idx,
        input logic [47:0] exp0,
        input logic [47:0] exp1,
        input logic [47:0] exp2
    );
        int wait_cycles;
        begin
            // Stimulus changes on falling edges, away from DUT sampling edges.
            @(negedge clk);
            if (transform_done !== 1'b0)
                $fatal(1, "transform_done high before starting index %0d", angle_idx);
            angle_y = angle_idx;
            vertex0_in = V0;
            vertex1_in = V1;
            vertex2_in = V2;
            transform_start = 1'b1;

            // Accept the command in IDLE at the intervening rising edge.
            @(negedge clk);
            transform_start = 1'b0;
            wait_cycles = 0;
            while ((transform_done !== 1'b1) && (wait_cycles < 15)) begin
                @(negedge clk);
                wait_cycles++;
            end
            if (transform_done !== 1'b1)
                $fatal(1, "TIMEOUT: angle index %0d never asserted transform_done", angle_idx);

            // SEND0/CAPTURE0/SEND1/CAPTURE1/SEND2/CAPTURE2 = 6 cycles
            // after accepting transform_start; FINISHED asserts done.
            if (wait_cycles != 6)
                $fatal(1, "Angle index %0d: expected 6 cycles, got %0d", angle_idx, wait_cycles);

            check_vertex("V0", vertex0_out, exp0);
            check_vertex("V1", vertex1_out, exp1);
            check_vertex("V2", vertex2_out, exp2);
            $display("PASS angle_index=%0d (%0d deg): V0=%012h V1=%012h V2=%012h",
                     angle_idx, angle_idx*225/10, vertex0_out, vertex1_out, vertex2_out);
            tests_passed++;

            // Done must be a one-cycle pulse; result registers must retain values.
            @(negedge clk);
            if (transform_done !== 1'b0)
                $fatal(1, "transform_done stuck high at angle index %0d", angle_idx);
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

        // Check complete three-vertex sequences and multiple consecutive requests.
        run_rotation(4'd0,  V0,     V1,     V2);
        run_rotation(4'd4,  V0_90,  V1_90,  V2_90);
        run_rotation(4'd8,  V0_180, V1_180, V2_180);
        run_rotation(4'd12, V0_270, V1_270, V2_270);
        run_rotation(4'd2,  V0_45,  V1_45,  V2_45);

        $display("SPARK3D TRANSFORM TEST PASSED: %0d rotations x 3 vertices", tests_passed);
        $finish;
    end

    // Hard stop for a stalled DUT.
    initial begin
        #100000;
        $fatal(1, "Global timeout: transform testbench did not finish");
    end
endmodule
