`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/27/2026 04:10:42 PM
// Design Name: 
// Module Name: spark3d_transform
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


module spark3d_transform(
        input logic clk, rst, transform_start,
        input logic [7:0] angle_y, angle_x, angle_z,
        input logic [47:0] vertex0_in, vertex1_in, vertex2_in,
        output logic [47:0] vertex0_out, vertex1_out, vertex2_out,
        output logic transform_done,
        input logic [47:0] normal_in,
        output logic [47:0] normal_out
    );
    
    logic signed [15:0] rot_x_in, rot_y_in, rot_z_in, y_rot_x, y_rot_y, y_rot_z, x_rot_x, x_rot_y, x_rot_z;
    logic y_rot_valid, x_rot_valid;
    
    
    //states
    typedef enum logic [3:0] {
        IDLE,
        SEND0, CAPTURE0,
        SEND1, CAPTURE1,
        SEND2, CAPTURE2,
        SEND_NORMAL, CAPTURE_NORMAL,
        FINISHED
    } state_t;
    state_t state, next_state;
    
    logic [47:0] selected_vector;
    assign rot_x_in = $signed(selected_vector[47:32]);
    assign rot_y_in = $signed(selected_vector[31:16]);
    assign rot_z_in = $signed(selected_vector[15:0]);
    logic rot_valid_in, rot_valid_out;
    assign rot_valid_in = (state == SEND0) ||
                          (state == SEND1) ||
                          (state == SEND2) ||
                          (state == SEND_NORMAL);
                          
    logic signed [15:0] rot_x_out, rot_y_out, rot_z_out;
    
    
    spark3d_rotate_y rotate_y_inst (
        .clk(clk),
        .rst(rst),
        
        .angle_index(angle_y),
        
        .valid_in(rot_valid_in),
        .valid_out(y_rot_valid),
        
        .x_in(rot_x_in),
        .y_in(rot_y_in),
        .z_in(rot_z_in),
        
        .x_out(y_rot_x),
        .y_out(y_rot_y),
        .z_out(y_rot_z)
    );
    spark3d_rotate_x rotate_x_inst (
        .clk(clk),
        .rst(rst),
        
        .angle_index(angle_x),
        
        .valid_in(y_rot_valid),
        .valid_out(x_rot_valid),
        
        .x_in(y_rot_x),
        .y_in(y_rot_y),
        .z_in(y_rot_z),
        
        .x_out(x_rot_x),
        .y_out(x_rot_y),
        .z_out(x_rot_z)
    );
    spark3d_rotate_z rotate_z_inst (
        .clk(clk),
        .rst(rst),
        
        .angle_index(angle_z),
        
        .valid_in(x_rot_valid),
        .valid_out(rot_valid_out),
        
        .x_in(x_rot_x),
        .y_in(x_rot_y),
        .z_in(x_rot_z),
        
        .x_out(rot_x_out),
        .y_out(rot_y_out),
        .z_out(rot_z_out)
    );
    
    always_comb begin
        selected_vector = 48'd0;
        case(state)
            SEND0 : selected_vector = vertex0_in;
            SEND1 : selected_vector = vertex1_in;
            SEND2 : selected_vector = vertex2_in;
            SEND_NORMAL : selected_vector = normal_in;
            default: ;
        endcase
    end
    
    always_ff @(posedge clk) begin
        if(rst == 1'b1) begin
            //reset conditions go here
            state <= IDLE;
            vertex0_out <= 48'd0;
            vertex1_out <= 48'd0;
            vertex2_out <= 48'd0;
            normal_out <= 48'd0;
        end
        else begin
            state <= next_state;
            case(state)
                CAPTURE0: begin
                    if(rot_valid_out == 1'b1) vertex0_out <= {rot_x_out, rot_y_out, rot_z_out};
                end
                CAPTURE1: begin
                    if(rot_valid_out == 1'b1) vertex1_out <= {rot_x_out, rot_y_out, rot_z_out};
                end
                CAPTURE2: begin
                    if(rot_valid_out == 1'b1) vertex2_out <= {rot_x_out, rot_y_out, rot_z_out};
                end
                CAPTURE_NORMAL : begin
                    if(rot_valid_out == 1'b1) normal_out <= {rot_x_out, rot_y_out, rot_z_out};
                end
            endcase
        end    
    end
    
    always_comb begin
        next_state = state;
        transform_done = 1'b0;
        case(state)
            IDLE: if(transform_start == 1'b1) next_state = SEND0;
            SEND0: next_state = CAPTURE0;
            CAPTURE0: if(rot_valid_out == 1'b1) next_state = SEND1;
            SEND1: next_state = CAPTURE1;
            CAPTURE1: if(rot_valid_out == 1'b1) next_state = SEND2;
            SEND2: next_state = CAPTURE2;
            CAPTURE2: if(rot_valid_out == 1'b1) next_state = SEND_NORMAL;
            SEND_NORMAL : next_state = CAPTURE_NORMAL;
            CAPTURE_NORMAL : if(rot_valid_out == 1'b1) next_state = FINISHED;
            FINISHED: begin 
                transform_done = 1'b1; 
                next_state = IDLE; 
            end
            default: next_state = IDLE;
        endcase
    end
    
    
endmodule
