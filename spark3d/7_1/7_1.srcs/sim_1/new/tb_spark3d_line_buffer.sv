// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_line_buffer;

    logic wr_clk = 0;
    logic rd_clk = 0;

    // MIG clock: 166.67 MHz
    always #3 wr_clk = ~wr_clk;

    // HDMI pixel clock: 25 MHz
    always #20 rd_clk = ~rd_clk;

    logic wr_en = 0;
    logic [6:0] wr_addr = 0;
    logic [63:0] wr_data = 0;

    logic [6:0] rd_addr = 79;
    logic [63:0] rd_data;

    spark3d_line_buffer dut (
        .wr_clk(wr_clk),
        .rd_clk(rd_clk),
        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data),
        .rd_addr(rd_addr),
        .rd_data(rd_data)
    );

    // Generate four distinguishable pixels per word.
    function automatic logic [63:0] pattern(input int i);
        return 64'h0123_0456_0789_0ABC
             + (64'h0001_0001_0001_0001 * i);
    endfunction

    task automatic write_word(
        input logic [6:0] addr,
        input logic [63:0] data,
        input logic enable
    );
        @(negedge wr_clk);

        wr_addr = addr;
        wr_data = data;
        wr_en = enable;

        @(posedge wr_clk);
        #1;

        @(negedge wr_clk);
        wr_en = 0;
    endtask

    task automatic check_read(
        input logic [6:0] addr,
        input logic [63:0] expected
    );
        logic [63:0] previous_data;

        @(negedge rd_clk);

        previous_data = rd_data;
        rd_addr = addr;

        #1;

        // Output must not change before the read clock edge.
        if (rd_data !== previous_data)
            $fatal(1, "FAIL: Read is not synchronous");

        @(posedge rd_clk);
        #1;

        if (rd_data !== expected)
            $fatal(1,
                "FAIL: Address %0d expected %h, received %h",
                addr, expected, rd_data);
    endtask

    initial begin

        // TEST 1: Fill all 80 memory locations.
        // Keep the read address away from the write address.

        for (int i = 0; i < 79; i++)
            write_word(i, pattern(i), 1'b1);

        @(negedge rd_clk);
        rd_addr = 0;

        @(posedge rd_clk);
        #1;

        write_word(79, pattern(79), 1'b1);

        // Verify every stored word.
        for (int i = 0; i < 80; i++)
            check_read(i, pattern(i));

        $display("PASS 1: All 80 words stored correctly");

        // TEST 2: Write enable protection.

        write_word(0, 64'hDEAD_BEEF_DEAD_BEEF, 1'b0);

        check_read(0, pattern(0));

        $display("PASS 2: Write enable protection");

        // TEST 3: Overwrite a single memory location.

        write_word(37, 64'h0F00_00F0_000F_0FFF, 1'b1);

        check_read(36, pattern(36));
        check_read(37, 64'h0F00_00F0_000F_0FFF);
        check_read(38, pattern(38));

        $display("PASS 3: Overwrite and adjacent word integrity");

        // All reads also checked synchronous latency.

        $display("PASS 4: Synchronous read latency");
        $display("ALL LINE BUFFER TESTS PASSED");

        $finish;
    end

    initial begin
        #10000;
        $fatal(1, "Simulation timeout");
    end

endmodule