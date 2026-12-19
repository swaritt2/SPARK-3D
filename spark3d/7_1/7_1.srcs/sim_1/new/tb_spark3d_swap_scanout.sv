// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_swap_scanout;

    localparam logic [31:0] FB_A = 32'h80000000;
    localparam logic [31:0] FB_B = 32'h80040000;

    logic gpu_clk = 0;
    logic mig_clk = 0;
    logic pix_clk = 0;

    always #5  gpu_clk = ~gpu_clk;
    always #3  mig_clk = ~mig_clk;
    always #20 pix_clk = ~pix_clk;

    logic gpu_rst, mig_rst, pix_rst;

    logic frame_commit, frame_commit_error;

    wire [31:0] render_base, scanout_base;
    wire swap_ready, swap_done, swap_error;
    wire swap_safe, scanout_enable;

    logic frame_begin, row_start, row_end;
    logic video_active;
    logic [7:0] display_row;

    wire fill_req_valid;
    logic fill_req_ready;

    wire fill_req_bank;
    wire [7:0] fill_req_row;
    wire [31:0] fill_req_base;

    logic fill_rsp_valid, fill_rsp_error;
    wire fill_rsp_ready;

    wire display_bank, display_valid, underflow;

    integer swap_count;

    spark3d_frame_swap swap_dut (
        .gpu_clk(gpu_clk),
        .gpu_rst(gpu_rst),
        .mig_clk(mig_clk),
        .mig_rst(mig_rst),
        .pix_clk(pix_clk),
        .pix_rst(pix_rst),

        .frame_commit(frame_commit),
        .frame_commit_error(frame_commit_error),

        .render_base(render_base),
        .scanout_base(scanout_base),
        .scanout_enable(scanout_enable),

        .swap_safe(swap_safe),
        .swap_ready(swap_ready),
        .swap_done(swap_done),
        .swap_error(swap_error)
    );

    spark3d_scanout_controller scanout_dut (
        .clk(pix_clk),
        .rst(pix_rst),

        .frame_begin(frame_begin),
        .row_start(row_start),
        .row_end(row_end),
        .video_active(video_active),
        .display_row(display_row),

        .framebuffer_base(scanout_base),
        .scanout_enable(scanout_enable),
        .swap_safe(swap_safe),

        .fill_req_valid(fill_req_valid),
        .fill_req_ready(fill_req_ready),
        .fill_req_bank(fill_req_bank),
        .fill_req_row(fill_req_row),
        .fill_req_base(fill_req_base),

        .fill_rsp_valid(fill_rsp_valid),
        .fill_rsp_ready(fill_rsp_ready),
        .fill_rsp_error(fill_rsp_error),

        .display_bank(display_bank),
        .display_valid(display_valid),
        .underflow(underflow)
    );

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

    task automatic send_commit;

        // Allow previous acknowledgement to reach MIG.
        repeat (8) @(posedge mig_clk);

        @(negedge mig_clk);
        frame_commit = 1;

        @(negedge mig_clk);
        frame_commit = 0;

        // Allow commit toggle to reach pixel domain.
        repeat (8) @(posedge pix_clk);
        #1;

    endtask

    task automatic boundary(
        input logic expected_safe,
        input logic [31:0] expected_base,
        input logic expected_enable
    );

        @(negedge pix_clk);
        frame_begin = 1;

        #1;

        check(swap_safe == expected_safe,
              "Incorrect swap_safe");

        check(scanout_base == expected_base,
              "Incorrect boundary address");

        check(scanout_enable == expected_enable,
              "Incorrect scanout enable");

        @(posedge pix_clk);
        #1;

        @(negedge pix_clk);
        frame_begin = 0;

    endtask

    task automatic accept_request(
        input logic [31:0] expected_base
    );

        while (fill_req_valid !== 1'b1)
            @(negedge pix_clk);

        check(fill_req_base == expected_base,
              "Incorrect line request framebuffer");

        check(fill_req_row == 0,
              "First request was not row zero");

        check(fill_req_bank == 0,
              "First request was not bank A");

        fill_req_ready = 1;

        @(posedge pix_clk);
        #1;

        fill_req_ready = 0;

        check(fill_rsp_ready,
              "Controller not waiting for response");

    endtask

    task automatic complete_request;

        @(negedge pix_clk);

        check(fill_rsp_ready,
              "Response not expected");

        fill_rsp_valid = 1;

        @(posedge pix_clk);
        #1;

        @(negedge pix_clk);
        fill_rsp_valid = 0;

    endtask

    initial begin

        gpu_rst = 1;
        mig_rst = 1;
        pix_rst = 1;

        frame_commit = 0;
        frame_commit_error = 0;

        frame_begin = 0;
        row_start = 0;
        row_end = 0;
        video_active = 0;
        display_row = 0;

        fill_req_ready = 0;
        fill_rsp_valid = 0;
        fill_rsp_error = 0;

        repeat (12) @(posedge pix_clk);

        @(negedge gpu_clk);
        gpu_rst = 0;

        @(negedge mig_clk);
        mig_rst = 0;

        @(negedge pix_clk);
        pix_rst = 0;

        wait (swap_ready === 1'b1);

        // ========================================
        // TEST 1: No reads before first commit
        // ========================================

        boundary(1'b1, FB_A, 1'b0);

        @(negedge pix_clk);

        row_start = 1;
        video_active = 1;

        @(posedge pix_clk);
        #1;

        check(!display_valid,
              "Uninitialized framebuffer displayed");

        check(!underflow,
              "Unexpected startup underflow");

        @(negedge pix_clk);

        row_start = 0;
        video_active = 0;

        repeat (10) begin
            @(posedge pix_clk);
            #1;

            check(!fill_req_valid,
                  "Read before first frame committed");
        end

        $display("PASS TEST 1: Scanout disabled at startup");

        // ========================================
        // TEST 2: First swap reads framebuffer B
        // ========================================

        send_commit();

        boundary(1'b1, FB_B, 1'b1);

        accept_request(FB_B);

        wait (swap_count == 1);
        #1;

        check(render_base == FB_A,
              "Incorrect render buffer after first swap");

        $display("PASS TEST 2: First frame reads buffer B");

        // ========================================
        // TEST 3: Cannot swap during pending response
        // ========================================

        // Leave the current line response outstanding.
        send_commit();

        boundary(1'b0, FB_B, 1'b1);

        repeat (8) @(posedge pix_clk);
        #1;

        check(swap_count == 1,
              "Swapped while old response outstanding");

        check(render_base == FB_A,
              "Renderer switched too early");

        check(fill_rsp_ready,
              "Outstanding response was abandoned");

        complete_request();

        repeat (3) @(posedge pix_clk);
        #1;

        check(!fill_req_valid,
              "New fetch launched during skipped frame");

        $display("PASS TEST 3: Outstanding response blocks swap");

        // ========================================
        // TEST 4: Swap after outstanding read drains
        // ========================================

        boundary(1'b1, FB_A, 1'b1);

        wait (swap_count == 2);
        #1;

        check(render_base == FB_B,
              "Incorrect render buffer after second swap");

        $display("PASS TEST 4: Swap after read drains");

        // ========================================
        // TEST 5: Pending request blocks swap
        // ========================================

        // Do not accept the next request yet.
        wait (fill_req_valid === 1'b1);

        send_commit();

        boundary(1'b0, FB_A, 1'b1);

        check(fill_req_valid,
              "Pending request was lost");

        check(fill_req_base == FB_A,
              "Stalled request address changed");

        check(swap_count == 2,
              "Swapped with pending request");

        accept_request(FB_A);
        complete_request();

        $display("PASS TEST 5: Outstanding request blocks swap");

        // ========================================
        // TEST 6: Third swap returns to framebuffer B
        // ========================================

        boundary(1'b1, FB_B, 1'b1);

        accept_request(FB_B);

        wait (swap_count == 3);
        #1;

        check(render_base == FB_A,
              "Incorrect third render buffer");

        check(!swap_error,
              "Unexpected swap error");

        complete_request();

        $display("PASS TEST 6: Third framebuffer swap");

        $display("----------------------------------------");
        $display("ALL SWAP SCANOUT TESTS PASSED");
        $display("----------------------------------------");

        $finish;

    end

    initial begin
        #100000;
        $fatal(1, "TESTBENCH TIMEOUT");
    end

endmodule