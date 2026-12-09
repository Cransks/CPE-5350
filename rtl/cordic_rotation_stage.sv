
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