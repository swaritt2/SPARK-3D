// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_pixel_to_ddr_marker;

    logic fb_we, fifo_in_ready;
    logic [16:0] fb_addr;
    logic [11:0] fb_wdata;
    logic [31:0] fb_base_addr;

    logic frame_marker_valid;
    wire frame_marker_ready;

    wire fb_ready, fifo_in_valid;
    wire [31:0] fifo_in_addr;
    wire [63:0] fifo_in_data;
    wire [7:0] fifo_in_strb;

    spark3d_pixel_to_ddr dut (.*);

    task automatic check(
        input logic condition,
        input string message
    );
        if (condition !== 1'b1)
            $fatal(1, "FAIL: %s", message);
    endtask

    initial begin

        fb_we = 0;
        fifo_in_ready = 1;
        fb_addr = 0;
        fb_wdata = 12'hABC;
        fb_base_addr = 32'h80000000;
        frame_marker_valid = 0;

        #10;

        check(!fifo_in_valid, "Unexpected valid in idle");

        $display("PASS TEST 1: Idle");

        // Test all four pixel lanes
        fb_we = 1;

        for (int i = 0; i < 4; i++) begin

            fb_addr = i;

            #10;

            check(fifo_in_valid, "Pixel valid missing");
            check(fb_ready, "Pixel ready missing");

            check(
                fifo_in_addr == 32'h80000000,
                "Incorrect aligned address"
            );

            check(
                fifo_in_strb == (8'h03 << (2*i)),
                "Incorrect byte strobe"
            );

            check(
                fifo_in_data == (64'h0ABC << (16*i)),
                "Incorrect pixel data"
            );

        end

        $display("PASS TEST 2: All four pixel lanes");

        // Second framebuffer, final pixel
        fb_base_addr = 32'h80040000;
        fb_addr = 17'd76799;

        #10;

        check(
            fifo_in_addr == 32'h800657F8,
            "Incorrect second framebuffer address"
        );

        check(
            fifo_in_strb == 8'hC0,
            "Incorrect final pixel strobe"
        );

        $display("PASS TEST 3: Second framebuffer address");

        // Marker arrives while final pixel is stalled
        frame_marker_valid = 1;
        fifo_in_ready = 0;

        #10;

        check(fifo_in_valid, "Final pixel valid lost");
        check(!fb_ready, "Pixel accepted during stall");
        check(!frame_marker_ready, "Marker accepted early");
        check(fifo_in_strb == 8'hC0, "Pixel overwritten");

        // FIFO becomes ready
        fifo_in_ready = 1;

        #10;

        check(fb_ready, "Final pixel not accepted");
        check(!frame_marker_ready, "Marker bypassed pixel");
        check(fifo_in_strb == 8'hC0, "Incorrect pixel strobe");

        $display("PASS TEST 4: Pixel priority");

        // Final pixel has been accepted
        fb_we = 0;
        fifo_in_ready = 0;

        // Hold marker under backpressure
        repeat (10) begin

            #10;

            check(fifo_in_valid, "Stalled marker lost");
            check(!frame_marker_ready, "Marker ready during stall");
            check(fifo_in_addr == 0, "Incorrect marker address");
            check(fifo_in_data == 0, "Incorrect marker data");
            check(fifo_in_strb == 0, "Incorrect marker strobe");

        end

        $display("PASS TEST 5: Marker backpressure");

        // Accept marker
        fifo_in_ready = 1;

        #10;

        check(frame_marker_ready, "Marker not ready");
        check(fifo_in_valid, "Marker valid missing");
        check(fifo_in_strb == 0, "Incorrect marker");

        // Producer removes marker after acceptance
        frame_marker_valid = 0;

        #10;

        check(!fifo_in_valid, "Unexpected duplicate marker");

        $display("PASS TEST 6: Marker acceptance");

        $display("----------------------------------------");
        $display("ALL PIXEL ADAPTER MARKER TESTS PASSED");
        $display("----------------------------------------");

        $finish;

    end

endmodule