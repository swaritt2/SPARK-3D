`timescale 1ns / 1ps
// =============================================================================
// ECE 385 SPARK-3D - Geometry Pipeline Integration Testbench
// AI-GENERATED TESTBENCH (ChatGPT, November 2026); simulation only.
// This file verifies the student's Geometry Loader -> Transform -> Projection.
// No changes to the synthesizable project modules are required.
//
// Requires these SystemVerilog design sources in the simulation fileset:
//   spark3d_geometry_pipeline.sv, spark3d_geometry_loader.sv,
//   spark3d_vertex_rom.sv, spark3d_index_rom.sv,
//   spark3d_transform.sv, spark3d_rotate_y.sv, spark3d_projection.sv
//
// Assumes the 8-vertex Q8.8 cube ROM and 12-triangle index ROM developed in
// the project. Angle indices: 0=0 deg, 2=45 deg, 4=90 deg.
// Projection: screen_x = 160 + ((x_q8_8 * 64) >>> 8)
//             screen_y = 120 - ((y_q8_8 * 64) >>> 8)
// =============================================================================

module tb_spark3d_geometry_pipeline;
    logic clk = 1'b0;
    always #5 clk = ~clk;  // 100 MHz, 10 ns period

    logic rst = 1'b1;
    logic [3:0] triangle_index = 4'd0;
    logic [3:0] angle_y = 4'd0;
    logic load_start = 1'b0;
    logic transform_start = 1'b0;
    logic load_done, transform_done;
    logic [11:0] triangle_color;
    logic [9:0] x0, y0, x1, y1, x2, y2;

    spark3d_geometry_pipeline dut (
        .clk(clk),
        .rst(rst),
        .triangle_index(triangle_index),
        .load_start(load_start),
        .transform_start(transform_start),
        .angle_y(angle_y),
        .load_done(load_done),
        .transform_done(transform_done),
        .triangle_color(triangle_color),
        .x0(x0), .y0(y0),
        .x1(x1), .y1(y1),
        .x2(x2), .y2(y2)
    );

    int test_count = 0;

    task automatic check_point(
        input string label,
        input logic [9:0] got_x, got_y,
        input logic [9:0] expected_x, expected_y
    );
        if (got_x !== expected_x || got_y !== expected_y) begin
            $fatal(1, "%s: got (%0d,%0d), expected (%0d,%0d)",
                   label, got_x, got_y, expected_x, expected_y);
        end
    endtask

    task automatic run_case(
        input logic [3:0] requested_triangle,
        input logic [3:0] requested_angle,
        input logic [11:0] expected_color,
        input logic [9:0] expected_x0, expected_y0,
        input logic [9:0] expected_x1, expected_y1,
        input logic [9:0] expected_x2, expected_y2
    );
        int elapsed_cycles;
        begin
            // All stimulus changes on falling edges, away from DUT capture edges.
            @(negedge clk);
            if (load_done !== 1'b0 || transform_done !== 1'b0)
                $fatal(1, "Previous operation has not returned to idle");

            triangle_index = requested_triangle;
            angle_y = requested_angle;
            load_start = 1'b1;

            @(negedge clk);
            load_start = 1'b0;  // single-cycle request

            elapsed_cycles = 0;
            while (load_done !== 1'b1 && elapsed_cycles < 20) begin
                @(negedge clk);
                elapsed_cycles++;
            end
            if (load_done !== 1'b1)
                $fatal(1, "Triangle %0d: timeout waiting for load_done", requested_triangle);

            if (triangle_color !== expected_color)
                $fatal(1, "Triangle %0d: color %03h expected %03h",
                       requested_triangle, triangle_color, expected_color);

            // Allow the loader's FINISHED pulse to fall and start transform.
            @(negedge clk);
            if (load_done !== 1'b0)
                $fatal(1, "load_done remained high longer than one cycle");
            transform_start = 1'b1;

            @(negedge clk);
            transform_start = 1'b0;  // single-cycle request

            elapsed_cycles = 0;
            while (transform_done !== 1'b1 && elapsed_cycles < 20) begin
                @(negedge clk);
                elapsed_cycles++;
            end
            if (transform_done !== 1'b1)
                $fatal(1, "Triangle %0d angle %0d: timeout waiting for transform_done",
                       requested_triangle, requested_angle);

            // Projection is combinational; results must be ready when transform_done=1.
            check_point("V0", x0, y0, expected_x0, expected_y0);
            check_point("V1", x1, y1, expected_x1, expected_y1);
            check_point("V2", x2, y2, expected_x2, expected_y2);
            if (triangle_color !== expected_color)
                $fatal(1, "Triangle %0d: color changed during transform", requested_triangle);

            $display("PASS triangle=%0d angle_index=%0d: V0=(%0d,%0d) V1=(%0d,%0d) V2=(%0d,%0d) RGB=%03h",
                     requested_triangle, requested_angle, x0,y0,x1,y1,x2,y2,triangle_color);
            test_count++;

            @(negedge clk);
            if (transform_done !== 1'b0)
                $fatal(1, "transform_done remained high longer than one cycle");
            // A finished result must remain available while no new command is accepted.
            check_point("V0 held", x0, y0, expected_x0, expected_y0);
            check_point("V1 held", x1, y1, expected_x1, expected_y1);
            check_point("V2 held", x2, y2, expected_x2, expected_y2);
        end
    endtask

    initial begin
        repeat (4) @(negedge clk);
        rst = 1'b0;

        // Triangle 0 = (vertex 0, vertex 2, vertex 1), RED.
        // Vertices: V0=(-1,-1,-1); V2=(+1,+1,-1); V1=(+1,-1,-1).
        run_case(4'd0, 4'd0, 12'hF00,
                 10'd96,10'd184,  10'd224,10'd56,  10'd224,10'd184);

        // At 90 deg around Y, x' = z. All three vertices have z=-1.
        run_case(4'd0, 4'd4, 12'hF00,
                 10'd96,10'd184,  10'd96,10'd56,  10'd96,10'd184);

        // At 45 deg, the LUT yields x'=-363 Q8.8 for (-1,-1),
        // so the screen x coordinate is 160 + ((-363*64) >>> 8) = 69.
        run_case(4'd0, 4'd2, 12'hF00,
                 10'd69,10'd184,  10'd160,10'd56, 10'd160,10'd184);

        // Triangle 2 = (vertex 4, vertex 5, vertex 6), BLUE.
        // 45 deg yields projected x = 160 for (-1,+1) and 250 for (+1,+1).
        run_case(4'd2, 4'd2, 12'h00F,
                 10'd160,10'd184, 10'd250,10'd184, 10'd250,10'd56);

        // Triangle 10 = (vertex 6, vertex 3, vertex 7), BLUE.
        // All three lie on y=+1, so their screen y must equal 56.
        run_case(4'd10, 4'd0, 12'h00F,
                 10'd224,10'd56,  10'd96,10'd56,  10'd96,10'd56);

        $display("SPARK3D GEOMETRY PIPELINE TEST PASSED: %0d triangle/angle cases", test_count);
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "Global timeout: geometry pipeline test did not finish");
    end
endmodule
