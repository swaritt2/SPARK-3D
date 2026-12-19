`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/25/2026 12:52:43 PM
// Design Name: 
// Module Name: spark3d_vertex_rom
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


module spark3d_vertex_rom #(
    parameter int NUM_VERTICES = 8,
    parameter int ADDR_W = $clog2(NUM_VERTICES)
)(
    input logic [ADDR_W-1:0] vertex_index,
    output logic [47:0] vertex_data
    );
    
    logic [47:0] vertex_rom [0:NUM_VERTICES-1];
    assign vertex_data = vertex_rom[vertex_index];
    initial begin
        vertex_rom[0] = {
            -16'sd256,
            -16'sd256,
            -16'sd256
        };
        vertex_rom[1] = {
            16'sd256,
            -16'sd256,
            -16'sd256
        };
        vertex_rom[2] = {
            16'sd256,
            16'sd256,
            -16'sd256
        };
        vertex_rom[3] = {
            -16'sd256,
            16'sd256,
            -16'sd256
        };
        vertex_rom[4] = {
            -16'sd256,
            -16'sd256,
            16'sd256
        };
        vertex_rom[5] = {
            16'sd256,
            -16'sd256,
            16'sd256
        };
        vertex_rom[6] = {
            16'sd256,
            16'sd256,
            16'sd256
        };
        vertex_rom[7] = {
            -16'sd256,
            16'sd256,
            16'sd256
        };
    end
endmodule
