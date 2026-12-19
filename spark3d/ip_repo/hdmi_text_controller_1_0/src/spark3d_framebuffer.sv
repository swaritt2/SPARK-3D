//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/16/2026 06:35:43 AM
// Design Name: 
// Module Name: spark3d_framebuffer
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
module spark3d_framebuffer #(
    parameter int WIDTH = 320,
    parameter int HEIGHT = 240,
    parameter int ADDR_W = $clog2(WIDTH*HEIGHT)
) (
    input  logic                   wr_clk,
    input  logic                   wr_en,
    input  logic [ADDR_W-1:0]      wr_addr,
    input  logic [11:0]            wr_data,
    input  logic                   rd_clk,
    input  logic [ADDR_W-1:0]      rd_addr,
    output logic [11:0]            rd_data
);
//since we prefer memory to be physically implemented as BRAM, we can tell Vivado to synthesize it as such, rather than depending on inferred 
//synthesis. AI suggested

    (* ram_style = "block" *) logic [11:0] memory [0:WIDTH*HEIGHT-1];
    always_ff @(posedge wr_clk) begin
        if (wr_en)
            memory[wr_addr] <= wr_data;
    end
    always_ff @(posedge rd_clk) begin
        rd_data <= memory[rd_addr];
    end
endmodule
