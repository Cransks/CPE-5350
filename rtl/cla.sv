`timescale 1ns / 1ps

module cla #(
    parameter int N = 8
) (
    input  logic [N-1:0] a, b,
    input  logic         cin,
    output logic [N-1:0] sum,
    output logic         cout
);

    localparam int STAGES = (N > 1) ? $clog2(N) : 0;

    logic [N-1:0] g [0:STAGES];
    logic [N-1:0] p [0:STAGES];
    logic [N:0]   c;

    // generate and propagate
    assign g[0] = a & b;
    assign p[0] = a ^ b;

    // sklansky
    for (genvar s = 0; s < STAGES; s++) begin : gen_stage
        localparam int HALF  = 1 << s;
        localparam int GROUP = 1 << (s + 1);

        for (genvar i = 0; i < N; i++) begin : gen_bit
            if ((i % GROUP) >= HALF) begin : gen_combine
                localparam int LOWER = (i / GROUP) * GROUP + HALF - 1;

                assign g[s+1][i] =
                    g[s][i] | (p[s][i] & g[s][LOWER]);
                assign p[s+1][i] =
                    p[s][i] & p[s][LOWER];
            end else begin : gen_pass
                assign g[s+1][i] = g[s][i];
                assign p[s+1][i] = p[s][i];
            end
        end
    end

    // prefix give carries
    assign c[0] = cin;

    for (genvar i = 0; i < N; i++) begin : gen_carry
        assign c[i+1] = g[STAGES][i] | (p[STAGES][i] & cin);
        assign sum[i] = p[0][i] ^ c[i];
    end

    assign cout = c[N];

endmodule
