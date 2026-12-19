`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/02/2026 07:01:15 PM
// Design Name: 
// Module Name: spark3d_line_buffer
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

module spark3d_line_buffer #(
    parameter int DEPTH = 80,
    parameter int ADDR_W = $clog2(DEPTH)
    )(
    input logic wr_clk,
    input logic rd_clk,
    input logic rd_en,
    input logic wr_en,
    input logic [ADDR_W-1:0] wr_addr,
    input logic [63:0] wr_data,

    input logic [ADDR_W-1:0] rd_addr,
    output logic [63:0] rd_data
);

    (* ram_style = "block" *) logic [63:0] memory [0:DEPTH-1];
    always_ff @(posedge wr_clk) begin
        if (wr_en)
            memory[wr_addr] <= wr_data;
    end
    always_ff @(posedge rd_clk) begin
    if(rd_en)
        rd_data <= memory[rd_addr];
    end
endmodule

