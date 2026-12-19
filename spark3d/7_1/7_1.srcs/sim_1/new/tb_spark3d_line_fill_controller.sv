// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_line_fill_controller;

    // MIG clock: 166.67 MHz
    logic clk = 0;
    always #3 clk = ~clk;

    logic rst = 1;

    // Request interface
    logic fill_start = 0;
    logic fill_bank = 0;
    logic [7:0] fill_row = 0;
    logic [31:0] framebuffer_base = 0;

    logic fill_busy;
    logic fill_done;
    logic fill_error;

    // Line fetcher interface
    logic line_start;
    logic [31:0] line_addr;

    logic line_busy = 0;
    logic line_done = 0;
    logic line_error = 0;

    // Write enable interface
    logic lb_we = 0;
    logic lb_a_we;
    logic lb_b_we;

    spark3d_line_fill_controller dut (
        .clk(clk),
        .rst(rst),

        .fill_start(fill_start),
        .fill_bank(fill_bank),
        .fill_row(fill_row),
        .framebuffer_base(framebuffer_base),

        .fill_busy(fill_busy),
        .fill_done(fill_done),
        .fill_error(fill_error),

        .line_start(line_start),
        .line_addr(line_addr),

        .line_busy(line_busy),
        .line_done(line_done),
        .line_error(line_error),

        .lb_we(lb_we),
        .lb_a_we(lb_a_we),
        .lb_b_we(lb_b_we)
    );

    // Verification counters
    int start_count = 0;
    int done_count = 0;
    int a_write_count = 0;
    int b_write_count = 0;

    always @(posedge clk) begin
        if (!rst) begin

            if (line_start && !line_busy)
                start_count++;

            if (fill_done)
                done_count++;

            if (lb_a_we)
                a_write_count++;

            if (lb_b_we)
                b_write_count++;

            if (lb_a_we && lb_b_we)
                $fatal(1, "FAIL: Both banks enabled simultaneously");

        end
    end

    // Advance one cycle and return on the falling edge
    // to avoid simulation races.
    task automatic tick;
        @(posedge clk);
        @(negedge clk);
    endtask

    // Verify idle or reset outputs
    task automatic check_idle;

        if (fill_busy !== 1'b0 ||
            fill_done !== 1'b0 ||
            fill_error !== 1'b0 ||
            line_start !== 1'b0 ||
            lb_a_we !== 1'b0 ||
            lb_b_we !== 1'b0)

            $fatal(1, "FAIL: Incorrect idle/reset outputs");

    endtask

    // Verify write enable routing while fetching.
    task automatic check_routing(
        input bit bank,
        input bit write_enable
    );

        if (lb_a_we !== (write_enable && !bank))
            $fatal(1, "FAIL: Incorrect bank A write enable");

        if (lb_b_we !== (write_enable && bank))
            $fatal(1, "FAIL: Incorrect bank B write enable");

        if (fill_busy !== 1'b1 ||
            fill_done !== 1'b0 ||
            fill_error !== 1'b0 ||
            line_start !== 1'b0)

            $fatal(1, "FAIL: Incorrect WAIT_FETCH outputs");

    endtask

    // Submit a row request and simulate the line
    // fetcher accepting it.
    task automatic begin_fill(
        input logic [31:0] base,
        input logic [7:0] row,
        input bit bank,
        input int stall_cycles
    );

        logic [31:0] expected_addr;

        expected_addr = base + (32'd640 * row);

        check_idle();

        framebuffer_base = base;
        fill_row = row;
        fill_bank = bank;
        fill_start = 1;

        // Initially keep the line fetcher busy.
        line_busy = (stall_cycles != 0);

        tick();

        fill_start = 0;

        // Change inputs after acceptance to verify
        // that the controller captured them.
        framebuffer_base = 32'hDEADBEEF;
        fill_row = 8'd255;
        fill_bank = !bank;

        // Verify that the controller waits while
        // the line fetcher is busy.
        repeat (stall_cycles) begin

            #1;

            if (line_start !== 1'b0)
                $fatal(1, "FAIL: Started a busy line fetcher");

            if (line_addr !== expected_addr)
                $fatal(1, "FAIL: Captured address changed");

            if (fill_busy !== 1'b1 ||
                fill_done !== 1'b0 ||
                lb_a_we !== 1'b0 ||
                lb_b_we !== 1'b0)

                $fatal(1, "FAIL: Incorrect START_FETCH outputs");

            tick();

        end

        // Fetcher is now available.
        line_busy = 0;

        #1;

        if (line_start !== 1'b1)
            $fatal(1, "FAIL: Missing line_start");

        if (line_addr !== expected_addr)
            $fatal(1,
                "FAIL: Expected address %h, received %h",
                expected_addr, line_addr);

        if (fill_busy !== 1'b1)
            $fatal(1, "FAIL: fill_busy not asserted");

        // Accept the request.
        tick();

        // Mock line fetcher is now processing the row.
        line_busy = 1;

    endtask

    // Simulate a completed line fill.
    task automatic run_fill(
        input logic [31:0] base,
        input logic [7:0] row,
        input bit bank,
        input int stall_cycles,
        input bit insert_gaps,
        input bit error
    );

        int old_starts;
        int old_done;
        int old_a_writes;
        int old_b_writes;
        int expected_writes;

        old_starts = start_count;
        old_done = done_count;
        old_a_writes = a_write_count;
        old_b_writes = b_write_count;

        // A successful row contains 80 writes.
        // A failed row may contain only partial data.
        expected_writes = error ? 15 : 80;

        begin_fill(base, row, bank, stall_cycles);

        for (int i = 0; i < expected_writes; i++) begin

            // Introduce gaps between writes.
            if (insert_gaps && (i % 3 == 0)) begin

                lb_we = 0;

                #1;
                check_routing(bank, 0);

                tick();

            end

            // Simulate a valid write from the fetcher.
            lb_we = 1;

            #1;
            check_routing(bank, 1);

            tick();

        end

        lb_we = 0;

        // Mock fetcher reports completion.
        line_done = 1;
        line_error = error;

        #1;
        check_routing(bank, 0);

        tick();

        // Fetcher completion pulse ends.
        line_done = 0;
        line_error = 0;
        line_busy = 0;

        #1;

        // Fill controller must independently retain
        // the completion and error status.
        if (fill_done !== 1'b1 ||
            fill_busy !== 1'b1)

            $fatal(1, "FAIL: Missing fill completion");

        if (fill_error !== error)
            $fatal(1, "FAIL: Incorrect fill_error");

        if (lb_a_we !== 1'b0 ||
            lb_b_we !== 1'b0 ||
            line_start !== 1'b0)

            $fatal(1, "FAIL: Incorrect DONE outputs");

        tick();

        check_idle();

        // Exactly one request and one completion.
        if (start_count - old_starts != 1)
            $fatal(1, "FAIL: Incorrect request count");

        if (done_count - old_done != 1)
            $fatal(1, "FAIL: Incorrect completion count");

        // Verify the number of writes to each bank.
        if (a_write_count - old_a_writes !=
            (bank ? 0 : expected_writes))

            $fatal(1, "FAIL: Incorrect bank A write count");

        if (b_write_count - old_b_writes !=
            (bank ? expected_writes : 0))

            $fatal(1, "FAIL: Incorrect bank B write count");

    endtask

    initial begin

        // Initial reset
        repeat (5) tick();

        rst = 0;
        tick();

        check_idle();

        // TEST 1: Fill bank A with row 0.
        run_fill(
            32'h80000000,
            8'd0,
            0,
            0,
            0,
            0
        );

        $display("PASS 1: Bank A selection and 80 writes");

        // TEST 2: Fill bank B with row 1.
        // Verify delayed request acceptance and write gaps.
        run_fill(
            32'h80000000,
            8'd1,
            1,
            5,
            1,
            0
        );

        $display("PASS 2: Bank B, busy fetcher and write gaps");

        // TEST 3: Last row of the second framebuffer.
        // Verify address calculation and input capture.
        run_fill(
            32'h80040000,
            8'd239,
            0,
            3,
            1,
            0
        );

        $display("PASS 3: Framebuffer base, row address and input capture");

        // TEST 4: Failed row fetch.
        run_fill(
            32'h80000000,
            8'd17,
            1,
            2,
            1,
            1
        );

        $display("PASS 4: Error propagation");

        // TEST 5: Successful fetch after an error.
        run_fill(
            32'h80000000,
            8'd18,
            0,
            0,
            0,
            0
        );

        $display("PASS 5: Recovery and consecutive requests");

        // TEST 6: Reset during an active fill.
        begin_fill(
            32'h80000000,
            8'd19,
            1,
            0
        );

        lb_we = 1;

        #1;
        check_routing(1, 1);

        tick();

        // Assert reset while write enable remains high.
        rst = 1;

        #1;
        check_idle();

        repeat (5) tick();

        // Simulate coordinated reset of the fetcher.
        lb_we = 0;
        line_busy = 0;
        line_done = 0;
        line_error = 0;

        rst = 0;

        tick();

        check_idle();

        // Verify successful operation after reset.
        run_fill(
            32'h80000000,
            8'd20,
            1,
            2,
            1,
            0
        );

        $display("PASS 6: Mid-fill reset and recovery");

        $display("ALL LINE FILL CONTROLLER TESTS PASSED");

        $finish;

    end

    // Simulation timeout protection
    initial begin
        #100000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule