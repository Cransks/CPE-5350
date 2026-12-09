`timescale 1ns / 1ps

module tb_cla;

    parameter int N = 24;

    logic [N-1:0] a, b;
    logic cin;

    wire [N-1:0] sum;
    wire cout;

    logic [N:0] expected;

    integer test_count = 0;
    integer error_count = 0;

    cla #(.N(N)) dut (
        .a(a),
        .b(b),
        .cin(cin),
        .sum(sum),
        .cout(cout)
    );

    task automatic check_result;
        begin
            #1;

            expected = {1'b0, a} + {1'b0, b} + cin;

            test_count++;

            assert ({cout, sum} === expected)
            else begin
                $error(
                    "FAIL: A=%h B=%h Cin=%b | Got=%b_%h Expected=%h",
                    a, b, cin, cout, sum, expected
                );

                error_count++;
            end
        end
    endtask

    task automatic test_pair(
        input logic [N-1:0] ta,
        input logic [N-1:0] tb
    );
        begin
            a = ta;
            b = tb;

            cin = 0;
            check_result();

            cin = 1;
            check_result();
        end
    endtask

    initial begin

        $display("CLA VERIFICATION TESTBENCH");
        $display("Width = %0d bits", N);

        a = '0;
        b = '0;
        cin = 0;

        // basic addition
        $display("TEST 1: Basic Addition");

        test_pair('d5, 'd3);
        test_pair('d10, 'd20);
        test_pair('d100, 'd200);

        // boundary conditions
        $display("TEST 2: Boundary Conditions");

        test_pair('0, '0);
        test_pair('1, '0);
        test_pair('0, '1);
        test_pair('1, '1);

        // carry propagation
        $display("TEST 3: Carry Propagation");

        for (int i = 1; i <= N; i++) begin
            a = {N{1'b1}} >> (N-i);
            b = 'd1;
            cin = 0;
            check_result();
        end

        // subtraction
        $display("TEST 4: Subtraction");

        a = 'd50;
        b = ~N'('d20);
        cin = 1;
        check_result();

        a = 'd20;
        b = ~N'('d50);
        cin = 1;
        check_result();

        a = 'd100;
        b = ~N'('d100);
        cin = 1;
        check_result();

        // randomized testing
        $display("TEST 5: Randomized Testing");

        for (int i = 0; i < 10000; i++) begin
            a = N'({$urandom, $urandom});
            b = N'({$urandom, $urandom});
            cin = 1'($urandom);

            check_result();
        end

        // exhaustive 8-bit testing
        if (N == 8) begin

            $display("TEST 6: Exhaustive Testing");

            for (int i = 0; i < 256; i++) begin
                for (int j = 0; j < 256; j++) begin
                    test_pair(N'(i), N'(j));
                end
            end

        end

        $display("Tests Run = %0d", test_count);
        $display("Errors    = %0d", error_count);

        if (error_count == 0)
            $display("ALL CLA TESTS PASSED");
        else
            $fatal(1, "CLA VERIFICATION FAILED");

        $finish;

    end

endmodule