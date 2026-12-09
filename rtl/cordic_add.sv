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