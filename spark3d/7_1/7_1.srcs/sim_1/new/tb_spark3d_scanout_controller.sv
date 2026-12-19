// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_scanout_controller;

    // HDMI pixel clock: 25 MHz
    logic clk = 0;
    always #20 clk = ~clk;

    logic rst = 1;

    // Display timing interface
    logic frame_begin = 0;
    logic row_start = 0;
    logic row_end = 0;
    logic video_active = 0;
    logic [7:0] display_row = 0;

    logic [31:0] framebuffer_base = 0;

    // Fill request interface
    logic fill_req_valid;
    logic fill_req_ready = 0;

    logic fill_req_bank;
    logic [7:0] fill_req_row;
    logic [31:0] fill_req_base;

    // Fill response interface
    logic fill_rsp_valid = 0;
    logic fill_rsp_ready;
    logic fill_rsp_error = 0;

    // Display outputs
    logic display_bank;
    logic display_valid;
    logic underflow;

    localparam logic [31:0] FB_A = 32'h80000000;
    localparam logic [31:0] FB_B = 32'h80040000;

    spark3d_scanout_controller dut (
        .clk(clk),
        .rst(rst),

        .frame_begin(frame_begin),
        .row_start(row_start),
        .row_end(row_end),
        .video_active(video_active),
        .display_row(display_row),

        .framebuffer_base(framebuffer_base),

        .fill_req_valid(fill_req_valid),
        .fill_req_ready(fill_req_ready),
        .fill_req_bank(fill_req_bank),
        .fill_req_row(fill_req_row),
        .fill_req_base(fill_req_base),

        .fill_rsp_valid(fill_rsp_valid),
        .fill_rsp_ready(fill_rsp_ready),
        .fill_rsp_error(fill_rsp_error),

        .display_bank(display_bank),
        .display_valid(display_valid),
        .underflow(underflow)
    );

    // Verification counters
    int request_count = 0;
    int response_count = 0;

    always @(posedge clk) begin
        if(rst) begin
            request_count = 0;
            response_count = 0;
        end
        else begin
            if(fill_req_valid && fill_req_ready)
                request_count++;

            if(fill_rsp_valid && fill_rsp_ready)
                response_count++;
        end
    end

    // Advance one clock cycle.
    task automatic tick;
        @(posedge clk);
        @(negedge clk);
    endtask

    // Reset both the controller and mocked CDC bridge.
    task automatic reset_dut;

        rst = 1;

        frame_begin = 0;
        row_start = 0;
        row_end = 0;
        video_active = 0;
        display_row = 0;

        fill_req_ready = 0;
        fill_rsp_valid = 0;
        fill_rsp_error = 0;

        repeat(5) tick();

        rst = 0;

        tick();

        if(fill_req_valid !== 1'b0 ||
           fill_rsp_ready !== 1'b0 ||
           display_valid !== 1'b0 ||
           underflow !== 1'b0)
            $fatal(1, "FAIL: Incorrect reset behavior");

    endtask

    // Begin a new display frame.
    task automatic start_frame(
        input logic [31:0] base
    );

        video_active = 0;
        row_start = 0;
        row_end = 0;

        framebuffer_base = base;
        frame_begin = 1;

        tick();

        frame_begin = 0;

        // Change the external address to verify that
        // the framebuffer base was captured.
        framebuffer_base = 32'hDEADBEEF;

        #1;

    endtask

    // Verify the request payload.
    task automatic check_request(
        input logic [31:0] expected_base,
        input logic [7:0] expected_row
    );

        if(fill_req_valid !== 1'b1)
            $fatal(1, "FAIL: Request valid missing");

        if(fill_req_base !== expected_base)
            $fatal(1,
                "FAIL: Expected base %h, received %h",
                expected_base, fill_req_base);

        if(fill_req_row !== expected_row)
            $fatal(1,
                "FAIL: Expected row %0d, received %0d",
                expected_row, fill_req_row);

        if(fill_req_bank !== expected_row[0])
            $fatal(1,
                "FAIL: Incorrect bank for row %0d",
                expected_row);

    endtask

    // Wait for a request without accepting it.
    task automatic wait_request(
        input logic [31:0] base,
        input logic [7:0] row
    );

        fill_req_ready = 0;

        #1;

        while(fill_req_valid !== 1'b1)
            tick();

        check_request(base, row);

    endtask

    // Accept a request after optional backpressure.
    task automatic accept_request(
        input logic [31:0] base,
        input logic [7:0] row,
        input int stall_cycles
    );

        wait_request(base, row);

        repeat(stall_cycles) begin

            tick();

            check_request(base, row);

        end

        fill_req_ready = 1;

        #1;

        check_request(base, row);

        tick();

        fill_req_ready = 0;

        if(fill_req_valid !== 1'b0 ||
           fill_rsp_ready !== 1'b1)
            $fatal(1,
                "FAIL: Did not enter WAIT_RESPONSE");

    endtask

    // Simulate a completed fill operation.
    task automatic send_response(
        input bit error
    );

        fill_rsp_valid = 1;
        fill_rsp_error = error;

        #1;

        if(fill_rsp_ready !== 1'b1)
            $fatal(1, "FAIL: Response not accepted");

        tick();

        fill_rsp_valid = 0;
        fill_rsp_error = 0;

        #1;

    endtask

    // Simulate a successful row fetch.
    task automatic fetch_row(
        input logic [31:0] base,
        input logic [7:0] row,
        input int stall_cycles
    );

        accept_request(base, row, stall_cycles);

        send_response(0);

    endtask

    // Check display validity and bank selection.
    task automatic check_display(
        input bit expected_valid
    );

        #1;

        if(display_bank !== display_row[0])
            $fatal(1, "FAIL: Incorrect display bank");

        if(display_valid !== expected_valid)
            $fatal(1,
                "FAIL: Row %0d expected display_valid=%b, got %b",
                display_row, expected_valid, display_valid);

    endtask

    // Verify that no new fill request is generated.
    task automatic expect_no_request(
        input int cycles
    );

        repeat(cycles) begin

            #1;

            if(fill_req_valid !== 1'b0 ||
               fill_rsp_ready !== 1'b0)
                $fatal(1,
                    "FAIL: Unexpected fill transaction");

            tick();

        end

    endtask

    // Verify that a new frame can recover after
    // an error or discarded transaction.
    task automatic check_recovery;

        start_frame(FB_B);

        fetch_row(FB_B, 8'd0, 2);

        display_row = 0;
        video_active = 1;

        check_display(1);

        video_active = 0;

    endtask

    initial begin

        // ========================================
        // TEST 1: Complete 240-row display frame
        // ========================================

        reset_dut();

        start_frame(FB_A);

        // Prefetch the first two source rows.
        fetch_row(FB_A, 8'd0, 3);
        fetch_row(FB_A, 8'd1, 5);

        // Both banks are occupied.
        // Row 2 must not be requested yet.
        expect_no_request(5);

        for(int r = 0; r < 240; r++) begin

            display_row = r[7:0];

            // Start the first HDMI row.
            video_active = 1;
            row_start = 1;

            check_display(1);

            tick();

            row_start = 0;

            // Fetch the next row while displaying
            // the current row.
            if(r > 0 && r < 239) begin

                accept_request(
                    FB_A,
                    8'(r + 1),
                    3
                );

                // Current row must remain available
                // while another bank is being filled.
                check_display(1);

                repeat(3) tick();

                check_display(1);

                send_response(0);

                check_display(1);

            end

            // Both banks are occupied, or all rows
            // have already been fetched.
            expect_no_request(2);

            // Horizontal blanking between the
            // two HDMI copies of the source row.
            video_active = 0;

            check_display(0);

            expect_no_request(2);

            // Display the second copy.
            video_active = 1;

            check_display(1);

            expect_no_request(2);

            // Release the bank only after both
            // copies have finished.
            row_end = 1;

            tick();

            row_end = 0;

            // The released bank is no longer valid.
            check_display(0);

            video_active = 0;

            if(underflow !== 1'b0)
                $fatal(1,
                    "FAIL: Unexpected underflow at row %0d",
                    r);

        end

        // There must not be a request for row 240.
        expect_no_request(10);

        if(request_count != 240 ||
           response_count != 240)
            $fatal(1,
                "FAIL: Expected 240 requests and responses");

        $display("PASS 1: Full 240-row frame and ping-pong ownership");

        // ========================================
        // TEST 2: Underflow with an outstanding fill
        // ========================================

        reset_dut();

        start_frame(FB_A);

        accept_request(FB_A, 8'd0, 2);

        // HDMI needs row 0, but its fill has
        // not completed.
        display_row = 0;
        video_active = 1;
        row_start = 1;

        check_display(0);

        tick();

        row_start = 0;

        if(underflow !== 1'b1)
            $fatal(1, "FAIL: Underflow not detected");

        // Late response must still be consumed,
        // but the row must not become displayable.
        send_response(0);

        check_display(0);

        video_active = 0;

        expect_no_request(5);

        check_recovery();

        // Underflow is sticky until reset.
        if(underflow !== 1'b1)
            $fatal(1, "FAIL: Underflow flag cleared");

        $display("PASS 2: Underflow, late response and recovery");

        // ========================================
        // TEST 3: DDR3 response error
        // ========================================

        reset_dut();

        start_frame(FB_A);

        accept_request(FB_A, 8'd0, 0);

        send_response(1);

        display_row = 0;
        video_active = 1;

        check_display(0);

        video_active = 0;

        // Failed frame must not keep fetching.
        expect_no_request(5);

        check_recovery();

        $display("PASS 3: Failed fill discarded and next-frame recovery");

        // ========================================
        // TEST 4: Frame boundary during SEND_REQUEST
        // ========================================

        reset_dut();

        start_frame(FB_A);

        wait_request(FB_A, 8'd0);

        // CDC bridge has not accepted the request.
        // A new frame begins while VALID is high.
        start_frame(FB_B);

        // Old request must remain unchanged.
        check_request(FB_A, 8'd0);

        repeat(4) begin

            tick();

            check_request(FB_A, 8'd0);

        end

        // Finish draining the old transaction.
        accept_request(FB_A, 8'd0, 0);

        send_response(0);

        expect_no_request(5);

        display_row = 0;
        video_active = 1;

        check_display(0);

        video_active = 0;

        check_recovery();

        $display("PASS 4: Frame boundary during stalled request");

        // ========================================
        // TEST 5: Frame boundary during WAIT_RESPONSE
        // ========================================

        reset_dut();

        start_frame(FB_A);

        accept_request(FB_A, 8'd0, 0);

        // Old request has been accepted but
        // has not finished.
        start_frame(FB_B);

        if(fill_rsp_ready !== 1'b1)
            $fatal(1,
                "FAIL: Outstanding response abandoned");

        repeat(5) tick();

        send_response(0);

        display_row = 0;
        video_active = 1;

        check_display(0);

        video_active = 0;

        expect_no_request(5);

        check_recovery();

        $display("PASS 5: Outstanding response drained across frame boundary");

        // ========================================
        // TEST 6: Response and frame boundary
        // occurring on the same clock edge
        // ========================================

        reset_dut();

        start_frame(FB_A);

        accept_request(FB_A, 8'd0, 0);

        framebuffer_base = FB_B;
        frame_begin = 1;

        fill_rsp_valid = 1;
        fill_rsp_error = 0;

        #1;

        if(fill_rsp_ready !== 1'b1)
            $fatal(1,
                "FAIL: Simultaneous response not accepted");

        tick();

        frame_begin = 0;
        fill_rsp_valid = 0;

        display_row = 0;
        video_active = 1;

        check_display(0);

        video_active = 0;

        expect_no_request(5);

        check_recovery();

        $display("PASS 6: Simultaneous frame boundary and response");

        // ========================================
        // TEST 7: Response on the same clock edge
        // as a missed display deadline
        // ========================================

        reset_dut();

        start_frame(FB_A);

        accept_request(FB_A, 8'd0, 0);

        display_row = 0;
        video_active = 1;
        row_start = 1;

        fill_rsp_valid = 1;
        fill_rsp_error = 0;

        #1;

        if(fill_rsp_ready !== 1'b1)
            $fatal(1, "FAIL: Missing response ready");

        // Row was not ready before the deadline.
        check_display(0);

        tick();

        row_start = 0;
        fill_rsp_valid = 0;

        if(underflow !== 1'b1)
            $fatal(1,
                "FAIL: Simultaneous underflow not detected");

        check_display(0);

        video_active = 0;

        expect_no_request(5);

        check_recovery();

        $display("PASS 7: Simultaneous response and underflow");

        // ========================================
        // TEST 8: Coordinated reset during fetch
        // ========================================

        reset_dut();

        start_frame(FB_A);

        accept_request(FB_A, 8'd0, 0);

        reset_dut();

        expect_no_request(5);

        check_recovery();

        if(underflow !== 1'b0)
            $fatal(1,
                "FAIL: Unexpected underflow after reset");

        $display("PASS 8: Coordinated mid-fetch reset and recovery");

        $display("ALL SCANOUT CONTROLLER TESTS PASSED");

        $finish;

    end

    // Simulation timeout protection
    initial begin
        #2000000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule