`timescale 1ns / 1ps

// ============================================================================
// SPARK-3D / ECE 385 - Rasterizer Backpressure Verification
// AI-GENERATED TESTBENCH (ChatGPT, December 2026)
//
// Compares two identical rasterizers:
//   REF:    fb_ready held at 1 (never stalled)
//   STALL:  fb_ready periodically 0 (simulated full write FIFO)
//
// Checks accepted {fb_addr, fb_wdata} sequences, held requests during stalls,
// completion, clear order, and render_cycles. No DDR3 or MIG needed.
// ============================================================================

module tb_spark3d_rasterizer_backpressure;

    // A small framebuffer keeps behavioral simulation fast.
    localparam int WIDTH      = 16;
    localparam int HEIGHT     = 12;
    localparam int PIXELS     = WIDTH * HEIGHT;
    localparam int ADDR_W     = $clog2(PIXELS);
    localparam int MAX_WRITES = 2 * PIXELS + 16;

    localparam logic [11:0] BG_COLOR  = 12'h135;
    localparam logic [11:0] TRI_COLOR = 12'hAC7;

    logic clk = 1'b0;
    always #5 clk = ~clk;  // 100 MHz

    logic rst, start, clear_first;
    logic [9:0] x0, y0, x1, y1, x2, y2;

    logic ref_busy, ref_done, ref_we;
    logic [ADDR_W-1:0] ref_addr;
    logic [11:0] ref_wdata;
    logic [31:0] ref_render_cycles;

    logic stalled_busy, stalled_done, stalled_we;
    logic [ADDR_W-1:0] stalled_addr;
    logic [11:0] stalled_wdata;
    logic [31:0] stalled_render_cycles;
    logic stalled_ready;

    // Independent, changing ready pattern. Inputs are stable within each cycle.
    int unsigned cycle_number = 0;
    always_ff @(posedge clk) begin
        if (rst)
            cycle_number <= 0;
        else
            cycle_number <= cycle_number + 1;
    end
    assign stalled_ready = ((cycle_number % 7) >= 3) &&
                           ((cycle_number % 19) != 5);

    spark3d_rasterizer #(
        .WIDTH(WIDTH), .HEIGHT(HEIGHT), .ADDR_W(ADDR_W)
    ) dut_reference (
        .clk(clk), .rst(rst), .start(start), .clear_first(clear_first),
        .fb_ready(1'b1),
        .x0(x0), .y0(y0), .x1(x1), .y1(y1), .x2(x2), .y2(y2),
        .triangle_color(TRI_COLOR), .background_color(BG_COLOR),
        .busy(ref_busy), .done(ref_done),
        .fb_we(ref_we), .fb_addr(ref_addr), .fb_wdata(ref_wdata),
        .render_cycles(ref_render_cycles)
    );

    spark3d_rasterizer #(
        .WIDTH(WIDTH), .HEIGHT(HEIGHT), .ADDR_W(ADDR_W)
    ) dut_stalled (
        .clk(clk), .rst(rst), .start(start), .clear_first(clear_first),
        .fb_ready(stalled_ready),
        .x0(x0), .y0(y0), .x1(x1), .y1(y1), .x2(x2), .y2(y2),
        .triangle_color(TRI_COLOR), .background_color(BG_COLOR),
        .busy(stalled_busy), .done(stalled_done),
        .fb_we(stalled_we), .fb_addr(stalled_addr),
        .fb_wdata(stalled_wdata),
        .render_cycles(stalled_render_cycles)
    );

    // Record ONLY writes accepted at the rising clock edge.
    logic [ADDR_W-1:0] reference_addresses [0:MAX_WRITES-1];
    logic [ADDR_W-1:0] stalled_addresses   [0:MAX_WRITES-1];
    logic [11:0]       reference_colors    [0:MAX_WRITES-1];
    logic [11:0]       stalled_colors      [0:MAX_WRITES-1];

    int ref_count = 0;
    int stalled_count = 0;
    int stalled_clear_cycles = 0;
    int stalled_draw_cycles = 0;
    int tests_passed = 0;
    bit monitoring = 0;

    // Check that a blocked VALID request remains stable across clock edges.
    bit held_request = 0;
    logic [ADDR_W-1:0] held_addr;
    logic [11:0] held_data;

    always @(posedge clk) begin
        if (rst || !monitoring) begin
            held_request = 0;
        end else begin
            if (held_request) begin
                if (stalled_we !== 1'b1 ||
                    stalled_addr !== held_addr ||
                    stalled_wdata !== held_data)
                    $fatal(1,
                        "Stalled pixel changed: got WE=%b ADDR=%0d DATA=%h, expected WE=1 ADDR=%0d DATA=%h",
                        stalled_we, stalled_addr, stalled_wdata,
                        held_addr, held_data);
            end

            held_request = stalled_we && !stalled_ready;
            if (held_request) begin
                held_addr = stalled_addr;
                held_data = stalled_wdata;
                if (stalled_wdata == BG_COLOR)
                    stalled_clear_cycles++;
                else if (stalled_wdata == TRI_COLOR)
                    stalled_draw_cycles++;
                else
                    $fatal(1, "Unknown pixel color during stall");
            end

            // REF always accepts when WE is high.
            if (ref_we) begin
                if (ref_count >= MAX_WRITES)
                    $fatal(1, "Reference write log overflow");
                if (ref_addr >= PIXELS)
                    $fatal(1, "Reference out-of-range pixel address");
                reference_addresses[ref_count] = ref_addr;
                reference_colors[ref_count] = ref_wdata;
                ref_count++;
            end

            // The stalled rasterizer may advance ONLY on WE && READY.
            if (stalled_we && stalled_ready) begin
                if (stalled_count >= MAX_WRITES)
                    $fatal(1, "Stalled write log overflow");
                if (stalled_addr >= PIXELS)
                    $fatal(1, "Stalled out-of-range pixel address");
                stalled_addresses[stalled_count] = stalled_addr;
                stalled_colors[stalled_count] = stalled_wdata;
                stalled_count++;
            end
        end
    end

    task automatic run_scenario(
        input string scenario_name,
        input bit clear_enable,
        input bit front_facing_triangle
    );
        bit completed;
        int expected_scanned;
        int triangle_writes;
        begin
            $display("--------------------------------------------");
            $display("TEST: %s", scenario_name);

            // Reset both instances before each independent run.
            @(negedge clk);
            monitoring = 0;
            rst = 1;
            start = 0;
            clear_first = clear_enable;
            ref_count = 0;
            stalled_count = 0;
            stalled_clear_cycles = 0;
            stalled_draw_cycles = 0;
            held_request = 0;

            // The positive-winding triangle has signed area > 0.
            x0 = 10'd2; y0 = 10'd2;
            if (front_facing_triangle) begin
                x1 = 10'd2;  y1 = 10'd9;
                x2 = 10'd13; y2 = 10'd2;
            end else begin
                x1 = 10'd13; y1 = 10'd2;
                x2 = 10'd2;  y2 = 10'd9;
            end

            repeat (4) @(negedge clk);
            rst = 0;
            start = 1;
            monitoring = 1;
            @(negedge clk);
            start = 0;

            completed = 0;
            for (int c = 0; c < 4000; c++) begin
                @(negedge clk);
                if (ref_done && stalled_done) begin
                    completed = 1;
                    break;
                end
            end
            if (!completed)
                $fatal(1, "%s: Timeout waiting for BOTH rasterizers to finish", scenario_name);

            // End observation before reading the logs.
            monitoring = 0;

            if (ref_count != stalled_count)
                $fatal(1, "%s: Write count differs: REF=%0d STALL=%0d",
                    scenario_name, ref_count, stalled_count);

            for (int i = 0; i < ref_count; i++) begin
                if (reference_addresses[i] !== stalled_addresses[i] ||
                    reference_colors[i] !== stalled_colors[i])
                    $fatal(1,
                        "%s: Write #%0d mismatch: REF=(%0d,%h), STALL=(%0d,%h)",
                        scenario_name, i,
                        reference_addresses[i], reference_colors[i],
                        stalled_addresses[i], stalled_colors[i]);
            end

            if (ref_render_cycles !== stalled_render_cycles)
                $fatal(1, "%s: render_cycles differs: REF=%0d STALL=%0d",
                    scenario_name, ref_render_cycles, stalled_render_cycles);

            // Independently check expected scanned-pixel count.
            expected_scanned = (clear_enable ? PIXELS : 0) +
                               (front_facing_triangle ? PIXELS : 0);
            if (ref_render_cycles !== expected_scanned)
                $fatal(1, "%s: Expected %0d raster scans, got %0d",
                    scenario_name, expected_scanned, ref_render_cycles);

            // CLEAR must write each framebuffer address exactly once, in order.
            if (clear_enable) begin
                if (ref_count < PIXELS)
                    $fatal(1, "%s: Incomplete framebuffer clear", scenario_name);
                for (int i = 0; i < PIXELS; i++) begin
                    if (reference_addresses[i] !== ADDR_W'(i) ||
                        reference_colors[i] !== BG_COLOR)
                        $fatal(1, "%s: CLEAR mismatch at pixel %0d", scenario_name, i);
                end
            end

            triangle_writes = ref_count - (clear_enable ? PIXELS : 0);
            if (front_facing_triangle && triangle_writes <= 0)
                $fatal(1, "%s: Front-facing triangle never drew any pixels", scenario_name);
            if (!front_facing_triangle && triangle_writes != 0)
                $fatal(1, "%s: Back-facing triangle produced writes", scenario_name);

            // The traffic generator must really have applied backpressure.
            if (clear_enable && stalled_clear_cycles == 0)
                $fatal(1, "%s: No stalls occurred during CLEAR", scenario_name);
            if (front_facing_triangle && stalled_draw_cycles == 0)
                $fatal(1, "%s: No stalls occurred during DRAW", scenario_name);

            tests_passed++;
            $display("PASS: %s | accepted writes=%0d | clear stalls=%0d | draw stalls=%0d | render_cycles=%0d",
                scenario_name, ref_count,
                stalled_clear_cycles, stalled_draw_cycles,
                ref_render_cycles);
        end
    endtask

    initial begin
        rst = 1;
        start = 0;
        clear_first = 0;
        x0 = 0; y0 = 0;
        x1 = 0; y1 = 0;
        x2 = 0; y2 = 0;

        run_scenario("CLEAR + front-facing DRAW", 1, 1);
        run_scenario("DRAW only, front-facing", 0, 1);
        run_scenario("CLEAR only, back-face culled", 1, 0);
        run_scenario("Back-face culled without clear", 0, 0);

        $display("");
        $display("============================================");
        $display("ALL RASTERIZER BACKPRESSURE TESTS PASSED");
        $display("Scenarios passed: %0d", tests_passed);
        $display("============================================");
        $finish;
    end

    initial begin
        #100_000;
        $fatal(1, "GLOBAL TIMEOUT: rasterizer backpressure test stuck");
    end
endmodule
