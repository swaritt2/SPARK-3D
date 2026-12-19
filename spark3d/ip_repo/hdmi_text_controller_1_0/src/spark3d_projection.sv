`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/28/2026 01:08:25 AM
// Design Name: 
// Module Name: spark3d_projection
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


module spark3d_projection(
        input logic clk, rst, start,

        input logic [47:0] vertex0_in,
        input logic [47:0] vertex1_in,
        input logic [47:0] vertex2_in,
    
        input logic signed [15:0] translate_x,
        input logic signed [15:0] translate_y,
        input logic signed [15:0] translate_z,
    
        input logic [9:0] focal_length,
    
        output logic signed [11:0] x0, y0,
        output logic signed [11:0] x1, y1,
        output logic signed [11:0] x2, y2,
    
        output logic busy, done,
        output logic projection_error
    );

    logic [1:0] vertex_index;
    logic [47:0] v0_q, v1_q, v2_q, selected_vertex;
    logic signed [15:0] tx_q, ty_q, tz_q;
    logic [9:0] focal_q;
    logic signed [16:0] world_x, world_y, world_z;
    logic signed [17:0] depth_next;
    logic signed [31:0] numerator_x, numerator_y;
    logic [15:0] depth_q;
    logic div_start, div_busy, div_done, div_error;
    logic signed [31:0] div_numerator;
    logic signed [31:0] div_quotient;
    typedef enum logic [3:0] {
        IDLE,
        SELECT_VERTEX,
        CALCULATE,
        START_X,
        WAIT_X,
        START_Y,
        WAIT_Y,
        ABORT,
        FINISHED
    } state_t;
    
   //PARTLY AI GENERATED PROJECTION CONTROL LOGIC

    state_t state;
    logic signed [32:0] screen_x, screen_y;
    assign busy = (state != IDLE);
    assign depth_next = 18'sd1536 - world_z;
    assign div_start = !rst && !div_busy && ((state == START_X) || (state == START_Y));
    assign div_numerator = (state == START_Y) ? numerator_y : numerator_x;
    assign screen_x = 33'sd160 + div_quotient;
    assign screen_y = 33'sd120 - div_quotient;

    always_comb begin
        case (vertex_index)
            2'd0: selected_vertex = v0_q;
            2'd1: selected_vertex = v1_q;
            2'd2: selected_vertex = v2_q;
            default: selected_vertex = 48'd0;
        endcase
    end
    spark3d_divider divider_inst (
        .clk(clk),
        .rst(rst),
        .start(div_start),
    
        .numerator(div_numerator),
        .denominator(depth_q),
    
        .quotient(div_quotient),
        .busy(div_busy),
        .done(div_done),
        .divide_by_zero(div_error)
    );

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            vertex_index <= 2'd0;
            v0_q <= '0;
            v1_q <= '0;
            v2_q <= '0;
            tx_q <= '0;
            ty_q <= '0;
            tz_q <= '0;
            focal_q <= 10'd384;
            world_x <= '0;
            world_y <= '0;
            world_z <= '0;
            numerator_x <= '0;
            numerator_y <= '0;
            depth_q <= '0;
            x0 <= '0;
            y0 <= '0;
            x1 <= '0;
            y1 <= '0;
            x2 <= '0;
            y2 <= '0;
            done <= 1'b0;
            projection_error <= 1'b0;
        end
        else begin
            done <= 1'b0;
            case (state)
                IDLE: begin
                    if (start) begin
                        v0_q <= vertex0_in;
                        v1_q <= vertex1_in;
                        v2_q <= vertex2_in;
                        tx_q <= translate_x;
                        ty_q <= translate_y;
                        tz_q <= translate_z;
                        focal_q <= focal_length;
                        vertex_index <= 2'd0;
                        projection_error <= 1'b0;
                        state <= SELECT_VERTEX;
                    end
                end
                SELECT_VERTEX: begin
                    world_x <= $signed(selected_vertex[47:32]) + tx_q;
                    world_y <= $signed(selected_vertex[31:16]) + ty_q;
                    world_z <= $signed(selected_vertex[15:0]) + tz_q;
                    state <= CALCULATE;
                end
                CALCULATE: begin
                    if (depth_next <= 18'sd0 ||
                        depth_next > 18'sd65535) begin
                        state <= ABORT;
                    end
                    else begin
                        numerator_x <= world_x * $signed({1'b0, focal_q});
                        numerator_y <= world_y * $signed({1'b0, focal_q});
                        depth_q <= depth_next[15:0];
                        state <= START_X;
                    end
                end
                START_X: begin
                    if (!div_busy)
                        state <= WAIT_X;
                end
                WAIT_X: begin
                    if (div_done) begin
                        if (div_error ||
                            screen_x < -33'sd2048 ||
                            screen_x > 33'sd2047) begin
                            state <= ABORT;
                        end
                        else begin
                            case (vertex_index)
                                2'd0: x0 <= screen_x[11:0];
                                2'd1: x1 <= screen_x[11:0];
                                2'd2: x2 <= screen_x[11:0];
                                default: ;
                            endcase
                            state <= START_Y;
                        end
                    end
                end
                START_Y: begin
                    if (!div_busy)
                        state <= WAIT_Y;
                end
                WAIT_Y: begin
                    if (div_done) begin
                        if (div_error ||
                            screen_y < -33'sd2048 ||
                            screen_y > 33'sd2047) begin
                            state <= ABORT;
                        end
                        else begin
                            case (vertex_index)
                                2'd0: y0 <= screen_y[11:0];
                                2'd1: y1 <= screen_y[11:0];
                                2'd2: y2 <= screen_y[11:0];
                                default: ;
                            endcase
                            if (vertex_index == 2'd2) begin
                                state <= FINISHED;
                            end
                            else begin
                                vertex_index <= vertex_index + 1'b1;
                                state <= SELECT_VERTEX;
                            end
                        end
                    end
                end
                ABORT: begin
                    x0 <= '0;
                    y0 <= '0;
                    x1 <= '0;
                    y1 <= '0;
                    x2 <= '0;
                    y2 <= '0;
                    projection_error <= 1'b1;
                    state <= FINISHED;
                end
                FINISHED: begin
                    done <= 1'b1;
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
