
`timescale 1ns / 1ps

// ============================================================================
// SPARK-3D / ECE 385 - Pixel-to-DDR Adapter Testbench
// AI-GENERATED TESTBENCH (ChatGPT, December 2026)
//
// Self-checking testbench for the combinational pixel-to-DDR adapter.
// Each RGB444 pixel is stored in 16 bits.
// Four pixels share one 64-bit DDR3 word.
// ============================================================================

module tb_spark3d_pixel_to_ddr;

    logic        fb_we;
    logic [16:0] fb_addr;
    logic [11:0] fb_wdata;
    logic [31:0] fb_base_addr;
    logic        fb_ready;

    logic        fifo_in_valid;
    logic [31:0] fifo_in_addr;
    logic [63:0] fifo_in_data;
    logic [7:0]  fifo_in_strb;
    logic        fifo_in_ready;

    integer checks = 0;
    integer groups_passed = 0;

    spark3d_pixel_to_ddr dut (
        .fb_we         (fb_we),
        .fb_addr       (fb_addr),
        .fb_wdata      (fb_wdata),
        .fb_base_addr  (fb_base_addr),
        .fb_ready      (fb_ready),
        .fifo_in_valid (fifo_in_valid),
        .fifo_in_addr  (fifo_in_addr),
        .fifo_in_data  (fifo_in_data),
        .fifo_in_strb  (fifo_in_strb),
        .fifo_in_ready (fifo_in_ready)
    );

    // Compute expected outputs independently of the DUT.
    task automatic check_now(input string test_name);
        logic [31:0] expected_addr;
        logic [63:0] expected_data;
        logic [7:0]  expected_strb;
        integer slot;

        begin
            slot = fb_addr % 4;

            expected_addr =
                fb_base_addr + ((fb_addr / 4) * 8);

            expected_data =
                ({52'b0, fb_wdata} << (16 * slot));

            expected_strb =
                (8'h03 << (2 * slot));

            if (fifo_in_addr !== expected_addr)
                $fatal(1,
                    "%s: ADDR pixel=%0d got=%h expected=%h",
                    test_name, fb_addr,
                    fifo_in_addr, expected_addr);

            if (fifo_in_data !== expected_data)
                $fatal(1,
                    "%s: DATA pixel=%0d got=%h expected=%h",
                    test_name, fb_addr,
                    fifo_in_data, expected_data);

            if (fifo_in_strb !== expected_strb)
                $fatal(1,
                    "%s: STRB pixel=%0d got=%h expected=%h",
                    test_name, fb_addr,
                    fifo_in_strb, expected_strb);

            if (fifo_in_valid !== fb_we)
                $fatal(1,
                    "%s: VALID got=%b expected=%b",
                    test_name, fifo_in_valid, fb_we);

            if (fb_ready !== fifo_in_ready)
                $fatal(1,
                    "%s: READY got=%b expected=%b",
                    test_name, fb_ready, fifo_in_ready);

            if (fifo_in_addr[2:0] !== 3'b000)
                $fatal(1,
                    "%s: Address not 8-byte aligned: %h",
                    test_name, fifo_in_addr);

            checks = checks + 1;
        end
    endtask

    // Drive one request and check all outputs.
    task automatic drive_and_check(
        input string       test_name,
        input logic [16:0] pixel_index,
        input logic [11:0] pixel_color,
        input logic [31:0] frame_base,
        input logic        valid,
        input logic        ready
    );
        begin
            fb_addr       = pixel_index;
            fb_wdata      = pixel_color;
            fb_base_addr  = frame_base;
            fb_we         = valid;
            fifo_in_ready = ready;

            #2;
            check_now(test_name);
        end
    endtask

    initial begin

        fb_we         = 1'b0;
        fb_addr       = '0;
        fb_wdata      = '0;
        fb_base_addr  = 32'h8030_0000;
        fifo_in_ready = 1'b0;

        #2;

        // ============================================================
        // TEST 1: All four pixel slots
        // ============================================================

        drive_and_check(
            "slot 0", 17'd0, 12'h123,
            32'h8030_0000, 1, 1
        );

        drive_and_check(
            "slot 1", 17'd1, 12'hABC,
            32'h8030_0000, 1, 1
        );

        drive_and_check(
            "slot 2", 17'd2, 12'h5E7,
            32'h8030_0000, 1, 1
        );

        drive_and_check(
            "slot 3", 17'd3, 12'hF01,
            32'h8030_0000, 1, 1
        );

        groups_passed++;
        $display("PASS 1: All four pixel slots");

        // ============================================================
        // TEST 2: Word and row boundaries
        // ============================================================

        drive_and_check(
            "last slot in word", 17'd3, 12'h111,
            32'h8030_0000, 1, 1
        );

        drive_and_check(
            "first slot next word", 17'd4, 12'h222,
            32'h8030_0000, 1, 1
        );

        drive_and_check(
            "last pixel row 0", 17'd319, 12'hEEE,
            32'h8030_0000, 1, 1
        );

        drive_and_check(
            "first pixel row 1", 17'd320, 12'hDDD,
            32'h8030_0000, 1, 1
        );

        groups_passed++;
        $display("PASS 2: Word and row boundaries");

        // ============================================================
        // TEST 3: Framebuffer boundaries
        // 320 x 240 = 76800 pixels
        // ============================================================

        drive_and_check(
            "frame first", 17'd0, 12'h000,
            32'h8030_0000, 1, 1
        );

        drive_and_check(
            "frame last", 17'd76799, 12'hABC,
            32'h8030_0000, 1, 1
        );

        if (fifo_in_addr !== 32'h8032_57F8 ||
            fifo_in_strb !== 8'hC0 ||
            fifo_in_data !== 64'h0ABC_0000_0000_0000)
            $fatal(1, "Last framebuffer pixel mapping incorrect");

        groups_passed++;
        $display("PASS 3: Framebuffer boundaries");

        // ============================================================
        // TEST 4: Framebuffer A/B switching
        // ============================================================

        drive_and_check(
            "frame A", 17'd12345, 12'hA55,
            32'h8020_0000, 1, 1
        );

        drive_and_check(
            "frame B", 17'd12345, 12'hA55,
            32'h8030_0000, 1, 1
        );

        groups_passed++;
        $display("PASS 4: Framebuffer base switching");

        // ============================================================
        // TEST 5: VALID/READY behavior
        // ============================================================

        drive_and_check(
            "idle not ready", 17'd25, 12'h987,
            32'h8030_0000, 0, 0
        );

        drive_and_check(
            "idle ready", 17'd25, 12'h987,
            32'h8030_0000, 0, 1
        );

        drive_and_check(
            "valid stalled", 17'd25, 12'h987,
            32'h8030_0000, 1, 0
        );

        drive_and_check(
            "valid accepted", 17'd25, 12'h987,
            32'h8030_0000, 1, 1
        );

        groups_passed++;
        $display("PASS 5: VALID/READY propagation");

        // ============================================================
        // TEST 6: FIFO backpressure
        // Producer holds its request while not ready.
        // ============================================================

        drive_and_check(
            "stall start", 17'd4567, 12'hC4D,
            32'h8030_0000, 1, 0
        );

        repeat (8) begin
            #3;
            check_now("held while FIFO not ready");
        end

        fifo_in_ready = 1'b1;
        #2;
        check_now("FIFO ready after stall");

        fb_we = 1'b0;
        #2;
        check_now("producer deasserts valid");

        groups_passed++;
        $display("PASS 6: Backpressure stability");

        // ============================================================
        // TEST 7: Randomized pixel mapping
        // ============================================================

        for (int i = 0; i < 200; i++) begin
            drive_and_check(
                "randomized mapping",
                $urandom_range(0, 76799),
                $urandom_range(0, 4095),
                (i % 2 == 0)
                    ? 32'h8020_0000
                    : 32'h8030_0000,
                (i % 3 != 0),
                (i % 5 != 0)
            );
        end

        groups_passed++;
        $display("PASS 7: 200 randomized combinations");

        $display("");
        $display("============================================");
        $display("ALL PIXEL-TO-DDR ADAPTER TESTS PASSED");
        $display("Test groups passed: %0d", groups_passed);
        $display("Individual checks: %0d", checks);
        $display("============================================");

        $finish;
    end

    initial begin
        #100_000;
        $fatal(1, "GLOBAL TIMEOUT");
    end

endmodule
