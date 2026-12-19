`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/29/2026 12:57:30 AM
// Design Name: 
// Module Name: spark3d_rotate_z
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


module spark3d_rotate_z(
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

    logic signed [31:0] xc, ys, yc, xs, xc_p, ys_p, yc_p, xs_p;
    logic signed [32:0] sum_x, sum_y;
    logic signed [15:0] z_q;
    logic valid_q;
    always_comb begin
        xc = x_in * cos_q14;
        ys = y_in * sin_q14;
        yc = y_in * cos_q14;
        xs = x_in * sin_q14;
        sum_x = $signed({xc_p[31],xc_p}) - $signed({ys_p[31],ys_p});
        sum_y = $signed({yc_p[31],yc_p}) + $signed({xs_p[31],xs_p});
    end
    always_ff @(posedge clk) begin
        if (rst) begin
            valid_out <= 1'b0;
            valid_q <= 1'b0;
            x_out <= '0;
            y_out <= '0;
            z_out <= '0;
        end else begin
            valid_out <= valid_q;
            valid_q <= valid_in;
            if (valid_in) begin
                xc_p <= xc;
                ys_p <= ys;
                yc_p <= yc;
                xs_p <= xs;
                z_q <= z_in;
            end
            if (valid_q) begin
                x_out <= 16'(sum_x >>> 14);
                z_out <= z_q;
                y_out <= 16'(sum_y >>> 14);
            end
        end
    end
endmodule
