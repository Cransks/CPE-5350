
module cordic_candidate #(
    parameter logic signed [15:0] C = 16'sd31499,
    parameter logic signed [15:0] S = 16'sd9032,
    parameter logic signed [23:0] ANGLE = 24'sd16384,
    parameter logic [5:0] CLA_MASK = 6'b0
)(
    input  wire signed [31:0] x_in, y_in,
    input  wire signed [23:0] z_in,

    output wire signed [31:0] xp, yp, xn, yn,
    output wire signed [23:0] zp, zn
);

    // constant coefficient multiplication
    wire signed [47:0] xc = x_in * C;
    wire signed [47:0] xs = x_in * S;
    wire signed [47:0] yc = y_in * C;
    wire signed [47:0] ys = y_in * S;

    // sign extension
    wire signed [63:0] xc64 = {{16{xc[47]}}, xc};
    wire signed [63:0] xs64 = {{16{xs[47]}}, xs};
    wire signed [63:0] yc64 = {{16{yc[47]}}, yc};
    wire signed [63:0] ys64 = {{16{ys[47]}}, ys};

    wire signed [63:0] xp_raw, yp_raw;
    wire signed [63:0] xn_raw, yn_raw;

    // positive rotation
    cordic_add #(
        .N(64),
        .USE_CLA(CLA_MASK[0])
    ) axp (
        .a(xc64),
        .b(ys64),
        .sub(1'b1),
        .sum(xp_raw)
    );

    cordic_add #(
        .N(64),
        .USE_CLA(CLA_MASK[1])
    ) ayp (
        .a(yc64),
        .b(xs64),
        .sub(1'b0),
        .sum(yp_raw)
    );

    // negative rotation
    cordic_add #(
        .N(64),
        .USE_CLA(CLA_MASK[2])
    ) axn (
        .a(xc64),
        .b(ys64),
        .sub(1'b0),
        .sum(xn_raw)
    );

    cordic_add #(
        .N(64),
        .USE_CLA(CLA_MASK[3])
    ) ayn (
        .a(yc64),
        .b(xs64),
        .sub(1'b1),
        .sum(yn_raw)
    );

    // residual angle updates
    cordic_add #(
        .N(24),
        .USE_CLA(CLA_MASK[4])
    ) azp (
        .a(z_in),
        .b(ANGLE),
        .sub(1'b1),
        .sum(zp)
    );

    cordic_add #(
        .N(24),
        .USE_CLA(CLA_MASK[5])
    ) azn (
        .a(z_in),
        .b(ANGLE),
        .sub(1'b0),
        .sum(zn)
    );

    // q1.15 coefficient rescaling
    assign xp = xp_raw[46:15];
    assign yp = yp_raw[46:15];
    assign xn = xn_raw[46:15];
    assign yn = yn_raw[46:15];

endmodule