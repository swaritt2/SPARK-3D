//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/16/2026 08:42:06 AM
// Design Name: 
// Module Name: spark3d_scanout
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
module spark3d_scanout (
    input  logic          pixel_clk,
    input  logic [9:0]    DrawX,
    input  logic [9:0]    DrawY,
    input  logic          active_video,
    input  logic          hsync_in,
    input  logic          vsync_in,
    output logic [16:0]   fb_rd_addr,
    input  logic [11:0]   fb_rd_data,
    output logic [11:0]   rgb_out,
    output logic          hsync_out,
    output logic          vsync_out,
    output logic          active_video_out
);
    logic [8:0] src_x;
    logic [7:0] src_y;
    assign src_x = DrawX[9:1];
    assign src_y = DrawY[8:1];
    always_comb begin
        fb_rd_addr = active_video ? (17'(src_y * 320 + src_x)) : 17'd0;
    end
    always_ff @(posedge pixel_clk) begin
        active_video_out <= active_video;
        hsync_out <= hsync_in;
        vsync_out <= vsync_in;
    end
    assign rgb_out = active_video_out ? fb_rd_data : 12'h000;
endmodule
