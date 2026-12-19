`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/06/2026 11:04:40 PM
// Design Name: 
// Module Name: spark3d_divider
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

//AI GENERATED
module spark3d_divider(
    input logic clk, rst,
    input logic start,

    input logic signed [31:0] numerator,
    input logic [15:0] denominator,

    output logic signed [31:0] quotient,
    output logic busy,
    output logic done,
    output logic divide_by_zero
    );
    typedef enum logic [1:0] {
        IDLE,
        DIVIDE,
        FINISH
    } state_t;

    state_t state;

    logic [31:0] work_q, work_next;
    logic [15:0] divisor_q;

    logic [15:0] remainder_q, remainder_next;
    logic [16:0] trial_remainder;
    logic [16:0] trial_difference;

    logic quotient_bit;
    logic negative_q;
    logic error_q;

    logic [4:0] iteration;

    assign busy = (state != IDLE);

    // Restoring division datapath.
    // Shift the next numerator bit into the remainder.
    assign trial_remainder = {
        remainder_q, work_q[31]
    };

    assign trial_difference =
        trial_remainder - {1'b0, divisor_q};

    assign quotient_bit =
        (trial_remainder >= {1'b0, divisor_q});

    // Keep the subtraction only if the divisor fits.
    assign remainder_next = quotient_bit
        ? trial_difference[15:0]
        : trial_remainder[15:0];

    // Shift in the newly calculated quotient bit.
    assign work_next = {
        work_q[30:0], quotient_bit
    };

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;

            work_q <= '0;
            divisor_q <= '0;
            remainder_q <= '0;

            negative_q <= 1'b0;
            error_q <= 1'b0;

            iteration <= '0;
            quotient <= '0;

            done <= 1'b0;
            divide_by_zero <= 1'b0;
        end
        else begin

            done <= 1'b0;

            case (state)

                IDLE: begin
                    if (start) begin

                        // Capture input operands.
                        divisor_q <= denominator;

                        negative_q <= numerator[31];

                        // Convert numerator to unsigned magnitude.
                        work_q <= numerator[31]
                            ? -$unsigned(numerator)
                            : $unsigned(numerator);

                        remainder_q <= '0;
                        iteration <= '0;

                        error_q <= (denominator == 16'd0);
                        divide_by_zero <= 1'b0;

                        if (denominator == 16'd0)
                            state <= FINISH;
                        else
                            state <= DIVIDE;

                    end
                end

                DIVIDE: begin

                    remainder_q <= remainder_next;
                    work_q <= work_next;

                    // Generate all 32 quotient bits.
                    if (iteration == 5'd31) begin
                        state <= FINISH;
                    end
                    else begin
                        iteration <= iteration + 1'b1;
                    end

                end

                FINISH: begin

                    if (error_q)
                        quotient <= 32'sd0;
                    else if (negative_q)
                        quotient <= -$signed(work_q);
                    else
                        quotient <= $signed(work_q);

                    divide_by_zero <= error_q;

                    done <= 1'b1;
                    state <= IDLE;

                end

                default: state <= IDLE;

            endcase
        end
    end
endmodule
