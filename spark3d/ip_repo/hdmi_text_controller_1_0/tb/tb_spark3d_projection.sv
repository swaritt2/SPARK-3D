// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_projection;

    logic clk = 0;
    logic rst, start;

    logic [47:0] vertex0_in;
    logic [47:0] vertex1_in;
    logic [47:0] vertex2_in;

    logic signed [15:0] translate_x;
    logic signed [15:0] translate_y;
    logic signed [15:0] translate_z;

    logic [9:0] focal_length;

    logic signed [11:0] x0, y0;
    logic signed [11:0] x1, y1;
    logic signed [11:0] x2, y2;

    logic busy, done, projection_error;

    integer passed = 0;

    always #5 clk = ~clk;

    spark3d_projection dut (
        .clk(clk),
        .rst(rst),
        .start(start),

        .vertex0_in(vertex0_in),
        .vertex1_in(vertex1_in),
        .vertex2_in(vertex2_in),

        .translate_x(translate_x),
        .translate_y(translate_y),
        .translate_z(translate_z),

        .focal_length(focal_length),

        .x0(x0), .y0(y0),
        .x1(x1), .y1(y1),
        .x2(x2), .y2(y2),

        .busy(busy),
        .done(done),
        .projection_error(projection_error)
    );

    // Pack three signed Q8 coordinates.
    function automatic logic [47:0] pack_vec(
        input integer x, y, z
    );
        return {x[15:0], y[15:0], z[15:0]};
    endfunction

    // Independent mathematical reference model.
    // Division is permitted here because this is
    // simulation-only code.
    task automatic reference_vertex(
        input logic [47:0] vertex,
        input integer tx, ty, tz,
        input integer focal,

        output logic signed [11:0] expected_x,
        output logic signed [11:0] expected_y,
        output bit invalid
    );

        integer wx, wy, wz;
        integer depth;
        integer sx, sy;

        wx = $signed(vertex[47:32]);
        wy = $signed(vertex[31:16]);
        wz = $signed(vertex[15:0]);

        wx = wx + tx;
        wy = wy + ty;
        wz = wz + tz;

        depth = 1536 - wz;

        invalid = 0;
        expected_x = 0;
        expected_y = 0;

        if (depth <= 0 || depth > 65535) begin

            invalid = 1;

        end
        else begin

            sx = 160 + (focal * wx) / depth;
            sy = 120 - (focal * wy) / depth;

            if (sx < -2048 || sx > 2047 ||
                sy < -2048 || sy > 2047) begin

                invalid = 1;

            end
            else begin

                expected_x = sx[11:0];
                expected_y = sy[11:0];

            end
        end

    endtask

    task automatic check_projection(
        input string test_name,

        input logic [47:0] v0, v1, v2,

        input integer tx, ty, tz,
        input integer focal,

        input bit verbose = 1
    );

        logic signed [11:0] ex0, ey0;
        logic signed [11:0] ex1, ey1;
        logic signed [11:0] ex2, ey2;

        bit invalid0, invalid1, invalid2;
        bit expected_error;

        integer cycles;

        // Calculate expected output for each vertex.
        reference_vertex(
            v0, tx, ty, tz, focal,
            ex0, ey0, invalid0
        );

        reference_vertex(
            v1, tx, ty, tz, focal,
            ex1, ey1, invalid1
        );

        reference_vertex(
            v2, tx, ty, tz, focal,
            ex2, ey2, invalid2
        );

        expected_error =
            invalid0 || invalid1 || invalid2;

        // Invalid projection must discard
        // the entire triangle.
        if (expected_error) begin
            ex0 = 0;
            ey0 = 0;
            ex1 = 0;
            ey1 = 0;
            ex2 = 0;
            ey2 = 0;
        end

        // Submit projection request.
        @(negedge clk);

        vertex0_in = v0;
        vertex1_in = v1;
        vertex2_in = v2;

        translate_x = tx;
        translate_y = ty;
        translate_z = tz;

        focal_length = focal;

        start = 1'b1;

        @(posedge clk);
        #1;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(1,
                "FAIL: %s - Startup handshake",
                test_name
            );

        // Change external inputs after acceptance.
        // Projection must use its captured operands.
        @(negedge clk);

        vertex0_in = 48'hFFFFFFFFFFFF;
        vertex1_in = 48'hAAAAAAAAAAAA;
        vertex2_in = 48'hBBBBBBBBBBBB;

        translate_x = 16'sd100;
        translate_y = -16'sd100;
        translate_z = 16'sd1500;

        focal_length = 10'd512;

        // Attempt another request while busy.
        start = 1'b1;

        @(posedge clk);
        #1;

        if (busy !== 1'b1 || done !== 1'b0)
            $fatal(1,
                "FAIL: %s - Unexpected busy behavior",
                test_name
            );

        @(negedge clk);
        start = 1'b0;

        cycles = 1;

        // Wait for all six divisions to complete.
        while (done !== 1'b1) begin

            @(posedge clk);
            #1;

            cycles++;

            if (cycles > 300)
                $fatal(1,
                    "FAIL: %s - Projection timeout",
                    test_name
                );

            if (done !== 1'b1 && busy !== 1'b1)
                $fatal(1,
                    "FAIL: %s - Busy deasserted early",
                    test_name
                );

        end

        if (busy !== 1'b0)
            $fatal(1,
                "FAIL: %s - Busy during completion",
                test_name
            );

        if (projection_error !== expected_error)
            $fatal(1,
                "FAIL: %s - Expected error=%b, actual=%b",
                test_name,
                expected_error,
                projection_error
            );

        // Check all six projected coordinates.
        if ({x0, y0, x1, y1, x2, y2} !==
            {ex0, ey0, ex1, ey1, ex2, ey2}) begin

            $display("FAIL: %s", test_name);

            $display(
                "Vertex 0: Expected (%0d,%0d), Actual (%0d,%0d)",
                ex0, ey0, x0, y0
            );

            $display(
                "Vertex 1: Expected (%0d,%0d), Actual (%0d,%0d)",
                ex1, ey1, x1, y1
            );

            $display(
                "Vertex 2: Expected (%0d,%0d), Actual (%0d,%0d)",
                ex2, ey2, x2, y2
            );

            $fatal(1, "Projection mismatch");

        end

        // Done must only remain high for one cycle.
        @(posedge clk);
        #1;

        if (done !== 1'b0 || busy !== 1'b0)
            $fatal(1,
                "FAIL: %s - Done pulse width",
                test_name
            );

        // Coordinates must remain stable while idle.
        if ({x0, y0, x1, y1, x2, y2} !==
            {ex0, ey0, ex1, ey1, ex2, ey2})
            $fatal(1,
                "FAIL: %s - Output stability",
                test_name
            );

        if (projection_error !== expected_error)
            $fatal(1, "FAIL: Error flag stability");

        passed++;

        if (verbose)
            $display(
                "PASS: %s | (%0d,%0d) (%0d,%0d) (%0d,%0d) | Error=%b | Cycles=%0d",
                test_name,
                x0, y0, x1, y1, x2, y2,
                projection_error, cycles
            );

    endtask

    // Random coordinates within the approximate
    // rotated cube's component range.
    function automatic logic [47:0] random_vertex();

        integer x, y, z;

        x = int'($urandom_range(448, 0)) * 2 - 448;
        y = int'($urandom_range(448, 0)) * 2 - 448;
        z = int'($urandom_range(448, 0)) * 2 - 448;

        return pack_vec(x, y, z);

    endfunction

    initial begin

        rst = 1;
        start = 0;

        vertex0_in = 0;
        vertex1_in = 0;
        vertex2_in = 0;

        translate_x = 0;
        translate_y = 0;
        translate_z = 0;

        focal_length = 384;

        repeat (3) @(negedge clk);
        rst = 0;

        // ========================================
        // DIRECTED PROJECTION TESTS
        // ========================================

        check_projection(
            "Basic projection",
            pack_vec(0, 0, 0),
            pack_vec(256, 256, 0),
            pack_vec(-256, -256, 0),
            0, 0, 0, 384
        );

        check_projection(
            "Different vertex depths",
            pack_vec(256, 256, 256),
            pack_vec(256, 256, -256),
            pack_vec(256, 256, 0),
            0, 0, 0, 384
        );

        check_projection(
            "Positive XYZ translation",
            pack_vec(-256, -256, 0),
            pack_vec(256, 256, 0),
            pack_vec(0, 256, 256),
            256, 128, 256, 384
        );

        check_projection(
            "Negative XYZ translation",
            pack_vec(-256, -256, 0),
            pack_vec(256, 256, 0),
            pack_vec(0, 256, 256),
            -256, -128, -256, 384
        );

        check_projection(
            "W movement - closer",
            pack_vec(-256, -256, 256),
            pack_vec(256, -256, 256),
            pack_vec(256, 256, 256),
            0, 0, 512, 384
        );

        check_projection(
            "S movement - farther",
            pack_vec(-256, -256, 256),
            pack_vec(256, -256, 256),
            pack_vec(256, 256, 256),
            0, 0, -512, 384
        );

        check_projection(
            "Minimum zoom",
            pack_vec(-256, -256, 256),
            pack_vec(256, -256, 256),
            pack_vec(256, 256, 256),
            0, 0, 0, 256
        );

        check_projection(
            "Maximum zoom",
            pack_vec(-256, -256, 256),
            pack_vec(256, -256, 256),
            pack_vec(256, 256, 256),
            0, 0, 0, 512
        );

        check_projection(
            "Signed offscreen coordinates",
            pack_vec(-512, 512, 768),
            pack_vec(512, -512, 768),
            pack_vec(0, 0, 0),
            0, 0, 0, 512
        );

        check_projection(
            "Signed division truncation",
            pack_vec(257, -257, 123),
            pack_vec(-257, 257, -123),
            pack_vec(1, -1, 0),
            0, 0, 0, 384
        );

        // ========================================
        // COORDINATE AND DEPTH BOUNDARIES
        // ========================================

        // Exactly -2048 and +2047 are representable.
        check_projection(
            "Valid signed coordinate limits",
            pack_vec(-2208, 2168, 1535),
            pack_vec(1887, -1927, 1535),
            pack_vec(0, 0, 1535),
            0, 0, 0, 1
        );

        // Invalid third vertex must discard the
        // already calculated first two vertices.
        check_projection(
            "Zero depth on third vertex",
            pack_vec(256, 256, 0),
            pack_vec(-256, -256, 0),
            pack_vec(0, 0, 1536),
            0, 0, 0, 384
        );

        check_projection(
            "Vertex behind camera",
            pack_vec(256, 256, 1600),
            pack_vec(0, 0, 0),
            pack_vec(0, 0, 0),
            0, 0, 0, 384
        );

        check_projection(
            "Denominator overflow",
            pack_vec(0, 0, -32768),
            pack_vec(0, 0, 0),
            pack_vec(0, 0, 0),
            0, 0, -32768, 384
        );

        check_projection(
            "Negative X overflow",
            pack_vec(-2209, 0, 1535),
            pack_vec(0, 0, 0),
            pack_vec(0, 0, 0),
            0, 0, 0, 1
        );

        check_projection(
            "Positive X overflow",
            pack_vec(1888, 0, 1535),
            pack_vec(0, 0, 0),
            pack_vec(0, 0, 0),
            0, 0, 0, 1
        );

        check_projection(
            "Negative Y overflow",
            pack_vec(0, 2169, 1535),
            pack_vec(0, 0, 0),
            pack_vec(0, 0, 0),
            0, 0, 0, 1
        );

        check_projection(
            "Positive Y overflow",
            pack_vec(0, -1928, 1535),
            pack_vec(0, 0, 0),
            pack_vec(0, 0, 0),
            0, 0, 0, 1
        );

        $display("PASS: All 18 directed projection tests");

        // ========================================
        // RANDOMIZED REGRESSION
        // ========================================

        for (integer i = 0; i < 256; i++) begin

            check_projection(
                $sformatf("Random projection %0d", i),

                random_vertex(),
                random_vertex(),
                random_vertex(),

                int'($urandom_range(1024, 0)) - 512,
                int'($urandom_range(1024, 0)) - 512,
                int'($urandom_range(1024, 0)) - 512,

                $urandom_range(512, 256),

                0
            );

            if ((i + 1) % 64 == 0)
                $display(
                    "PASS: Randomized projections %0d/256",
                    i + 1
                );

        end

        // ========================================
        // RESET DURING ACTIVE DIVISION
        // ========================================

        @(negedge clk);

        vertex0_in = pack_vec(256, 256, 256);
        vertex1_in = pack_vec(-256, -256, 256);
        vertex2_in = pack_vec(0, 0, 0);

        translate_x = 0;
        translate_y = 0;
        translate_z = 0;

        focal_length = 384;
        start = 1;

        @(negedge clk);
        start = 0;

        repeat (10) @(negedge clk);

        if (busy !== 1'b1)
            $fatal(1, "FAIL: Reset test not active");

        rst = 1;

        @(posedge clk);
        #1;

        if (busy !== 1'b0 ||
            done !== 1'b0 ||
            projection_error !== 1'b0 ||
            {x0, y0, x1, y1, x2, y2} !== 72'b0)
            $fatal(1, "FAIL: Reset during projection");

        @(negedge clk);
        rst = 0;

        // Aborted operation must not produce
        // a delayed completion pulse.
        repeat (40) begin

            @(posedge clk);
            #1;

            if (done !== 1'b0 || busy !== 1'b0)
                $fatal(1, "FAIL: Stale completion after reset");

        end

        $display("PASS: Reset during projection");

        check_projection(
            "Reset recovery",
            pack_vec(0, 0, 0),
            pack_vec(256, 256, 0),
            pack_vec(-256, -256, 0),
            0, 0, 0, 384
        );

        $display(
            "ALL %0d PROJECTION TRANSACTIONS PASSED",
            passed
        );

        $display("ALL RESET AND CONTROL CHECKS PASSED");

        $finish;

    end

    initial begin
        #2000000;
        $fatal(1, "FAIL: Global simulation timeout");
    end

endmodule