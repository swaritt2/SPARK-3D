// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_lighting;

    logic clk = 0;
    logic rst, start;
    logic [47:0] normal_data;
    logic [11:0] base_color;

    logic [11:0] shaded_color;
    logic busy, done;

    integer passed = 0;

    always #5 clk = ~clk;

    spark3d_lighting dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .normal_data(normal_data),
        .base_color(base_color),
        .shaded_color(shaded_color),
        .busy(busy),
        .done(done)
    );

    task automatic test_lighting(
        input string test_name,
        input logic signed [15:0] nx,
        input logic signed [15:0] ny,
        input logic signed [15:0] nz,
        input logic [11:0] color,
        input logic [11:0] expected
    );

        // Submit triangle
        @(negedge clk);
        normal_data = {nx, ny, nz};
        base_color = color;
        start = 1'b1;

        // IDLE -> DOT_PROD
        @(posedge clk);
        #1;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(1, "FAIL: %s - Startup handshake", test_name);

        // Change inputs and attempt another request while busy.
        // Neither should affect the current calculation.
        @(negedge clk);
        normal_data = 48'b0;
        base_color = 12'h000;
        start = 1'b1;

        // DOT_PROD -> INTENSITY
        @(posedge clk);
        #1;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(1, "FAIL: %s - Dot product handshake", test_name);

        @(negedge clk);
        start = 1'b0;

        // INTENSITY -> SHADE
        @(posedge clk);
        #1;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(1, "FAIL: %s - Intensity handshake", test_name);

        // SHADE -> IDLE
        @(posedge clk);
        #1;

        if (busy !== 1'b0 || done !== 1'b1)
            $fatal(1, "FAIL: %s - Completion handshake", test_name);

        if (shaded_color !== expected)
            $fatal(1,
                "FAIL: %s - Expected %h, got %h",
                test_name, expected, shaded_color
            );

        // Verify done is a single-cycle pulse
        @(posedge clk);
        #1;

        if (done !== 1'b0 || busy !== 1'b0)
            $fatal(1, "FAIL: %s - Done pulse", test_name);

        if (shaded_color !== expected)
            $fatal(1, "FAIL: %s - Output stability", test_name);

        passed = passed + 1;

        $display(
            "PASS: %s | Color %h -> %h",
            test_name, color, shaded_color
        );

    endtask

    initial begin

        rst = 1'b1;
        start = 1'b0;
        normal_data = 48'b0;
        base_color = 12'b0;

        repeat (3) @(negedge clk);
        rst = 1'b0;

        // All six cube faces
        test_lighting("Positive X",  256, 0, 0, 12'hFFF, 12'h999);
        test_lighting("Negative X", -256, 0, 0, 12'hFFF, 12'h333);

        test_lighting("Positive Y", 0,  256, 0, 12'hFFF, 12'h999);
        test_lighting("Negative Y", 0, -256, 0, 12'hFFF, 12'h333);

        test_lighting("Positive Z", 0, 0,  256, 12'hFFF, 12'h333);
        test_lighting("Negative Z", 0, 0, -256, 12'hFFF, 12'hBBB);

        // Fractional fixed-point normal
        test_lighting("Diagonal XY", 181, 181, 0, 12'hFFF, 12'hBBB);

        // Test individual color channels
        test_lighting("Mixed RGB", 256, 0, 0, 12'hF84, 12'h952);

        // Ambient-only illumination
        test_lighting("Zero normal", 0, 0, 0, 12'hFFF, 12'h333);

        // Black should remain black
        test_lighting("Black material", 0, 0, -256, 12'h000, 12'h000);

        // Synthetic non-unit normals to test saturation
        test_lighting("Full intensity", 256, 256, 0, 12'hFFF, 12'hFFF);

        test_lighting("Upper clamp", 256, 256, -256, 12'hABC, 12'hABC);

        test_lighting("Lower clamp", -256, -256, 256, 12'hFFF, 12'h333);

        // Reset during an active lighting calculation
        @(negedge clk);
        normal_data = {16'sd256, 16'sd0, 16'sd0};
        base_color = 12'hFFF;
        start = 1'b1;

        @(posedge clk);
        #1;

        if (busy !== 1'b1)
            $fatal(1, "FAIL: Reset test did not start");

        @(negedge clk);
        start = 1'b0;
        rst = 1'b1;

        @(posedge clk);
        #1;

        if (busy !== 1'b0 ||
            done !== 1'b0 ||
            shaded_color !== 12'h000)
            $fatal(1, "FAIL: Reset during calculation");

        @(negedge clk);
        rst = 1'b0;

        passed = passed + 1;
        $display("PASS: Reset during calculation");

        test_lighting("Reset recovery", 256, 0, 0, 12'hFFF, 12'h999);

        $display("ALL %0d LIGHTING TESTS PASSED", passed);
        $finish;

    end

    initial begin
        #100000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule