// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_pixel_shader_pipelined;

    logic clk = 0;
    logic rst;

    logic in_valid, in_ready;
    logic [9:0] px, py;
    logic [16:0] in_addr;
    logic [11:0] base_color;
    logic in_clear;

    logic out_valid, out_ready;
    logic [16:0] out_addr;
    logic [11:0] shaded_color;
    logic pipeline_empty;

    // Reference pipeline scoreboard
    logic [3:0] valid_ref = 0;
    logic [16:0] addr_ref [0:3];
    logic [11:0] color_ref [0:3];

    integer submitted = 0;
    integer received = 0;
    integer stalls = 0;

    bit accepted;

    always #5 clk = ~clk;

    spark3d_pixel_shader dut (
        .clk(clk),
        .rst(rst),
        .in_valid(in_valid),
        .in_ready(in_ready),
        .px(px),
        .py(py),
        .in_addr(in_addr),
        .base_color(base_color),
        .in_clear(in_clear),
        .out_valid(out_valid),
        .out_ready(out_ready),
        .out_addr(out_addr),
        .shaded_color(shaded_color),
        .pipeline_empty(pipeline_empty)
    );

    function automatic logic [11:0] shade_ref(
        input integer x, y,
        input logic [11:0] color,
        input bit clear
    );

        integer dx, dy;
        integer dist_squared;
        integer attenuation;
        integer r, g, b;

        if (clear)
            return color;

        dx = x - 64;
        dy = y - 48;

        dist_squared = dx*dx + dy*dy;

        attenuation = 256 - dist_squared/512;

        if (attenuation < 160)
            attenuation = 160;

        r = (color[11:8]*attenuation + 128)/256;
        g = (color[7:4] *attenuation + 128)/256;
        b = (color[3:0] *attenuation + 128)/256;

        return {r[3:0], g[3:0], b[3:0]};

    endfunction

    task automatic verify_outputs();

        if (out_valid !== (valid_ref[3] && !rst))
            $fatal(1, "FAIL: Output valid timing");

        if (in_ready !==
            ((!valid_ref[3] || out_ready) && !rst))
            $fatal(1, "FAIL: Input ready");

        if (pipeline_empty !== (valid_ref == 0))
            $fatal(1, "FAIL: Pipeline empty");

        if (out_valid) begin

            if (out_addr !== addr_ref[3])
                $fatal(1,
                    "FAIL: Address expected=%0d actual=%0d",
                    addr_ref[3], out_addr
                );

            if (shaded_color !== color_ref[3])
                $fatal(1,
                    "FAIL: Address=%0d expected=%h actual=%h",
                    out_addr, color_ref[3], shaded_color
                );

        end

    endtask

    task automatic step(
        input bit send,
        input bit ready,
        input integer id,
        input bit reset_now = 0
    );

        bit advance_ref;

        @(negedge clk);

        rst = reset_now;
        in_valid = send;
        out_ready = ready;

        px = id % 320;
        py = (id / 320) % 240;

        in_addr = id;
        base_color = (id*17) ^ (id*31);

        // Mix background and triangle pixels.
        in_clear = ((id % 7) == 0);

        #1;

        if (!rst)
            verify_outputs();

        advance_ref = !valid_ref[3] || out_ready;

        accepted = in_valid && advance_ref && !rst;

        @(posedge clk);

        if (rst) begin

            valid_ref = 0;

        end
        else begin

            if (valid_ref[3] && out_ready)
                received++;

            if (valid_ref[3] && !out_ready)
                stalls++;

            if (accepted)
                submitted++;

            // Advance the independent scoreboard.
            if (advance_ref) begin

                for (integer i = 3; i > 0; i--) begin

                    valid_ref[i] = valid_ref[i-1];
                    addr_ref[i] = addr_ref[i-1];
                    color_ref[i] = color_ref[i-1];

                end

                valid_ref[0] = in_valid;

                addr_ref[0] = in_addr;

                color_ref[0] = shade_ref(
                    px, py, base_color, in_clear
                );

            end

        end

        #1;

        verify_outputs();

    endtask

    initial begin

        rst = 1;
        in_valid = 0;
        out_ready = 0;
        px = 0;
        py = 0;
        in_addr = 0;
        base_color = 0;
        in_clear = 0;

        step(0, 0, 0, 1);

        // TEST 1:
        // Continuous input, no output backpressure.

        for (integer i = 0; i < 32; i++) begin

            step(1, 1, i);

            if (!accepted)
                $fatal(1, "FAIL: Throughput");

        end

        // Drain the pipeline.
        repeat (4)
            step(0, 1, 0);

        if (submitted != 32 ||
            received != 32 ||
            !pipeline_empty)
            $fatal(1, "FAIL: Continuous stream");

        $display("PASS: Four-stage latency");
        $display("PASS: One pixel per clock throughput");

        // TEST 2:
        // Sweep the entire framebuffer with stalls
        // and periodic input bubbles.

        begin

            integer id;
            integer cycles;

            id = 0;
            cycles = 0;

            while (id < 76800) begin

                step(
                    1,
                    ((cycles % 17) >= 5),
                    id
                );

                if (accepted) begin

                    id++;

                    // Insert bubbles between transactions.
                    if ((id % 13) == 0)
                        step(0, 1, 0);

                end

                cycles++;

            end

        end

        repeat (4)
            step(0, 1, 0);

        if (submitted != 76832 ||
            received != 76832 ||
            !pipeline_empty)
            $fatal(1, "FAIL: Framebuffer sweep");

        if (stalls == 0)
            $fatal(1, "FAIL: Backpressure not exercised");

        $display("PASS: Full framebuffer sweep");
        $display("PASS: Pixel ordering and RGB accuracy");
        $display("PASS: Background clear bypass");
        $display("PASS: Input bubbles");
        $display("PASS: %0d stalled cycles", stalls);

        // TEST 3:
        // Fill all four stages while output is stalled.

        for (integer i = 0; i < 4; i++) begin

            step(1, 0, i);

            if (!accepted)
                $fatal(1, "FAIL: Pipeline capacity");

        end

        if (pipeline_empty || in_ready || !out_valid)
            $fatal(1, "FAIL: Full pipeline");

        // Hold an additional transaction while full.
        repeat (10) begin

            step(1, 0, 4);

            if (accepted)
                $fatal(1, "FAIL: Accepted while full");

        end

        $display("PASS: Full pipeline backpressure");

        // TEST 4:
        // Reset must discard all four pending pixels.

        step(0, 0, 0, 1);

        if (!pipeline_empty || out_valid)
            $fatal(1, "FAIL: Reset flushing");

        // Make sure discarded pixels never appear.
        repeat (8)
            step(0, 1, 0);

        $display("PASS: Reset flushing");

        // TEST 5:
        // Check operation after reset.

        for (integer i = 0; i < 16; i++)
            step(1, 1, i + 100);

        repeat (4)
            step(0, 1, 0);

        if (!pipeline_empty)
            $fatal(1, "FAIL: Final drain");

        // Four accepted transactions were discarded
        // intentionally during reset.
        if (submitted != received + 4)
            $fatal(1, "FAIL: Transaction count");

        $display("PASS: Reset recovery");

        $display("Submitted: %0d", submitted);
        $display("Received: %0d", received);
        $display("Flushed: 4");

        $display("ALL PIPELINED PIXEL SHADER TESTS PASSED");

        $finish;

    end

    initial begin
        #10000000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule