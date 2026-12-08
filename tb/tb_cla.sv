`timescale 1ns / 1ps

module tb_cla;

    parameter N = 8;

    reg  [N-1:0] a, b;
    reg          cin;

    wire [N-1:0] sum;
    wire         cout;

    reg  [N:0] expected;

    integer i, j, k;
    integer errors;
    integer tests;

    // Instantiate CLA
    cla #(.N(N)) dut (
        .a(a),
        .b(b),
        .cin(cin),
        .sum(sum),
        .cout(cout)
    );

    initial begin

        errors = 0;
        tests  = 0;

        $display("Starting CLA verification...");
        // Exhaustive testing
        for (i = 0; i < 256; i = i + 1) begin
            for (j = 0; j < 256; j = j + 1) begin
                for (k = 0; k < 2; k = k + 1) begin

                    a = i;
                    b = j;
                    cin = k;

                    #1;

                    expected = {1'b0,a} + {1'b0,b} + cin;

                    tests = tests + 1;

                    if ({cout,sum} !== expected) begin

                        errors = errors + 1;

                        $display(
                            "ERROR: A=%h B=%h Cin=%b Expected=%h Actual=%h",
                            a, b, cin, expected, {cout,sum}
                        );

                    end

                end
            end
        end

        $display("--------------------------------");
        $display("Total tests : %0d", tests);
        $display("Total errors: %0d", errors);
        $display("--------------------------------");

        if (errors == 0)
            $display("CLA VERIFICATION PASSED");
        else
            $display("CLA VERIFICATION FAILED");

        $finish;

    end

endmodule

