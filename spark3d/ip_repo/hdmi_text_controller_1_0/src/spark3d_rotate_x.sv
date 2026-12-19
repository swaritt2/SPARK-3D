`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/28/2026 11:36:38 PM
// Design Name: 
// Module Name: spark3d_rotate_x
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module spark3d_rotate_x(
    input  logic               clk,
    input  logic               rst,
    input  logic               valid_in,
    input  logic [7:0]         angle_index,
    input  logic signed [15:0] x_in, y_in, z_in,
    output logic               valid_out,
    output logic signed [15:0] x_out, y_out, z_out
    );
    logic signed [15:0] sin_q14, cos_q14;
    spark3d_trig_lut trig_lut_inst (
    .angle_index(angle_index),
    .sin_q14(sin_q14),
    .cos_q14(cos_q14)
    );
    logic signed [31:0] yc, zs, zc, ys;
    logic signed [32:0] sum_y, sum_z;
    always_comb begin
        yc = y_in * cos_q14;
        zs = z_in * sin_q14;
        zc = z_in * cos_q14;
        ys = y_in * sin_q14;
        sum_y = $signed({yc[31],yc}) - $signed({zs[31],zs});
        sum_z = $signed({zc[31],zc}) + $signed({ys[31],ys});
    end
    always_ff @(posedge clk) begin
        if (rst) begin
            valid_out <= 1'b0;
            x_out <= '0;
            y_out <= '0;
            z_out <= '0;
        end else begin
            valid_out <= valid_in;
            if (valid_in) begin
                y_out <= 16'(sum_y >>> 14);
                x_out <= x_in;
                z_out <= 16'(sum_z >>> 14);
            end
        end
    end
endmodule
