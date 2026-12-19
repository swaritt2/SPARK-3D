`timescale 1ns / 1ps
// ============================================================================
// AI-GENERATED VERIFICATION CODE (ChatGPT, November 2026)
// ECE 385 SPARK-3D: Controller-only self-checking testbench.
// No FPGA hardware is inferred from this file. Review/adapt before submitting.
// ============================================================================

module tb_spark3d_controller;
    localparam int NUM_TRIANGLES = 2;
    localparam int COUNT_W = $clog2(NUM_TRIANGLES + 1);

    // 100 MHz test clock: 10 ns period (toggle every 5 ns).
    logic clk = 1'b0;
    always #5 clk = ~clk;

    logic rst = 1'b1;
    logic frame_start = 1'b0;
    logic rasterizer_busy = 1'b0;
    logic rasterizer_done = 1'b0;
    logic rasterizer_start, clear_first;
    logic [COUNT_W-1:0] triangle_index;
    logic frame_busy, frame_done;

    spark3d_controller #(.NUM_TRIANGLES(NUM_TRIANGLES)) dut (
        .clk(clk),
        .rst(rst),
        .frame_start(frame_start),
        .rasterizer_busy(rasterizer_busy),
        .rasterizer_done(rasterizer_done),
        .rasterizer_start(rasterizer_start),
        .clear_first(clear_first),
        .triangle_index(triangle_index),
        .frame_busy(frame_busy),
        .frame_done(frame_done)
    );

    // A fake rasterizer. It accepts a start only when idle, spends six cycles
    // busy, then leaves done HIGH until it accepts a new start. This matters:
    // the controller must not mistake the PREVIOUS triangle's done for a new one.
    integer cycles_to_finish = 0;
    always_ff @(posedge clk) begin
        if (rst) begin
            rasterizer_busy <= 1'b0;
            rasterizer_done <= 1'b0;
            cycles_to_finish <= 0;
        end else if (!rasterizer_busy && rasterizer_start) begin
            rasterizer_busy <= 1'b1;
            rasterizer_done <= 1'b0;
            cycles_to_finish <= 6;
        end else if (rasterizer_busy) begin
            if (cycles_to_finish == 1) begin
                rasterizer_busy <= 1'b0;
                rasterizer_done <= 1'b1;
                cycles_to_finish <= 0;
            end else begin
                cycles_to_finish <= cycles_to_finish - 1;
            end
        end
    end

    integer starts_this_frame = 0;
    integer completed_frames = 0;
    logic previous_frame_done = 1'b0;

    // Scoreboard: verify start order, clear command and frame completion.
    always @(posedge clk) begin
        if (rst) begin
            starts_this_frame = 0;
            completed_frames = 0;
            previous_frame_done = 1'b0;
        end else begin
            if (rasterizer_start) begin
                if (starts_this_frame >= NUM_TRIANGLES)
                    $fatal(1, "Too many triangle starts in one frame");
                if (triangle_index !== COUNT_W'(starts_this_frame))
                    $fatal(1, "Wrong triangle index: got %0d, expected %0d",
                           triangle_index, starts_this_frame);
                if (clear_first !== (starts_this_frame == 0))
                    $fatal(1, "clear_first incorrect for triangle %0d", starts_this_frame);
                if (frame_busy !== 1'b1)
                    $fatal(1, "frame_busy must be 1 while starting triangles");
                $display("%0t: start triangle %0d, clear_first=%b", $time,
                         triangle_index, clear_first);
                starts_this_frame = starts_this_frame + 1;
            end

            if (frame_done) begin
                if (previous_frame_done)
                    $fatal(1, "frame_done must be a one-cycle pulse");
                if (starts_this_frame != NUM_TRIANGLES)
                    $fatal(1, "Frame finished after %0d starts, expected %0d",
                           starts_this_frame, NUM_TRIANGLES);
                if (frame_busy !== 1'b0)
                    $fatal(1, "frame_busy must be 0 when frame_done is 1");
                // The user's current controller has this named internal register.
                if (dut.triangles_remaining !== COUNT_W'(0))
                    $fatal(1, "triangles_remaining must reach zero");
                completed_frames = completed_frames + 1;
                starts_this_frame = 0;
                $display("%0t: frame %0d completed", $time, completed_frames);
            end
            previous_frame_done = frame_done;
        end
    end

    task automatic request_frame;
        begin
            @(negedge clk);
            frame_start = 1'b1;
            @(negedge clk);
            frame_start = 1'b0;
        end
    endtask

    initial begin
        repeat (4) @(negedge clk);
        rst = 1'b0;

        request_frame();
        wait (completed_frames == 1);
        repeat (3) @(negedge clk);
        if (frame_done !== 1'b0 || frame_busy !== 1'b0)
            $fatal(1, "Controller did not return to idle after frame 1");

        // Repeat: confirms index/count reset and a fresh clear on frame 2.
        request_frame();
        wait (completed_frames == 2);
        repeat (3) @(negedge clk);
        if (frame_done !== 1'b0 || frame_busy !== 1'b0)
            $fatal(1, "Controller did not return to idle after frame 2");

        $display("CONTROLLER TEST PASSED: 2 frames x 2 triangles");
        $finish;
    end

    initial begin
        #100_000; // 100 us watchdog
        $fatal(1, "CONTROLLER TEST TIMEOUT (likely handshake/FSM problem)");
    end
endmodule
