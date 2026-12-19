
`timescale 1ns / 1ps

// ============================================================================
// SPARK-3D / ECE 385 - AXI4 Writer Testbench
// AI-GENERATED TESTBENCH (ChatGPT, December 2026)
//
// Tests:
// 1. Immediate address/data handshake
// 2. Address before data
// 3. Data before address
// 4. Independent stalls and delayed response
// 5. AXI SLVERR response
// 6. Consecutive write transactions
// 7. Partial 16-bit pixel write using WSTRB
// ============================================================================

module tb_spark3d_axi_writer;

    logic clk = 1'b0;
    always #5 clk = ~clk;

    logic rst;

    // Internal request interface
    logic        wr_valid;
    logic [31:0] wr_addr;
    logic [63:0] wr_data;
    logic [7:0]  wr_strb;
    logic        wr_ready;
    logic        wr_done;
    logic        wr_error;

    // AXI4 Write Address Channel
    logic        m_axi_awid;
    logic [31:0] m_axi_awaddr;
    logic [7:0]  m_axi_awlen;
    logic [2:0]  m_axi_awsize;
    logic [1:0]  m_axi_awburst;
    logic        m_axi_awlock;
    logic [3:0]  m_axi_awcache;
    logic [2:0]  m_axi_awprot;
    logic [3:0]  m_axi_awqos;
    logic        m_axi_awvalid;
    logic        m_axi_awready;

    // AXI4 Write Data Channel
    logic [63:0] m_axi_wdata;
    logic [7:0]  m_axi_wstrb;
    logic        m_axi_wlast;
    logic        m_axi_wvalid;
    logic        m_axi_wready;

    // AXI4 Write Response Channel
    logic        m_axi_bid;
    logic [1:0]  m_axi_bresp;
    logic        m_axi_bvalid;
    logic        m_axi_bready;

    // DUT
    spark3d_axi_writer dut (
        .clk(clk),
        .rst(rst),

        .wr_valid(wr_valid),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .wr_strb(wr_strb),
        .wr_ready(wr_ready),
        .wr_done(wr_done),
        .wr_error(wr_error),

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

        .m_axi_bid(m_axi_bid),
        .m_axi_bresp(m_axi_bresp),
        .m_axi_bvalid(m_axi_bvalid),
        .m_axi_bready(m_axi_bready)
    );

    // Transaction counters
    int aw_hits = 0;
    int w_hits  = 0;
    int b_hits  = 0;

    int tests_passed = 0;

    logic test_active = 1'b0;

    logic [31:0] expected_addr;
    logic [63:0] expected_data;
    logic [7:0]  expected_strb;

    // ================================================================
    // AXI Handshake Scoreboard
    // ================================================================
    always @(posedge clk) begin
        if (!rst && test_active) begin

            // Address handshake
            if (m_axi_awvalid && m_axi_awready) begin

                if (m_axi_awaddr !== expected_addr)
                    $fatal(1,
                        "AWADDR mismatch: got %h expected %h",
                        m_axi_awaddr, expected_addr);

                if (m_axi_awlen !== 8'd0)
                    $fatal(1, "AWLEN must be zero");

                if (m_axi_awsize !== 3'd3)
                    $fatal(1, "AWSIZE must equal 3");

                if (m_axi_awburst !== 2'b01)
                    $fatal(1, "AWBURST must be INCR");

                if (m_axi_awid !== 1'b0 ||
                    m_axi_awlock !== 1'b0 ||
                    m_axi_awcache !== 4'b0011 ||
                    m_axi_awprot !== 3'b000 ||
                    m_axi_awqos !== 4'b0000)
                    $fatal(1, "Incorrect AXI address attributes");

                aw_hits = aw_hits + 1;
            end

            // Data handshake
            if (m_axi_wvalid && m_axi_wready) begin

                if (m_axi_wdata !== expected_data)
                    $fatal(1,
                        "WDATA mismatch: got %h expected %h",
                        m_axi_wdata, expected_data);

                // NEW: Check byte strobes
                if (m_axi_wstrb !== expected_strb)
                    $fatal(1,
                        "WSTRB mismatch: got %h expected %h",
                        m_axi_wstrb, expected_strb);

                if (m_axi_wlast !== 1'b1)
                    $fatal(1, "WLAST must be 1");

                w_hits = w_hits + 1;
            end

            // Response handshake
            if (m_axi_bvalid && m_axi_bready)
                b_hits = b_hits + 1;
        end
    end

    // ================================================================
    // One Complete AXI Write Test
    // ================================================================
    task automatic run_case(
        input string case_name,
        input int aw_delay,
        input int w_delay,
        input int b_delay,
        input logic [1:0] response,
        input logic [31:0] address,
        input logic [63:0] data,
        input logic [7:0] strobe
    );

        int aw_before;
        int w_before;
        int b_before;
        int response_wait;
        bit completed;

        begin
            $display("--------------------------------------------");
            $display("TEST: %s", case_name);

            aw_before = aw_hits;
            w_before  = w_hits;
            b_before  = b_hits;

            response_wait = -1;
            completed = 0;

            // Send request on falling edge
            @(negedge clk);

            if (wr_ready !== 1'b1)
                $fatal(1, "%s: DUT not ready", case_name);

            expected_addr = address;
            expected_data = data;
            expected_strb = strobe;
            test_active   = 1'b1;

            wr_addr  = address;
            wr_data  = data;
            wr_strb  = strobe;
            wr_valid = 1'b1;

            m_axi_awready = 1'b0;
            m_axi_wready  = 1'b0;
            m_axi_bvalid  = 1'b0;
            m_axi_bresp   = response;

            // Wait for request acceptance
            @(posedge clk);
            #1;

            if (wr_ready !== 1'b0)
                $fatal(1,
                    "%s: DUT failed to leave IDLE",
                    case_name);

            wr_valid = 1'b0;

            // Change inputs after acceptance to verify
            // that the writer captured all request fields.
            wr_addr = 32'hDEAD_0000;
            wr_data = 64'h0000_0000_0000_0000;
            wr_strb = 8'h00;

            // Simulate AXI slave responses
            for (int cycle = 0; cycle < 80; cycle++) begin

                @(negedge clk);

                m_axi_awready = (cycle >= aw_delay);
                m_axi_wready  = (cycle >= w_delay);

                // Slave responds only after both
                // address and data are accepted.
                if ((aw_hits == aw_before + 1) &&
                    (w_hits  == w_before + 1)) begin

                    response_wait = response_wait + 1;
                    m_axi_bvalid =
                        (response_wait >= b_delay);

                end
                else begin
                    m_axi_bvalid = 1'b0;
                end

                // AWVALID and address must remain
                // stable until AW handshake.
                if (aw_hits == aw_before) begin

                    if (m_axi_awvalid !== 1'b1)
                        $fatal(1,
                            "%s: AWVALID dropped early",
                            case_name);

                    if (m_axi_awaddr !== expected_addr)
                        $fatal(1,
                            "%s: AWADDR changed while waiting",
                            case_name);

                end
                else begin

                    if (m_axi_awvalid !== 1'b0)
                        $fatal(1,
                            "%s: Duplicate AWVALID",
                            case_name);
                end

                // WVALID, WDATA and WSTRB must remain
                // stable until W handshake.
                if (w_hits == w_before) begin

                    if (m_axi_wvalid !== 1'b1)
                        $fatal(1,
                            "%s: WVALID dropped early",
                            case_name);

                    if (m_axi_wdata !== expected_data)
                        $fatal(1,
                            "%s: WDATA changed while waiting",
                            case_name);

                    if (m_axi_wstrb !== expected_strb)
                        $fatal(1,
                            "%s: WSTRB changed while waiting",
                            case_name);

                end
                else begin

                    if (m_axi_wvalid !== 1'b0)
                        $fatal(1,
                            "%s: Duplicate WVALID",
                            case_name);
                end

                @(posedge clk);
                #1;

                // Check for duplicate AXI transfers
                if (aw_hits > aw_before + 1 ||
                    w_hits  > w_before + 1 ||
                    b_hits  > b_before + 1)
                    $fatal(1,
                        "%s: Duplicate AXI transfer",
                        case_name);

                // Check completion
                if (wr_done === 1'b1) begin

                    if (aw_hits != aw_before + 1 ||
                        w_hits  != w_before  + 1 ||
                        b_hits  != b_before  + 1)
                        $fatal(1,
                            "%s: Handshake count mismatch",
                            case_name);

                    if (wr_error !== (response != 2'b00))
                        $fatal(1,
                            "%s: Incorrect error result",
                            case_name);

                    completed = 1;
                    break;

                end
                else begin
                    if (wr_error !== 1'b0)
                        $fatal(1,
                            "%s: Unexpected wr_error",
                            case_name);
                end
            end

            if (!completed)
                $fatal(1,
                    "%s: Timeout waiting for wr_done",
                    case_name);

            // Check one-cycle completion pulse
            @(negedge clk);

            m_axi_awready = 1'b0;
            m_axi_wready  = 1'b0;
            m_axi_bvalid  = 1'b0;

            @(posedge clk);
            #1;

            if (wr_done !== 1'b0)
                $fatal(1,
                    "%s: wr_done pulse too long",
                    case_name);

            if (wr_error !== 1'b0)
                $fatal(1,
                    "%s: wr_error did not clear",
                    case_name);

            if (wr_ready !== 1'b1)
                $fatal(1,
                    "%s: Writer did not return to IDLE",
                    case_name);

            test_active = 1'b0;
            tests_passed++;

            $display(
                "PASS %s | AW=%0d W=%0d B=%0d | WSTRB=%h",
                case_name,
                aw_hits - aw_before,
                w_hits  - w_before,
                b_hits  - b_before,
                strobe
            );
        end

    endtask

    // ================================================================
    // Main Test Sequence
    // ================================================================
    initial begin

        rst = 1'b1;

        wr_valid = 1'b0;
        wr_addr  = '0;
        wr_data  = '0;
        wr_strb  = '0;

        m_axi_awready = 1'b0;
        m_axi_wready  = 1'b0;

        m_axi_bid    = 1'b0;
        m_axi_bresp  = 2'b00;
        m_axi_bvalid = 1'b0;

        repeat (4) @(negedge clk);
        rst = 1'b0;

        @(negedge clk);

        if (wr_ready !== 1'b1)
            $fatal(1, "Reset failed");

        $display("PASS reset / initial IDLE");

        // TEST 1: Normal full-width write
        run_case(
            "Immediate AW and W",
            0, 0, 0,
            2'b00,
            32'h80001000,
            64'h1122334455667788,
            8'hFF
        );

        // TEST 2: Address accepted first
        run_case(
            "AW before W",
            0, 4, 1,
            2'b00,
            32'h80001008,
            64'hAABBCCDDEEFF0011,
            8'hFF
        );

        // TEST 3: Data accepted first
        run_case(
            "W before AW",
            5, 0, 2,
            2'b00,
            32'h80001010,
            64'h0123456789ABCDEF,
            8'hFF
        );

        // TEST 4: Delayed handshakes and response
        run_case(
            "Independent stalls and delayed B",
            4, 6, 5,
            2'b00,
            32'h80001018,
            64'hDEADBEEFCAFEBABE,
            8'hFF
        );

        // TEST 5: Write error
        run_case(
            "SLVERR response",
            0, 0, 0,
            2'b10,
            32'h80001020,
            64'hFFFFFFFFFFFFFFFF,
            8'hFF
        );

        // TEST 6: Another full-width write
        run_case(
            "Next write after completion",
            0, 0, 0,
            2'b00,
            32'h80001028,
            64'h1234567890ABCDEF,
            8'hFF
        );

        // TEST 7: NEW partial 16-bit pixel write
        // Pixel 1 is in WDATA[31:16].
        // WSTRB=0C enables only byte lanes 2 and 3.
        run_case(
            "Partial write: Pixel 1",
            2, 4, 1,
            2'b00,
            32'h80200000,
            64'h000000000ABC0000,
            8'h0C
        );

        $display("");
        $display("============================================");
        $display("ALL AXI WRITER TESTS PASSED");
        $display("Tests passed: %0d", tests_passed);
        $display("Total AW handshakes: %0d", aw_hits);
        $display("Total W handshakes:  %0d", w_hits);
        $display("Total B handshakes:  %0d", b_hits);
        $display("============================================");

        $finish;
    end

    // Global timeout
    initial begin
        #100_000;
        $fatal(1, "GLOBAL TIMEOUT: AXI writer stalled");
    end

endmodule
