`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/06/2026 08:31:02 PM
// Design Name: 
// Module Name: spark3d_fps_counter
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


module spark3d_fps_counter #(
    parameter int CLOCK_HZ = 100_000_000
)(
    input logic clk, rst,
    input logic frame_presented,

    output logic [7:0] fps_bcd,
    output logic fps_update
);

    localparam int TIMER_W =
        (CLOCK_HZ > 1) ? $clog2(CLOCK_HZ) : 1;

    logic [TIMER_W-1:0] timer;
    logic [7:0] count_bcd, count_next;

    always_comb begin
        count_next = count_bcd;
        if (frame_presented && count_bcd != 8'h99) begin
            if (count_bcd[3:0] == 4'd9) begin
                count_next[3:0] = 4'd0;
                count_next[7:4] = count_bcd[7:4] + 4'd1;
            end
            else begin
                count_next[3:0] = count_bcd[3:0] + 4'd1;
            end
        end
    end
    
    always_ff @(posedge clk) begin
        if (rst) begin
            timer <= '0;
            count_bcd <= 8'h00;
            fps_bcd <= 8'h00;
            fps_update <= 1'b0;
        end
        else begin
            fps_update <= 1'b0;
    
            if (timer == CLOCK_HZ - 1) begin
                timer <= '0;
                fps_bcd <= count_next;
                count_bcd <= 8'h00;
                fps_update <= 1'b1;
            end
            else begin
                timer <= timer + 1'b1;
                count_bcd <= count_next;
            end
        end
    end
endmodule