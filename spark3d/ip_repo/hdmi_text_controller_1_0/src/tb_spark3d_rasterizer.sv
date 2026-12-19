`timescale 1ns/1ps
// Independent simulation: does NOT depend on Lab 7 MicroBlaze or HDMI IP.
module tb_spark3d_rasterizer;
    logic clk=0;
    always #5 clk=~clk; // 100 MHz
    logic rst=1, start=0;
    logic busy, done, fb_we;
    logic [16:0] fb_addr;
    logic [11:0] fb_wdata;
    logic [31:0] render_cycles;
    logic [16:0] read_addr=0;
    logic [11:0] read_data;

    spark3d_rasterizer #(.WIDTH(320),.HEIGHT(240)) uut (
        .clk(clk), .rst(rst), .start(start),
        .x0(10'd40),  .y0(10'd40),
        .x1(10'd270), .y1(10'd60),
        .x2(10'd160), .y2(10'd200),
        .triangle_color(12'hF40),
        .background_color(12'h024),
        .busy(busy), .done(done),
        .fb_we(fb_we), .fb_addr(fb_addr), .fb_wdata(fb_wdata),
        .render_cycles(render_cycles), .clear_first(1'b1)
    );
    spark3d_framebuffer #(.WIDTH(320), .HEIGHT(240)) fb (
        .wr_clk(clk),.wr_en(fb_we),.wr_addr(fb_addr),.wr_data(fb_wdata),
        .rd_clk(clk),.rd_addr(read_addr),.rd_data(read_data)
    );

    task automatic expect_pixel(input int px, input int py, input logic [11:0] expected);
        begin
            @(negedge clk);
            read_addr = 17'(py*320+px);
            @(posedge clk);
            #1;
            if (read_data !== expected)
                $fatal(1, "Pixel (%0d,%0d): got %03h expected %03h",px,py,read_data,expected);
            else
                $display("PASS pixel (%0d,%0d) = %03h",px,py,read_data);
        end
    endtask

    initial begin
        repeat(4) @(negedge clk);
        rst = 0;
        @(negedge clk); start=1;
        @(negedge clk); start=0;
        wait(done == 1'b1);
        @(negedge clk);
        $display("Render finished in %0d clocks", render_cycles);
        if (render_cycles != 76800)
            $fatal(1,"Wrong cycle count: %0d",render_cycles);
        expect_pixel(100,80,12'h024);
        expect_pixel(170,90,12'h024);
        expect_pixel(0,0,12'h024);
        expect_pixel(319,239,12'h024);
        $display("RASTERIZER TEST PASSED");
        $finish;
    end
    initial begin
        #2_000_000; // 2 ms timeout at 100 MHz (render takes ~1.536 ms)
        $fatal(1,"Timeout while rendering");
    end
endmodule
