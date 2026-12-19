module spark3d_triangle_rom #(
    parameter int NUM_TRIANGLES = 2,
    parameter int COUNT_W = $clog2(NUM_TRIANGLES + 1)
)(
    input logic [COUNT_W-1:0] triangle_index,
    output logic [71:0] triangle_data
);

    logic [71:0] triangle_rom [0:NUM_TRIANGLES-1];

    initial begin
        triangle_rom[0] = {
            10'd40, 10'd40,   // V0
            10'd140, 10'd40,  // V1
            10'd90, 10'd170,  // V2
            12'hF40           // Orange
        };

        triangle_rom[1] = {
            10'd180, 10'd60,  // V0
            10'd280, 10'd60,  // V1
            10'd230, 10'd190, // V2
            12'h0AF           // Blue
        };
    end

    assign triangle_data = triangle_rom[triangle_index];

endmodule