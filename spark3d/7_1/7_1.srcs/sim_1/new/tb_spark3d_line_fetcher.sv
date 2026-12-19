// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_line_fetcher;

    logic clk = 0;
    always #3 clk = ~clk;

    logic rst = 1;

    logic line_start = 0;
    logic [31:0] line_addr = 0;

    logic line_busy;
    logic line_done;
    logic line_error;

    logic [31:0] rd_addr;
    logic [7:0] rd_len;
    logic rd_valid;
    logic rd_ready = 0;

    logic [63:0] rd_data = 0;
    logic rd_data_valid = 0;
    logic rd_data_last = 0;
    logic rd_error = 0;
    logic rd_data_ready;

    logic lb_we;
    logic [6:0] lb_wr_addr;
    logic [63:0] lb_wr_data;

    spark3d_line_fetcher dut (
        .clk(clk),
        .rst(rst),

        .line_start(line_start),
        .line_addr(line_addr),
        .line_busy(line_busy),
        .line_done(line_done),
        .line_error(line_error),

        .rd_addr(rd_addr),
        .rd_len(rd_len),
        .rd_valid(rd_valid),
        .rd_ready(rd_ready),

        .rd_data(rd_data),
        .rd_data_valid(rd_data_valid),
        .rd_data_last(rd_data_last),
        .rd_error(rd_error),
        .rd_data_ready(rd_data_ready),

        .lb_we(lb_we),
        .lb_wr_addr(lb_wr_addr),
        .lb_wr_data(lb_wr_data)
    );

    // Transaction counters for verification
    int request_count = 0;
    int beat_count = 0;
    int write_count = 0;
    int done_count = 0;

    always @(posedge clk) begin
        if (!rst) begin
            if (rd_valid && rd_ready)
                request_count++;

            if (rd_data_valid && rd_data_ready)
                beat_count++;

            if (lb_we)
                write_count++;

            if (line_done)
                done_count++;
        end
    end

    // Advance one clock cycle.
    // Return on the falling edge to avoid simulation races.
    task automatic tick;
        @(posedge clk);
        @(negedge clk);
    endtask

    // Generate distinguishable data for each row and word.
    function automatic logic [63:0] pattern(
        input logic [31:0] base,
        input logic [31:0] index
    );
        return {base, index ^ 32'hA5A55A5A};
    endfunction

    // Verify that the fetcher is idle.
    task automatic check_idle;
        if (line_busy !== 1'b0 ||
            line_done !== 1'b0 ||
            line_error !== 1'b0 ||
            rd_valid !== 1'b0 ||
            rd_data_ready !== 1'b0 ||
            lb_we !== 1'b0)
            $fatal(1, "FAIL: Incorrect idle outputs");
    endtask

    // Start fetching a row.
    task automatic start_line(
        input logic [31:0] base
    );
        check_idle();

        line_addr = base;
        line_start = 1;

        tick();

        line_start = 0;

        // Change the external address to verify that
        // the original address was captured internally.
        line_addr = 32'hDEADBEEF;
    endtask

    // Check the address and length of a burst request.
    task automatic check_request(
        input logic [31:0] expected_addr
    );
        if (rd_valid !== 1'b1)
            $fatal(1, "FAIL: Missing request valid");

        if (rd_addr !== expected_addr)
            $fatal(1,
                "FAIL: Expected address %h, got %h",
                expected_addr, rd_addr);

        if (rd_len !== 8'd15)
            $fatal(1, "FAIL: Incorrect burst length");

        if (line_busy !== 1'b1 ||
            line_done !== 1'b0 ||
            rd_data_ready !== 1'b0 ||
            lb_we !== 1'b0)
            $fatal(1, "FAIL: Incorrect request outputs");
    endtask

    // Simulate accepting a burst request.
    task automatic accept_request(
        input logic [31:0] expected_addr,
        input int stall_cycles
    );
        rd_ready = 0;

        // Delay acceptance to verify backpressure.
        repeat (stall_cycles) begin
            #1;
            check_request(expected_addr);
            tick();
        end

        rd_ready = 1;

        #1;
        check_request(expected_addr);

        tick();

        rd_ready = 0;

        if (rd_valid !== 1'b0 ||
            rd_data_ready !== 1'b1)
            $fatal(1, "FAIL: Did not enter RECEIVE_DATA");
    endtask

    // Introduce gaps between returned data beats.
    task automatic response_gap(
        input int cycles
    );
        rd_data_valid = 0;
        rd_data_last = 0;
        rd_error = 0;

        repeat (cycles) begin
            #1;

            if (lb_we !== 1'b0 ||
                rd_data_ready !== 1'b1 ||
                rd_valid !== 1'b0 ||
                line_done !== 1'b0 ||
                line_busy !== 1'b1)
                $fatal(1, "FAIL: Incorrect behavior during response gap");

            tick();
        end
    endtask

    // Simulate one returned AXI data beat.
    task automatic send_beat(
        input logic [31:0] base,
        input int index,
        input bit last,
        input bit error
    );
        rd_data = pattern(base, index);
        rd_data_valid = 1;
        rd_data_last = last;
        rd_error = error;

        #1;

        if (rd_data_ready !== 1'b1)
            $fatal(1, "FAIL: Data not accepted");

        if (line_done !== 1'b0 ||
            line_busy !== 1'b1)
            $fatal(1, "FAIL: Premature completion");

        if (lb_we !== !error)
            $fatal(1,
                "FAIL: Incorrect write enable at word %0d",
                index);

        if (lb_wr_addr !== index[6:0])
            $fatal(1,
                "FAIL: Expected word address %0d, got %0d",
                index, lb_wr_addr);

        if (lb_wr_data !== rd_data)
            $fatal(1, "FAIL: Incorrect write data");

        tick();

        rd_data_valid = 0;
        rd_data_last = 0;
        rd_error = 0;
    endtask

    // Test a complete or intentionally failed row fetch.
    task automatic run_line(
        input logic [31:0] base,
        input bit insert_delays,
        input int error_word
    );

        int expected_bursts;
        int expected_beats;
        int expected_writes;
        int old_requests;
        int old_beats;
        int old_writes;
        int old_done;
        int index;

        old_requests = request_count;
        old_beats = beat_count;
        old_writes = write_count;
        old_done = done_count;

        // An error should stop the fetcher only after
        // the outstanding burst has been drained.
        if (error_word >= 0)
            expected_bursts = (error_word / 16) + 1;
        else
            expected_bursts = 5;

        expected_beats = expected_bursts * 16;

        expected_writes = expected_beats -
                          ((error_word >= 0) ? 1 : 0);

        start_line(base);

        for (int b = 0; b < expected_bursts; b++) begin

            accept_request(
                base + (128 * b),
                insert_delays ? 4 : 0
            );

            if (insert_delays)
                response_gap(5);

            for (int i = 0; i < 16; i++) begin

                index = b * 16 + i;

                if (insert_delays && (i % 3 == 0))
                    response_gap(2);

                send_beat(
                    base,
                    index,
                    (i == 15),
                    (index == error_word)
                );
            end
        end

        // Completion must be asserted after the
        // final accepted beat.
        if (line_done !== 1'b1 ||
            line_busy !== 1'b1)
            $fatal(1, "FAIL: Missing completion pulse");

        if (line_error !== (error_word >= 0))
            $fatal(1, "FAIL: Incorrect line error status");

        if (rd_valid !== 1'b0 ||
            rd_data_ready !== 1'b0 ||
            lb_we !== 1'b0)
            $fatal(1, "FAIL: Incorrect DONE outputs");

        tick();

        check_idle();

        // Verify overall transaction counts.
        if (request_count - old_requests != expected_bursts)
            $fatal(1, "FAIL: Incorrect burst count");

        if (beat_count - old_beats != expected_beats)
            $fatal(1, "FAIL: Incorrect accepted beat count");

        if (write_count - old_writes != expected_writes)
            $fatal(1, "FAIL: Incorrect memory write count");

        if (done_count - old_done != 1)
            $fatal(1, "FAIL: Incorrect completion pulse count");

    endtask

    initial begin

        // Initial reset
        repeat (5) tick();

        rst = 0;
        tick();

        // TEST 1: Normal full row
        run_line(32'h80000000, 0, -1);

        $display("PASS 1: Five bursts and 80 correct word writes");

        // TEST 2: New row, delayed requests and response gaps
        run_line(32'h80000280, 1, -1);

        $display("PASS 2: Backpressure, response gaps and address capture");

        // TEST 3: Error in the middle of the second burst
        run_line(32'h80000500, 1, 19);

        $display("PASS 3: Sticky error handling and burst draining");

        // TEST 4: Error on the final beat of the first burst
        run_line(32'h80000780, 1, 15);

        $display("PASS 4: Final-beat error detection");

        // TEST 5: Recover after previous errors
        run_line(32'h80000A00, 0, -1);

        $display("PASS 5: Successful recovery after failed fetches");

        // TEST 6: Coordinated reset during an active burst
        start_line(32'h80000C80);

        accept_request(32'h80000C80, 2);

        for (int i = 0; i < 3; i++)
            send_beat(32'h80000C80, i, 0, 0);

        rst = 1;

        #1;
        check_idle();

        repeat (5) tick();

        rst = 0;

        tick();

        check_idle();

        run_line(32'h80000F00, 1, -1);

        $display("PASS 6: Coordinated mid-burst reset and recovery");

        $display("ALL LINE FETCHER TESTS PASSED");

        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule