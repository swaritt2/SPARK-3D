`timescale 1ns/1ps
// 3D math test: (x=1,y=0,z=0) at 90 degrees -> (0,0,-1).
// Q8.8 encodes 1.0 as signed decimal 256.
module tb_spark3d_rotate_y;
    logic clk=0;
    always #5 clk=~clk;
    logic rst=1, valid_in=0;
    logic [3:0] angle_index=0;
    logic signed [15:0] x_in=16'sd256, y_in=0, z_in=0;
    logic valid_out;
    logic signed [15:0] x_out, y_out, z_out;
    spark3d_rotate_y dut (.*);
    initial begin
        repeat(3) @(negedge clk);
        rst=0;
        @(negedge clk);
        angle_index=4; // 4*22.5 = 90 deg
        valid_in=1;
        @(posedge clk);
        #1;
        if (!valid_out || x_out !== 0 || y_out !== 0 || z_out !== -16'sd256)
            $fatal(1,"90-degree test failed: x=%0d y=%0d z=%0d",x_out,y_out,z_out);
        $display("PASS: rotate (1,0,0) by +90 degrees around Y -> (0,0,-1)");
        @(negedge clk);
        valid_in=0;
        $finish;
    end
endmodule
