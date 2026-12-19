`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/06/2026 09:10:47 PM
// Design Name: 
// Module Name: spark3d_debug_overlay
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


module spark3d_debug_overlay (
    input logic [9:0] draw_x, draw_y,
    input logic video_active,
    input logic [7:0] fps_bcd,
    input logic [11:0] scene_rgb,

    output logic [11:0] display_rgb
);

    logic [6:0] character_code;
    logic [7:0] glyph_row;
    logic overlay_region;
    logic glyph_pixel;
    font_rom font_rom_inst (
        .addr({character_code, draw_y[3:0]}),
        .data(glyph_row)
    );
    assign overlay_region =
        video_active &&
        (draw_x >= 10'd8) &&
        (draw_x < 10'd64) &&
        (draw_y >= 10'd16) &&
        (draw_y < 10'd32);
    
    assign glyph_pixel =
        glyph_row[7 - draw_x[2:0]];
    
    assign display_rgb =
        (overlay_region && glyph_pixel)
        ? 12'hFFF
        : scene_rgb;
    always_comb begin
        case (draw_x[9:3])
            7'd1: character_code = 7'h46;
            7'd2: character_code = 7'h50;
            7'd3: character_code = 7'h53;
            7'd4: character_code = 7'h3A;
            7'd5: character_code = 7'h20;
            7'd6: character_code = 7'h30 + fps_bcd[7:4];
            7'd7: character_code = 7'h30 + fps_bcd[3:0];
            default: character_code = 7'h20;
        endcase
    end
endmodule
