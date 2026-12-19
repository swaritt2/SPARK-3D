`timescale 1ns / 1ps

// Skeleton and final completion AI assisted
module spark3d_scanout_controller (

    input logic clk,
    input logic rst,
    input logic scanout_enable,
    output logic swap_safe,
    // Display timing interface
    input logic frame_begin,
    input logic row_start,
    input logic row_end,
    input logic video_active,
    input logic [7:0] display_row,

    input logic [31:0] framebuffer_base,

    // Fill request interface (to CDC bridge)
    output logic fill_req_valid,
    input logic fill_req_ready,

    output logic fill_req_bank,
    output logic [7:0] fill_req_row,
    output logic [31:0] fill_req_base,

    // Fill response interface (from CDC bridge)
    input logic fill_rsp_valid,
    output logic fill_rsp_ready,
    input logic fill_rsp_error,

    // Display bank selection
    output logic display_bank,
    output logic display_valid,

    // Debug / error detection
    output logic underflow

);

    // Internal registers
    logic [31:0] frame_base_q;
    logic [7:0] next_row;
    logic [1:0] bank_ready;
    logic frame_enabled;

    logic row_miss;

    // FSM state declarations
    typedef enum logic [1:0] {
        IDLE,
        SEND_REQUEST,
        WAIT_RESPONSE
    } state_t;

    state_t state;

    // Combinational output logic
    assign fill_req_bank = next_row[0];
    assign fill_req_valid = (state == SEND_REQUEST) && !rst;
    assign fill_req_row = next_row;
    assign fill_req_base = frame_base_q;
    assign fill_rsp_ready = (state == WAIT_RESPONSE) && !rst;

    assign display_bank = display_row[0];
    assign display_valid = bank_ready[display_bank] &&
                           frame_enabled &&
                           video_active &&
                           (display_row < 8'd240) &&
                           !frame_begin &&
                           !rst;
    assign row_miss =
        row_start &&
        !frame_begin &&
        scanout_enable &&
        (!frame_enabled || !bank_ready[display_bank]);
    assign swap_safe =
        frame_begin &&
        (state == IDLE) &&
        !rst;
    // Sequential logic
    always_ff @(posedge clk) begin
        if(rst) begin
            frame_base_q <= '0;
            next_row <= '0;
            bank_ready <= '0;
            frame_enabled <= 1'b0;
            state <= IDLE;
            underflow <= 1'b0;
        end
        else begin
            if (frame_begin) begin
                bank_ready <= 2'b00;
            
                if (state == IDLE) begin
                    frame_base_q  <= framebuffer_base;
                    next_row      <= 8'd0;
                    frame_enabled <= scanout_enable;
                end
                else begin
                    frame_enabled <= 1'b0;
                end
            
            end

            // AI ASSISTED: Underflow protection
            else if(row_miss) begin

                underflow <= 1'b1;
                frame_enabled <= 1'b0;

            end
            else if(frame_enabled &&
                    row_end &&
                    bank_ready[display_bank]) begin

                bank_ready[display_bank] <= 1'b0;

            end
            case(state)

                IDLE: begin

                    if(!frame_begin &&
                       frame_enabled &&
                       !row_miss &&
                       next_row < 8'd240 &&
                       !bank_ready[next_row[0]]) begin

                        state <= SEND_REQUEST;

                    end
                end

                SEND_REQUEST: begin

                    if(fill_req_valid && fill_req_ready) begin
                        state <= WAIT_RESPONSE;
                    end

                end

                WAIT_RESPONSE: begin

                    if(fill_rsp_valid && fill_rsp_ready) begin
                        if(!fill_rsp_error &&
                           frame_enabled &&
                           !frame_begin &&
                           !row_miss) begin

                            bank_ready[next_row[0]] <= 1'b1;
                            next_row <= next_row + 1'b1;

                        end
                        else begin
                            frame_enabled <= 1'b0;
                        end
                        state <= IDLE;
                    end
                end
                default: begin
                    state <= IDLE;
                    frame_enabled <= 1'b0;
                end

            endcase
        end
    end

endmodule