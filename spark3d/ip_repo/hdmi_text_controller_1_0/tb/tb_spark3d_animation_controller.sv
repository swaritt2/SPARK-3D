
`timescale 1ns / 1ps
// =============================================================================
// SPARK-3D / ECE 385 - Animation Controller Testbench
// AI-GENERATED TESTBENCH (ChatGPT, November 2026)
// Simulation only.
// Tests automatic frame scheduling, rotation angle updates,
// frame_done handshake, timer accuracy, and angle wraparound.
// =============================================================================

module tb_spark3d_animation_controller;

    localparam int TB_UPDATE_CYCLES = 10;

    logic clk = 1'b0;
    always #5 clk = ~clk;  // 100 MHz

    logic rst = 1'b1;
    logic frame_done = 1'b0;
    logic frame_busy = 1'b0;

    logic frame_start;
    logic [3:0] angle_x, angle_y, angle_z;

    int frames_checked = 0;
    logic [3:0] expected_y;

    spark3d_animation_controller #(
        .UPDATE_CYCLES(TB_UPDATE_CYCLES)
    ) dut (
        .clk(clk),
        .rst(rst),

        .frame_done(frame_done),
        .frame_busy(frame_busy),

        .frame_start(frame_start),

        .angle_x(angle_x),
        .angle_y(angle_y),
        .angle_z(angle_z)
    );

    // Check all three rotation angles and frame_start.
    // Called on falling clock edges to avoid scheduling races.
    task automatic check_state(
        input logic [3:0] expected_angle_y,
        input logic expected_start,
        input string label
    );
        begin
            if (angle_x !== 4'd2)
                $fatal(1,
                    "%s: angle_x got %0d expected 2",
                    label, angle_x);

            if (angle_y !== expected_angle_y)
                $fatal(1,
                    "%s: angle_y got %0d expected %0d",
                    label, angle_y, expected_angle_y);

            if (angle_z !== 4'd1)
                $fatal(1,
                    "%s: angle_z got %0d expected 1",
                    label, angle_z);

            if (frame_start !== expected_start)
                $fatal(1,
                    "%s: frame_start got %b expected %b",
                    label, frame_start, expected_start);
        end
    endtask

    initial begin
        // Initialize and release reset.
        repeat (4) @(negedge clk);
        rst = 1'b0;

        // IDLE transitions to START_FRAME.
        @(negedge clk);
        check_state(4'd2, 1'b0, "After IDLE");

        // START_FRAME generates the first start pulse.
        @(negedge clk);
        check_state(4'd2, 1'b1, "First frame start");

        $display("PASS automatic startup");

        // Test 16 complete frame/update cycles.
        // Starting at angle 2, sixteen increments
        // must wrap the 4-bit angle back to 2.
        for (int f = 0; f < 16; f++) begin

            expected_y = 4'(2 + f);

            check_state(
                expected_y,
                1'b1,
                "Beginning of frame"
            );

            // Simulate GPU being busy rendering triangles.
            frame_busy = 1'b1;

            // Withhold frame_done for four clock cycles.
            // No new frame should begin, and the angles
            // should not change.
            repeat (4) begin
                @(negedge clk);
                check_state(
                    expected_y,
                    1'b0,
                    "While GPU rendering"
                );
            end

            // Simulate completion of all 12 triangles.
            frame_busy = 1'b0;
            frame_done = 1'b1;

            // WAIT_DONE samples frame_done.
            @(negedge clk);
            frame_done = 1'b0;

            check_state(
                expected_y,
                1'b0,
                "After frame_done"
            );

            // Verify that WAIT_INTERVAL lasts exactly
            // TB_UPDATE_CYCLES clock cycles.
            for (int k = 1; k <= TB_UPDATE_CYCLES; k++) begin
                @(negedge clk);

                if (k < TB_UPDATE_CYCLES) begin
                    check_state(
                        expected_y,
                        1'b0,
                        "Waiting for timer"
                    );
                end
                else begin
                    // Angle should advance on the
                    // final interval clock edge.
                    check_state(
                        4'(expected_y + 1),
                        1'b0,
                        "Timer expiration"
                    );
                end
            end

            // START_FRAME should now generate a new pulse.
            @(negedge clk);

            check_state(
                4'(expected_y + 1),
                1'b1,
                "Next frame start"
            );

            frames_checked++;

            $display(
                "PASS frame %0d: angle_y %0d -> %0d | interval=%0d cycles",
                frames_checked,
                expected_y,
                angle_y,
                TB_UPDATE_CYCLES
            );
        end

        // After 16 increments, angle 2 must be restored.
        if (angle_y !== 4'd2)
            $fatal(1,
                "Angle wraparound failed: got %0d expected 2",
                angle_y);

        $display("PASS 4-bit angle wraparound");

        // Final frame_start pulse must deassert.
        @(negedge clk);
        check_state(4'd2, 1'b0, "Final pulse deassertion");

        $display("PASS frame_start pulse width");

        $display("============================================");
        $display("ALL ANIMATION CONTROLLER TESTS PASSED");
        $display("Frames completed: %0d", frames_checked);
        $display("Timer interval: %0d cycles", TB_UPDATE_CYCLES);
        $display("Final angle_y: %0d", angle_y);
        $display("============================================");

        $finish;
    end

    // Global timeout protection
    initial begin
        #100_000;
        $fatal(1, "GLOBAL TIMEOUT: Animation controller stalled");
    end

endmodule
