// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_divider;

    logic clk = 0;
    logic rst, start;

    logic signed [31:0] numerator;
    logic [15:0] denominator;

    logic signed [31:0] quotient;
    logic busy, done, divide_by_zero;

    integer passed = 0;

    always #5 clk = ~clk;

    spark3d_divider dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .numerator(numerator),
        .denominator(denominator),
        .quotient(quotient),
        .busy(busy),
        .done(done),
        .divide_by_zero(divide_by_zero)
    );

    task automatic check_division(
        input logic signed [31:0] n,
        input logic [15:0] d
    );

        logic signed [31:0] expected;
        integer expected_cycles;

        if (d == 0) begin
            expected = 0;
            expected_cycles = 1;
        end
        else begin
            expected = n / $signed({1'b0, d});
            expected_cycles = 33;
        end

        // Submit operands.
        @(negedge clk);

        numerator = n;
        denominator = d;
        start = 1;

        @(posedge clk);
        #1;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(1, "FAIL: Startup handshake");

        for (integer i = 1; i <= expected_cycles; i++) begin

            @(negedge clk);

            // Change inputs after acceptance.
            numerator = 32'sd123456;
            denominator = 16'd7;

            // Attempt another request while busy.
            start = (i == 1);

            @(posedge clk);
            #1;

            if (i < expected_cycles) begin

                if (done !== 1'b0 || busy !== 1'b1)
                    $fatal(1, "FAIL: Premature completion");

            end
            else begin

                if (done !== 1'b1 || busy !== 1'b0)
                    $fatal(1, "FAIL: Completion handshake");

            end
        end

        if (quotient !== expected)
            $fatal(1,
                "FAIL: %0d / %0d expected=%0d actual=%0d",
                n, d, expected, quotient
            );

        if (divide_by_zero !== (d == 0))
            $fatal(1, "FAIL: Divide-by-zero flag");

        @(negedge clk);
        start = 0;

        @(posedge clk);
        #1;

        if (done !== 1'b0)
            $fatal(1, "FAIL: Done pulse width");

        if (quotient !== expected)
            $fatal(1, "FAIL: Output stability");

        passed++;

    endtask

    initial begin

        rst = 1;
        start = 0;
        numerator = 0;
        denominator = 0;

        repeat (3) @(negedge clk);
        rst = 0;

        // Basic arithmetic.
        check_division(0, 1);
        check_division(1, 1);
        check_division(5, 2);
        check_division(-5, 2);

        // Quotient rounds toward zero.
        check_division(1, 65535);
        check_division(-1, 65535);

        // Representative perspective calculations.
        check_division(98304, 1536);
        check_division(-98304, 1536);

        // Maximum operand sizes.
        check_division(32'sh7FFFFFFF, 1);
        check_division(32'sh80000000, 1);
        check_division(32'sh7FFFFFFF, 65535);
        check_division(32'sh80000000, 65535);

        // Invalid denominator.
        check_division(12345, 0);
        check_division(-12345, 0);

        $display("PASS: All 14 directed division tests");

        // Randomized arithmetic regression.
        repeat (256)
            check_division($urandom, $urandom);

        $display("PASS: 256 randomized division tests");

        $display(
            "ALL %0d DIVIDER TESTS PASSED",
            passed
        );

        $finish;

    end

    initial begin
        #1000000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule