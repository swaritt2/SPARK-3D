`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/06/2026 11:57:24 AM
// Design Name: 
// Module Name: spark3d_normal_rom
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


module spark3d_normal_rom(
    input logic [3:0] triangle_index,
    output logic [47:0] normal_data
    );
   
   always_comb begin
       case(triangle_index)
           4'd0, 4'd1 : normal_data = {16'sd0, 16'sd0, -16'sd256};
           4'd2, 4'd3 : normal_data = {16'sd0, 16'sd0, 16'sd256};  
           4'd4, 4'd5 : normal_data = {-16'sd256, 16'sd0, 16'sd0};
           4'd6, 4'd7 : normal_data = {16'sd256, 16'sd0, 16'sd0};
           4'd8, 4'd9 : normal_data = {16'sd0, -16'sd256, 16'sd0};
           4'd10, 4'd11 : normal_data = {16'sd0, 16'sd256, 16'sd0};
           default: normal_data = 48'b0;
       endcase
   end
endmodule
