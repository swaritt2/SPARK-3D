// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_pixel_unpacker;

    logic clk = 0;
    logic wr_clk = 0;

    always #20 clk = ~clk;
    always #3 wr_clk = ~wr_clk;

    logic rst = 1;

    logic [9:0] draw_x = 0;
    logic display_bank = 0;
    logic display_valid = 0;

    logic [6:0] lb_rd_addr;
    logic lb_a_rd_en;
    logic lb_b_rd_en;

    logic [63:0] lb_a_rd_data;
    logic [63:0] lb_b_rd_data;

    logic [11:0] pixel_rgb;

    logic wr_en = 0;
    logic [6:0] wr_addr = 0;

    logic [63:0] wr_data_a = 0;
    logic [63:0] wr_data_b = 0;

    spark3d_pixel_unpacker dut (
        .clk(clk),
        .rst(rst),

        .draw_x(draw_x),
        .display_bank(display_bank),
        .display_valid(display_valid),

        .lb_rd_addr(lb_rd_addr),
        .lb_a_rd_en(lb_a_rd_en),
        .lb_b_rd_en(lb_b_rd_en),

        .lb_a_rd_data(lb_a_rd_data),
        .lb_b_rd_data(lb_b_rd_data),

        .pixel_rgb(pixel_rgb)
    );

    spark3d_line_buffer bank_a (
        .wr_clk(wr_clk),
        .rd_clk(clk),

        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data_a),

        .rd_en(lb_a_rd_en),
        .rd_addr(lb_rd_addr),
        .rd_data(lb_a_rd_data)
    );

    spark3d_line_buffer bank_b (
        .wr_clk(wr_clk),
        .rd_clk(clk),

        .wr_en(wr_en),
        .wr_addr(wr_addr),
        .wr_data(wr_data_b),

        .rd_en(lb_b_rd_en),
        .rd_addr(lb_rd_addr),
        .rd_data(lb_b_rd_data)
    );

    // Distinguishable pixel values for each bank.
    function automatic logic [11:0] color(
        input bit bank,
        input int index
    );

        if(bank)
            return 12'h800 + index;
        else
            return 12'h100 + index;

    endfunction

    // Pack four pixels into one DDR3 word.
    function automatic logic [63:0] make_word(
        input bit bank,
        input int word_index
    );

        return {
            4'h0, color(bank, word_index*4 + 3),
            4'h0, color(bank, word_index*4 + 2),
            4'h0, color(bank, word_index*4 + 1),
            4'h0, color(bank, word_index*4)
        };

    endfunction

    // Apply an HDMI coordinate and verify the
    // resulting pixel after the BRAM read edge.
    task automatic check_pixel(
        input logic [9:0] x,
        input bit bank,
        input bit valid
    );

        logic expected_valid;
        logic [6:0] expected_addr;
        logic [11:0] expected_pixel;

        expected_valid = valid && (x < 640);

        expected_addr = expected_valid ?
                        (x >> 3) : 7'd0;

        expected_pixel = expected_valid ?
                         color(bank, x / 2) :
                         12'h000;

        @(negedge clk);

        draw_x = x;
        display_bank = bank;
        display_valid = valid;

        #1;

        // Verify address generation.
        if(lb_rd_addr !== expected_addr)
            $fatal(1,
                "FAIL: Incorrect word address at x=%0d",
                x);

        // Verify read-enable routing.
        if(lb_a_rd_en !== (expected_valid && !bank))
            $fatal(1, "FAIL: Incorrect bank A read enable");

        if(lb_b_rd_en !== (expected_valid && bank))
            $fatal(1, "FAIL: Incorrect bank B read enable");

        @(posedge clk);

        #1;

        // Check actual RGB output after BRAM access.
        if(pixel_rgb !== expected_pixel)
            $fatal(1,
                "FAIL: x=%0d bank=%0d expected=%h got=%h",
                x, bank, expected_pixel, pixel_rgb);

    endtask

    initial begin

        repeat(5) @(negedge clk);

        // Populate both line buffers while
        // the display read ports are disabled.
        for(int i = 0; i < 80; i++) begin

            @(negedge wr_clk);

            wr_en = 1;
            wr_addr = i[6:0];

            wr_data_a = make_word(0, i);
            wr_data_b = make_word(1, i);

        end

        @(negedge wr_clk);

        wr_en = 0;

        @(negedge clk);

        rst = 0;

        // TEST 1: Every HDMI pixel from bank A.
        for(int x = 0; x < 640; x++)
            check_pixel(x[9:0], 0, 1);

        $display("PASS 1: All 640 output pixels from bank A");

        // TEST 2: Every HDMI pixel from bank B.
        for(int x = 0; x < 640; x++)
            check_pixel(x[9:0], 1, 1);

        $display("PASS 2: All 640 output pixels from bank B");

        // TEST 3: Word and bank transitions.
        check_pixel(10'd6, 0, 1);
        check_pixel(10'd7, 0, 1);
        check_pixel(10'd8, 1, 1);
        check_pixel(10'd9, 0, 1);
        check_pixel(10'd10, 1, 1);

        $display("PASS 3: Bank switching and pipeline alignment");

        // TEST 4: Invalid display data.
        check_pixel(10'd100, 0, 0);
        check_pixel(10'd200, 1, 0);

        $display("PASS 4: Invalid display outputs black");

        // TEST 5: Horizontal blanking.
        // Even an incorrectly asserted display_valid
        // must not cause an out-of-range BRAM address.
        for(int x = 640; x < 800; x++)
            check_pixel(x[9:0], 0, 1);

        $display("PASS 5: Blanking and address protection");

        // TEST 6: Reset protection and recovery.
        check_pixel(10'd639, 1, 1);

        @(negedge clk);

        rst = 1;

        #1;

        if(lb_a_rd_en !== 1'b0 ||
           lb_b_rd_en !== 1'b0 ||
           pixel_rgb !== 12'h000)
            $fatal(1, "FAIL: Reset protection");

        repeat(3) @(negedge clk);

        rst = 0;

        check_pixel(10'd0, 0, 1);

        $display("PASS 6: Reset and recovery");

        $display("ALL PIXEL UNPACKER TESTS PASSED");

        $finish;

    end

    initial begin
        #200000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule