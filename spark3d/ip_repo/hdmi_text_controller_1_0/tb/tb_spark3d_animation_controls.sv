// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_animation_controls;

    logic clk = 0;
    logic rst;

    logic frame_done, frame_busy;
    logic swap_ready, swap_done, swap_error;
    logic frame_marker_ready, frame_marker_valid;
    logic frame_start;

    logic [31:0] gpu_control;

    logic [7:0] angle_x, angle_y, angle_z;
    logic signed [15:0] translate_x;
    logic signed [15:0] translate_y;
    logic signed [15:0] translate_z;
    logic [9:0] focal_length;

    integer passed = 0;
    integer frames = 0;

    always #5 clk = ~clk;

    spark3d_animation_controller #(
        .UPDATE_CYCLES(3),
        .ANGLE_STEP(8'd2)
    ) dut (
        .clk(clk),
        .rst(rst),
        .frame_done(frame_done),
        .frame_busy(frame_busy),
        .swap_ready(swap_ready),
        .swap_done(swap_done),
        .swap_error(swap_error),
        .frame_marker_ready(frame_marker_ready),
        .frame_marker_valid(frame_marker_valid),
        .frame_start(frame_start),
        .angle_x(angle_x),
        .angle_y(angle_y),
        .angle_z(angle_z),
        .gpu_control(gpu_control),
        .translate_x(translate_x),
        .translate_y(translate_y),
        .translate_z(translate_z),
        .focal_length(focal_length)
    );

    task automatic tick();
        @(posedge clk);
        #1;
    endtask

    function automatic logic [81:0] pose();
        return {
            angle_x, angle_y, angle_z,
            translate_x, translate_y, translate_z,
            focal_length
        };
    endfunction

    task automatic check_pose(
        input string name,
        input integer ax, ay, az,
        input integer tx, ty, tz,
        input integer focal
    );

        if (angle_x !== ax[7:0] ||
            angle_y !== ay[7:0] ||
            angle_z !== az[7:0] ||
            translate_x !== tx[15:0] ||
            translate_y !== ty[15:0] ||
            translate_z !== tz[15:0] ||
            focal_length !== focal[9:0])

            $fatal(1,
                "FAIL: %s | Angles=(%0d,%0d,%0d) Translation=(%0d,%0d,%0d) Focal=%0d",
                name,
                angle_x, angle_y, angle_z,
                translate_x, translate_y, translate_z,
                focal_length
            );

        passed++;
        $display("PASS: %s", name);

    endtask

    task automatic render_frame(
        input logic [31:0] control
    );

        logic [81:0] previous_pose;
        integer timeout;

        swap_ready = 1;
        timeout = 0;

        // Wait for frame launch.
        while (frame_start !== 1'b1) begin
            tick();
            timeout++;

            if (timeout > 20)
                $fatal(1, "FAIL: Frame start timeout");
        end

        previous_pose = pose();

        // Change keyboard controls during rendering.
        gpu_control = control;
        frame_busy = 1;

        repeat (3) begin
            tick();

            if (pose() !== previous_pose)
                $fatal(1, "FAIL: Pose changed mid-frame");
        end

        // Finish rendering.
        frame_busy = 0;
        frame_done = 1;

        tick();

        if (frame_marker_valid !== 1'b1)
            $fatal(1, "FAIL: Missing frame marker");

        frame_done = 0;

        // Simulate marker backpressure.
        repeat (2) begin
            tick();

            if (frame_marker_valid !== 1'b1)
                $fatal(1, "FAIL: Marker not held");

            if (pose() !== previous_pose)
                $fatal(1, "FAIL: Pose changed before swap");
        end

        // Accept marker.
        frame_marker_ready = 1;
        tick();
        frame_marker_ready = 0;

        // Wait for framebuffer swap.
        repeat (2) begin
            tick();

            if (pose() !== previous_pose)
                $fatal(1, "FAIL: Pose changed during swap");
        end

        swap_done = 1;
        tick();
        swap_done = 0;

        if (pose() !== previous_pose)
            $fatal(1, "FAIL: Premature pose update");

        // UPDATE_CYCLES = 3.
        repeat (2) begin
            tick();

            if (pose() !== previous_pose)
                $fatal(1, "FAIL: Premature interval update");
        end

        // Apply controls exactly once.
        tick();

        frames++;

    endtask

    initial begin

        rst = 1;
        frame_done = 0;
        frame_busy = 0;
        swap_ready = 0;
        swap_done = 0;
        swap_error = 0;
        frame_marker_ready = 0;

        gpu_control = 32'h00000400;

        repeat (3) tick();
        rst = 0;

        check_pose("Initial pose",
            32, 32, 16, 0, 0, 0, 384);

        // Default positive Y rotation.
        render_frame(32'h00000400);

        check_pose("Automatic Y rotation",
            32, 34, 16, 0, 0, 0, 384);

        // X positive, Y negative, Z positive.
        // D, Space, W and C held.
        render_frame(32'h00001959);

        check_pose("Simultaneous XYZ movement and rotation",
            34, 32, 18, 8, 8, 8, 392);

        // Pause rotation.
        // A, Shift, S and V held.
        render_frame(32'h000059A6);

        check_pose("Pause preserves movement and zoom",
            34, 32, 18, 0, 0, 0, 384);

        // Opposing movement and zoom keys.
        // Reserved rotation modes.
        render_frame(32'h00003FFF);

        check_pose("Opposing keys and reserved modes",
            34, 32, 18, 0, 0, 0, 384);

        // Positive translation and zoom saturation.
        repeat (80)
            render_frame(32'h00000059);

        check_pose("Positive saturation",
            34, 32, 18, 512, 512, 512, 512);

        // Negative translation and zoom saturation.
        repeat (140)
            render_frame(32'h000000A6);

        check_pose("Negative saturation",
            34, 32, 18, -512, -512, -512, 256);

        // Positive rotation on all axes.
        repeat (128)
            render_frame(32'h00001500);

        check_pose("Complete XYZ revolution",
            34, 32, 18, -512, -512, -512, 256);

        // Reset takes priority over movement and rotation.
        render_frame(32'h00009959);

        check_pose("Reset priority",
            32, 32, 16, 0, 0, 0, 384);

        // Keep reset toggle unchanged.
        // Reset must not repeat.
        render_frame(32'h00008008);

        check_pose("Reset is one-shot",
            32, 32, 16, 8, 0, 0, 384);

        // Toggle reset bit back to zero.
        render_frame(32'h00000000);

        check_pose("Second reset toggle",
            32, 32, 16, 0, 0, 0, 384);

        $display("Frame transactions: %0d", frames);
        $display("ALL %0d ANIMATION CONTROL TESTS PASSED",
                 passed);

        $finish;

    end

    initial begin
        #1000000;
        $fatal(1, "FAIL: Global timeout");
    end

endmodule