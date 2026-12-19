`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/25/2026 02:35:08 PM
// Design Name: 
// Module Name: spark3d_index_rom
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


module spark3d_index_rom #(
    parameter int NUM_TRIANGLES = 12,
    parameter int ADDR_W = $clog2(NUM_TRIANGLES)
)(
    input logic [ADDR_W-1:0] triangle_index,
    output logic [20:0] triangle_data
    );
    
    logic [20:0] triangle_rom [0:NUM_TRIANGLES - 1];
    assign triangle_data = triangle_rom[triangle_index];
    
    initial begin
    //face Z = -1;
        triangle_rom[0] = {3'd0, 3'd2, 3'd1, 12'hF00};
        triangle_rom[1] = {3'd0, 3'd3, 3'd2, 12'hF00};
    //face Z = 1;
        triangle_rom[2] = {3'd4, 3'd5, 3'd6, 12'h00F};
        triangle_rom[3] = {3'd4, 3'd6, 3'd7, 12'h00F};
    //X = -1
        triangle_rom[4] = {3'd0, 3'd7, 3'd3, 12'hF00};
        triangle_rom[5] = {3'd0, 3'd4, 3'd7, 12'hF00};
    //X = 1
        triangle_rom[6] = {3'd1, 3'd2, 3'd5, 12'h00F}; 
        triangle_rom[7] = {3'd2, 3'd6, 3'd5, 12'h00F}; 
    //Y = =1
        triangle_rom[8] = {3'd0, 3'd5, 3'd4, 12'hF00};
        triangle_rom[9] = {3'd0, 3'd1, 3'd5, 12'hF00};
    //Y = 1
        triangle_rom[10] = {3'd6, 3'd3, 3'd7, 12'h0F0};
        triangle_rom[11] = {3'd6, 3'd2, 3'd3, 12'h0F0};
    end
    
    
endmodule
