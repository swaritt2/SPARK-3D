
`timescale 1ns / 1ps

// ============================================================================
// SPARK-3D DDR3 Partial-Write Test Generator
// AI-GENERATED TEST SUPPORT (ChatGPT, December 2026)
// ============================================================================

module spark3d_ddr_test_generator (
    input  wire        clk,
    input  wire        rst,
    input  wire        calib_done,

    // Write request interface
    output wire        wr_valid,
    output wire [31:0] wr_addr,
    output wire [63:0] wr_data,
    output wire [7:0]  wr_strb,

    // AXI writer response
    input  wire        wr_ready,
    input  wire        wr_done,
    input  wire        wr_error,

    // Test status
    output wire        test_done,
    output wire        test_error
);

    // Test constants
    localparam [31:0] TEST_ADDR = 32'h8000_2010;
    localparam [63:0] FIRST_DATA = 64'h1122_3344_5566_7788;
    localparam [63:0] PIXEL_DATA = 64'h0000_0000_0ABC_0000;

    // FSM states
    localparam [1:0]
        WAIT_CALIB = 2'd0,
        SEND_REQ   = 2'd1,
        WAIT_RESP  = 2'd2,
        FINISHED   = 2'd3;

    reg [1:0] state;

    // 0 = first full write
    // 1 = second partial write
    reg write_index;
    reg error_latched;

    // Write request assignments
    assign wr_addr = TEST_ADDR;

    assign wr_data = write_index
        ? PIXEL_DATA
        : FIRST_DATA;

    assign wr_strb = write_index
        ? 8'h0C
        : 8'hFF;

    assign wr_valid = (state == SEND_REQ) && !rst;

    // Status
    assign test_done  = (state == FINISHED);
    assign test_error = error_latched;

    // FSM
    always @(posedge clk) begin
        if (rst) begin
            state         <= WAIT_CALIB;
            write_index   <= 1'b0;
            error_latched <= 1'b0;
        end
        else begin
            case (state)

                WAIT_CALIB: begin
                    if (calib_done)
                        state <= SEND_REQ;
                end

                SEND_REQ: begin
                    if (wr_valid && wr_ready)
                        state <= WAIT_RESP;
                end

                WAIT_RESP: begin
                    if (wr_done) begin

                        if (wr_error) begin
                            error_latched <= 1'b1;
                            state <= FINISHED;
                        end

                        else if (write_index == 1'b0) begin
                            write_index <= 1'b1;
                            state <= SEND_REQ;
                        end

                        else begin
                            state <= FINISHED;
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
