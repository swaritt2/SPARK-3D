// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_fps_counter;

    localparam int CLOCK_HZ = 128;

    logic clk = 0;
    logic rst;
    logic frame_presented;
    logic [7:0] fps_bcd;
    logic fps_update;

    always #5 clk = ~clk;

    spark3d_fps_counter #(
        .CLOCK_HZ(CLOCK_HZ)
    ) dut (
        .clk(clk),
        .rst(rst),
        .frame_presented(frame_presented),
        .fps_bcd(fps_bcd),
        .fps_update(fps_update)
    );

    task automatic check_window(
        input integer frames,
        input logic [7:0] expected
    );

        logic [7:0] previous_fps;

        previous_fps = fps_bcd;

        for (int i = 0; i < CLOCK_HZ; i++) begin

            @(negedge clk);

            // Include a frame on the final cycle
            // whenever frames > 0.
            frame_presented =
                (i >= CLOCK_HZ - frames);

            @(posedge clk);
            #1;

            if (i == CLOCK_HZ - 1) begin

                if (fps_update !== 1'b1)
                    $fatal(1, "FAIL: Missing update");

                if (fps_bcd !== expected)
                    $fatal(1,
                        "FAIL: Expected %h, got %h",
                        expected, fps_bcd
                    );

            end
            else begin

                if (fps_update !== 1'b0)
                    $fatal(1, "FAIL: Premature update");

                if (fps_bcd !== previous_fps)
                    $fatal(1, "FAIL: Unstable FPS output");

            end
        end

        $display(
            "PASS: %0d frames -> FPS %h",
            frames, fps_bcd
        );

    endtask

    initial begin

        rst = 1;
        frame_presented = 0;

        repeat (3) @(posedge clk);
        #1;

        if (fps_bcd !== 8'h00 ||
            fps_update !== 1'b0)
            $fatal(1, "FAIL: Reset");

        rst = 0;

        check_window(0,   8'h00);
        check_window(9,   8'h09);
        check_window(10,  8'h10);
        check_window(27,  8'h27);
        check_window(60,  8'h60);
        check_window(128, 8'h99);
        check_window(1,   8'h01);
        check_window(0,   8'h00);

        $display("ALL 8 FPS COUNTER TESTS PASSED");
        $finish;

    end

    initial begin
        #100000;
        $fatal(1, "FAIL: Timeout");
    end

endmodule