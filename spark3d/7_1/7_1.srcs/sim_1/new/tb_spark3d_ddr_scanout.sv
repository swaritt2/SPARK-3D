// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_ddr_scanout;

    // ========================================
    // CLOCKS AND RESET
    // ========================================

    logic pix_clk = 0;
    logic mig_clk = 0;

    always #20 pix_clk = ~pix_clk;
    always #3  mig_clk = ~mig_clk;

    logic pix_rst = 1;
    logic mig_rst = 1;

    // ========================================
    // DISPLAY INTERFACE
    // ========================================

    logic [9:0] draw_x = 1;
    logic [9:0] draw_y = 480;
    logic video_active = 0;

    logic [31:0] framebuffer_base = 0;

    logic [11:0] pixel_rgb;
    logic underflow;

    localparam logic [31:0] FB_A = 32'h80000000;
    localparam logic [31:0] FB_B = 32'h80040000;

    // ========================================
    // AXI READER INTERFACE
    // ========================================

    logic [31:0] rd_addr;
    logic [7:0] rd_len;
    logic rd_valid;
    logic rd_ready;

    logic [63:0] rd_data;
    logic rd_data_valid;
    logic rd_data_last;
    logic rd_error;
    logic rd_data_ready;

    // ========================================
    // DEVICE UNDER TEST
    // ========================================

    spark3d_ddr_scanout dut (
        .pix_clk(pix_clk),
        .pix_rst(pix_rst),

        .mig_clk(mig_clk),
        .mig_rst(mig_rst),

        .draw_x(draw_x),
        .draw_y(draw_y),
        .video_active(video_active),

        .framebuffer_base(framebuffer_base),

        .rd_addr(rd_addr),
        .rd_len(rd_len),
        .rd_valid(rd_valid),
        .rd_ready(rd_ready),

        .rd_data(rd_data),
        .rd_data_valid(rd_data_valid),
        .rd_data_last(rd_data_last),
        .rd_error(rd_error),
        .rd_data_ready(rd_data_ready),

        .pixel_rgb(pixel_rgb),
        .underflow(underflow)
    );

    // ========================================
    // VERIFICATION COUNTERS
    // ========================================

    int request_count = 0;
    int beat_count = 0;

    int a_write_count = 0;
    int b_write_count = 0;

    int frame_request_start = 0;

    logic [31:0] expected_base = FB_A;

    // ========================================
    // FRAMEBUFFER MEMORY MODEL
    // ========================================

    // Generate a unique test pattern based on
    // framebuffer, source row and source column.
    function automatic logic [11:0] color(
        input logic [31:0] base,
        input int y,
        input int x
    );

        int value;

        value = y * 37 + x * 11;

        if(base == FB_B)
            value = value + 2047;

        // Avoid black so missing pixels are detectable.
        return (value % 4095) + 1;

    endfunction

    // Convert a DDR3 byte address into four
    // packed RGB444 pixels.
    function automatic logic [63:0] memory_word(
        input logic [31:0] address
    );

        logic [31:0] base;

        int unsigned offset;
        int unsigned row;
        int unsigned first_x;

        if(address >= FB_B)
            base = FB_B;
        else
            base = FB_A;

        offset = address - base;

        row = offset / 640;

        first_x = (offset % 640) / 2;

        return {
            4'h0, color(base, row, first_x + 3),
            4'h0, color(base, row, first_x + 2),
            4'h0, color(base, row, first_x + 1),
            4'h0, color(base, row, first_x)
        };

    endfunction

    // ========================================
    // MOCK AXI BURST READER
    // ========================================

    logic model_active = 0;

    logic [31:0] burst_addr;
    logic [3:0] beat_index;

    int delay_count;
    int mig_cycle;

    logic pause_responses = 0;
    logic inject_error = 0;

    // Introduce request backpressure.
    assign rd_ready = !mig_rst &&
                      !model_active &&
                      ((mig_cycle % 5) != 0);

    // Data is valid only after the simulated
    // memory response delay.
    assign rd_data_valid = !mig_rst &&
                           model_active &&
                           (delay_count == 0) &&
                           !pause_responses;

    assign rd_data_last = rd_data_valid &&
                          (beat_index == 4'd15);

    assign rd_data = model_active ?
                     memory_word(
                         burst_addr + (32'd8 * beat_index)
                     ) : 64'b0;

    // Optionally inject an AXI read error.
    assign rd_error = rd_data_valid &&
                      inject_error &&
                      (beat_index == 4'd3);

    always @(posedge mig_clk) begin

        if(mig_rst) begin

            model_active <= 0;

            burst_addr <= 0;
            beat_index <= 0;

            delay_count <= 0;
            mig_cycle <= 0;

            request_count <= 0;
            beat_count <= 0;

        end
        else begin

            mig_cycle <= mig_cycle + 1;

            // Accept a new read request.
            if(rd_valid && rd_ready) begin

                if(rd_len !== 8'd15)
                    $fatal(1,
                        "FAIL: Incorrect burst length");

                // Each burst transfers 128 bytes.
                // The entire framebuffer should be
                // fetched in sequential address order.
                if(rd_addr !==
                    expected_base +
                    (32'd128 *
                    (request_count - frame_request_start)))

                    $fatal(1,
                        "FAIL: Incorrect DDR address. Request=%0d address=%h",
                        request_count, rd_addr);

                if(rd_addr[6:0] !== 7'b0)
                    $fatal(1,
                        "FAIL: Unaligned burst address");

                if(request_count -
                   frame_request_start >= 1200)

                    $fatal(1,
                        "FAIL: Request beyond framebuffer");

                burst_addr <= rd_addr;

                beat_index <= 0;

                model_active <= 1;

                request_count <= request_count + 1;

                // Variable initial memory latency.
                delay_count <= 20 + (request_count % 7);

            end

            else if(model_active) begin

                if(delay_count > 0) begin

                    delay_count <= delay_count - 1;

                end

                else if(rd_data_valid && rd_data_ready) begin

                    beat_count <= beat_count + 1;

                    if(beat_index == 4'd15) begin

                        model_active <= 0;

                    end
                    else begin

                        beat_index <= beat_index + 1'b1;

                        // Introduce occasional gaps
                        // between consecutive data beats.
                        if((beat_index % 5) == 2)
                            delay_count <= 2;

                    end
                end
            end
        end
    end

    // ========================================
    // LINE BUFFER OWNERSHIP MONITORS
    // ========================================

    always @(posedge mig_clk) begin

        if(mig_rst) begin

            a_write_count <= 0;
            b_write_count <= 0;

        end
        else begin

            if(dut.lb_a_we)
                a_write_count <= a_write_count + 1;

            if(dut.lb_b_we)
                b_write_count <= b_write_count + 1;

            // Both banks must never receive
            // the same write simultaneously.
            if(dut.lb_a_we && dut.lb_b_we)
                $fatal(1,
                    "FAIL: Both line buffers written simultaneously");

            // A bank being displayed must not be
            // overwritten by the fill controller.
            if(dut.lb_a_we && dut.lb_a_rd_en)
                $fatal(1,
                    "FAIL: Bank A overwritten during display");

            if(dut.lb_b_we && dut.lb_b_rd_en)
                $fatal(1,
                    "FAIL: Bank B overwritten during display");

            if(dut.lb_a_we || dut.lb_b_we) begin

                if(dut.lb_wr_addr >= 7'd80)
                    $fatal(1,
                        "FAIL: Invalid line buffer write address");

            end

            // Every successful accepted beat must
            // produce exactly one BRAM write.
            if((dut.lb_a_we || dut.lb_b_we) !==
               (rd_data_valid &&
                rd_data_ready &&
                !rd_error))

                $fatal(1,
                    "FAIL: Incorrect line buffer write routing");

        end
    end

    always @(posedge pix_clk) begin

        if(!pix_rst) begin

            if(dut.lb_a_rd_en && dut.lb_b_rd_en)
                $fatal(1,
                    "FAIL: Both line buffers read simultaneously");

            if(dut.lb_a_rd_en || dut.lb_b_rd_en) begin

                if(dut.lb_rd_addr >= 7'd80)
                    $fatal(1,
                        "FAIL: Invalid line buffer read address");

            end
        end
    end

    // ========================================
    // COORDINATED RESET
    // ========================================

    task automatic reset_all;

        @(negedge pix_clk);

        pix_rst = 1;

        draw_x = 1;
        draw_y = 480;

        video_active = 0;

        pause_responses = 0;
        inject_error = 0;

        @(negedge mig_clk);

        mig_rst = 1;

        // Both clocks remain running.
        repeat(20) @(negedge pix_clk);

        @(negedge mig_clk);

        mig_rst = 0;

        @(negedge pix_clk);

        pix_rst = 0;

        // Allow the XPM FIFOs to initialize.
        repeat(20) @(negedge pix_clk);

        #1;

        if(rd_valid !== 1'b0 ||
           pixel_rgb !== 12'h000 ||
           underflow !== 1'b0)

            $fatal(1,
                "FAIL: Incorrect reset behavior");

    endtask

    // ========================================
    // DRIVE AND VERIFY ONE HDMI PIXEL
    // ========================================

    task automatic pixel_step(
        input int x,
        input int y,
        input bit show_frame
    );

        logic [11:0] expected_pixel;

        @(negedge pix_clk);

        draw_x = x;
        draw_y = y;

        video_active = (x < 640) && (y < 480);

        if(video_active && show_frame)

            expected_pixel = color(
                expected_base,
                y / 2,
                x / 2
            );

        else

            expected_pixel = 12'h000;

        // The line buffer and unpacker sample
        // their inputs on this rising edge.
        @(posedge pix_clk);

        #1;

        if(pixel_rgb !== expected_pixel)
            $fatal(1,
                "FAIL: Pixel x=%0d y=%0d expected=%h actual=%h underflow=%b",
                x, y, expected_pixel,
                pixel_rgb, underflow);

    endtask

    // ========================================
    // BEGIN A NEW DISPLAY FRAME
    // ========================================

    task automatic begin_frame(
        input logic [31:0] base,
        input bit full_blanking
    );

        expected_base = base;

        frame_request_start = request_count;

        framebuffer_base = base;

        if(full_blanking) begin

            // Actual 640x480 VGA vertical blanking:
            // 45 lines, each containing 800 clocks.
            for(int y = 480; y < 525; y++) begin

                for(int x = 0; x < 800; x++)
                    pixel_step(x, y, 0);

            end

        end
        else begin

            // Shortened vertical blanking for
            // faster error and recovery testing.
            pixel_step(0, 480, 0);

            repeat(300)
                pixel_step(1, 480, 0);

        end

    endtask

    // ========================================
    // DISPLAY ONE COMPLETE HDMI ROW
    // ========================================

    task automatic scan_line(
        input int y
    );

        // 640 active pixels + 160 blanking clocks.
        for(int x = 0; x < 800; x++)
            pixel_step(x, y, 1);

    endtask

    // ========================================
    // TEST SEQUENCE
    // ========================================

    initial begin

        reset_all();

        // ====================================
        // TEST 1: Complete 640x480 frame
        // ====================================

        $display("Starting full-frame scanout test");

        begin_frame(FB_A, 1);

        // Both initial rows should be prefetched.
        if(request_count != 10)
            $fatal(1,
                "FAIL: Initial two rows not prefetched");

        for(int y = 0; y < 480; y++) begin

            scan_line(y);

            if(underflow !== 1'b0)
                $fatal(1,
                    "FAIL: Unexpected underflow at row %0d",
                    y);

            if((y % 80) == 79)
                $display(
                    "Verified HDMI rows 0-%0d", y);

        end

        // 240 source rows x 5 bursts.
        if(request_count != 1200)
            $fatal(1,
                "FAIL: Expected 1200 burst requests, got %0d",
                request_count);

        // 240 source rows x 80 words.
        if(beat_count != 19200)
            $fatal(1,
                "FAIL: Expected 19200 data beats, got %0d",
                beat_count);

        // Each bank stores 120 source rows.
        if(a_write_count != 9600 ||
           b_write_count != 9600)

            $fatal(1,
                "FAIL: Incorrect bank write counts");

        $display(
            "PASS 1: All 307200 visible pixels verified");

        $display(
            "PASS 2: 1200 bursts and 19200 data beats");

        $display(
            "PASS 3: Ping-pong bank ownership");

        // ====================================
        // TEST 2: Second framebuffer address
        // ====================================

        begin_frame(FB_B, 0);

        if(request_count -
           frame_request_start != 10)

            $fatal(1,
                "FAIL: Second framebuffer prefetch");

        // Two complete source rows,
        // each displayed twice.
        scan_line(0);
        scan_line(1);
        scan_line(2);
        scan_line(3);

        if(underflow !== 1'b0)
            $fatal(1,
                "FAIL: Second framebuffer underflow");

        $display(
            "PASS 4: Second framebuffer address and pixel data");

        // ====================================
        // TEST 3: Force display underflow
        // ====================================

        reset_all();

        // Prevent the first request from returning.
        @(negedge mig_clk);
        pause_responses = 1;

        begin_frame(FB_A, 0);

        if(request_count != 1 ||
           model_active !== 1'b1)

            $fatal(1,
                "FAIL: Underflow test did not start read");

        // Display deadline arrives before
        // the first row has finished loading.
        pixel_step(0, 0, 0);

        if(underflow !== 1'b1)
            $fatal(1,
                "FAIL: Underflow not detected");

        pixel_step(1, 0, 0);

        // Allow the outstanding line fetch
        // to finish and be discarded.
        @(negedge mig_clk);
        pause_responses = 0;

        repeat(400)
            pixel_step(640, 0, 0);

        if(request_count != 5 ||
           beat_count != 80)

            $fatal(1,
                "FAIL: Outstanding line not drained");

        if(model_active !== 1'b0 ||
           dut.fill_rsp_ready !== 1'b0)

            $fatal(1,
                "FAIL: Outstanding transaction remains");

        $display(
            "PASS 5: Underflow protection and late-response draining");

        // The next frame should recover.
        begin_frame(FB_B, 0);

        scan_line(0);
        scan_line(1);

        // Underflow is intentionally sticky.
        if(underflow !== 1'b1)
            $fatal(1,
                "FAIL: Sticky underflow flag cleared");

        $display(
            "PASS 6: Successful display recovery after underflow");

        // ====================================
        // TEST 4: AXI response error
        // ====================================

        reset_all();
        @(negedge mig_clk);
        inject_error = 1;

        begin_frame(FB_A, 0);

        // Fetcher must drain the failed burst
        // but must not request another burst.
        if(request_count != 1 ||
           beat_count != 16)

            $fatal(1,
                "FAIL: Incorrect failed-burst handling");

        // One erroneous data beat must not
        // be written into the line buffer.
        if(a_write_count != 15 ||
           b_write_count != 0)

            $fatal(1,
                "FAIL: Erroneous data written to BRAM");

        // Failed row must not be displayed.
        pixel_step(0, 0, 0);
        pixel_step(1, 0, 0);

        $display(
            "PASS 7: AXI read error and corrupted-row rejection");

        // Verify recovery on the next frame.
        @(negedge mig_clk);
        inject_error = 0;

        begin_frame(FB_B, 0);

        scan_line(0);
        scan_line(1);

        $display(
            "PASS 8: Recovery after AXI read error");

        $display(
            "ALL DDR SCANOUT INTEGRATION TESTS PASSED");

        $finish;

    end

    // ========================================
    // SIMULATION WATCHDOG
    // ========================================

    initial begin

        // 50 ms of simulated time.
        #50000000;

        $fatal(1, "FAIL: Simulation timeout");

    end

endmodule