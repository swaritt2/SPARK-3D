// AI GENERATED TESTBENCH
`timescale 1ns / 1ps

module tb_spark3d_pixel_shader;

    logic [9:0] px, py;
    logic [11:0] base_color;

    logic [11:0] shaded_color;
    logic [11:0] alternate_color;

    integer passed = 0;

    // Production configuration.
    spark3d_pixel_shader dut (
        .px(px),
        .py(py),
        .base_color(base_color),
        .shaded_color(shaded_color)
    );

    // Alternate configuration to verify parameterization.
    spark3d_pixel_shader #(
        .LIGHT_X(10'd160),
        .LIGHT_Y(10'd120),
        .FALLOFF_SHIFT(7),
        .MIN_ATTENTUATION(9'd96)
    ) alternate_dut (
        .px(px),
        .py(py),
        .base_color(base_color),
        .shaded_color(alternate_color)
    );

    // Independent mathematical reference model.
    function automatic logic [11:0] shade_ref(
        input integer x, y,
        input logic [11:0] color,
        input integer lx, ly,
        input integer shift,
        input integer minimum
    );

        integer dx, dy;
        integer distance_squared;
        integer attenuation;
        integer r, g, b;

        dx = x - lx;
        dy = y - ly;

        distance_squared = dx*dx + dy*dy;

        attenuation = 256 -
            (distance_squared / (2**shift));

        if (attenuation < minimum)
            attenuation = minimum;

        // Round to nearest integer.
        r = (color[11:8]*attenuation + 128)/256;
        g = (color[7:4] *attenuation + 128)/256;
        b = (color[3:0] *attenuation + 128)/256;

        return {r[3:0], g[3:0], b[3:0]};

    endfunction

    task automatic check_pixel(
        input integer x, y,
        input logic [11:0] color
    );

        logic [11:0] expected;
        logic [11:0] expected_alternate;

        px = x;
        py = y;
        base_color = color;

        #1;

        expected = shade_ref(
            x, y, color, 64, 48, 9, 160
        );

        expected_alternate = shade_ref(
            x, y, color, 160, 120, 7, 96
        );

        if (shaded_color !== expected)
            $fatal(1,
                "FAIL: Pixel (%0d,%0d), color=%h, expected=%h, actual=%h",
                x, y, color, expected, shaded_color
            );

        if (alternate_color !== expected_alternate)
            $fatal(1,
                "FAIL: Alternate parameters (%0d,%0d), expected=%h, actual=%h",
                x, y, expected_alternate, alternate_color
            );

        passed++;

    endtask

    initial begin

        // Light source center: no attenuation.
        check_pixel(64, 48, 12'hFFF);

        // Screen corners and center.
        check_pixel(0, 0, 12'hFFF);
        check_pixel(319, 0, 12'hFFF);
        check_pixel(0, 239, 12'hFFF);
        check_pixel(319, 239, 12'hFFF);
        check_pixel(160, 120, 12'hFFF);

        // Independent RGB channels.
        check_pixel(160, 120, 12'hF84);
        check_pixel(160, 120, 12'hABC);

        // Black remains black.
        check_pixel(64, 48, 12'h000);

        // Verify rounding at minimum intensity.
        check_pixel(319, 239, 12'h111);

        // Attenuation clamp boundary.
        check_pixel(285, 48, 12'hFFF);
        check_pixel(286, 48, 12'hFFF);

        // Check symmetry around the light source.
        check_pixel(44, 28, 12'hFFF);
        check_pixel(84, 68, 12'hFFF);

        // Maximum 10-bit coordinates.
        // Tests underflow and intermediate widths.
        check_pixel(1023, 1023, 12'hFFF);

        $display("PASS: All 15 directed shader tests");

        // Sweep every framebuffer coordinate,
        // varying the input RGB444 color.
        for (integer y = 0; y < 240; y++) begin

            for (integer x = 0; x < 320; x++) begin

                check_pixel(
                    x, y,
                    (x*17) ^ (y*31)
                );

            end

            if ((y + 1) % 40 == 0)
                $display(
                    "PASS: Screen rows %0d/240",
                    y + 1
                );

        end

        $display(
            "ALL %0d PIXEL SHADER TEST CASES PASSED",
            passed
        );

        $finish;

    end

    initial begin
        #1000000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule