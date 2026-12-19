`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/02/2026 10:39:17 PM
// Design Name: 
// Module Name: spark3d_line_fill_controller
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

module spark3d_line_fill_controller (

    input logic clk,
    input logic rst,

    // Request interface
    input logic fill_start,
    input logic fill_bank,
    input logic [7:0] fill_row,
    input logic [31:0] framebuffer_base,

    output logic fill_busy,
    output logic fill_done,
    output logic fill_error,

    // Line fetcher interface
    output logic line_start,
    output logic [31:0] line_addr,

    input logic line_busy,
    input logic line_done,
    input logic line_error,

    // Incoming write enable from line fetcher
    input logic lb_we,

    // Individual line buffer write enables
    output logic lb_a_we,
    output logic lb_b_we
);

    // Internal registers
    logic [31:0] row_addr;
    logic selected_bank;
    logic error_status;
    
    

    // FSM state declarations
    typedef enum logic [1:0] {IDLE, START_FETCH, WAIT_FETCH, DONE} state_t;
    state_t state;
    // Combinational output logic
    assign line_addr = row_addr;
    assign line_start = (state == START_FETCH) && !line_busy && !rst;
    assign lb_a_we = (state == WAIT_FETCH) && !selected_bank && lb_we && !rst;
    assign lb_b_we = (state == WAIT_FETCH) && selected_bank && lb_we && !rst;
    assign fill_busy = (state != IDLE) && !rst;
    assign fill_done = (state == DONE) && !rst;
    assign fill_error = (state == DONE) && error_status && !rst;
    // Sequential FSM logic
    always_ff @(posedge clk) begin
        if(rst) begin
            row_addr <= '0;
            selected_bank <= '0;
            error_status <= '0;
            state <= IDLE;
        end
        else begin
            case(state)
                IDLE : begin
                    if(fill_start) begin
                        selected_bank <= fill_bank;
                        error_status <= 1'b0;
                        state <= START_FETCH;
                        row_addr <= (fill_row * 32'd640) + framebuffer_base;
                    end
                end 
                START_FETCH : begin
                    if(line_start) begin
                        state <= WAIT_FETCH;
                    end
                end 
                WAIT_FETCH : begin
                    if(line_done) begin
                        error_status <= line_error;
                        state <= DONE;
                    end 
                end 
                DONE : begin
                    state <=IDLE;
                end
                default : state <= IDLE;
            endcase
        end
    end
endmodule
