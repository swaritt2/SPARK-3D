`timescale 1ns / 1ps

//AI generated
module tb_spark3d_axi_reader;
    logic clk = 1'b0;
    always #5 clk = ~clk; // 100 MHz test clock; actual MIG frequency is not required here

    logic rst = 1'b1;
    logic [31:0] rd_addr = '0;
    logic rd_valid = 1'b0, rd_data_ready = 1'b0;
    logic [63:0] rd_data;
    logic rd_data_valid, rd_error, rd_ready;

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
        .clk(clk), .rst(rst),
        .rd_addr(rd_addr), .rd_valid(rd_valid), .rd_ready(rd_ready),
        .rd_data(rd_data), .rd_data_valid(rd_data_valid),
        .rd_data_ready(rd_data_ready), .rd_error(rd_error),
        .m_axi_araddr(m_axi_araddr), .m_axi_arlen(m_axi_arlen),
        .m_axi_arsize(m_axi_arsize), .m_axi_arburst(m_axi_arburst),
        .m_axi_arvalid(m_axi_arvalid), .m_axi_arready(m_axi_arready),
        .m_axi_rdata(m_axi_rdata), .m_axi_rresp(m_axi_rresp),
        .m_axi_rlast(m_axi_rlast), .m_axi_rvalid(m_axi_rvalid),
        .m_axi_rready(m_axi_rready)
    );

    // Treat X and Z as failures too, rather than silently passing them.
    task automatic check(input logic condition, input string message);
        if (condition !== 1'b1)
            $fatal(1, "FAIL at %0t: %s", $time, message);
    endtask

    // Sample after nonblocking assignments and combinational logic settle.
    task automatic tick;
        @(posedge clk);
        #1;
    endtask

    task automatic check_idle;
        check(rd_ready && !m_axi_arvalid && !m_axi_rready &&
              !rd_data_valid && !rd_error, "Reader should be idle");
    endtask

    // Submit an address through the consumer interface, then change the
    // external address to prove that the reader actually latched it.
    task automatic submit_request(input logic [31:0] addr);
        @(negedge clk);
        check_idle();
        rd_addr = addr;
        rd_valid = 1'b1;
        tick(); // request handshake
        check(m_axi_arvalid && !rd_ready, "Request was not captured");
        check(m_axi_araddr == addr, "Wrong captured address");
        @(negedge clk);
        rd_valid = 1'b0;
        rd_addr = addr + 32'd8;
    endtask

    // Model the slave delaying ARREADY for an adjustable number of cycles.
    task automatic accept_address(input logic [31:0] addr,
                                  input int stall_cycles);
        repeat (stall_cycles) begin
            tick();
            check(m_axi_arvalid && !rd_ready, "Lost ARVALID during stall");
            check(m_axi_araddr == addr, "ARADDR changed under backpressure");
            check(!rd_data_valid && !m_axi_rready,
                  "Read channel active before address acceptance");
        end
        @(negedge clk);
        m_axi_arready = 1'b1;
        #1;
        check(m_axi_arvalid && m_axi_araddr == addr, "Bad AR handshake");
        check(m_axi_arlen == 8'd0 && m_axi_arsize == 3'd3 &&
              m_axi_arburst == 2'b01, "Incorrect single-beat configuration");
        tick(); // address handshake
        check(!m_axi_arvalid && !rd_ready, "Did not enter WAIT_DATA");
        @(negedge clk);
        m_axi_arready = 1'b0;
        rd_data_ready = 1'b1;
        #1;
        check(m_axi_rready && !rd_data_valid && !rd_error,
              "Incorrect behavior while waiting for RVALID");
    endtask

    // Model a legal single-beat AXI response. Hold data and response
    // stable until RREADY is asserted and the beat is accepted.
    task automatic return_data(input logic [63:0] data,
                               input logic [1:0] resp,
                               input int stall_cycles);
        logic expected_error;
        expected_error = resp[1]; // SLVERR or DECERR
        @(negedge clk);
        m_axi_rdata = data;
        m_axi_rresp = resp;
        m_axi_rvalid = 1'b1;
        m_axi_rlast = 1'b1;
        rd_data_ready = (stall_cycles == 0);
        #1;
        for (int i = 0; i < stall_cycles; i++) begin
            check(rd_data_valid && rd_data == data, "Data not forwarded");
            check(rd_error == expected_error, "Incorrect error status");
            check(!m_axi_rready && !rd_ready, "Accepted data while stalled");
            tick();
            check(!rd_ready && rd_data_valid && rd_data == data,
                  "Reader left WAIT_DATA prematurely");
            @(negedge clk);
        end
        rd_data_ready = 1'b1;
        #1;
        check(m_axi_rready && rd_data_valid && rd_data == data,
              "Response handshake or data incorrect");
        check(rd_error == expected_error, "Wrong response error flag");
        tick(); // final response handshake
        check_idle();
        @(negedge clk);
        m_axi_rvalid = 1'b0;
        m_axi_rlast = 1'b0;
        m_axi_rresp = 2'b00;
        rd_data_ready = 1'b0;
    endtask

    initial begin
        // Reset and normal single-beat transaction.
        repeat (3) tick();
        check(!rd_ready && !rd_data_valid && !m_axi_arvalid &&
              !m_axi_rready && !rd_error, "Handshake outputs active during reset");
        @(negedge clk);
        rst = 1'b0;
        tick();
        check_idle();
        submit_request(32'h8000_0000);
        accept_address(32'h8000_0000, 0);
        return_data(64'h0024_0024_0024_0024, 2'b00, 0);
        $display("PASS 1: Normal read");

        // Address backpressure, then delayed data arrival.
        submit_request(32'h8000_0008);
        accept_address(32'h8000_0008, 4);
        repeat (5) begin
            tick();
            check(m_axi_rready && !rd_data_valid && !rd_ready && !rd_error,
                  "Reader did not wait for delayed response");
        end
        return_data(64'h0123_0456_0789_0ABC, 2'b00, 0);
        $display("PASS 2: Address stall and delayed response");

        // Downstream consumer cannot accept a valid response immediately.
        submit_request(32'h8000_0010);
        accept_address(32'h8000_0010, 0);
        return_data(64'h1122_3344_5566_7788, 2'b00, 5);
        $display("PASS 3: Consumer backpressure");

        // Test both AXI error encodings, including one stalled error.
        submit_request(32'h8000_0018);
        accept_address(32'h8000_0018, 0);
        return_data(64'hDEAD_BEEF_0000_0000, 2'b10, 2);
        submit_request(32'h8000_0020);
        accept_address(32'h8000_0020, 0);
        return_data(64'h0000_0000_0000_0000, 2'b11, 0);
        $display("PASS 4: SLVERR and DECERR");

        // Reset while a response is pending. In hardware the reader and
        // slave/interconnect must be reset together to abandon a transaction.
        submit_request(32'h8000_0028);
        accept_address(32'h8000_0028, 0);
        @(negedge clk);
        rd_data_ready = 1'b0;
        m_axi_rvalid = 1'b1;
        m_axi_rlast = 1'b1;
        m_axi_rdata = 64'hCAFE_BABE_1234_5678;
        #1;
        check(rd_data_valid && !m_axi_rready, "Reset test setup failed");
        tick();
        @(negedge clk);
        rst = 1'b1;
        #1;
        check(!rd_ready && !m_axi_arvalid && !m_axi_rready &&
              !rd_data_valid && !rd_error, "Reset did not gate handshakes");
        // Simultaneously reset the mock slave.
        m_axi_rvalid = 1'b0;
        m_axi_rlast = 1'b0;
        m_axi_arready = 1'b0;
        repeat (3) tick();
        @(negedge clk);
        rst = 1'b0;
        tick();
        check_idle();
        submit_request(32'h8000_0030);
        accept_address(32'h8000_0030, 1);
        return_data(64'hA5A5_5A5A_DEAD_BEEF, 2'b00, 1);
        $display("PASS 5: Coordinated reset and recovery");

        $display("ALL AXI READER TESTS PASSED");
        $finish;
    end

    // Avoid a simulation that runs forever if the testbench gets stuck.
    initial begin
        #10000;
        $fatal(1, "Simulation timeout");
    end
endmodule
