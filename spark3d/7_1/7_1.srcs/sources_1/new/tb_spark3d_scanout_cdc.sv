// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_scanout_cdc;

    // Two independent clocks
    logic pix_clk = 0;
    logic mig_clk = 0;

    always #20 pix_clk = ~pix_clk;
    always #3  mig_clk = ~mig_clk;

    logic pix_rst = 1;
    logic mig_rst = 1;

    // Scanout request interface
    logic fill_req_valid = 0;
    logic fill_req_ready;
    logic fill_req_bank = 0;
    logic [7:0] fill_req_row = 0;
    logic [31:0] fill_req_base = 0;

    // Scanout response interface
    logic fill_rsp_valid;
    logic fill_rsp_ready = 0;
    logic fill_rsp_error;

    // Fill controller interface
    logic fill_start;
    logic fill_bank;
    logic [7:0] fill_row;
    logic [31:0] framebuffer_base;

    logic fill_busy;
    logic fill_done = 0;
    logic fill_error = 0;

    spark3d_scanout_cdc dut (
        .pix_clk(pix_clk),
        .pix_rst(pix_rst),

        .mig_clk(mig_clk),
        .mig_rst(mig_rst),

        .fill_req_valid(fill_req_valid),
        .fill_req_ready(fill_req_ready),
        .fill_req_bank(fill_req_bank),
        .fill_req_row(fill_req_row),
        .fill_req_base(fill_req_base),

        .fill_rsp_valid(fill_rsp_valid),
        .fill_rsp_ready(fill_rsp_ready),
        .fill_rsp_error(fill_rsp_error),

        .fill_start(fill_start),
        .fill_bank(fill_bank),
        .fill_row(fill_row),
        .framebuffer_base(framebuffer_base),

        .fill_busy(fill_busy),
        .fill_done(fill_done),
        .fill_error(fill_error)
    );

    // ========================================
    // MOCK LINE FILL CONTROLLER
    // ========================================

    logic hold_busy = 0;
    logic mock_busy = 0;

    int mock_delay = 10;
    logic mock_error = 0;
    logic mock_error_q;

    int remaining_cycles;

    int start_count = 0;

    logic [31:0] captured_base;
    logic [7:0] captured_row;
    logic captured_bank;

    assign fill_busy = hold_busy ||
                       mock_busy ||
                       fill_done;

    always @(posedge mig_clk) begin
        if(mig_rst) begin

            mock_busy <= 0;
            mock_error_q <= 0;

            fill_done <= 0;
            fill_error <= 0;

            remaining_cycles <= 0;
            start_count <= 0;

            captured_base <= 0;
            captured_row <= 0;
            captured_bank <= 0;

        end
        else begin

            // Completion is only one MIG cycle.
            fill_done <= 0;
            fill_error <= 0;

            if(fill_start) begin

                if(fill_busy)
                    $fatal(1,
                        "FAIL: Started busy fill controller");

                captured_base <= framebuffer_base;
                captured_row <= fill_row;
                captured_bank <= fill_bank;

                start_count <= start_count + 1;

                mock_busy <= 1;
                mock_error_q <= mock_error;

                remaining_cycles <= mock_delay;

            end
            else if(mock_busy) begin

                if(remaining_cycles == 0) begin

                    mock_busy <= 0;

                    fill_done <= 1;
                    fill_error <= mock_error_q;

                end
                else begin

                    remaining_cycles <=
                        remaining_cycles - 1;

                end
            end
        end
    end

    // ========================================
    // PIXEL DOMAIN TRANSACTION COUNTERS
    // ========================================

    int request_count = 0;
    int response_count = 0;

    always @(posedge pix_clk) begin
        if(pix_rst) begin

            request_count <= 0;
            response_count <= 0;

        end
        else begin

            if(fill_req_valid && fill_req_ready)
                request_count <= request_count + 1;

            if(fill_rsp_valid && fill_rsp_ready)
                response_count <= response_count + 1;

        end
    end

    // ========================================
    // RESET
    // ========================================

    task automatic reset_all;

        @(negedge pix_clk);

        pix_rst = 1;
        fill_req_valid = 0;
        fill_rsp_ready = 0;

        @(negedge mig_clk);

        mig_rst = 1;
        hold_busy = 0;

        // Keep both clocks running during reset.
        repeat(20) @(negedge pix_clk);

        @(negedge mig_clk);
        mig_rst = 0;

        @(negedge pix_clk);
        pix_rst = 0;

        // Wait for XPM FIFO initialization.
        while(fill_req_ready !== 1'b1)
            @(negedge pix_clk);

        repeat(8) @(negedge pix_clk);
        if ({dut.req_wr_rst_busy,
         dut.req_rd_rst_busy,
         dut.rsp_wr_rst_busy,
         dut.rsp_rd_rst_busy} !== 4'b0000)
        $fatal(1, "FAIL: FIFO reset did not complete");
    
        if (dut.req_empty !== 1'b1 ||
            dut.rsp_empty !== 1'b1)
            $fatal(1, "FAIL: FIFO not empty after reset");
            if(fill_rsp_valid !== 1'b0 ||
               start_count != 0)
                $fatal(1,
                    "FAIL: Stale transaction after reset");

    endtask

    // ========================================
    // SEND REQUEST FROM PIXEL DOMAIN
    // ========================================

    task automatic send_request(
        input logic [31:0] base,
        input logic [7:0] row,
        input logic bank
    );

        @(negedge pix_clk);

        fill_req_base = base;
        fill_req_row = row;
        fill_req_bank = bank;

        fill_req_valid = 1;

        // Wait for the accepting clock edge.
        do begin
            @(posedge pix_clk);
        end while(fill_req_ready !== 1'b1);

        @(negedge pix_clk);

        fill_req_valid = 0;

        // Change the input payload after acceptance.
        // The FIFO must retain the original request.
        fill_req_base = 32'hDEADBEEF;
        fill_req_row = 8'hFF;
        fill_req_bank = !bank;

        #1;

        if(fill_req_ready !== 1'b0)
            $fatal(1,
                "FAIL: Multiple outstanding requests allowed");

    endtask

    // ========================================
    // VERIFY REQUEST REACHED MIG DOMAIN
    // ========================================

    task automatic check_start(
        input logic [31:0] base,
        input logic [7:0] row,
        input logic bank,
        input int expected_count
    );

        @(negedge mig_clk);

        while(start_count < expected_count)
            @(negedge mig_clk);

        if(start_count != expected_count)
            $fatal(1, "FAIL: Duplicate fill_start");

        if(captured_base !== base)
            $fatal(1, "FAIL: Incorrect framebuffer base");

        if(captured_row !== row)
            $fatal(1, "FAIL: Incorrect row");

        if(captured_bank !== bank)
            $fatal(1, "FAIL: Incorrect destination bank");

    endtask

    // ========================================
    // ACCEPT RESPONSE IN PIXEL DOMAIN
    // ========================================

    task automatic receive_response(
        input logic expected_error,
        input int stall_cycles
    );

        @(negedge pix_clk);

        while(fill_rsp_valid !== 1'b1)
            @(negedge pix_clk);

        // Hold READY low and verify that the
        // response remains stable.
        repeat(stall_cycles) begin

            if(fill_rsp_valid !== 1'b1 ||
               fill_rsp_error !== expected_error)
                $fatal(1,
                    "FAIL: Response changed during stall");

            if(fill_req_ready !== 1'b0)
                $fatal(1,
                    "FAIL: New request allowed too early");

            @(negedge pix_clk);

        end

        if(fill_rsp_error !== expected_error)
            $fatal(1, "FAIL: Incorrect response error");

        fill_rsp_ready = 1;

        @(posedge pix_clk);

        if(fill_rsp_valid !== 1'b1)
            $fatal(1, "FAIL: Response disappeared");

        @(negedge pix_clk);

        fill_rsp_ready = 0;

        #1;

        if(fill_rsp_valid !== 1'b0)
            $fatal(1, "FAIL: Duplicate response");

    endtask

    // ========================================
    // COMPLETE CDC ROUND TRIP
    // ========================================

    task automatic run_transfer(
        input logic [31:0] base,
        input logic [7:0] row,
        input logic bank,
        input logic error,
        input int busy_cycles,
        input int response_stalls
    );

        int old_requests;
        int old_starts;
        int old_responses;

        old_requests = request_count;
        old_starts = start_count;
        old_responses = response_count;

        @(negedge mig_clk);

        mock_error = error;
        mock_delay = 10;

        hold_busy = (busy_cycles != 0);

        send_request(base, row, bank);

        // Verify that the request waits while
        // the fill controller is unavailable.
        repeat(busy_cycles) begin

            @(negedge mig_clk);

            if(start_count != old_starts)
                $fatal(1,
                    "FAIL: Request started while busy");

        end

        @(negedge mig_clk);

        hold_busy = 0;

        check_start(
            base,
            row,
            bank,
            old_starts + 1
        );

        receive_response(error, response_stalls);

        // Check for unwanted duplicate transactions.
        repeat(8) begin

            @(negedge pix_clk);

            if(fill_rsp_valid !== 1'b0)
                $fatal(1, "FAIL: Unexpected response");

        end

        if(request_count != old_requests + 1)
            $fatal(1, "FAIL: Incorrect request count");

        if(start_count != old_starts + 1)
            $fatal(1, "FAIL: Incorrect fill_start count");

        if(response_count != old_responses + 1)
            $fatal(1, "FAIL: Incorrect response count");

        if(fill_req_ready !== 1'b1)
            $fatal(1, "FAIL: Bridge failed to return idle");

    endtask

    // ========================================
    // TEST SEQUENCE
    // ========================================

    initial begin

        reset_all();

        // TEST 1: Normal request and response
        run_transfer(
            32'h80000000,
            8'd0,
            0,
            0,
            0,
            0
        );

        $display("PASS 1: Request payload and completion crossing");

        // TEST 2: Destination initially unavailable
        run_transfer(
            32'h80040000,
            8'd239,
            1,
            0,
            30,
            0
        );

        $display("PASS 2: Busy fill controller and request retention");

        // TEST 3: Stall response consumption
        run_transfer(
            32'h80000000,
            8'd18,
            0,
            0,
            0,
            20
        );

        $display("PASS 3: Response backpressure and one outstanding request");

        // TEST 4: Error propagation
        run_transfer(
            32'h80040000,
            8'd127,
            1,
            1,
            0,
            5
        );

        $display("PASS 4: Error propagation across clock domains");

        // TEST 5: Repeated transfers
        // Exercise FIFO pointer wraparound.
        for(int i = 0; i < 40; i++) begin

            run_transfer(
                32'h80000000,
                i[7:0],
                i[0],
                i[0],
                i % 5,
                i % 4
            );

        end

        $display("PASS 5: Repeated transfers and FIFO pointer wraparound");

        // TEST 6: Coordinated reset during a fill
        reset_all();

        @(negedge mig_clk);

        mock_delay = 1000;
        mock_error = 0;

        send_request(
            32'h80000000,
            8'd10,
            0
        );

        check_start(
            32'h80000000,
            8'd10,
            0,
            1
        );

        if(fill_busy !== 1'b1)
            $fatal(1, "FAIL: Reset test did not start fill");

        reset_all();

        // Confirm successful recovery.
        run_transfer(
            32'h80040000,
            8'd11,
            1,
            0,
            0,
            0
        );

        $display("PASS 6: Coordinated reset and recovery");

        // Allow the safety monitors to continue
        // checking the idle bridge.
        repeat(10) @(negedge pix_clk);

        $display("PASS 7: No unsafe FIFO reads or writes detected");

        $display("ALL SCANOUT CDC TESTS PASSED");

        $finish;

    end

    // ========================================
    // NEW: INDEPENDENT FIFO SAFETY CHECKS
    // ========================================

    // These monitors run throughout the entire
    // simulation, including reset.

    // Pixel clock domain safety checks
    always @(posedge pix_clk) begin

        // Request FIFO write protection
        if(pix_rst ||
           (dut.req_wr_rst_busy !== 1'b0) ||
           (dut.req_full !== 1'b0)) begin

            if(dut.req_wr_en !== 1'b0)
                $fatal(1,
                    "FAIL: Unsafe request FIFO write at %0t",
                    $time);

        end

        // Response FIFO read protection
        if(pix_rst ||
           (dut.rsp_rd_rst_busy !== 1'b0) ||
           (dut.rsp_empty !== 1'b0)) begin

            if(dut.rsp_rd_en !== 1'b0)
                $fatal(1,
                    "FAIL: Unsafe response FIFO read at %0t",
                    $time);

        end

    end

    // MIG clock domain safety checks
    always @(posedge mig_clk) begin

        // Request FIFO read protection
        if(mig_rst ||
           (dut.req_rd_rst_busy !== 1'b0) ||
           (dut.req_empty !== 1'b0)) begin

            if(dut.req_rd_en !== 1'b0)
                $fatal(1,
                    "FAIL: Unsafe request FIFO read at %0t",
                    $time);

        end

        // Response FIFO write protection
        if(mig_rst ||
           (dut.rsp_wr_rst_busy !== 1'b0) ||
           (dut.rsp_full !== 1'b0)) begin

            if(dut.rsp_wr_en !== 1'b0)
                $fatal(1,
                    "FAIL: Unsafe response FIFO write at %0t",
                    $time);

        end

    end

    // ========================================
    // SIMULATION WATCHDOG
    // ========================================

    initial begin
        #1000000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule