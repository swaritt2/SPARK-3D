// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_animation_swap;

    localparam int UPDATE_CYCLES = 8;

    logic clk = 0;
    always #5 clk = ~clk;

    logic rst;
    logic frame_done, frame_busy;

    logic swap_ready, swap_done, swap_error;
    logic frame_marker_ready;

    wire frame_marker_valid;
    wire frame_start;
    wire [3:0] angle_x, angle_y, angle_z;

    integer starts, markers;

    spark3d_animation_controller #(
        .UPDATE_CYCLES(UPDATE_CYCLES)
    ) dut (.*);

    always @(posedge clk) begin
        if (rst) begin
            starts = 0;
            markers = 0;
        end
        else begin
            if (frame_start)
                starts = starts + 1;

            if (frame_marker_valid && frame_marker_ready)
                markers = markers + 1;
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

    task automatic wait_start;

        while (frame_start !== 1'b1)
            tick();

        tick();

        check(!frame_start, "Frame start pulse too long");

    endtask

    initial begin

        rst = 1;
        frame_done = 0;
        frame_busy = 0;

        swap_ready = 0;
        swap_done = 0;
        swap_error = 0;
        frame_marker_ready = 0;

        repeat (5) tick();

        rst = 0;

        // TEST 1: Wait for startup readiness

        repeat (20) begin
            tick();
            check(!frame_start, "Started before ready");
            check(!frame_marker_valid, "Premature marker");
        end

        check(angle_x == 2, "Incorrect initial X angle");
        check(angle_y == 2, "Incorrect initial Y angle");
        check(angle_z == 1, "Incorrect initial Z angle");

        $display("PASS TEST 1: Startup readiness");

        // TEST 2: Do not start while renderer busy

        swap_ready = 1;
        frame_busy = 1;

        repeat (10) begin
            tick();
            check(!frame_start, "Started while busy");
        end

        frame_busy = 0;

        wait_start();

        check(starts == 1, "Incorrect start count");

        frame_busy = 1;

        repeat (20) begin
            tick();
            check(!frame_start, "Duplicate frame start");
            check(!frame_marker_valid, "Marker before frame done");
        end

        $display("PASS TEST 2: Single frame start");

        // TEST 3: Hold marker under FIFO backpressure

        frame_busy = 0;
        frame_done = 1;

        tick();

        frame_done = 0;

        repeat (20) begin
            tick();
            check(frame_marker_valid, "Marker lost under stall");
            check(!frame_start, "Started before marker accepted");
            check(markers == 0, "Marker accepted during stall");
        end

        frame_marker_ready = 1;

        tick();

        check(!frame_marker_valid, "Marker did not clear");
        check(markers == 1, "Incorrect marker count");

        $display("PASS TEST 3: Marker backpressure");

        // TEST 4: Wait indefinitely for swap

        repeat (30) begin
            tick();
            check(!frame_start, "Started before swap");
            check(!frame_marker_valid, "Duplicate marker");
            check(angle_y == 2, "Angle changed before swap");
        end

        check(starts == 1, "Unexpected frame start");

        $display("PASS TEST 4: Wait for swap acknowledgement");

        // TEST 5: Animation interval starts after swap

        swap_done = 1;

        tick();

        swap_done = 0;

        repeat (UPDATE_CYCLES - 1) begin
            tick();
            check(!frame_start, "Animation interval too short");
            check(angle_y == 2, "Angle incremented early");
        end

        tick();

        check(angle_y == 3, "Angle did not increment");

        wait_start();

        check(starts == 2, "Second frame not started");

        $display("PASS TEST 5: Next frame after swap and delay");

        // TEST 6: Failed frame halts rendering

        frame_done = 1;

        tick();

        frame_done = 0;

        tick();

        check(markers == 2, "Second marker not accepted");

        swap_error = 1;

        tick();

        // Even if error input clears, remain halted.
        swap_error = 0;

        repeat (30) begin
            tick();
            check(!frame_start, "Renderer restarted after error");
            check(!frame_marker_valid, "Marker generated after error");
        end

        $display("PASS TEST 6: Swap error halts rendering");

        // TEST 7: Reset restores startup state

        rst = 1;
        swap_ready = 0;

        repeat (5) tick();

        rst = 0;

        repeat (10) begin
            tick();
            check(!frame_start, "Started before reset recovery");
        end

        check(angle_y == 2, "Initial angle not restored");

        swap_ready = 1;

        wait_start();

        check(starts == 1, "Renderer did not recover");

        $display("PASS TEST 7: Reset recovery");

        $display("----------------------------------------");
        $display("ALL ANIMATION SWAP TESTS PASSED");
        $display("----------------------------------------");

        $finish;

    end

    initial begin
        #100000;
        $fatal(1, "TESTBENCH TIMEOUT");
    end

endmodule