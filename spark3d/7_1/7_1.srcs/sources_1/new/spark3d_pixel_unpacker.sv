// AI GENERATED
`timescale 1ns / 1ps

module spark3d_pixel_unpacker (

    input logic clk,
    input logic rst,

    // Display interface
    input logic [9:0] draw_x,
    input logic display_bank,
    input logic display_valid,

    // Line buffer read interface
    output logic [6:0] lb_rd_addr,
    output logic lb_a_rd_en,
    output logic lb_b_rd_en,

    input logic [63:0] lb_a_rd_data,
    input logic [63:0] lb_b_rd_data,

    // Pixel output
    output logic [11:0] pixel_rgb

);

    logic [1:0] lane_q;
    logic bank_q;
    logic valid_q;

    logic read_valid;
    logic [63:0] selected_word;

    // Prevent invalid addresses during blanking.
    assign read_valid = display_valid &&
                        (draw_x < 10'd640) &&
                        !rst;

    assign lb_rd_addr = read_valid ?
                        draw_x[9:3] : 7'd0;

    // Read only from the bank being displayed.
    assign lb_a_rd_en = read_valid && !display_bank;
    assign lb_b_rd_en = read_valid && display_bank;

    // Delay control signals to match synchronous
    // BRAM read latency.
    always_ff @(posedge clk) begin
        if(rst) begin
            lane_q <= '0;
            bank_q <= 1'b0;
            valid_q <= 1'b0;
        end
        else begin
            lane_q <= draw_x[2:1];
            bank_q <= display_bank;
            valid_q <= read_valid;
        end
    end

    // Select the appropriate line buffer.
    assign selected_word = bank_q ?
                           lb_b_rd_data :
                           lb_a_rd_data;

    // Extract one RGB444 pixel.
    always_comb begin

        pixel_rgb = 12'h000;

        if(valid_q && !rst) begin
            case(lane_q)

                2'd0: pixel_rgb = selected_word[11:0];
                2'd1: pixel_rgb = selected_word[27:16];
                2'd2: pixel_rgb = selected_word[43:32];
                2'd3: pixel_rgb = selected_word[59:48];

                default: pixel_rgb = 12'h000;

            endcase
        end
    end

endmodule