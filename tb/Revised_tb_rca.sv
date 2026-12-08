`timescale 1ns / 1ps

// Verification methods inspired by:
// https://github.com/lwamzeche/Combinational-Logic-Design-Using-Verilog/blob/main/lab2_part2/tb_partII.v
// https://github.com/Dullbi/4bit-adder-Testbench-using-system-verilog
// Adaptations: parameterized 4/24/64-bit checks, directed cases,
// exhaustive 4-bit inputs, and an arithmetic scoreboard.

module revised_rca_checker #(
    parameter int N = 24
)(
    output logic done,
    output integer test_count,
    output integer error_count
);
    logic [N-1:0] a, b;
    logic cin;
    wire [N-1:0] sum;
    wire cout;
    logic [N:0] expected;

    rca #(.N(N)) dut (
        .a(a), .b(b), .cin(cin), .sum(sum), .cout(cout)
    );

    task automatic check_result;
        begin
            #1;
            expected = {1'b0, a} + {1'b0, b} + cin;
            test_count++;

            if ({cout, sum} !== expected) begin
                error_count++;

                $error(
                    "RCA N=%0d A=%h B=%h Cin=%b Got=%b_%h Expected=%h",
                    N, a, b, cin, cout, sum, expected
                );
            end
        end
    endtask

    task automatic apply_test(
        input logic [N-1:0] ta, tb,
        input logic tc
    );
        begin
            a = ta;
            b = tb;
            cin = tc;
            check_result();
        end
    endtask

    task automatic test_pair(
        input logic [N-1:0] ta, tb
    );
        begin
            apply_test(ta, tb, 1'b0);
            apply_test(ta, tb, 1'b1);
        end
    endtask

    initial begin
        done = 0;
        test_count = 0;
        error_count = 0;

        a = '0;
        b = '0;
        cin = 0;

        $display("RCA N=%0d verification", N);

        if (N == 4) begin

            // Exhaustive: 16 * 16 * 2 = 512 cases.
            for (int i = 0; i < 16; i++) begin
                for (int j = 0; j < 16; j++) begin
                    test_pair(N'(i), N'(j));
                end
            end

        end else begin

            // Directed arithmetic and corner cases.
            test_pair(N'(5), N'(3));
            test_pair(N'(10), N'(20));
            test_pair(N'(100), N'(200));

            test_pair('0, '0);
            test_pair(N'(1), '0);
            test_pair('0, N'(1));
            test_pair(N'(1), N'(1));
            test_pair('1, '0);
            test_pair('1, N'(1));
            test_pair('1, '1);

            // Long carry-chain propagation.
            for (int i = 1; i <= N; i++) begin
                apply_test(
                    ({N{1'b1}} >> (N-i)),
                    N'(1),
                    1'b0
                );
            end

            // Two's-complement subtraction.
            apply_test(N'(50), ~N'(20), 1'b1);
            apply_test(N'(20), ~N'(50), 1'b1);
            apply_test(N'(100), ~N'(100), 1'b1);

            // Two 32-bit random words cover the 64-bit datapath.
            for (int i = 0; i < 10000; i++) begin
                apply_test(
                    N'({$urandom, $urandom}),
                    N'({$urandom, $urandom}),
                    1'($urandom)
                );
            end

        end

        $display(
            "RCA N=%0d Tests=%0d Errors=%0d",
            N, test_count, error_count
        );

        done = 1;
    end

endmodule


module revised_tb_rca;

    wire done4, done24, done64;

    wire [31:0] tests4, tests24, tests64;
    wire [31:0] errors4, errors24, errors64;

    revised_rca_checker #(.N(4)) test4 (
        .done(done4),
        .test_count(tests4),
        .error_count(errors4)
    );

    revised_rca_checker #(.N(24)) test24 (
        .done(done24),
        .test_count(tests24),
        .error_count(errors24)
    );

    revised_rca_checker #(.N(64)) test64 (
        .done(done64),
        .test_count(tests64),
        .error_count(errors64)
    );

    initial begin

        wait (done4 && done24 && done64);

        $display("RCA VERIFICATION SUMMARY");

        $display(
            "4-bit: Tests=%0d Errors=%0d",
            tests4, errors4
        );

        $display(
            "24-bit: Tests=%0d Errors=%0d",
            tests24, errors24
        );

        $display(
            "64-bit: Tests=%0d Errors=%0d",
            tests64, errors64
        );

        $display(
            "Total Tests = %0d",
            tests4 + tests24 + tests64
        );

        $display(
            "Total Errors = %0d",
            errors4 + errors24 + errors64
        );

        if ((errors4 + errors24 + errors64) == 0)
            $display("ALL RCA TESTS PASSED");
        else
            $fatal(1, "RCA VERIFICATION FAILED");

        $finish;
    end

endmodule

