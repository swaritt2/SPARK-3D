// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_axi_writer_commit;

    logic clk = 0;
    always #3 clk = ~clk;

    logic rst;

    // Internal write interface
    logic        wr_valid;
    logic [31:0] wr_addr;
    logic [63:0] wr_data;
    logic [7:0]  wr_strb;

    wire wr_ready;
    wire wr_done;
    wire wr_error;
    wire frame_commit;
    wire frame_commit_error;

    // AXI write address channel
    wire        m_axi_awid;
    wire [31:0] m_axi_awaddr;
    wire [7:0]  m_axi_awlen;
    wire [2:0]  m_axi_awsize;
    wire [1:0]  m_axi_awburst;
    wire        m_axi_awlock;
    wire [3:0]  m_axi_awcache;
    wire [2:0]  m_axi_awprot;
    wire [3:0]  m_axi_awqos;
    wire        m_axi_awvalid;
    logic       m_axi_awready;

    // AXI write data channel
    wire [63:0] m_axi_wdata;
    wire [7:0]  m_axi_wstrb;
    wire        m_axi_wlast;
    wire        m_axi_wvalid;
    logic       m_axi_wready;

    // AXI write response channel
    logic [1:0] m_axi_bresp;
    logic       m_axi_bvalid;
    wire        m_axi_bready;

    integer aw_count;
    integer w_count;
    integer b_count;

    spark3d_axi_writer_wrapper dut (
        .clk(clk),
        .rst(rst),

        .wr_valid(wr_valid),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .wr_strb(wr_strb),
        .wr_ready(wr_ready),
        .wr_done(wr_done),
        .wr_error(wr_error),

        .frame_commit(frame_commit),
        .frame_commit_error(frame_commit_error),

        .m_axi_awid(m_axi_awid),
        .m_axi_awaddr(m_axi_awaddr),
        .m_axi_awlen(m_axi_awlen),
        .m_axi_awsize(m_axi_awsize),
        .m_axi_awburst(m_axi_awburst),
        .m_axi_awlock(m_axi_awlock),
        .m_axi_awcache(m_axi_awcache),
        .m_axi_awprot(m_axi_awprot),
        .m_axi_awqos(m_axi_awqos),
        .m_axi_awvalid(m_axi_awvalid),
        .m_axi_awready(m_axi_awready),

        .m_axi_wdata(m_axi_wdata),
        .m_axi_wstrb(m_axi_wstrb),
        .m_axi_wlast(m_axi_wlast),
        .m_axi_wvalid(m_axi_wvalid),
        .m_axi_wready(m_axi_wready),

        .m_axi_bid(1'b0),
        .m_axi_bresp(m_axi_bresp),
        .m_axi_bvalid(m_axi_bvalid),
        .m_axi_bready(m_axi_bready)
    );

    // Count actual AXI transactions
    always @(posedge clk) begin
        if (rst) begin
            aw_count = 0;
            w_count  = 0;
            b_count  = 0;
        end
        else begin
            if (m_axi_awvalid && m_axi_awready)
                aw_count = aw_count + 1;

            if (m_axi_wvalid && m_axi_wready)
                w_count = w_count + 1;

            if (m_axi_bvalid && m_axi_bready)
                b_count = b_count + 1;
        end
    end

    task automatic tick;
        @(posedge clk);
        #1;
    endtask

    task automatic check(
        input logic condition,
        input string message
    );
        if (condition !== 1'b1)
            $fatal(1, "FAIL: %s", message);
    endtask

    task automatic check_counts(input integer expected);
        check(aw_count == expected, "Incorrect AW count");
        check(w_count  == expected, "Incorrect W count");
        check(b_count  == expected, "Incorrect B count");
    endtask

    task automatic check_payload(
        input logic [31:0] addr,
        input logic [63:0] data,
        input logic [7:0] strb
    );
        check(m_axi_awaddr == addr, "Incorrect AWADDR");
        check(m_axi_wdata == data, "Incorrect WDATA");
        check(m_axi_wstrb == strb, "Incorrect WSTRB");
        check(m_axi_awlen == 8'd0, "Incorrect AWLEN");
        check(m_axi_awsize == 3'd3, "Incorrect AWSIZE");
        check(m_axi_awburst == 2'b01, "Incorrect AWBURST");
        check(m_axi_awcache == 4'b0010, "Incorrect AWCACHE");
        check(m_axi_wlast == 1'b1, "Incorrect WLAST");
    endtask

    // Start a normal write and advance to WAIT_RESPONSE.
    // AW and W are deliberately accepted separately.
    task automatic start_write(
        input logic [31:0] addr,
        input logic [63:0] data,
        input logic [7:0] strb,
        input logic aw_first
    );

        check(wr_ready, "Writer not ready");

        wr_addr  = addr;
        wr_data  = data;
        wr_strb  = strb;
        wr_valid = 1;

        tick();

        wr_valid = 0;

        // Change input payload after handshake.
        // AXI outputs must retain the captured values.
        wr_addr = addr + 32'd8;
        wr_data = ~data;
        wr_strb = 8'h00;

        check(m_axi_awvalid, "AWVALID missing");
        check(m_axi_wvalid, "WVALID missing");
        check(!wr_ready, "Writer accepted another request");

        // Stall both channels.
        repeat (4) begin
            tick();
            check(m_axi_awvalid, "AWVALID lost under stall");
            check(m_axi_wvalid, "WVALID lost under stall");
            check_payload(addr, data, strb);
            check(!frame_commit, "Premature commit");
        end

        if (aw_first) begin
            m_axi_awready = 1;
            tick();
            m_axi_awready = 0;

            check(!m_axi_awvalid, "Duplicate AW");
            check(m_axi_wvalid, "WVALID lost");

            repeat (3) begin
                tick();
                check_payload(addr, data, strb);
                check(m_axi_wvalid, "WVALID lost under stall");
            end

            m_axi_wready = 1;
            tick();
            m_axi_wready = 0;
        end
        else begin
            m_axi_wready = 1;
            tick();
            m_axi_wready = 0;

            check(!m_axi_wvalid, "Duplicate W");
            check(m_axi_awvalid, "AWVALID lost");

            repeat (3) begin
                tick();
                check_payload(addr, data, strb);
                check(m_axi_awvalid, "AWVALID lost under stall");
            end

            m_axi_awready = 1;
            tick();
            m_axi_awready = 0;
        end

        tick();

        check(m_axi_bready, "Writer did not enter WAIT_RESPONSE");
        check(!wr_ready, "Writer ready before B response");
        check(!frame_commit, "Premature frame commit");

    endtask

    // Complete an outstanding AXI write.
    task automatic finish_write(
        input logic [1:0] response
    );

        check(m_axi_bready, "BREADY missing");

        m_axi_bresp  = response;
        m_axi_bvalid = 1;

        tick();

        m_axi_bvalid = 0;

        check(wr_done, "WR_DONE missing");
        check(
            wr_error == (response != 2'b00),
            "Incorrect WR_ERROR"
        );

        check(!frame_commit, "Normal write generated commit");
        check(wr_ready, "Writer did not return to IDLE");

    endtask

    // Insert an end-of-frame marker.
    task automatic send_marker(
        input logic expected_error
    );

        check(wr_ready, "Writer not ready for marker");

        wr_valid = 1;
        wr_addr  = 32'h00000000;
        wr_data  = 64'h0000000000000000;
        wr_strb  = 8'h00;

        tick();

        wr_valid = 0;

        check(frame_commit, "Marker did not generate commit");
        check(
            frame_commit_error == expected_error,
            "Incorrect frame error status"
        );

        check(!m_axi_awvalid, "Marker generated AW transaction");
        check(!m_axi_wvalid, "Marker generated W transaction");
        check(!m_axi_bready, "Marker incorrectly expects B");
        check(!wr_done, "Marker generated WR_DONE");

        tick();

        check(!frame_commit, "Commit pulse longer than one cycle");
        check(!frame_commit_error, "Commit error did not clear");

    endtask

    initial begin

        rst = 1;

        wr_valid = 0;
        wr_addr  = 0;
        wr_data  = 0;
        wr_strb  = 0;

        m_axi_awready = 0;
        m_axi_wready  = 0;
        m_axi_bvalid  = 0;
        m_axi_bresp   = 0;

        repeat (5) tick();

        rst = 0;

        tick();

        // ============================================
        // TEST 1: Marker waits for final B response
        // ============================================

        start_write(
            32'h80040000,
            64'h123456789ABCDEF0,
            8'h03,
            1'b1
        );

        // Emulate marker waiting at FIFO output.
        wr_valid = 1;
        wr_strb  = 8'h00;
        wr_addr  = 0;
        wr_data  = 0;

        repeat (20) begin
            tick();
            check(!wr_ready, "Marker accepted before B response");
            check(!frame_commit, "Frame committed too early");
            check(!wr_done, "Write completed too early");
        end

        finish_write(2'b00);

        // Marker must now be accepted.
        tick();

        wr_valid = 0;

        check(frame_commit, "Delayed marker not committed");
        check(!frame_commit_error, "Unexpected frame error");
        check(!m_axi_awvalid, "Marker issued AW");
        check(!m_axi_wvalid, "Marker issued W");

        tick();

        check(!frame_commit, "Commit pulse did not clear");
        check_counts(1);

        $display("PASS TEST 1: Marker waits for final B response");

        // ============================================
        // TEST 2: Error survives subsequent good write
        // ============================================

        start_write(
            32'h80040008,
            64'h1111222233334444,
            8'h0C,
            1'b0
        );

        finish_write(2'b10); // SLVERR

        start_write(
            32'h80040010,
            64'hAAAABBBBCCCCDDDD,
            8'h30,
            1'b1
        );

        finish_write(2'b00);

        send_marker(1'b1);

        check_counts(3);

        $display("PASS TEST 2: Frame error accumulation");

        // ============================================
        // TEST 3: Following frame is clean
        // ============================================

        start_write(
            32'h80000000,
            64'h5555666677778888,
            8'hC0,
            1'b0
        );

        finish_write(2'b00);

        send_marker(1'b0);

        check_counts(4);

        $display("PASS TEST 3: Frame error clears between frames");

        // ============================================
        // TEST 4: DECERR detection
        // ============================================

        start_write(
            32'h80000008,
            64'hDEADBEEFDEADBEEF,
            8'h03,
            1'b1
        );

        finish_write(2'b11); // DECERR

        send_marker(1'b1);

        check_counts(5);

        $display("PASS TEST 4: DECERR reported at frame commit");

        // ============================================
        // TEST 5: Reset clears accumulated frame error
        // ============================================

        start_write(
            32'h80000010,
            64'hABCDEF0123456789,
            8'h0C,
            1'b0
        );

        finish_write(2'b10);

        rst = 1;

        repeat (5) tick();

        rst = 0;

        tick();

        check(!frame_commit, "Commit asserted after reset");
        check(!frame_commit_error, "Frame error after reset");

        start_write(
            32'h80040000,
            64'h0123456789ABCDEF,
            8'hFF,
            1'b1
        );

        finish_write(2'b00);

        send_marker(1'b0);

        check_counts(1);

        $display("PASS TEST 5: Reset clears frame error");

        $display("----------------------------------------");
        $display("ALL AXI WRITER COMMIT TESTS PASSED");
        $display("----------------------------------------");

        $finish;

    end

    // Watchdog
    initial begin
        #100000;
        $fatal(1, "TESTBENCH TIMEOUT");
    end

endmodule