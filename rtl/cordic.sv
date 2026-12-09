`timescale 1ns / 1ps

module cordic #(
    parameter int RCA_COUNT = 54,
    parameter bit OUTPUT_MILLI = 0
)(
    input  logic clk, rst,
    input  logic valid_in,
    input  logic [14:0] theta_in,

    output wire valid_out,
    output wire signed [15:0] cos_out, sin_out
);

    logic signed [31:0] x [0:5];
    logic signed [31:0] y [0:5];
    logic signed [23:0] z [0:5];

    logic [1:0] quad [0:5];
    logic swapped [0:5];
    logic [5:0] valid;

    logic [1:0] quad_in;
    logic [14:0] alpha, folded;
    logic swap_in;

    logic signed [31:0] x_init, y_init;
    logic signed [23:0] z_init;

    // quadrant and octant folding
    always @* begin

        if (theta_in < 15'd90) begin
            quad_in = 0;
            alpha = theta_in;
        end else if (theta_in < 15'd180) begin
            quad_in = 1;
            alpha = 15'd180 - theta_in;
        end else if (theta_in < 15'd270) begin
            quad_in = 2;
            alpha = theta_in - 15'd180;
        end else if (theta_in < 15'd360) begin
            quad_in = 3;
            alpha = 15'd360 - theta_in;
        end else begin
            quad_in = 0;
            alpha = 0;
        end

        swap_in = (alpha > 15'd45);
        folded = swap_in ? (15'd90 - alpha) : alpha;

        // initial vector
        if (folded > 15'd22) begin
            x_init = 32'sd23170;
            y_init = 32'sd23170;

            z_init = $signed({9'b0, folded})
                     * 24'sd1024 - 24'sd46080;
        end else begin
            x_init = 32'sd32767;
            y_init = 0;

            z_init = $signed({9'b0, folded})
                     * 24'sd1024;
        end

    end

    // initialization registers
    always @(posedge clk) begin

        if (rst) begin
            x[0] <= 0;
            y[0] <= 0;
            z[0] <= 0;

            quad[0] <= 0;
            swapped[0] <= 0;
            valid[0] <= 0;
        end else begin
            x[0] <= x_init;
            y[0] <= y_init;
            z[0] <= z_init;

            quad[0] <= quad_in;
            swapped[0] <= swap_in;

            valid[0] <= valid_in &&
                        (theta_in < 15'd360);
        end

    end

    function automatic [11:0] make_mask(
        input integer base
    );
        for (integer i = 0; i < 12; i++)
            make_mask[i] = (base+i >= RCA_COUNT);
    endfunction

    // computational pipeline stages
    for (genvar s = 1; s <= 5; s++) begin : stage_gen

        localparam int BASE =
            (s == 1) ? 0 : 6 + 12*(s-2);

        localparam int COUNT =
            (s == 1) ? 6 : 12;

        localparam logic [11:0] MASK =
            make_mask(BASE);

        wire signed [31:0] xn, yn;
        wire signed [23:0] zn;

        if (RCA_COUNT >= BASE+COUNT) begin : all_rca

            cordic_rca_stage #(
                .STAGE(s)
            ) rot (
                .x_in(x[s-1]),
                .y_in(y[s-1]),
                .z_in(z[s-1]),

                .x_out(xn),
                .y_out(yn),
                .z_out(zn)
            );

        end else if (RCA_COUNT <= BASE) begin : all_cla

            cordic_cla_stage #(
                .STAGE(s)
            ) rot (
                .x_in(x[s-1]),
                .y_in(y[s-1]),
                .z_in(z[s-1]),

                .x_out(xn),
                .y_out(yn),
                .z_out(zn)
            );

        end else begin : mixed

            cordic_rotation_stage #(
                .STAGE(s),
                .CLA_MASK(MASK)
            ) rot (
                .x_in(x[s-1]),
                .y_in(y[s-1]),
                .z_in(z[s-1]),

                .x_out(xn),
                .y_out(yn),
                .z_out(zn)
            );

        end

        // pipeline registers
        always @(posedge clk) begin

            if (rst) begin
                x[s] <= 0;
                y[s] <= 0;
                z[s] <= 0;

                quad[s] <= 0;
                swapped[s] <= 0;
                valid[s] <= 0;
            end else begin
                x[s] <= xn;
                y[s] <= yn;
                z[s] <= zn;

                quad[s] <= quad[s-1];
                swapped[s] <= swapped[s-1];
                valid[s] <= valid[s-1];
            end

        end

    end

    // quadrant correction
    wire signed [31:0] cx =
        swapped[5] ? y[5] : x[5];

    wire signed [31:0] sy =
        swapped[5] ? x[5] : y[5];

    wire signed [31:0] c_signed =
        (quad[5] == 1 || quad[5] == 2) ? -cx : cx;

    wire signed [31:0] s_signed =
        (quad[5] == 2 || quad[5] == 3) ? -sy : sy;

    // output formatting
    function automatic signed [15:0] output_value(
        input logic signed [31:0] value
    );

        logic signed [31:0] clipped;
        logic signed [63:0] scaled;

        begin

            if (value > 32767)
                clipped = 32767;
            else if (value < -32768)
                clipped = -32768;
            else
                clipped = value;

            if (OUTPUT_MILLI) begin

                scaled = clipped * 64'sd1000;

                scaled = (scaled >= 0) ?
                    scaled + 64'sd16383 :
                    scaled - 64'sd16383;

                output_value = 16'(scaled / 64'sd32767);

            end else begin

                output_value = clipped[15:0];

            end

        end

    endfunction

    assign valid_out = valid[5];

    assign cos_out = valid_out ?
        output_value(c_signed) : 16'sd0;

    assign sin_out = valid_out ?
        output_value(s_signed) : 16'sd0;

endmodule