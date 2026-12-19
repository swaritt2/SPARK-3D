// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

// Self-checking testbench for the burst-capable spark3d_axi_reader.
// rd_len and ARLEN encode the number of beats minus one.

module tb_spark3d_axi_reader_burst;

    logic clk = 1'b0;
    always #5 clk = ~clk;

    logic rst = 1'b1;
    logic [31:0] rd_addr = '0;
    logic [7:0] rd_len = '0;
    logic rd_valid = 1'b0, rd_data_ready = 1'b0;
    logic rd_ready, rd_data_valid, rd_data_last, rd_error;
    logic [63:0] rd_data;

    logic [31:0] m_axi_araddr;
    logic [7:0] m_axi_arlen;
    logic [2:0] m_axi_arsize;
    logic [1:0] m_axi_arburst;
    logic m_axi_arvalid, m_axi_rready;
    logic m_axi_arready = 1'b0;
    logic [63:0] m_axi_rdata = '0;
    logic [1:0] m_axi_rresp = 2'b00;
    logic m_axi_rlast = 1'b0, m_axi_rvalid = 1'b0;

    spark3d_axi_reader dut (
        .clk(clk),
        .rst(rst),
        .rd_addr(rd_addr),
        .rd_len(rd_len),
        .rd_valid(rd_valid),
        .rd_ready(rd_ready),
        .rd_data(rd_data),
        .rd_data_valid(rd_data_valid),
        .rd_data_ready(rd_data_ready),
        .rd_data_last(rd_data_last),
        .rd_error(rd_error),
        .m_axi_araddr(m_axi_araddr),
        .m_axi_arlen(m_axi_arlen),
        .m_axi_arsize(m_axi_arsize),
        .m_axi_arburst(m_axi_arburst),
        .m_axi_arvalid(m_axi_arvalid),
        .m_axi_arready(m_axi_arready),
        .m_axi_rdata(m_axi_rdata),
        .m_axi_rresp(m_axi_rresp),
        .m_axi_rlast(m_axi_rlast),
        .m_axi_rvalid(m_axi_rvalid),
        .m_axi_rready(m_axi_rready)
    );

    // Count actual handshakes independently of stimulus.
    int req_count = 0;
    int ar_count = 0;
    int beat_count = 0;
    int last_count = 0;

    always @(posedge clk) begin
        if (!rst) begin

            if (rd_valid && rd_ready)
                req_count = req_count + 1;

            if (m_axi_arvalid && m_axi_arready)
                ar_count = ar_count + 1;

            if ((rd_data_valid && rd_data_ready) !==
                (m_axi_rvalid && m_axi_rready))
                $fatal(1, "FAIL: consumer and AXI data handshakes differ");

            if (rd_data_valid && rd_data_ready) begin
                beat_count = beat_count + 1;

                if (rd_data_last)
                    last_count = last_count + 1;
            end
        end
    end

    // Check a condition, including unknown values.
    task automatic check(
        input logic ok,
        input string message
    );
        if (ok !== 1'b1)
            $fatal(1, "FAIL at %0t: %s", $time, message);
    endtask

    // Advance one clock cycle.
    task automatic tick;
        @(posedge clk);
        #1;
    endtask

    // Verify that the reader is idle.
    task automatic check_idle;
        check(
            rd_ready &&
            !m_axi_arvalid &&
            !m_axi_rready &&
            !rd_data_valid &&
            !rd_data_last &&
            !rd_error,
            "Expected IDLE with inactive response and AXI controls"
        );
    endtask

    // Verify address and burst length stability.
    task automatic check_address(
        input logic [31:0] addr,
        input logic [7:0] len
    );
        check(
            m_axi_arvalid && !rd_ready,
            "ARVALID lost before handshake"
        );

        check(
            m_axi_araddr == addr && m_axi_arlen == len,
            "ARADDR or ARLEN changed before handshake"
        );

        check(
            m_axi_arsize == 3'd3 &&
            m_axi_arburst == 2'b01,
            "Incorrect AXI beat size or burst type"
        );

        check(
            !m_axi_rready &&
            !rd_data_valid &&
            !rd_data_last &&
            !rd_error,
            "Response channel active before address handshake"
        );
    endtask

    // Submit a burst request.
    // Change incoming address and length after acceptance
    // to ensure that the reader captured both correctly.
    task automatic request_burst(
        input logic [31:0] addr,
        input logic [7:0] len,
        input int ar_stall
    );
        @(negedge clk);

        check_idle();

        rd_addr = addr;
        rd_len = len;
        rd_valid = 1'b1;
        rd_data_ready = 1'b1;

        m_axi_arready = 1'b0;
        m_axi_rvalid = 1'b0;
        m_axi_rlast = 1'b0;
        m_axi_rresp = 2'b00;

        tick();

        check_address(addr, len);

        @(negedge clk);

        rd_valid = 1'b0;
        rd_addr = addr + 32'h80;
        rd_len = ~len;

        #1;
        check_address(addr, len);

        // Simulate address-channel backpressure.
        repeat (ar_stall) begin
            tick();
            check_address(addr, len);
            @(negedge clk);
        end

        m_axi_arready = 1'b1;

        #1;
        check_address(addr, len);

        tick();

        check(
            !m_axi_arvalid &&
            !rd_ready &&
            m_axi_rready &&
            !rd_data_valid &&
            !rd_data_last,
            "Expected WAIT_DATA after AR handshake"
        );

        @(negedge clk);
        m_axi_arready = 1'b0;
    endtask

    // Simulate DDR3 response latency or gaps between beats.
    task automatic response_gap(input int cycles);

        @(negedge clk);

        m_axi_rvalid = 1'b0;
        m_axi_rlast = 1'b0;
        m_axi_rresp = 2'b00;
        rd_data_ready = 1'b1;

        repeat (cycles) begin
            tick();

            check(
                !rd_ready &&
                !m_axi_arvalid &&
                m_axi_rready &&
                !rd_data_valid &&
                !rd_data_last &&
                !rd_error,
                "Reader did not wait through a response gap"
            );
        end
    endtask

    // Send one AXI response beat.
    // Hold the response stable during backpressure.
    task automatic send_beat(
        input logic [63:0] data,
        input logic [1:0] resp,
        input logic last,
        input int stall_cycles
    );
        @(negedge clk);

        m_axi_rdata = data;
        m_axi_rresp = resp;
        m_axi_rlast = last;
        m_axi_rvalid = 1'b1;

        rd_data_ready = (stall_cycles == 0);

        #1;

        // Simulate consumer backpressure.
        for (int s = 0; s < stall_cycles; s++) begin

            check(
                rd_data_valid &&
                rd_data == data &&
                rd_data_last == last &&
                rd_error == resp[1],
                "Incorrect data/last/error during stall"
            );

            check(
                !m_axi_rready &&
                !rd_ready &&
                !m_axi_arvalid,
                "Accepted or abandoned a stalled response"
            );

            tick();

            check(
                rd_data_valid &&
                rd_data == data &&
                rd_data_last == last &&
                rd_error == resp[1] &&
                !rd_ready &&
                !m_axi_rready,
                "Response did not remain pending through stall"
            );

            @(negedge clk);
        end

        // Consumer accepts the current beat.
        rd_data_ready = 1'b1;

        #1;

        check(
            m_axi_rready &&
            rd_data_valid &&
            rd_data == data &&
            rd_data_last == last &&
            rd_error == resp[1],
            "Incorrect accepted response beat"
        );

        tick();

        // Return to IDLE only after the final beat.
        if (last)
            check_idle();
        else
            check(
                !rd_ready &&
                !m_axi_arvalid &&
                m_axi_rready,
                "Returned to IDLE before the final beat"
            );
    endtask

    // Verify that no transfers were lost or duplicated.
    task automatic check_counts(
        input int requests,
        input int beats,
        input int lasts
    );
        check(
            req_count == requests &&
            ar_count == requests &&
            beat_count == beats &&
            last_count == lasts,

            $sformatf(
                "Transfer count mismatch: req=%0d AR=%0d R=%0d last=%0d",
                req_count,
                ar_count,
                beat_count,
                last_count
            )
        );
    endtask

    initial begin

        // Initial reset.
        repeat (3) tick();

        check(
            !rd_ready &&
            !m_axi_arvalid &&
            !m_axi_rready &&
            !rd_data_valid &&
            !rd_data_last &&
            !rd_error,
            "Handshake outputs must be inactive in reset"
        );

        @(negedge clk);
        rst = 1'b0;

        tick();
        check_idle();

        // ====================================================
        // TEST 1: Single-beat regression
        // ====================================================

        request_burst(32'h8000_0000, 8'd0, 0);

        send_beat(
            64'h0024_0024_0024_0024,
            2'b00,
            1'b1,
            0
        );

        check_counts(1, 1, 1);

        $display("PASS 1: Single-beat regression");

        // ====================================================
        // TEST 2: 16-beat burst
        // Address stall, length capture, and delayed response
        // ====================================================

        request_burst(32'h8010_0000, 8'd15, 4);

        response_gap(5);

        for (int i = 0; i < 16; i++) begin
            send_beat(
                64'h1234_5678_9ABC_0000 + i,
                2'b00,
                (i == 15),
                0
            );
        end

        check_counts(2, 17, 2);

        $display("PASS 2: 16-beat burst, address/length capture and delayed response");

        // ====================================================
        // TEST 3: Intermediate and final-beat backpressure
        // ====================================================

        request_burst(32'h8010_0080, 8'd3, 2);

        send_beat(
            64'hAAAA_0000_0000_0000,
            2'b00, 1'b0, 0
        );

        response_gap(3);

        send_beat(
            64'hAAAA_0000_0000_0001,
            2'b00, 1'b0, 4
        );

        send_beat(
            64'hAAAA_0000_0000_0002,
            2'b00, 1'b0, 0
        );

        send_beat(
            64'hAAAA_0000_0000_0003,
            2'b00, 1'b1, 5
        );

        check_counts(3, 21, 3);

        $display("PASS 3: Mid-burst and final-beat backpressure");

        // ====================================================
        // TEST 4: AXI errors during a burst
        // ====================================================

        request_burst(32'h8010_0100, 8'd3, 0);

        send_beat(
            64'hBBBB_0000_0000_0000,
            2'b00, 1'b0, 0
        );

        // SLVERR on an intermediate beat.
        send_beat(
            64'hBBBB_0000_0000_0001,
            2'b10, 1'b0, 2
        );

        send_beat(
            64'hBBBB_0000_0000_0002,
            2'b00, 1'b0, 0
        );

        // DECERR on the final beat.
        send_beat(
            64'hBBBB_0000_0000_0003,
            2'b11, 1'b1, 0
        );

        check_counts(4, 25, 4);

        $display("PASS 4: Per-beat SLVERR and DECERR handling");

        // ====================================================
        // TEST 5: Coordinated mid-burst reset and recovery
        // ====================================================

        request_burst(32'h8010_0180, 8'd3, 1);

        send_beat(
            64'hCCCC_0000_0000_0000,
            2'b00, 1'b0, 0
        );

        @(negedge clk);

        rd_data_ready = 1'b0;
        m_axi_rvalid = 1'b1;
        m_axi_rlast = 1'b0;
        m_axi_rdata = 64'hCCCC_0000_0000_0001;

        tick();

        check(
            rd_data_valid &&
            !m_axi_rready &&
            !rd_ready,
            "Reset test setup failed"
        );

        @(negedge clk);

        rst = 1'b1;

        #1;

        check(
            !rd_ready &&
            !m_axi_arvalid &&
            !m_axi_rready &&
            !rd_data_valid &&
            !rd_data_last &&
            !rd_error,
            "Reset failed to gate response controls"
        );

        // Reset the simulated AXI slave as well.
        m_axi_rvalid = 1'b0;
        m_axi_rlast = 1'b0;
        m_axi_arready = 1'b0;

        repeat (3) tick();

        check(
            m_axi_arlen == 8'd0,
            "Burst length register not reset"
        );

        @(negedge clk);

        rst = 1'b0;

        tick();
        check_idle();

        // Verify that the reader accepts another request.
        request_burst(32'h8010_0200, 8'd0, 1);

        send_beat(
            64'hA5A5_5A5A_DEAD_BEEF,
            2'b00, 1'b1, 1
        );

        check_counts(6, 27, 5);

        $display("PASS 5: Coordinated mid-burst reset and recovery");

        // ====================================================
        // ALL TESTS COMPLETE
        // ====================================================

        $display("ALL AXI BURST READER TESTS PASSED");

        $finish;
    end

    // Prevent infinite simulation in case of failure.
    initial begin
        #20000;
        $fatal(1, "Simulation timeout");
    end

endmodule