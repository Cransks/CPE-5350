`timescale 1ns / 1ps

module cordic_cla_stage #(
    parameter int STAGE = 1
)(
    input  wire signed [31:0] x_in, y_in,
    input  wire signed [23:0] z_in,

    output wire signed [31:0] x_out, y_out,
    output wire signed [23:0] z_out
);

    cordic_rotation_stage #(
        .STAGE(STAGE),
        .CLA_MASK(12'hFFF)
    ) stage_i (
        .x_in(x_in),
        .y_in(y_in),
        .z_in(z_in),

        .x_out(x_out),
        .y_out(y_out),
        .z_out(z_out)
    );

endmodule
