`timescale 1ns / 1ps

// ============================================================================
// SPARK-3D / ECE 385 - Asynchronous DDR Write FIFO Testbench
// AI-GENERATED TESTBENCH (ChatGPT, December 2026)
// DUT: spark3d_ddr_write_fifo.sv (104-bit, FWFT, XPM FIFO)
// ============================================================================

module tb_spark3d_ddr_write_fifo;

    // Separate clock domains: 100 MHz writer and ~166.7 MHz reader.
    logic wr_clk = 1'b0;
    logic rd_clk = 1'b0;
    always #5 wr_clk = ~wr_clk;
    always #3 rd_clk = ~rd_clk;

    logic rst = 1'b1;

    logic         in_valid = 1'b0;
    logic [31:0]  in_addr  = '0;
    logic [63:0]  in_data  = '0;
    logic [7:0]   in_strb  = '0;
    logic         in_ready;

    logic         out_valid;
    logic [31:0]  out_addr;
    logic [63:0]  out_data;
    logic [7:0]   out_strb;
    logic         out_ready = 1'b0;

    spark3d_ddr_write_fifo dut (
        .wr_clk    (wr_clk),
        .rd_clk    (rd_clk),
        .rst       (rst),
        .in_valid  (in_valid),
        .in_addr   (in_addr),
        .in_data   (in_data),
        .in_strb   (in_strb),
        .in_ready  (in_ready),
        .out_valid (out_valid),
        .out_addr  (out_addr),
        .out_data  (out_data),
        .out_strb  (out_strb),
        .out_ready (out_ready)
    );

    // Scoreboard: every accepted input must appear once, in the same order.
    logic [103:0] expected [0:2047];
    integer pushed = 0;
    integer popped = 0;
    integer tests_passed = 0;

    // The read-side READY is driven on falling edges, avoiding edge races.
    logic enable_reads = 1'b0;
    logic random_stalls = 1'b0;

    always @(negedge rd_clk) begin
        if (rst || !enable_reads)
            out_ready = 1'b0;
        else if (random_stalls)
            out_ready = ($urandom_range(0, 3) != 0);
        else
            out_ready = 1'b1;
    end

    // Expected data patterns (addresses are 8-byte aligned).
    function automatic logic [31:0] packet_addr(input integer id);
        packet_addr = 32'h8030_0000 + (id * 8);
    endfunction

    function automatic logic [63:0] packet_data(input integer id);
        packet_data = {32'hA1B2_C3D4 ^ id, 32'h5E6F_7081 + id};
    endfunction

    function automatic logic [7:0] packet_strb(input integer id);
        case (id % 5)
            0: packet_strb = 8'hFF;
            1: packet_strb = 8'h03;
            2: packet_strb = 8'h0C;
            3: packet_strb = 8'h30;
            4: packet_strb = 8'hC0;
        endcase
    endfunction

    // Check every write-side handshake.
    always @(posedge wr_clk) begin
        if (!rst && in_valid && in_ready) begin
            if (pushed >= 2048)
                $fatal(1, "Scoreboard overflow");
            expected[pushed] = {in_addr, in_data, in_strb};
            pushed = pushed + 1;
        end
    end

    // Check every read-side handshake, plus data stability during stalls.
    logic stalled_last = 1'b0;
    logic [103:0] stalled_word;
    logic [103:0] observed_word;

    always @(posedge rd_clk) begin
        if (rst) begin
            stalled_last = 1'b0;
        end
        else begin
            observed_word = {out_addr, out_data, out_strb};

            if (stalled_last) begin
                if (out_valid !== 1'b1)
                    $fatal(1, "out_valid dropped while stalled");
                if (observed_word !== stalled_word)
                    $fatal(1, "FIFO output changed while stalled");
            end

            if (out_valid === 1'b1 && out_ready === 1'b1) begin
                if (popped >= pushed)
                    $fatal(1, "Unexpected/duplicate FIFO output");

                if (observed_word !== expected[popped]) begin
                    $display("Expected: %h", expected[popped]);
                    $display("Received: %h", observed_word);
                    $fatal(1, "FIFO mismatch at entry %0d", popped);
                end

                popped = popped + 1;
            end

            stalled_last = (out_valid === 1'b1 && out_ready === 1'b0);
            if (stalled_last)
                stalled_word = observed_word;
        end
    end

    // Send exactly one request; hold VALID and payload until accepted.
    task automatic send_packet(input integer id);
        integer cycles;
        bit accepted;
        begin
            @(negedge wr_clk);
            in_valid = 1'b1;
            in_addr  = packet_addr(id);
            in_data  = packet_data(id);
            in_strb  = packet_strb(id);

            accepted = 1'b0;
            for (cycles = 0; cycles < 1000; cycles = cycles + 1) begin
                @(posedge wr_clk);
                if (in_ready === 1'b1) begin
                    accepted = 1'b1;
                    break;
                end
            end
            if (!accepted)
                $fatal(1, "Input handshake timeout for packet %0d", id);

            @(negedge wr_clk);
            in_valid = 1'b0;
        end
    endtask

    task automatic send_packets(input integer start_id, input integer count);
        for (integer i = 0; i < count; i = i + 1)
            send_packet(start_id + i);
    endtask

    // Wait for all previously accepted requests to be consumed.
    task automatic wait_for_reads(input integer target);
        bit reached;
        begin
            reached = 1'b0;
            for (integer i = 0; i < 5000; i = i + 1) begin
                @(negedge rd_clk);
                if (popped == target) begin
                    reached = 1'b1;
                    break;
                end
            end
            if (!reached)
                $fatal(1, "Read timeout: popped=%0d expected=%0d", popped, target);

            // Extra cycles catch duplicates and premature VALID assertions.
            repeat (12) @(negedge rd_clk);
            if (out_valid !== 1'b0)
                $fatal(1, "FIFO not empty after draining");
            if (popped !== target)
                $fatal(1, "Extra output after expected drain");
        end
    endtask

    // Reset is asserted and released away from wr_clk rising edges.
    task automatic reset_fifo;
        bit ready_seen;
        begin
            @(negedge wr_clk);
            rst = 1'b1;
            in_valid = 1'b0;
            enable_reads = 1'b0;
            random_stalls = 1'b0;
            pushed = 0;
            popped = 0;

            repeat (12) @(negedge wr_clk);
            rst = 1'b0;

            ready_seen = 1'b0;
            for (integer i = 0; i < 200; i = i + 1) begin
                @(negedge wr_clk);
                if (in_ready === 1'b1) begin
                    ready_seen = 1'b1;
                    break;
                end
            end
            if (!ready_seen)
                $fatal(1, "FIFO never became ready after reset");

            repeat (12) @(negedge rd_clk);
            if (out_valid !== 1'b0)
                $fatal(1, "FIFO should be empty after reset");
        end
    endtask

    integer before_reads;
    integer before_writes;
    integer next_id;
    bit saw_full;
    bit accepted_blocked;

    initial begin
        // Initial reset
        reset_fifo();
        $display("PASS reset / empty FIFO");
        tests_passed++;

        // TEST 1: First-word-fall-through with reader stalled.
        send_packet(1);
        for (integer i = 0; i < 100; i = i + 1) begin
            @(negedge rd_clk);
            if (out_valid === 1'b1)
                break;
        end
        if (out_valid !== 1'b1)
            $fatal(1, "FWFT output never became valid");
        if ({out_addr, out_data, out_strb} !==
            {packet_addr(1), packet_data(1), packet_strb(1)})
            $fatal(1, "FWFT front entry is incorrect");
        if (popped != 0)
            $fatal(1, "Output consumed while out_ready=0");
        enable_reads = 1'b1;
        wait_for_reads(pushed);
        $display("PASS 1: FWFT single packet");
        tests_passed++;

        // TEST 2: Queue many entries while blocked, then drain in order.
        enable_reads = 1'b0;
        before_reads = popped;
        send_packets(100, 20);
        repeat (12) @(negedge rd_clk);
        if (popped != before_reads)
            $fatal(1, "Data was consumed with out_ready=0");
        enable_reads = 1'b1;
        wait_for_reads(pushed);
        $display("PASS 2: Ordered burst of 20 entries");
        tests_passed++;

        // TEST 3: Independent clocks with random read backpressure.
        random_stalls = 1'b1;
        send_packets(200, 60);
        wait_for_reads(pushed);
        random_stalls = 1'b0;
        $display("PASS 3: 60 entries with random AXI stalls");
        tests_passed++;

        // TEST 4: Fill FIFO completely while the reader is stopped.
        enable_reads = 1'b0;
        repeat (6) @(negedge rd_clk);
        before_writes = pushed;
        next_id = 1000;
        saw_full = 1'b0;

        for (integer i = 0; i < 300; i = i + 1) begin
            @(negedge wr_clk);
            in_valid = 1'b1;
            in_addr  = packet_addr(next_id);
            in_data  = packet_data(next_id);
            in_strb  = packet_strb(next_id);

            @(posedge wr_clk);
            if (in_ready === 1'b1)
                next_id = next_id + 1;
            else begin
                saw_full = 1'b1;
                break;
            end
        end

        @(negedge wr_clk);
        in_valid = 1'b0;

        if (!saw_full)
            $fatal(1, "FIFO did not apply backpressure when full");
        if ((pushed - before_writes) < 250)
            $fatal(1, "FIFO filled unexpectedly early: %0d entries",
                   pushed - before_writes);
        repeat (6) @(negedge wr_clk);
        if (in_ready !== 1'b0)
            $fatal(1, "in_ready should be low for full FIFO");

        // Hold one additional request while full, then allow draining.
        @(negedge wr_clk);
        in_valid = 1'b1;
        in_addr  = packet_addr(next_id);
        in_data  = packet_data(next_id);
        in_strb  = packet_strb(next_id);
        repeat (6) begin
            @(posedge wr_clk);
            if (in_ready !== 1'b0)
                $fatal(1, "Full FIFO unexpectedly accepted another request");
        end

        enable_reads = 1'b1;
        accepted_blocked = 1'b0;
        for (integer i = 0; i < 300; i = i + 1) begin
            @(posedge wr_clk);
            if (in_ready === 1'b1) begin
                accepted_blocked = 1'b1;
                break;
            end
        end
        if (!accepted_blocked)
            $fatal(1, "Full FIFO never resumed accepting writes");
        @(negedge wr_clk);
        in_valid = 1'b0;

        wait_for_reads(pushed);
        $display("PASS 4: Full condition, blocked write, and complete drain");
        tests_passed++;

        // TEST 5: Reset with unread requests; they must be discarded.
        enable_reads = 1'b0;
        send_packets(2000, 8);
        repeat (12) @(negedge rd_clk);
        if (out_valid !== 1'b1)
            $fatal(1, "Pre-reset data never appeared");
        reset_fifo();
        enable_reads = 1'b1;
        send_packets(3000, 12);
        wait_for_reads(pushed);
        $display("PASS 5: Reset discards queued data; FIFO recovers");
        tests_passed++;

        $display("");
        $display("============================================");
        $display("ALL ASYNC DDR WRITE FIFO TESTS PASSED");
        $display("Tests passed: %0d", tests_passed);
        $display("Final epoch writes: %0d", pushed);
        $display("Final epoch reads:  %0d", popped);
        $display("============================================");
        $finish;
    end

    initial begin
        #2_000_000;
        $fatal(1, "GLOBAL TIMEOUT: asynchronous FIFO simulation stalled");
    end

endmodule
