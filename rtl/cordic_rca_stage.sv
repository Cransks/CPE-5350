`timescale 1ns / 1ps

module cordic_add #(
    parameter int N = 64,
    parameter bit USE_CLA = 0
)(
    input  wire [N-1:0] a, b,
    input  wire         sub,
    output wire [N-1:0] sum
);

    wire [N-1:0] b_eff = b ^ {N{sub}};
    wire cout;

    if (USE_CLA) begin : cla_gen

        cla #(.N(N)) adder (
            .a(a),
            .b(b_eff),
            .cin(sub),
            .sum(sum),
            .cout(cout)
        );

    end else begin : rca_gen

        rca #(.N(N)) adder (
            .a(a),
            .b(b_eff),
            .cin(sub),
            .sum(sum),
            .cout(cout)
        );

    end

endmodule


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


module cordic_rotation_stage #(
    parameter int STAGE = 1,
    parameter logic [11:0] CLA_MASK = 12'b0
)(
    input  wire signed [31:0] x_in, y_in,
    input  wire signed [23:0] z_in,

    output logic signed [31:0] x_out, y_out,
    output logic signed [23:0] z_out
);

    // rotation angles in degrees times 1024
    localparam int A_H =
        (STAGE == 1) ? 16384 :
        (STAGE == 2) ? 10240 :
        (STAGE == 3) ? 3072  :
        (STAGE == 4) ? 1024  : 256;

    localparam int A_L =
        (STAGE == 1) ? 0    :
        (STAGE == 2) ? 4096 :
        (STAGE == 3) ? 1024 :
        (STAGE == 4) ? 256  : 64;

    // rotation thresholds
    localparam int TH_H = (A_H + A_L) / 2;
    localparam int TH_L = A_L / 2;

    // high-angle coefficients
    localparam logic signed [15:0] C_H =
        (STAGE == 1) ? 16'sd31499 :
        (STAGE == 2) ? 16'sd32270 :
        (STAGE == 3) ? 16'sd32723 :
        (STAGE == 4) ? 16'sd32763 : 16'sd32767;

    localparam logic signed [15:0] S_H =
        (STAGE == 1) ? 16'sd9032 :
        (STAGE == 2) ? 16'sd5690 :
        (STAGE == 3) ? 16'sd1715 :
        (STAGE == 4) ? 16'sd572  : 16'sd143;

    // low-angle coefficients
    localparam logic signed [15:0] C_L =
        (STAGE == 2) ? 16'sd32688 :
        (STAGE == 3) ? 16'sd32763 : 16'sd32767;

    localparam logic signed [15:0] S_L =
        (STAGE == 2) ? 16'sd2286 :
        (STAGE == 3) ? 16'sd572  :
        (STAGE == 4) ? 16'sd143  : 16'sd36;

    wire signed [31:0] xhp, yhp, xhn, yhn;
    wire signed [31:0] xlp, ylp, xln, yln;

    wire signed [23:0] zhp, zhn, zlp, zln;

    // high-angle candidates
    cordic_candidate #(
        .C(C_H),
        .S(S_H),
        .ANGLE(24'(A_H)),
        .CLA_MASK(CLA_MASK[5:0])
    ) high (
        .x_in(x_in),
        .y_in(y_in),
        .z_in(z_in),

        .xp(xhp),
        .yp(yhp),
        .xn(xhn),
        .yn(yhn),
        .zp(zhp),
        .zn(zhn)
    );

    // low-angle candidates
    if (STAGE != 1) begin : low_gen

        cordic_candidate #(
            .C(C_L),
            .S(S_L),
            .ANGLE(24'(A_L)),
            .CLA_MASK(CLA_MASK[11:6])
        ) low (
            .x_in(x_in),
            .y_in(y_in),
            .z_in(z_in),

            .xp(xlp),
            .yp(ylp),
            .xn(xln),
            .yn(yln),
            .zp(zlp),
            .zn(zln)
        );

    end else begin : no_low

        assign xlp = x_in;
        assign ylp = y_in;
        assign zlp = z_in;

        assign xln = x_in;
        assign yln = y_in;
        assign zln = z_in;

    end

    // threshold selection
    always @* begin

        x_out = x_in;
        y_out = y_in;
        z_out = z_in;

        if ($signed(z_in) >= TH_H) begin

            x_out = xhp;
            y_out = yhp;
            z_out = zhp;

        end else if ($signed(z_in) <= -TH_H) begin

            x_out = xhn;
            y_out = yhn;
            z_out = zhn;

        end else if (STAGE != 1 && $signed(z_in) >= TH_L) begin

            x_out = xlp;
            y_out = ylp;
            z_out = zlp;

        end else if (STAGE != 1 && $signed(z_in) <= -TH_L) begin

            x_out = xln;
            y_out = yln;
            z_out = zln;

        end

    end

endmodule


module cordic_rca_stage #(
    parameter int STAGE = 1
)(
    input  wire signed [31:0] x_in, y_in,
    input  wire signed [23:0] z_in,

    output wire signed [31:0] x_out, y_out,
    output wire signed [23:0] z_out
);

    cordic_rotation_stage #(
        .STAGE(STAGE),
        .CLA_MASK(12'b0)
    ) stage_i (
        .x_in(x_in),
        .y_in(y_in),
        .z_in(z_in),

        .x_out(x_out),
        .y_out(y_out),
        .z_out(z_out)
    );

endmodule