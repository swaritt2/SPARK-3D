`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/06/2026 05:06:51 PM
// Design Name: 
// Module Name: spark3d_pixel_shader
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


module spark3d_pixel_shader# (
    parameter logic [9:0] LIGHT_X = 10'd64,
    parameter logic [9:0] LIGHT_Y = 10'd48,
    parameter int FALLOFF_SHIFT = 9,
    parameter logic [8:0] MIN_ATTENTUATION = 9'd160,
    parameter int ADDR_W = 17
)(
    input logic clk, rst,

    input logic in_valid,
    output logic in_ready,
    
    input logic [9:0] px, py,
    input logic [ADDR_W-1:0] in_addr,
    input logic [11:0] base_color,
    input logic in_clear,
    
    output logic out_valid,
    input logic out_ready,
    
    output logic [ADDR_W-1:0] out_addr,
    output logic [11:0] shaded_color,
    output logic pipeline_empty
    );
    logic [9:0] dx_s1, dy_s1;
    logic [19:0] dx_sq_s2, dy_sq_s2;
    logic [12:0] red_prod, green_prod, blue_prod;
    logic [20:0] dist_sq, falloff;
    logic [8:0] attenuation_next;
    logic [8:0] attenuation_s3;
    logic [ADDR_W-1:0] addr_s1, addr_s2, addr_s3;
    
    logic [11:0] color_s1, color_s2, color_s3;
    
    logic clear_s1, clear_s2, clear_s3;
    
    logic [3:0] valid_pipe;
    logic advance;
    assign advance = !valid_pipe[3] || out_ready;

    assign in_ready = advance && !rst;
    
    assign out_valid = valid_pipe[3] && !rst;
    
    assign pipeline_empty = (valid_pipe == 4'b0000);
    assign dist_sq = dx_sq_s2 + dy_sq_s2;
    assign falloff = dist_sq >> FALLOFF_SHIFT;
    
    always_comb begin
        if (falloff >= (9'd256 - MIN_ATTENTUATION))
            attenuation_next = MIN_ATTENTUATION;
        else
            attenuation_next = 9'd256 - falloff[8:0];
    end
    assign red_prod =
        color_s3[11:8] * attenuation_s3 + 13'd128;
    assign green_prod =
        color_s3[7:4] * attenuation_s3 + 13'd128;   
    assign blue_prod =
        color_s3[3:0] * attenuation_s3 + 13'd128;
        
    always_ff @(posedge clk) begin
        if (rst) begin
            valid_pipe <= 4'b0000;
            out_addr <= '0;
            shaded_color <= '0;
        end
        else if (advance) begin
    
            valid_pipe <= {valid_pipe[2:0], in_valid};
    
            // Stage 1
            if (in_valid) begin
                dx_s1 <= (px >= LIGHT_X) ?
                         (px - LIGHT_X) : (LIGHT_X - px);
            
                dy_s1 <= (py >= LIGHT_Y) ?
                         (py - LIGHT_Y) : (LIGHT_Y - py);
            
                addr_s1 <= in_addr;
                color_s1 <= base_color;
                clear_s1 <= in_clear;
            end
            // Stage 2
            if (valid_pipe[0]) begin
                dx_sq_s2 <= dx_s1 * dx_s1;
                dy_sq_s2 <= dy_s1 * dy_s1;
            
                addr_s2 <= addr_s1;
                color_s2 <= color_s1;
                clear_s2 <= clear_s1;
            end
            // Stage 3
            if (valid_pipe[1]) begin
                attenuation_s3 <= attenuation_next;
            
                addr_s3 <= addr_s2;
                color_s3 <= color_s2;
                clear_s3 <= clear_s2;
            end
            // Stage 4
            if (valid_pipe[2]) begin
                out_addr <= addr_s3;
            
                if (clear_s3)
                    shaded_color <= color_s3;
                else
                    shaded_color <= {
                        red_prod[11:8],
                        green_prod[11:8],
                        blue_prod[11:8]
                    };
            end
        end
    end
endmodule
