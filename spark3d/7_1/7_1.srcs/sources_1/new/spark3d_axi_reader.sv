`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/01/2026 07:08:10 PM
// Design Name: 
// Module Name: spark3d_axi_reader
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


module spark3d_axi_reader(
    input logic [31:0] rd_addr,
    input logic clk, rst, rd_valid, rd_data_ready,
    
    output logic [63:0] rd_data,
    output logic rd_data_valid,
    output logic rd_error, rd_ready,
    input  logic [7:0] rd_len,
    output logic       rd_data_last,
    output logic [31:0] m_axi_araddr,
    output logic [7:0] m_axi_arlen,
    output logic [2:0] m_axi_arsize,
    output logic [1:0] m_axi_arburst,
    output logic m_axi_arvalid, m_axi_rready,
    
    input logic m_axi_arready,   
    input logic [63:0] m_axi_rdata,
    input logic [1:0] m_axi_rresp,
    input logic m_axi_rlast, m_axi_rvalid
    
    
    );
    logic [31:0] rd_addr_q;
    logic [7:0] rd_len_q;
    typedef enum logic [1:0] {IDLE, SEND_ADDR, WAIT_DATA} state_t;
    state_t state;
    assign m_axi_arlen = rd_len_q;
    assign m_axi_arsize = 3'd3;
    assign m_axi_arburst = 2'b01;
    assign rd_data_last = rd_data_valid && m_axi_rlast;
    always_comb begin
        if(state == IDLE && !rst) 
            rd_ready = 1'b1;
        else 
            rd_ready = 1'b0;
        
        m_axi_araddr = rd_addr_q;
        
        if(state == SEND_ADDR && !rst) 
            m_axi_arvalid = 1'b1;
        else 
            m_axi_arvalid = 1'b0;
            
        rd_data = m_axi_rdata;
        
        if(state == WAIT_DATA && m_axi_rvalid == 1'b1 && !rst) 
            rd_data_valid = 1'b1;
        else
            rd_data_valid = 1'b0;
        
        if(state == WAIT_DATA && rd_data_ready == 1'b1 && !rst)
            m_axi_rready = 1'b1;
        else
            m_axi_rready = 1'b0;
        
        if(rd_data_valid == 1'b1 && (m_axi_rresp == 2'b10 || m_axi_rresp == 2'b11))
            rd_error = 1'b1;
        else
            rd_error = 1'b0;
    end
    always_ff @(posedge clk) begin
        if(rst) begin
            rd_len_q <= 8'd0;
            state <= IDLE;
            rd_addr_q <= 32'b0;
        end
        else begin
            case(state)
                IDLE: begin
                    if(rd_valid == 1'b1 && rd_ready == 1'b1) begin
                        rd_addr_q <= rd_addr;
                        state <= SEND_ADDR;
                        rd_len_q <= rd_len;
                    end
                end
                
                SEND_ADDR : begin
                    if(m_axi_arvalid == 1'b1 && m_axi_arready == 1'b1) begin
                        state <= WAIT_DATA;                  
                    end
                end
                WAIT_DATA : begin
                    if(m_axi_rvalid && m_axi_rready && m_axi_rlast) begin
                        state <= IDLE;
                    end
                end
                default : state <= IDLE;
            endcase
        end
    end
    
endmodule
