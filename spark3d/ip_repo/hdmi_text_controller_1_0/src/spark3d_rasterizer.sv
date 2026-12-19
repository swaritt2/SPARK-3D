//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/16/2026 05:32:23 AM
// Design Name: 
// Module Name: spark3d_rasterizer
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
module spark3d_rasterizer #(
    parameter int WIDTH = 320,
    parameter int HEIGHT = 240,
    parameter int ADDR_W = $clog2(WIDTH*HEIGHT)
) (
    input  logic                  clk,
    input  logic                  rst,
    input  logic                  start,
    input  logic                  clear_first,
    input  logic                  fb_ready,
    input  logic signed [11:0]            x0, y0, x1, y1, x2, y2,
    input  logic [11:0]           triangle_color,
    input  logic [11:0]           background_color,
    output logic                  busy,
    output logic                  done,
    output logic                  fb_we,
    output logic [ADDR_W-1:0]     fb_addr,
    output logic [11:0]           fb_wdata,
    output logic [31:0]           render_cycles
);
    typedef enum logic [2:0] {
        IDLE, CLEAR, DRAW, INIT, CULL, DRAIN
    } state_t;
    state_t state;
    
    logic [9:0] px, py;
    logic [11:0] triangle_q, background_q;
    logic clear_first_q;
    logic pixel_stall;
    logic shader_in_valid;
    logic shader_in_ready;
    logic shader_empty;
    logic shader_in_clear;
    
    logic [ADDR_W-1:0] shader_in_addr;
    logic [11:0] shader_in_color;
    
    // Edge function E(a,b,p) = (px-ax)*(by-ay) - (py-ay)*(bx-ax).
    // Moving one pixel to the right adds dy; moving one row down subtracts dx.
    // This avoids multiplying for every pixel in the inner raster loop.
    logic signed [15:0] dx01, dy01, dx12, dy12, dx20, dy20;
    logic signed [31:0] edge0, edge1, edge2;
    logic signed [31:0] row0, row1, row2;
    logic signed [31:0] area2;
    logic signed [15:0] sx0_q, sy0_q;
    logic signed [15:0] sx1_q, sy1_q;
    logic signed [15:0] sx2_q, sy2_q;
    
    wire signed [15:0] sx0 = $signed(x0);
    wire signed [15:0] sy0 = $signed(y0);
    
    wire signed [15:0] sx1 = $signed(x1);
    wire signed [15:0] sy1 = $signed(y1);
    
    wire signed [15:0] sx2 = $signed(x2);
    wire signed [15:0] sy2 = $signed(y2);
    
    wire front_facing = (area2>0);
    wire signed [15:0] dx01_new = sx1 - sx0;
    wire signed [15:0] dy01_new = sy1 - sy0;
    wire signed [15:0] dx12_new = sx2 - sx1;
    wire signed [15:0] dy12_new = sy2 - sy1;
    wire signed [15:0] dx20_new = sx0 - sx2;
    wire signed [15:0] dy20_new = sy0 - sy2;

    wire signed [31:0] e0_origin = (sy0_q * dx01) - (sx0_q * dy01);
    wire signed [31:0] e1_origin = (sy1_q * dx12) - (sx1_q * dy12);
    wire signed [31:0] e2_origin = (sy2_q * dx20) - (sx2_q * dy20);
    wire signed [31:0] signed_area =
                (dy20 * dx01) - (dx20 * dy01);
    logic inside_triangle;
    always_comb begin
        inside_triangle = 1'b0;
        if (area2 > 0)
            inside_triangle = (edge0 >= 0) && (edge1 >= 0) && (edge2 >= 0);
        else if (area2 < 0)
            inside_triangle = (edge0 <= 0) && (edge1 <= 0) && (edge2 <= 0);
        // Zero-area (degenerate) triangle never draws.
    end

    assign busy = (state != IDLE);
    assign shader_in_valid = !rst && ((state == CLEAR) || ((state == DRAW) && inside_triangle));    
    assign shader_in_addr = ADDR_W'((py * WIDTH) + px);    
    assign shader_in_clear = (state == CLEAR);   
    assign shader_in_color = shader_in_clear ? background_q : triangle_q;   
    assign pixel_stall = shader_in_valid && !shader_in_ready;
    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            px <= 0;
            py <= 0;
            done <= 1'b0;
            render_cycles <= '0;
            triangle_q <= '0;
            background_q <= '0;
            dx01 <= '0; dy01 <= '0;
            dx12 <= '0; dy12 <= '0;
            dx20 <= '0; dy20 <= '0;
            edge0 <= '0; edge1 <= '0; edge2 <= '0;
            row0 <= '0; row1 <= '0; row2 <= '0;
            area2 <= '0;
            clear_first_q <= 1'b0;
            sx0_q <= '0; sy0_q <= '0;
            sx1_q <= '0; sy1_q <= '0;
            sx2_q <= '0; sy2_q <= '0;
        end else begin
            case (state)
                IDLE: begin
                    if (start) begin
                        state <= INIT;
                        done <= 1'b0;
                        render_cycles <= 0;
                        px <= 0;
                        py <= 0;
                        triangle_q <= triangle_color;
                        background_q <= background_color;
                        dx01 <= dx01_new; dy01 <= dy01_new;
                        dx12 <= dx12_new; dy12 <= dy12_new;
                        dx20 <= dx20_new; dy20 <= dy20_new;
                        sx0_q <= sx0;
                        sy0_q <= sy0;
                        sx1_q <= sx1;
                        sy1_q <= sy1;
                        sx2_q <= sx2;
                        sy2_q <= sy2;
                        clear_first_q <= clear_first;
                    end
                end
                INIT: begin
                    row0 <= e0_origin; row1 <= e1_origin; row2 <= e2_origin;
                    edge0 <= e0_origin; edge1 <= e1_origin; edge2 <= e2_origin;
                    area2 <= signed_area;
                    state <= CULL;
                end
                CULL: begin
                    if(clear_first_q)
                        state <= CLEAR;
                    else if(front_facing == 1'b1)
                        state <= DRAW;
                    else begin
                        state <= DRAIN;
                    end                 
                end
                CLEAR: begin
                    if(!pixel_stall) begin
                        render_cycles <= render_cycles + 1;               
                        if (px == WIDTH-1) begin
                            px <= 0;
                            if (py == HEIGHT-1) begin
                                py <= 0;             
                                if (front_facing) begin
                                    state <= DRAW;
                                    edge0 <= row0;
                                    edge1 <= row1;
                                    edge2 <= row2;
                                end else begin
                                    state <= DRAIN;
                                end       
                            end else begin
                                py <= py + 1;
                            end     
                        end else begin
                            px <= px + 1;
                        end
                    end
                end
                DRAW: begin
                    if(!pixel_stall) begin
                        render_cycles <= render_cycles + 1;
                        if (px == WIDTH-1) begin
                            px <= 0;
                            row0 <= row0 - dx01;
                            row1 <= row1 - dx12;
                            row2 <= row2 - dx20;
                            edge0 <= row0 - dx01;
                            edge1 <= row1 - dx12;
                            edge2 <= row2 - dx20;
                            if (py == HEIGHT-1) begin
                                py <= 0;
                                state <= DRAIN;
                            end else begin
                                py <= py + 1;
                            end
                            end else begin
                                px <= px + 1;
                                edge0 <= edge0 + dy01;
                                edge1 <= edge1 + dy12;
                                edge2 <= edge2 + dy20;
                            end
                        end
                    end
                    DRAIN: begin
                        if (shader_empty) begin
                            state <= IDLE;
                            done <= 1'b1;
                        end
                    end
                default: state <= IDLE;
            endcase
        end
    end
    spark3d_pixel_shader pixel_shader_inst (
        .clk(clk), .rst(rst), .in_valid(shader_in_valid), .in_ready(shader_in_ready), .px(px), .py(py),
        .in_addr(shader_in_addr), .base_color(shader_in_color), .in_clear(shader_in_clear), 
        .out_valid(fb_we), .out_ready(fb_ready), .out_addr(fb_addr), .shaded_color(fb_wdata), .pipeline_empty(shader_empty));
endmodule
