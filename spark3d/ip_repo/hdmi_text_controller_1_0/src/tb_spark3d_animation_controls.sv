`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/29/2026 11:34:21 PM
// Design Name: 
// Module Name: spark3d_animation_controller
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


module spark3d_animation_controller #(
    parameter int UPDATE_CYCLES = 1,
    parameter logic [7:0] ANGLE_STEP = 8'd2
)(
    input logic clk, rst,
    input logic frame_done, frame_busy,

    input logic swap_ready,
    input logic swap_done,
    input logic swap_error,

    input logic frame_marker_ready,
    output logic frame_marker_valid,

    output logic frame_start,
    output logic [7:0] angle_x, angle_y, angle_z,
    input logic [31:0] gpu_control,
    
    output logic signed [15:0] translate_x,
    output logic signed [15:0] translate_y,
    output logic signed [15:0] translate_z,
    
    output logic [9:0] focal_length
);

    typedef enum logic [2:0] {
        IDLE,
        START_FRAME,
        WAIT_DONE,
        SEND_MARKER,
        WAIT_SWAP,
        WAIT_INTERVAL,
        HALTED
    } state_t;
    localparam logic signed [15:0] MOVE_STEP = 16'sd8;
    localparam logic [9:0] ZOOM_STEP = 10'd8;
    
    logic reset_seen;
    localparam int TIMER_W =
        (UPDATE_CYCLES > 1) ? $clog2(UPDATE_CYCLES) : 1;

    logic [TIMER_W-1:0] timer;
    logic [7:0] a_x, a_y, a_z;

    state_t state;

    assign frame_marker_valid =
        (state == SEND_MARKER) && !rst;
    assign angle_x = a_x;
    assign angle_y = a_y;
    assign angle_z = a_z;
    //functions are AI generated
    function automatic logic [7:0] rotate_axis(
        input logic [7:0] current,
        input logic [1:0] mode
    );
        case (mode)
            2'b01: return current + ANGLE_STEP;
            2'b10: return current - ANGLE_STEP;
            default: return current;
        endcase
    endfunction
    
    function automatic logic signed [15:0] move_axis(
        input logic signed [15:0] current,
        input logic positive,
        input logic negative
    );
        logic signed [16:0] candidate;
    
        candidate = current;
    
        if (positive && !negative)
            candidate = candidate + MOVE_STEP;
        else if (negative && !positive)
            candidate = candidate - MOVE_STEP;
    
        if (candidate > 17'sd512)
            candidate = 17'sd512;
        else if (candidate < -17'sd512)
            candidate = -17'sd512;
    
        return candidate[15:0];
    endfunction
    
    function automatic logic [9:0] zoom_axis(
        input logic [9:0] current,
        input logic zoom_in,
        input logic zoom_out
    );
        logic signed [11:0] candidate;
    
        candidate = $signed({1'b0, current});
    
        if (zoom_in && !zoom_out)
            candidate = candidate + $signed({1'b0, ZOOM_STEP});
        else if (zoom_out && !zoom_in)
            candidate = candidate - $signed({1'b0, ZOOM_STEP});
    
        if (candidate > 12'sd512)
            candidate = 12'sd512;
        else if (candidate < 12'sd256)
            candidate = 12'sd256;
    
        return candidate[9:0];
    endfunction

    always_ff @(posedge clk) begin
        frame_start <= 1'b0;
        if (rst) begin
            state <= IDLE;
            timer <= '0;
            a_x <= 8'd32;
            a_y <= 8'd32;
            a_z <= 8'd16;
            translate_x <= 16'sd0;
            translate_y <= 16'sd0;
            translate_z <= 16'sd0;
            
            focal_length <= 10'd384;
            
            reset_seen <= 1'b0;
        end
        else if (swap_error) begin
            state <= HALTED;
        end
        else begin
            case (state)
                IDLE: begin
                    if (swap_ready)
                        state <= START_FRAME;
                end
                START_FRAME: begin
                    if (swap_ready && !frame_busy) begin
                        frame_start <= 1'b1;
                        state <= WAIT_DONE;
                    end
                end
                WAIT_DONE: begin
                    if (frame_done)
                        state <= SEND_MARKER;
                end
                SEND_MARKER: begin
                    if (frame_marker_valid &&
                        frame_marker_ready)
                        state <= WAIT_SWAP;
                end
                WAIT_SWAP: begin
                    if (swap_done) begin
                        timer <= '0;
                        state <= WAIT_INTERVAL;
                    end
                end
                WAIT_INTERVAL: begin
                //original function upgraded using AI to support USB inputs
                    if (timer == UPDATE_CYCLES - 1) begin
                
                        // Reset request takes priority
                        if (gpu_control[15] != reset_seen) begin
                
                            reset_seen <= gpu_control[15];
                
                            a_x <= 8'd32;
                            a_y <= 8'd32;
                            a_z <= 8'd16;
                
                            translate_x <= 16'sd0;
                            translate_y <= 16'sd0;
                            translate_z <= 16'sd0;
                
                            focal_length <= 10'd384;
                
                        end
                        else begin
                
                            // XYZ translation
                            translate_x <= move_axis(
                                translate_x,
                                gpu_control[3],
                                gpu_control[2]
                            );
                
                            translate_y <= move_axis(
                                translate_y,
                                gpu_control[4],
                                gpu_control[5]
                            );
                
                            translate_z <= move_axis(
                                translate_z,
                                gpu_control[0],
                                gpu_control[1]
                            );
                
                            // Zoom
                            focal_length <= zoom_axis(
                                focal_length,
                                gpu_control[6],
                                gpu_control[7]
                            );
                
                            // Independent XYZ rotation
                            if (!gpu_control[14]) begin
                                a_x <= rotate_axis(a_x, gpu_control[9:8]);
                                a_y <= rotate_axis(a_y, gpu_control[11:10]);
                                a_z <= rotate_axis(a_z, gpu_control[13:12]);
                            end
                
                        end
                
                        timer <= '0;
                        state <= START_FRAME;
                
                    end
                    else begin
                        timer <= timer + 1'b1;
                    end
                end
                HALTED: begin
                    state <= HALTED;
                end
                default: state <= HALTED;
            endcase
        end
    end
endmodule
