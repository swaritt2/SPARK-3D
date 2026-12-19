
`timescale 1ns / 1ps

// ============================================================================
// SPARK-3D DDR3 Pixel Test Generator
// AI-GENERATED TEST SUPPORT (ChatGPT, December 2026)
//
// Sends four RGB444 pixels to the DDR3 framebuffer.
// Waits for each AXI write response before sending the next pixel.
// ============================================================================

module spark3d_pixel_test_generator (
    input  wire        clk,
    input  wire        rst,
    input  wire        calib_done,

    // Pixel-to-DDR adapter interface
    output wire        fb_we,
    output wire [16:0] fb_addr,
    output reg  [11:0] fb_wdata,
    output wire [31:0] fb_base_addr,
    input  wire        fb_ready,

    // AXI writer completion signals
    input  wire        wr_done,
    input  wire        wr_error,

    // Test status
    output wire        test_done,
    output wire        test_error
);

    localparam [31:0] FRAME_BASE = 32'h8030_0000;

    localparam [1:0]
        WAIT_CALIB = 2'd0,
        SEND_PIXEL = 2'd1,
        WAIT_WRITE = 2'd2,
        FINISHED   = 2'd3;

    reg [1:0] state;
    reg [1:0] pixel_index;
    reg error_latched;

    // Pixel address and framebuffer base
    assign fb_addr = {15'b0, pixel_index};
    assign fb_base_addr = FRAME_BASE;

    // Assert write enable until adapter accepts the pixel
    assign fb_we = (state == SEND_PIXEL) && !rst;

    // Four test colors
    always @(*) begin
        case (pixel_index)
            2'd0: fb_wdata = 12'h123;
            2'd1: fb_wdata = 12'h456;
            2'd2: fb_wdata = 12'h789;
            2'd3: fb_wdata = 12'hABC;
            default: fb_wdata = 12'h000;
        endcase
    end

    // Status outputs
    assign test_done = (state == FINISHED);
    assign test_error = error_latched;

    always @(posedge clk) begin
        if (rst) begin
            state         <= WAIT_CALIB;
            pixel_index   <= 2'd0;
            error_latched <= 1'b0;
        end
        else begin
            case (state)

                WAIT_CALIB: begin
                    if (calib_done)
                        state <= SEND_PIXEL;
                end

                SEND_PIXEL: begin
                    if (fb_we && fb_ready)
                        state <= WAIT_WRITE;
                end

                WAIT_WRITE: begin
                    if (wr_done) begin
                        if (wr_error) begin
                            error_latched <= 1'b1;
                            state <= FINISHED;
                        end
                        else if (pixel_index == 2'd3) begin
                            state <= FINISHED;
                        end
                        else begin
                            pixel_index <= pixel_index + 2'd1;
                            state <= SEND_PIXEL;
                        end
                    end
                end

                FINISHED: begin
                    state <= FINISHED;
                end

                default: begin
                    state <= WAIT_CALIB;
                end

            endcase
        end
    end

endmodule
