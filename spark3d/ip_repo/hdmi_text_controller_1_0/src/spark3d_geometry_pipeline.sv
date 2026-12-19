`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/28/2026 03:59:27 PM
// Design Name: 
// Module Name: spark3d_geometry_pipeline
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


module spark3d_geometry_pipeline(
    input logic clk, rst,
    input logic [3:0] triangle_index,
    input logic load_start, transform_start,
    input logic [7:0] angle_y, angle_x, angle_z,
    
    output logic load_done, transform_done,
    output logic [11:0] triangle_color,
    output logic signed [11:0] x0, y0, x1, y1, x2, y2,
    input logic signed [15:0] translate_x,
    input logic signed [15:0] translate_y,
    input logic signed [15:0] translate_z,
    input logic [9:0] focal_length
    );
    logic projection_done;
    logic projection_error;
    logic [47:0] loaded_v0, loaded_v1, loaded_v2;
    logic [47:0] rotated_v0, rotated_v1, rotated_v2;
    logic [47:0] loaded_normal;
    logic [47:0] rotated_normal;
    logic [11:0] base_color;
    logic rotation_done;
    spark3d_geometry_loader geometry_loader_inst (
        .clk(clk), .rst(rst), .load_start(load_start), .triangle_index(triangle_index), .load_done(load_done),
        .vertex0_out(loaded_v0), .vertex1_out(loaded_v1), .vertex2_out(loaded_v2),
        .triangle_color_out(base_color),
        .normal_out(loaded_normal));
    
    spark3d_transform transform_inst (
        .clk(clk), .rst(rst), .transform_start(transform_start),
        .angle_y(angle_y), .angle_x(angle_x), .angle_z(angle_z), .vertex0_in(loaded_v0), .vertex1_in(loaded_v1), .vertex2_in(loaded_v2),
        .vertex0_out(rotated_v0), .vertex1_out(rotated_v1), .vertex2_out(rotated_v2),
        .transform_done(rotation_done),
        .normal_in(loaded_normal),
        .normal_out(rotated_normal));

    spark3d_projection projection_inst (
        .clk(clk),
        .rst(rst),
        .start(rotation_done),
    
        .vertex0_in(rotated_v0),
        .vertex1_in(rotated_v1),
        .vertex2_in(rotated_v2),
    
        .translate_x(translate_x),
        .translate_y(translate_y),
        .translate_z(translate_z),
        .focal_length(focal_length),
    
        .x0(x0), .y0(y0),
        .x1(x1), .y1(y1),
        .x2(x2), .y2(y2),
    
        .busy(),
        .done(projection_done),
        .projection_error(projection_error)
    );
    
    spark3d_lighting lighting_inst (.clk(clk), .rst(rst), .start(projection_done),
                                    .normal_data(rotated_normal),
                                    .base_color(base_color),
                                    .shaded_color(triangle_color),
                                    .done(transform_done),
                                    .busy());
    
endmodule
