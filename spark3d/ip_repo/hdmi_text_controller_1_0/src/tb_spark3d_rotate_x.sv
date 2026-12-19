//ai generated testbench
`timescale 1ns / 1ps

module tb_spark3d_rotate_x;
    logic clk = 1'b0;
    always #5 clk = ~clk;  // 100 MHz

    logic rst = 1'b1;
    logic valid_in = 1'b0;
    logic [3:0] angle_index = 4'd0;
    logic signed [15:0] x_in = '0, y_in = '0, z_in = '0;

    logic valid_out;
    logic signed [15:0] x_out, y_out, z_out;

    spark3d_rotate_x dut (
        .clk(clk), .rst(rst),
        .valid_in(valid_in), .angle_index(angle_index),
        .x_in(x_in), .y_in(y_in), .z_in(z_in),
        .valid_out(valid_out),
        .x_out(x_out), .y_out(y_out), .z_out(z_out)
    );

    task automatic check_rotation(
        input logic [3:0] angle,
        input logic signed [15:0] xi, yi, zi,
        input logic signed [15:0] expected_x, expected_y, expected_z
    );
        begin
            // Apply inputs before the active clock edge.
            @(negedge clk);
            angle_index = angle;
            x_in = xi;
            y_in = yi;
            z_in = zi;
            valid_in = 1'b1;

            @(posedge clk);
            #1;  // Allow nonblocking assignments to update.

            if (valid_out !== 1'b1 ||
                x_out !== expected_x ||
                y_out !== expected_y ||
                z_out !== expected_z) begin
                $fatal(1,
                    "FAIL angle=%0d input=(%0d,%0d,%0d) got=(%0d,%0d,%0d) valid=%b expected=(%0d,%0d,%0d)",
                    angle, xi, yi, zi, x_out, y_out, z_out, valid_out,
                    expected_x, expected_y, expected_z);
            end

            $display("PASS angle=%0d input=(%0d,%0d,%0d) output=(%0d,%0d,%0d)",
                     angle, xi, yi, zi, x_out, y_out, z_out);

            // Check that valid_out deasserts when valid_in is low.
            @(negedge clk);
            valid_in = 1'b0;
            @(posedge clk);
            #1;
            if (valid_out !== 1'b0)
                $fatal(1, "FAIL: valid_out stayed asserted after valid_in went low");
        end
    endtask

    initial begin
        repeat (3) @(negedge clk);
        rst = 1'b0;

        // Coordinates are signed Q8.8: 256 represents 1.0.
        check_rotation(4'd0,  16'sd0,   16'sd256, 16'sd0,
                             16'sd0,   16'sd256, 16'sd0);    // 0 deg
        check_rotation(4'd4,  16'sd0,   16'sd256, 16'sd0,
                             16'sd0,   16'sd0,   16'sd256);  // +90 deg
        check_rotation(4'd2,  16'sd0,   16'sd256, 16'sd0,
                             16'sd0,   16'sd181, 16'sd181);  // +45 deg
        check_rotation(4'd4,  16'sd512, 16'sd0,   16'sd256,
                             16'sd512, -16'sd256,16'sd0);    // Z -> -Y
        check_rotation(4'd12, 16'sd0,   16'sd256, 16'sd0,
                             16'sd0,   16'sd0,  -16'sd256);  // 270 deg
        check_rotation(4'd8, -16'sd256, 16'sd256, 16'sd0,
                            -16'sd256,-16'sd256,16'sd0);    // 180 deg

        $display("ALL ROTATE_X TESTS PASSED");
        $finish;
    end

    initial begin
        #10_000;
        $fatal(1, "TIMEOUT: rotate_x simulation did not complete");
    end
endmodule
