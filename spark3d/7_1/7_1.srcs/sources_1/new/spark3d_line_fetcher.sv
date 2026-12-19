`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/02/2026 07:11:15 PM
// Design Name: 
// Module Name: spark3d_line_fetcher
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
module spark3d_line_fetcher (
    input logic clk,
    input logic rst,

    // Scanout controller interface
    input logic line_start,
    input logic [31:0] line_addr,

    output logic line_busy,
    output logic line_done,
    output logic line_error,

    // AXI reader request interface
    output logic [31:0] rd_addr,
    output logic [7:0] rd_len,
    output logic rd_valid,
    input logic rd_ready,

    // AXI reader response interface
    input logic [63:0] rd_data,
    input logic rd_data_valid,
    input logic rd_data_last,
    input logic rd_error,
    output logic rd_data_ready,

    // Line buffer write interface
    output logic lb_we,
    output logic [6:0] lb_wr_addr,
    output logic [63:0] lb_wr_data
);

    // Internal registers and counters
    logic [31:0] line_addr_q;
    logic [2:0] burst_index;
    logic [6:0] word_index;
    logic acc_error;
    // FSM state declarations
    typedef enum logic [1:0] {IDLE, REQUEST_BURST, RECEIVE_DATA, DONE} state_t;
    state_t state;

    // Combinational output logic
    assign rd_valid = (state == REQUEST_BURST) && !rst;
    assign rd_len = 8'd15;
    assign rd_addr = line_addr_q + (32'd128 * burst_index);
    assign rd_data_ready = ((state == RECEIVE_DATA) && !rst);
    assign lb_wr_addr = word_index;
    assign lb_wr_data = rd_data;
    assign lb_we = rd_data_valid && rd_data_ready && !rd_error;
    assign line_busy = (state != IDLE) && !rst;
    assign line_done = (state == DONE) && !rst;
    assign line_error = (state == DONE) && acc_error && !rst;
    // Sequential FSM logic
    always_ff @(posedge clk) begin
        if(rst) begin
            state <= IDLE;
            burst_index <= 3'b0;
            word_index <= 7'b0;
            acc_error <= 1'b0;
            line_addr_q <= 32'b0;
        end
        else begin
            case(state)
                IDLE: begin
                    if(line_start) begin
                        state <= REQUEST_BURST;
                        line_addr_q <= line_addr;
                        burst_index <= 3'b0;
                        word_index <= 7'b0;
                        acc_error <= 1'b0;
                    end
                end
                REQUEST_BURST: begin
                     if(rd_valid && rd_ready) begin
                        state <= RECEIVE_DATA;
                    end            
                end 
                RECEIVE_DATA: begin
                    if(rd_data_valid && rd_data_ready) begin
                        if(word_index != 7'd79) begin
                            word_index <= word_index + 1'b1;
                        end
                        acc_error <= rd_error || acc_error;
                        if(rd_data_last) begin
                            if(burst_index == 3'd4 || acc_error || rd_error) begin
                                state <= DONE;
                            end
                            else begin
                                burst_index <= burst_index + 1'b1;
                                state <= REQUEST_BURST;
                            end
                        end
                    end
                 end
                 DONE: begin
                    state <= IDLE;
                end
                
                default: begin
                    state <= IDLE;
                end
            endcase
        end
    end

endmodule