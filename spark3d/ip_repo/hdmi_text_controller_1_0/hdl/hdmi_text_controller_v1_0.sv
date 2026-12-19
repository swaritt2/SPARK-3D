//Provided HDMI_Text_controller_v1_0 for HDMI AXI4 IP 
//Fall 2024 Distribution

//Modified 3/10/24 by Zuofu
//Updated 11/18/24 by Zuofu


`timescale 1 ns / 1 ps

module hdmi_text_controller_v1_0 #
(
    // Parameters of Axi Slave Bus Interface S00_AXI
    // Modify parameters as necessary for access of full VRAM range

    parameter integer C_AXI_DATA_WIDTH	= 32,
    parameter integer C_AXI_ADDR_WIDTH	= 16
    
)
(
    // Users to add ports here
    
    //HDMI
    output logic hdmi_clk_n,
    output logic hdmi_clk_p,
    output logic [2:0] hdmi_tx_n,
    output logic [2:0] hdmi_tx_p,
    
    // User ports ends
    // Do not modify the ports beyond this line


    // Ports of Axi Slave Bus Interface AXI
    input logic  axi_aclk,
    input logic  axi_aresetn,
    input logic [C_AXI_ADDR_WIDTH-1 : 0] axi_awaddr,
    input logic [2 : 0] axi_awprot,
    input logic  axi_awvalid,
    output logic  axi_awready,
    input logic [C_AXI_DATA_WIDTH-1 : 0] axi_wdata,
    input logic [(C_AXI_DATA_WIDTH/8)-1 : 0] axi_wstrb,
    input logic  axi_wvalid,
    output logic  axi_wready,
    output logic [1 : 0] axi_bresp,
    output logic  axi_bvalid,
    input logic  axi_bready,
    input logic [C_AXI_ADDR_WIDTH-1 : 0] axi_araddr,
    input logic [2 : 0] axi_arprot,
    input logic  axi_arvalid,
    output logic  axi_arready,
    output logic [C_AXI_DATA_WIDTH-1 : 0] axi_rdata,
    output logic [1 : 0] axi_rresp,
    output logic  axi_rvalid,
    input logic  axi_rready,
    
    // SPARK-3D external DDR3 framebuffer interface
    output logic        gpu_fb_we,
    output logic [16:0] gpu_fb_addr,
    output logic [11:0] gpu_fb_wdata,
    input  logic        gpu_fb_ready,
    output logic        scan_pix_clk,
    output logic        scan_pix_reset_req,
    output logic [9:0]  scan_draw_x,
    output logic [9:0]  scan_draw_y,
    output logic        scan_video_active,
    
    input logic [11:0]  scan_pixel_rgb,
    input logic         use_ddr_scanout,
    input logic gpu_swap_ready,
    input logic gpu_swap_done,
    input logic gpu_swap_error,
    
    input logic gpu_frame_marker_ready,
    output logic gpu_frame_marker_valid
);

//additional logic variables as necessary to support VGA, and HDMI modules.

// Instantiation of Axi Bus Interface AXI
hdmi_text_controller_v1_0_AXI # ( 
    .C_S_AXI_DATA_WIDTH(C_AXI_DATA_WIDTH),
    .C_S_AXI_ADDR_WIDTH(C_AXI_ADDR_WIDTH)
) hdmi_text_controller_v1_0_AXI_inst (
    .S_AXI_ACLK(axi_aclk),
    .S_AXI_ARESETN(axi_aresetn),
    .S_AXI_AWADDR(axi_awaddr),
    .S_AXI_AWPROT(axi_awprot),
    .S_AXI_AWVALID(axi_awvalid),
    .S_AXI_AWREADY(axi_awready),
    .S_AXI_WDATA(axi_wdata),
    .S_AXI_WSTRB(axi_wstrb),
    .S_AXI_WVALID(axi_wvalid),
    .S_AXI_WREADY(axi_wready),
    .S_AXI_BRESP(axi_bresp),
    .S_AXI_BVALID(axi_bvalid),
    .S_AXI_BREADY(axi_bready),
    .S_AXI_ARADDR(axi_araddr),
    .S_AXI_ARPROT(axi_arprot),
    .S_AXI_ARVALID(axi_arvalid),
    .S_AXI_ARREADY(axi_arready),
    .S_AXI_RDATA(axi_rdata),
    .S_AXI_RRESP(axi_rresp),
    .S_AXI_RVALID(axi_rvalid),
    .S_AXI_RREADY(axi_rready),
    .frame_counter(frame_counter),
    .drawX(drawX), .drawY(drawY),
    .index(index), .character_data(character_data),
    .foreground(foreground), .background(background),
    .pixel_clk(clk_25MHz), .gpu_control(gpu_control)
    
);


//Instiante clocking wizard, VGA sync generator modules, and VGA-HDMI IP here. For a hint, refer to the provided
//top-level from the previous lab. You should get the IP to generate a valid HDMI signal (e.g. blue screen or gradient)
//prior to working on the text drawing.


// User logic ends
    logic  [15:0] character_data;
    logic clk_25MHz;
    logic clk_125MHz;
    logic locked;
    logic reset_ah;
    logic [7:0] character_code;
    logic [11:0] foreground, background;
    logic [9:0] drawX, drawY;
    logic hsync, vsync, vde;
    logic [31:0] frame_counter;
    logic [3:0] red, green, blue;
    //spark 3d signals
    logic [11:0] gpu_rgb;
    logic gpu_hsync, gpu_vsync, gpu_vde;
    logic [31:0] gpu_control;
    
    logic gpu_busy, gpu_done;
    logic [31:0] gpu_cycles;
    assign reset_ah = ~axi_aresetn;
    logic vsync_meta, vsync_curr, vsync_prev;
    assign index = 80* (drawY/16) + (drawX/8);
    logic [7:0] rom_data;
    logic pixel;
    logic [11:0] index;
    logic [9:0] drawX_d1, drawY_d1;
    logic hsync_d1, vsync_d1, vde_d1;
    
//    localparam int NUM_TRIANGLES = 2;
//    localparam int COUNT_W = $clog2(NUM_TRIANGLES + 1);
    localparam int NUM_TRIANGLES = 12;
    localparam int COUNT_W = 4;
    logic [11:0] triangle_color;
    logic [COUNT_W - 1 : 0] triangle_index;   
//    logic [71:0] selected_triangle;
    logic signed [11:0] x0, y0, x1, y1, x2, y2;
    logic rasterizer_start;
    logic clear_first;
    logic frame_busy, frame_done;
    
    // Geometry Pipeline control signals:
    logic load_start, load_done,
          transform_start, transform_done;
          
    logic signed [11:0] projected_x0, projected_y0;
    logic signed [11:0] projected_x1, projected_y1;
    logic signed [11:0] projected_x2, projected_y2;
    logic [11:0] projected_color;
    
    logic anim_frame_start;
    logic [7:0] anim_angle_x, anim_angle_y, anim_angle_z;
          
    logic [11:0] display_rgb;    
    logic [7:0] fps_bcd_gpu;
    logic fps_update;
    
    // CDC source signals
    logic [7:0] fps_src_data = 8'h00;
    logic fps_src_send = 1'b0;
    logic fps_src_rcv;
    
    // CDC destination signals
    logic [7:0] fps_dest_data;
    logic fps_dest_req;
    
    logic [7:0] fps_pending = 8'h00;
    logic [7:0] fps_display_bcd = 8'h00;
    
    logic [11:0] scene_rgb;  
    
    logic signed [15:0] anim_translate_x;
    logic signed [15:0] anim_translate_y;
    logic signed [15:0] anim_translate_z;
    logic [9:0] anim_focal_length;
    
    assign scan_pix_clk = clk_25MHz;
    assign scan_pix_reset_req = reset_ah || !locked;
    assign scan_draw_x = drawX;
    assign scan_draw_y = drawY;
    assign scan_video_active = vde;
    assign scene_rgb = use_ddr_scanout ?
                   scan_pixel_rgb : gpu_rgb;
    always_ff @(posedge clk_25MHz) begin
        drawX_d1 <= drawX;
        drawY_d1 <= drawY;
        hsync_d1 <= hsync;
        vsync_d1 <= vsync;
        vde_d1 <= vde;
    end
    //pipeline register stage
    always_ff @(posedge axi_aclk) begin
        if (reset_ah || !locked) begin
            {x0, y0, x1, y1, x2, y2} <= '0;
            triangle_color <= '0;
        end
        else if (transform_done) begin
            {x0, y0, x1, y1, x2, y2} <=
                {projected_x0, projected_y0,
                 projected_x1, projected_y1,
                 projected_x2, projected_y2};
    
            triangle_color <= projected_color;
        end
    end
    always_ff @(posedge axi_aclk or negedge axi_aresetn) begin
        if(axi_aresetn == 1'b0) begin
        vsync_meta <= 0;
        vsync_curr <= 0;
        vsync_prev <= 0;
        frame_counter <= 0;
        end
        
        else begin
            vsync_meta <= vsync;
            vsync_curr <= vsync_meta;
            vsync_prev <= vsync_curr;
            
            if(vsync_prev && !vsync_curr) frame_counter <= frame_counter + 1;
        end      
    end
    clk_wiz_0 clk_wiz(
        .clk_out1(clk_25MHz),
        .clk_out2(clk_125MHz),
        .reset(reset_ah),
        .locked(locked),
        .clk_in1(axi_aclk)
    );
    vga_controller vga(
        .pixel_clk(clk_25MHz),
        .reset(reset_ah),
        .hs(hsync),
        .vs(vsync),
        .active_nblank(vde),
        .drawX(drawX),
        .drawY(drawY)
    );
    // Start one rendering operation after reset and clock lock
//    always_ff @(posedge axi_aclk or negedge axi_aresetn) begin
//        if (!axi_aresetn) begin
//            gpu_start_pending <= 1'b1;
//            gpu_start <= 1'b0;
//        end
//        else if (!locked) begin
//            gpu_start_pending <= 1'b1;
//            gpu_start <= 1'b0;
//        end
//        else begin
//            gpu_start <= gpu_start_pending;
//            gpu_start_pending <= 1'b0;
//        end
//    end
    
    spark3d_pixel_pipeline gpu (
        .axi_clk(axi_aclk),
        .axi_rst(reset_ah | ~locked),
        .pixel_clk(clk_25MHz),
    
        // Triangle vertices (320x240 coordinates)
        .x0(x0),  .y0(y0),
        .x1(x1), .y1(y1),
        .x2(x2), .y2(y2),
    
        // RGB444 colors
        .triangle_color(triangle_color),
        .background_color(12'h024),
    
        // Existing VGA controller outputs
        .DrawX(drawX),
        .DrawY(drawY),
        .active_video(vde),
        .hsync_in(hsync),
        .vsync_in(vsync),
    
        // Outputs to HDMI
        .rgb_to_hdmi(gpu_rgb),
        .hsync_to_hdmi(gpu_hsync),
        .vsync_to_hdmi(gpu_vsync),
        .active_video_to_hdmi(gpu_vde),
    
        // Hardware status
        .busy(gpu_busy),
        .done(gpu_done),
        .render_cycles(gpu_cycles),
        .start(rasterizer_start),
        .clear_first(clear_first),
        
        // External DDR3 framebuffer interface
        .gpu_fb_we(gpu_fb_we),
        .gpu_fb_addr(gpu_fb_addr),
        .gpu_fb_wdata(gpu_fb_wdata),
        .gpu_fb_ready(gpu_fb_ready)
    );
    //draw the  gradient
//    assign red = drawX[9:6];
//    assign green = drawY[8:5];
//    assign blue = 4'h4;
    
    hdmi_tx_0 vga_to_hdmi (
        .pix_clk(clk_25MHz),
        .pix_clkx5(clk_125MHz),
        .pix_clk_locked(locked),
        .rst(reset_ah),

        .red(display_rgb[11:8]),
        .green(display_rgb[7:4]),
        .blue(display_rgb[3:0]),
        .hsync(hsync_d1),
        .vsync(vsync_d1),
        .vde(vde_d1),

        .aux0_din(4'b0),
        .aux1_din(4'b0),
        .aux2_din(4'b0),
        .ade(1'b0),

        .TMDS_CLK_P(hdmi_clk_p),
        .TMDS_CLK_N(hdmi_clk_n),
        .TMDS_DATA_P(hdmi_tx_p),
        .TMDS_DATA_N(hdmi_tx_n)
    );
    font_rom font_rom(.addr({character_data[14:8], drawY_d1[3:0]}), .data(rom_data));
    
 
    assign pixel = rom_data[7 - drawX_d1[2:0]];
    // GPU framebuffer output -> HDMI RGB444
    assign red   = gpu_rgb[11:8];
    assign green = gpu_rgb[7:4];
    assign blue  = gpu_rgb[3:0];  
    
    
//    assign {x0, y0, x1, y1, x2, y2, triangle_color} = selected_triangle;
    spark3d_controller #(
        .NUM_TRIANGLES(NUM_TRIANGLES),
        .COUNT_W(COUNT_W)
        ) controller (
            .clk(axi_aclk),
            .rst(reset_ah | ~locked),
            .frame_start(anim_frame_start),
            .rasterizer_busy(gpu_busy),
            .rasterizer_done(gpu_done),
            .rasterizer_start(rasterizer_start),
            .clear_first(clear_first),
            .triangle_index(triangle_index),
            .frame_busy(frame_busy),
            .frame_done(frame_done),
            .load_start(load_start),
            .load_done(load_done),
            .transform_start(transform_start),
            .transform_done(transform_done)
        );
      spark3d_geometry_pipeline geometry_pipeline_inst (
            .clk(axi_aclk),
            .rst(reset_ah | ~locked),
            .triangle_index(triangle_index),
            .load_start(load_start),
            .load_done(load_done),
            .transform_start(transform_start),
            .transform_done(transform_done),
            //test angle = 45
            .angle_y(anim_angle_y), .angle_x(anim_angle_x), .angle_z(anim_angle_z),
            .triangle_color(projected_color),
            .x0(projected_x0), .y0(projected_y0),
            .x1(projected_x1), .y1(projected_y1),
            .x2(projected_x2), .y2(projected_y2),
            .translate_x(anim_translate_x),
            .translate_y(anim_translate_y),
            .translate_z(anim_translate_z),
            .focal_length(anim_focal_length)
            );
//    spark3d_triangle_rom #(
//        .NUM_TRIANGLES(NUM_TRIANGLES),
//        .COUNT_W(COUNT_W)
//        ) rom (
//        .triangle_index(triangle_index),
//        .triangle_data(selected_triangle)
//        );
       spark3d_animation_controller animation_controller_inst (
        .clk(axi_aclk),
        .rst(reset_ah | ~locked),
    
        .frame_done(frame_done),
        .frame_busy(frame_busy),
        .frame_start(anim_frame_start),
    
        .swap_ready(gpu_swap_ready),
        .swap_done(gpu_swap_done),
        .swap_error(gpu_swap_error),
    
        .frame_marker_ready(gpu_frame_marker_ready),
        .frame_marker_valid(gpu_frame_marker_valid),
    
        .angle_x(anim_angle_x),
        .angle_y(anim_angle_y),
        .angle_z(anim_angle_z),
        .gpu_control(gpu_control),
        .translate_x(anim_translate_x),
        .translate_y(anim_translate_y),
        .translate_z(anim_translate_z),
        .focal_length(anim_focal_length)
        );
    
    spark3d_fps_counter #(
        .CLOCK_HZ(100_000_000)
    ) fps_counter_inst (
        .clk(axi_aclk),
        .rst(reset_ah | ~locked),
        .frame_presented(gpu_swap_done),
        .fps_bcd(fps_bcd_gpu),
        .fps_update(fps_update)
    );
    always_ff @(posedge axi_aclk) begin
        if (fps_src_send) begin
            if (fps_src_rcv)
                fps_src_send <= 1'b0;
        end
        else if (!fps_src_rcv &&
                 fps_update &&
                 !reset_ah && locked) begin
    
            fps_src_data <= fps_bcd_gpu;
            fps_src_send <= 1'b1;
    
        end
    end
    xpm_cdc_handshake #(
        .DEST_EXT_HSK(0),
        .DEST_SYNC_FF(4),
        .SRC_SYNC_FF(4),
        .INIT_SYNC_FF(1),
        .SIM_ASSERT_CHK(1),
        .WIDTH(8)
    ) fps_cdc_inst (
        .src_clk(axi_aclk),
        .src_in(fps_src_data),
        .src_send(fps_src_send),
        .src_rcv(fps_src_rcv),
    
        .dest_clk(clk_25MHz),
        .dest_out(fps_dest_data),
        .dest_req(fps_dest_req),
        .dest_ack(1'b0)
    );
    always_ff @(posedge clk_25MHz) begin
        if (fps_dest_req)
            fps_pending <= fps_dest_data;
    
        if ((drawX == 10'd0) &&
            (drawY == 10'd480))
            fps_display_bcd <= fps_pending;
    end
    spark3d_debug_overlay debug_overlay_inst (
        .draw_x(drawX_d1),
        .draw_y(drawY_d1),
        .video_active(vde_d1),
        .fps_bcd(fps_display_bcd),
        .scene_rgb(scene_rgb),
        .display_rgb(display_rgb)
    );
endmodule
