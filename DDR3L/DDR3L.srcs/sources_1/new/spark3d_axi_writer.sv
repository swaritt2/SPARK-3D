`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/30/2026 05:26:31 PM
// Design Name: 
// Module Name: spark3d_axi_writer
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


module spark3d_axi_writer(
//AI GENERATED:
    // Clock and reset
    input  logic        clk,
    input  logic        rst,
    
    // Internal write-request interface
    input  logic        wr_valid,
    input  logic [31:0] wr_addr,
    input  logic [63:0] wr_data,
    output logic        wr_ready,
    output logic        wr_done,
    output logic        wr_error,
    input  logic [7:0]  wr_strb, 
    // AXI4 Write Address Channel (AW)
    output logic        m_axi_awid,
    output logic [31:0] m_axi_awaddr,
    output logic [7:0]  m_axi_awlen,
    output logic [2:0]  m_axi_awsize,
    output logic [1:0]  m_axi_awburst,
    output logic        m_axi_awlock,
    output logic [3:0]  m_axi_awcache,
    output logic [2:0]  m_axi_awprot,
    output logic [3:0]  m_axi_awqos,
    output logic        m_axi_awvalid,
    input  logic        m_axi_awready,

    // AXI4 Write Data Channel (W)
    output logic [63:0] m_axi_wdata,
    output logic [7:0]  m_axi_wstrb,
    output logic        m_axi_wlast,
    output logic        m_axi_wvalid,
    input  logic        m_axi_wready,

    // AXI4 Write Response Channel (B)
    input  logic        m_axi_bid,
    input  logic [1:0]  m_axi_bresp,
    input  logic        m_axi_bvalid,
    output logic        m_axi_bready
    
    );
    logic [31:0] addr_q;
    logic [63:0] data_q;
    logic [7:0] strb_q;
    typedef enum logic [1:0] {
    IDLE,
    SEND_WRITE,
    WAIT_RESPONSE
    } state_t;
    
    state_t state;
    logic aw_sent, w_sent;
    
    always_ff @(posedge clk) begin
        wr_done  <= 1'b0;
        wr_error <= 1'b0;
        if(rst) begin
            state <= IDLE;
            aw_sent <= 1'b0;
            w_sent <= 1'b0;
        end
        else begin
            case(state)
                IDLE : begin
                    if(wr_valid && wr_ready) begin
                        addr_q <= wr_addr;
                        data_q <= wr_data;
                        strb_q <= wr_strb;
                        aw_sent <= 1'b0;
                        w_sent <= 1'b0;
                        state <= SEND_WRITE;
                    end
                end
                
                SEND_WRITE : begin
                    if (m_axi_awvalid && m_axi_awready)
                        aw_sent <= 1'b1;
                    
                    if (m_axi_wvalid && m_axi_wready)
                        w_sent <= 1'b1;
                    
                    if(aw_sent && w_sent)
                        state <= WAIT_RESPONSE;
                    //else state remains send_write
                end
                WAIT_RESPONSE: begin
                    if (m_axi_bvalid && m_axi_bready) begin
                        wr_done  <= 1'b1;
                        wr_error <= (m_axi_bresp != 2'b00);
                        state    <= IDLE;
                    end
                end
                
                default: state <= IDLE;
            endcase
        end     
    end
    assign wr_ready = (state == IDLE) && !(rst);
    assign m_axi_awid    = 1'b0;
    assign m_axi_awaddr  = addr_q;
    assign m_axi_awlen   = 8'd0;
    assign m_axi_awsize  = 3'd3;
    assign m_axi_awburst = 2'b01;
    assign m_axi_awlock  = 1'b0;
    assign m_axi_awcache = 4'b0011;
    assign m_axi_awprot  = 3'b000;
    assign m_axi_awqos   = 4'b0000;
    
    assign m_axi_awvalid = (state == SEND_WRITE) && !aw_sent && !rst;
    
    // AXI4 Write Data Channel
    assign m_axi_wdata  = data_q;
    assign m_axi_wstrb = strb_q;
    assign m_axi_wlast  = 1'b1;
    
    assign m_axi_wvalid = (state == SEND_WRITE) && !w_sent && !rst;
    // AXI4 Write Response Channel
    assign m_axi_bready = (state == WAIT_RESPONSE) && !rst;
endmodule
