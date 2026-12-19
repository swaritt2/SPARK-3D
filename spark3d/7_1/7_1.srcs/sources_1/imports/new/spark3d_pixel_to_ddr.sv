`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/30/2026 11:26:42 PM
// Design Name: 
// Module Name: spark3d_pixel_to_ddr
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


module spark3d_pixel_to_ddr(
    input logic fb_we, fifo_in_ready,
    input logic [16:0] fb_addr,
    input logic [11:0] fb_wdata,
    input logic [31:0] fb_base_addr,
    input logic frame_marker_valid,
    output logic frame_marker_ready,

    output logic fb_ready, fifo_in_valid,
    output logic [31:0] fifo_in_addr,
    output logic [63:0] fifo_in_data,
    output logic [7:0] fifo_in_strb
);

    logic select_marker;
    assign select_marker = frame_marker_valid && !fb_we;
    assign fifo_in_valid = fb_we || frame_marker_valid;
    assign fb_ready = fifo_in_ready;
    assign frame_marker_ready = fifo_in_ready && !fb_we;
    assign fifo_in_addr = select_marker ? 32'b0 : fb_base_addr + {14'b0, fb_addr[16:2], 3'b000};
    always_comb begin
        fifo_in_data = 64'b0;
        fifo_in_strb = 8'b0;
        if (!select_marker) begin
            case (fb_addr[1:0])
                2'b00: begin
                    fifo_in_strb = 8'h03;
                    fifo_in_data[15:0] = {4'b0, fb_wdata};
                end
                2'b01: begin
                    fifo_in_strb = 8'h0C;
                    fifo_in_data[31:16] = {4'b0, fb_wdata};
                end
                2'b10: begin
                    fifo_in_strb = 8'h30;
                    fifo_in_data[47:32] = {4'b0, fb_wdata};
                end
                2'b11: begin
                    fifo_in_strb = 8'hC0;
                    fifo_in_data[63:48] = {4'b0, fb_wdata};
                end
            endcase
        end
    end
endmodule
