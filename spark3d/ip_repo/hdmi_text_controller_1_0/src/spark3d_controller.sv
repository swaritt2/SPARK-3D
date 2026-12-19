`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/21/2026 08:34:44 PM
// Design Name: 
// Module Name: spark3d_controller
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


module spark3d_controller #(
    parameter int NUM_TRIANGLES = 12,
    parameter int COUNT_W = $clog2(NUM_TRIANGLES + 1)
)(
    //Clock + Reset
    input logic clk, rst,
    
    //Command to render an entire frame
    input logic frame_start,
    //Status inputs from the rasterizer
    input logic rasterizer_busy, rasterizer_done,
    
    //geometry loader
    input logic load_done, transform_done,
    
    //Control outputs to the rasterizer
    output logic rasterizer_start, clear_first,
    
    //Triangle Selection
    output logic [COUNT_W-1:0] triangle_index,
    
    //GPU Controller Status
    output logic frame_busy, frame_done,
    
    output logic load_start, transform_start
    
);

    typedef enum logic[3:0] {
        IDLE,
        LOAD_TRIANGLE,
        START_TRIANGLE,
        WAIT_BUSY,
        WAIT_DONE,
        WAIT_LOAD,
        START_TRANSFORM,
        WAIT_TRANSFORM,
        NEXT_TRIANGLE,
        FINISHED    
    }   state_t;
    
    state_t state, next_state;
    
    //Triangle Counter Registers
    logic [COUNT_W-1:0] triangles_remaining;
    logic [COUNT_W-1:0] next_triangles_remaining;
    logic [COUNT_W-1:0] next_triangle_index;
    
    
    always_ff @(posedge clk) begin
        if(rst) begin
            state <= IDLE;
            triangle_index <= 0;
            triangles_remaining <= 0;
        end
        else begin
            state <= next_state;
            triangle_index <= next_triangle_index;
            triangles_remaining <= next_triangles_remaining;
        end
    end
    
    always_comb begin
        //default assignments;
        next_state = state;
        next_triangle_index = triangle_index;
        next_triangles_remaining = triangles_remaining;
        rasterizer_start = 1'b0;
        clear_first = 1'b0;
        frame_busy = (state != IDLE) && (state != FINISHED);
        frame_done = 1'b0;
        load_start = 1'b0;
        transform_start = 1'b0;
        case(state)
            IDLE : begin
                if(frame_start == 1'b1) begin
                    next_triangle_index = 0;
                    next_triangles_remaining = NUM_TRIANGLES;
                    next_state = LOAD_TRIANGLE;
                    end
                end    
            LOAD_TRIANGLE : begin
                load_start = 1'b1;
                next_state = WAIT_LOAD;
                end
            START_TRIANGLE : begin
                rasterizer_start = 1'b1;
                next_state = WAIT_BUSY;
                clear_first = (triangle_index == 0);
//                load_start = 1'b1;
            end
            WAIT_LOAD : begin
                if(load_done == 1'b1) next_state = START_TRANSFORM;
            end
            WAIT_BUSY : begin
                if(rasterizer_busy == 1'b1) next_state = WAIT_DONE;
            end
            WAIT_DONE : begin
                if(rasterizer_done == 1'b1) next_state = NEXT_TRIANGLE;
                else next_state = WAIT_DONE;
            end
            START_TRANSFORM : begin
                transform_start = 1'b1;
                next_state = WAIT_TRANSFORM;
            end
            WAIT_TRANSFORM : begin
               if(transform_done) next_state = START_TRIANGLE;
            end
            NEXT_TRIANGLE : begin
                next_triangles_remaining = triangles_remaining - 1'b1;
                if(triangles_remaining > 1) begin
                    next_triangle_index = next_triangle_index + 1'b1;
                    next_state = LOAD_TRIANGLE;
                end
                else begin
                    //Finished rendering the frame
                    next_state = FINISHED;
                end
            end
            FINISHED : begin
                frame_done = 1'b1;
                next_state = IDLE;
            end            
            default : next_state = IDLE;       
        endcase
    end
    
endmodule
