// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_frame_swap;

    localparam logic [31:0] FB_A = 32'h80000000;
    localparam logic [31:0] FB_B = 32'h80040000;

    // Three independent clock domains
    logic gpu_clk = 0;
    logic mig_clk = 0;
    logic pix_clk = 0;

    always #5  gpu_clk = ~gpu_clk;
    always #3  mig_clk = ~mig_clk;
    always #20 pix_clk = ~pix_clk;

    logic gpu_rst;
    logic mig_rst;
    logic pix_rst;

    logic frame_commit;
    logic frame_commit_error;
    logic swap_safe;

    wire [31:0] render_base;
    wire [31:0] scanout_base;

    wire swap_ready;
    wire swap_done;
    wire swap_error;
    wire scanout_enable;

    integer swap_count;

    spark3d_frame_swap dut (.*);


    // Count acknowledgement pulses
    always @(posedge gpu_clk) begin

        if (gpu_rst)
            swap_count <= 0;
        else if (swap_done)
            swap_count <= swap_count + 1;

    end


    task automatic check(
        input logic condition,
        input string message
    );

        if (condition !== 1'b1)
            $fatal(1, "FAIL: %s", message);

    endtask


    // Emulate the AXI writer consuming a marker
    task automatic send_commit(input logic err);

        @(negedge mig_clk);

        frame_commit       = 1;
        frame_commit_error = err;

        @(negedge mig_clk);

        frame_commit       = 0;
        frame_commit_error = 0;

    endtask


    // Allow the request to cross into pixel domain
    task automatic wait_cdc;

        repeat (8) @(posedge pix_clk);
        #1;

    endtask


    // Emulate a safe vertical blank boundary
    task automatic safe_boundary(
        input logic [31:0] expected_base,
        input logic expected_enable
    );

        @(negedge pix_clk);

        swap_safe = 1;

        #1;

        // Address must already be correct before
        // the scanout controller captures it.

        check(
            scanout_base == expected_base,
            "Incorrect framebuffer at swap boundary"
        );

        check(
            scanout_enable == expected_enable,
            "Incorrect scanout enable"
        );

        @(posedge pix_clk);
        #1;

        check(
            scanout_base == expected_base,
            "Incorrect framebuffer after swap"
        );

        @(negedge pix_clk);

        swap_safe = 0;

    endtask


    initial begin

        gpu_rst = 1;
        mig_rst = 1;
        pix_rst = 1;

        frame_commit = 0;
        frame_commit_error = 0;
        swap_safe = 0;

        wait_cdc();

        // =========================================
        // TEST 1: Coordinated startup
        // =========================================

        @(negedge gpu_clk);
        gpu_rst = 0;

        @(negedge mig_clk);
        mig_rst = 0;

        wait_cdc();

        check(!swap_ready, "GPU ready before pixel domain");

        @(negedge pix_clk);
        pix_rst = 0;

        wait (swap_ready === 1'b1);

        #1;

        check(render_base == FB_B, "Incorrect initial back buffer");
        check(scanout_base == FB_A, "Incorrect initial front buffer");
        check(!scanout_enable, "Uninitialized framebuffer displayed");
        check(!swap_error, "Unexpected startup error");

        safe_boundary(FB_A, 1'b0);

        $display("PASS TEST 1: Coordinated startup");


        // =========================================
        // TEST 2: Commit must wait for safe boundary
        // =========================================

        send_commit(1'b0);

        wait_cdc();

        check(render_base == FB_B, "Renderer switched too early");
        check(scanout_base == FB_A, "Scanout switched too early");
        check(!scanout_enable, "Frame displayed before boundary");
        check(swap_count == 0, "Premature acknowledgement");

        $display("PASS TEST 2: Commit waits for safe boundary");


        // =========================================
        // TEST 3: First framebuffer swap
        // =========================================

        safe_boundary(FB_B, 1'b1);

        wait (swap_count == 1);
        #1;

        check(render_base == FB_A, "Back buffer did not switch");
        check(scanout_base == FB_B, "Front buffer did not switch");
        check(scanout_enable, "Completed frame not enabled");

        wait_cdc();

        check(swap_count == 1, "Duplicate acknowledgement");
        check(!swap_done, "Swap acknowledgement stuck high");

        $display("PASS TEST 3: First swap B becomes front");


        // =========================================
        // TEST 4: No new frame, no swap
        // =========================================

        repeat (3) begin

            safe_boundary(FB_B, 1'b1);

            wait_cdc();

            check(render_base == FB_A, "Back buffer changed");
            check(swap_count == 1, "Unexpected swap");

        end

        $display("PASS TEST 4: Repeated display of completed frame");


        // =========================================
        // TEST 5: Second framebuffer swap
        // =========================================

        send_commit(1'b0);

        wait_cdc();

        check(scanout_base == FB_B, "Second swap too early");
        check(render_base == FB_A, "Renderer switched too early");

        safe_boundary(FB_A, 1'b1);

        wait (swap_count == 2);
        #1;

        check(render_base == FB_B, "Incorrect second back buffer");
        check(scanout_base == FB_A, "Incorrect second front buffer");

        wait_cdc();

        $display("PASS TEST 5: Second swap A becomes front");


        // =========================================
        // TEST 6: Reject a failed frame
        // =========================================

        send_commit(1'b1);

        wait (swap_error === 1'b1);

        #1;

        check(!swap_ready, "Renderer ready after write error");

        wait_cdc();

        safe_boundary(FB_A, 1'b1);

        wait_cdc();

        check(swap_count == 2, "Failed frame was displayed");
        check(render_base == FB_B, "Failed frame changed ownership");
        check(scanout_base == FB_A, "Last good frame was lost");
        check(swap_error, "Error status was not sticky");

        $display("PASS TEST 6: Failed frame rejected");


        // =========================================
        // TEST 7: Coordinated reset
        // =========================================

        @(negedge gpu_clk);

        gpu_rst = 1;
        mig_rst = 1;
        pix_rst = 1;

        wait_cdc();

        @(negedge gpu_clk);
        gpu_rst = 0;

        @(negedge mig_clk);
        mig_rst = 0;

        @(negedge pix_clk);
        pix_rst = 0;

        wait (swap_ready === 1'b1);

        wait_cdc();

        check(!swap_error, "Error did not clear");
        check(!scanout_enable, "Old framebuffer still enabled");
        check(render_base == FB_B, "Incorrect reset back buffer");
        check(scanout_base == FB_A, "Incorrect reset front buffer");
        check(swap_count == 0, "Unexpected swap after reset");

        $display("PASS TEST 7: Coordinated reset");

        $display("----------------------------------------");
        $display("ALL FRAME SWAP TESTS PASSED");
        $display("----------------------------------------");

        $finish;

    end

    // Watchdog
    initial begin
        #100000;
        $fatal(1, "TESTBENCH TIMEOUT");
    end

endmodule