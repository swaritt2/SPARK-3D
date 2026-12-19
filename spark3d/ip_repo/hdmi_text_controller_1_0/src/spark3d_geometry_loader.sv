`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/26/2026 08:49:56 PM
// Design Name: 
// Module Name: spark3d_geometry_loader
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


module spark3d_geometry_loader(
    input logic clk, rst, load_start,
    input logic [3:0] triangle_index,
    output logic load_done,
    output logic [47:0] vertex0_out, vertex1_out, vertex2_out,
    output logic [11:0] triangle_color_out,
    output logic [47:0] normal_out
    );
    logic [47:0] vertex0_reg, vertex1_reg, vertex2_reg;
    logic [11:0] triangle_color_reg;
    
    logic [2:0] vertex_addr, vertex_index0, vertex_index1, vertex_index2;
    logic [47:0] vertex_data;
    logic [47:0] normal_data, normal_reg;
    logic [20:0] triangle_data;
    spark3d_vertex_rom vertex_rom_inst (.vertex_index(vertex_addr), .vertex_data(vertex_data));
    spark3d_index_rom index_rom_isnt (.triangle_index(triangle_index), .triangle_data(triangle_data));
    
    spark3d_normal_rom normal_rom_inst (
        .triangle_index(triangle_index),
        .normal_data(normal_data)
    );
    typedef enum logic [2:0] {
        IDLE, START, LOAD0, LOAD1, LOAD2, FINISHED
    } state_t;
    
    state_t state, next_state;
    
    always_comb begin
        vertex_addr = 3'd0;
        case(state)          
            LOAD0: vertex_addr = vertex_index0;
            LOAD1: vertex_addr = vertex_index1;
            LOAD2: vertex_addr = vertex_index2;
            default: ;
        endcase
    end
    
    always_ff @(posedge clk) begin
    
        if(rst == 1'b1) state <= IDLE;
        else begin
            state <= next_state;
            case(state)
                START: begin
                    vertex_index0 <= triangle_data[20:18];
                    vertex_index1 <= triangle_data[17:15];
                    vertex_index2 <= triangle_data[14:12];
                    triangle_color_reg <= triangle_data[11:0];
                    normal_reg <= normal_data;
                end
                
                LOAD0: begin
                    vertex0_reg <= vertex_data;
                end
                LOAD1: begin
                    vertex1_reg <= vertex_data;
                end
                LOAD2: begin
                    vertex2_reg <= vertex_data;
                end
            endcase
        end
    end
    
    always_comb begin
        next_state = state;
        load_done = 1'b0;
        case(state)
            IDLE: begin
                if(load_start == 1'b1) next_state = START;
                else next_state = IDLE;
            end
            START: next_state = LOAD0;
            LOAD0: next_state = LOAD1;
            LOAD1: next_state = LOAD2;
            LOAD2: next_state = FINISHED;
            FINISHED: begin
                next_state = IDLE;
                load_done = 1'b1;
            end
            default: next_state = IDLE;
        endcase
    end
    assign vertex0_out = vertex0_reg;
    assign vertex1_out = vertex1_reg;
    assign vertex2_out = vertex2_reg;
    assign triangle_color_out = triangle_color_reg;
    assign normal_out = normal_reg;
    
endmodule
