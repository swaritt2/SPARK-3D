//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/17/2026 08:23:44 PM
// Design Name: 
// Module Name: spark3d_pixel_pipeline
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
module spark3d_pixel_pipeline (
    input  logic        axi_clk,
    input  logic        axi_rst,
    input  logic        pixel_clk,
    input  logic        start,
    input  logic        clear_first,
    input  logic signed [11:0]  x0, y0, x1, y1, x2, y2,
    input  logic [11:0] triangle_color,
    input  logic [11:0] background_color,
    input  logic [9:0]  DrawX, DrawY,
    input  logic        active_video,
    input  logic        hsync_in, vsync_in,
    output logic [11:0] rgb_to_hdmi,
    output logic        hsync_to_hdmi, vsync_to_hdmi, active_video_to_hdmi,
    output logic        busy, done,
    output logic [31:0] render_cycles,
    
    // External DDR3 framebuffer interface
    output logic        gpu_fb_we,
    output logic [16:0] gpu_fb_addr,
    output logic [11:0] gpu_fb_wdata,
    input  logic        gpu_fb_ready
);
    logic fb_we;
    logic [16:0] fb_wr_addr, fb_rd_addr;
    logic [11:0] fb_wr_data, fb_rd_data;
    assign gpu_fb_we    = fb_we;
    assign gpu_fb_addr  = fb_wr_addr;
    assign gpu_fb_wdata = fb_wr_data;
    
    
    spark3d_rasterizer #(.WIDTH(320), .HEIGHT(240)) rasterizer (
        .clk(axi_clk), .rst(axi_rst), .start(start),
        .x0(x0),.y0(y0), .x1(x1),.y1(y1), .x2(x2),.y2(y2),
        .triangle_color(triangle_color),
        .background_color(background_color),
        .busy(busy), .done(done),
        .fb_we(fb_we), .fb_addr(fb_wr_addr), .fb_wdata(fb_wr_data),
        .render_cycles(render_cycles),
        .clear_first(clear_first),
        .fb_ready(gpu_fb_ready)
    );

    spark3d_framebuffer #(.WIDTH(320), .HEIGHT(240)) framebuffer (
        .wr_clk(axi_clk),
        .wr_en(fb_we && gpu_fb_ready),
        .wr_addr(fb_wr_addr),
        .wr_data(fb_wr_data),
        .rd_clk(pixel_clk), .rd_addr(fb_rd_addr), .rd_data(fb_rd_data)
    );

    spark3d_scanout scanout (
        .pixel_clk(pixel_clk), .DrawX(DrawX), .DrawY(DrawY),
        .active_video(active_video), .hsync_in(hsync_in), .vsync_in(vsync_in),
        .fb_rd_addr(fb_rd_addr), .fb_rd_data(fb_rd_data),
        .rgb_out(rgb_to_hdmi),
        .hsync_out(hsync_to_hdmi), .vsync_out(vsync_to_hdmi),
        .active_video_out(active_video_to_hdmi)
    );
endmodule
