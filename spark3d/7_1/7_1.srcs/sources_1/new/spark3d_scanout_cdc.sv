// AI GENERATED - CDC integration
`timescale 1ns / 1ps

module spark3d_scanout_cdc (

    // HDMI clock domain
    input logic pix_clk,
    input logic pix_rst,

    // MIG clock domain
    input logic mig_clk,
    input logic mig_rst,

    // Scanout controller request interface
    input logic fill_req_valid,
    output logic fill_req_ready,
    input logic fill_req_bank,
    input logic [7:0] fill_req_row,
    input logic [31:0] fill_req_base,

    // Scanout controller response interface
    output logic fill_rsp_valid,
    input logic fill_rsp_ready,
    output logic fill_rsp_error,

    // Line fill controller interface
    output logic fill_start,
    output logic fill_bank,
    output logic [7:0] fill_row,
    output logic [31:0] framebuffer_base,

    input logic fill_busy,
    input logic fill_done,
    input logic fill_error
);

    // Request FIFO signals
    logic [40:0] req_din;
    logic [40:0] req_dout;

    logic req_full;
    logic req_empty;
    logic req_wr_en;
    logic req_rd_en;
    logic req_wr_rst_busy;
    logic req_rd_rst_busy;

    // Response FIFO signals
    logic rsp_full;
    logic rsp_empty;
    logic rsp_wr_en;
    logic rsp_rd_en;
    logic rsp_wr_rst_busy;
    logic rsp_rd_rst_busy;

    logic rsp_error_q;

    // Permit only one outstanding request.
    logic pix_pending;

    // Pack the request into one 41-bit word.
    assign req_din = {
        fill_req_base,
        fill_req_row,
        fill_req_bank
    };

    // Unpack the request in the MIG domain.
    assign framebuffer_base = req_dout[40:9];
    assign fill_row = req_dout[8:1];
    assign fill_bank = req_dout[0];

    // ========================================
    // HDMI DOMAIN
    // ========================================

    assign fill_req_ready = !pix_pending &&
                            !req_full &&
                            !req_wr_rst_busy &&
                            !rsp_rd_rst_busy &&
                            !pix_rst;

    assign req_wr_en = fill_req_valid &&
                       fill_req_ready;

    assign fill_rsp_valid = pix_pending &&
                            !rsp_empty &&
                            !rsp_rd_rst_busy &&
                            !pix_rst;

    assign rsp_rd_en = fill_rsp_valid &&
                       fill_rsp_ready;

    always_ff @(posedge pix_clk) begin
        if(pix_rst) begin
            pix_pending <= 1'b0;
        end
        else begin
            if(req_wr_en)
                pix_pending <= 1'b1;
            else if(rsp_rd_en)
                pix_pending <= 1'b0;
        end
    end

    // ========================================
    // MIG DOMAIN
    // ========================================

    typedef enum logic [1:0] {
        IDLE,
        WAIT_FILL,
        SEND_RESPONSE
    } state_t;

    state_t state;

    // Start a fill only when a complete request
    // is available and the fill controller is idle.
    assign fill_start = (state == IDLE) &&
                        !req_empty &&
                        !req_rd_rst_busy &&
                        !rsp_wr_rst_busy &&
                        !fill_busy &&
                        !mig_rst;

    assign req_rd_en = fill_start;

    // Transfer the captured completion status.
    assign rsp_wr_en = (state == SEND_RESPONSE) &&
                       !rsp_full &&
                       !rsp_wr_rst_busy &&
                       !mig_rst;

    always_ff @(posedge mig_clk) begin
        if(mig_rst) begin
            state <= IDLE;
            rsp_error_q <= 1'b0;
        end
        else begin
            case(state)

                IDLE: begin
                    if(fill_start)
                        state <= WAIT_FILL;
                end

                WAIT_FILL: begin
                    if(fill_done) begin
                        rsp_error_q <= fill_error;
                        state <= SEND_RESPONSE;
                    end
                end

                SEND_RESPONSE: begin
                    if(rsp_wr_en)
                        state <= IDLE;
                end

                default: state <= IDLE;

            endcase
        end
    end

    // ========================================
    // REQUEST FIFO: HDMI -> MIG
    // ========================================

    xpm_fifo_async #(
        .FIFO_MEMORY_TYPE("distributed"),
        .FIFO_WRITE_DEPTH(16),
        .WRITE_DATA_WIDTH(41),
        .READ_DATA_WIDTH(41),

        .READ_MODE("fwft"),
        .FIFO_READ_LATENCY(0),

        .CDC_SYNC_STAGES(2),
        .RELATED_CLOCKS(0),

        .ECC_MODE("no_ecc"),
        .DOUT_RESET_VALUE("0"),
        .FULL_RESET_VALUE(0),

        .PROG_EMPTY_THRESH(10),
        .PROG_FULL_THRESH(10),

        .WR_DATA_COUNT_WIDTH(5),
        .RD_DATA_COUNT_WIDTH(5),

        .USE_ADV_FEATURES("0000"),
        .SIM_ASSERT_CHK(1),
        .WAKEUP_TIME(0)
    ) u_request_fifo (

        .rst(pix_rst),

        .wr_clk(pix_clk),
        .din(req_din),
        .wr_en(req_wr_en),
        .full(req_full),
        .wr_rst_busy(req_wr_rst_busy),

        .rd_clk(mig_clk),
        .dout(req_dout),
        .rd_en(req_rd_en),
        .empty(req_empty),
        .rd_rst_busy(req_rd_rst_busy),

        .sleep(1'b0),
        .injectsbiterr(1'b0),
        .injectdbiterr(1'b0)
    );

    // ========================================
    // RESPONSE FIFO: MIG -> HDMI
    // ========================================

    xpm_fifo_async #(
        .FIFO_MEMORY_TYPE("distributed"),
        .FIFO_WRITE_DEPTH(16),
        .WRITE_DATA_WIDTH(1),
        .READ_DATA_WIDTH(1),

        .READ_MODE("fwft"),
        .FIFO_READ_LATENCY(0),

        .CDC_SYNC_STAGES(2),
        .RELATED_CLOCKS(0),

        .ECC_MODE("no_ecc"),
        .DOUT_RESET_VALUE("0"),
        .FULL_RESET_VALUE(0),

        .PROG_EMPTY_THRESH(10),
        .PROG_FULL_THRESH(10),

        .WR_DATA_COUNT_WIDTH(5),
        .RD_DATA_COUNT_WIDTH(5),

        .USE_ADV_FEATURES("0000"),
        .SIM_ASSERT_CHK(1),
        .WAKEUP_TIME(0)
    ) u_response_fifo (

        .rst(mig_rst),

        .wr_clk(mig_clk),
        .din(rsp_error_q),
        .wr_en(rsp_wr_en),
        .full(rsp_full),
        .wr_rst_busy(rsp_wr_rst_busy),

        .rd_clk(pix_clk),
        .dout(fill_rsp_error),
        .rd_en(rsp_rd_en),
        .empty(rsp_empty),
        .rd_rst_busy(rsp_rd_rst_busy),

        .sleep(1'b0),
        .injectsbiterr(1'b0),
        .injectdbiterr(1'b0)
    );

endmodule   