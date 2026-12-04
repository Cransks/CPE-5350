`timescale 1ns / 1ps

module tb_rca;

    parameter int N = 18;

    logic [N-1:0] a, b;
    logic cin;

    wire [N-1:0] sum;
    wire cout;

    logic [N:0] expected;

    integer test_count = 0;
    integer error_count = 0;

    // Device Under Test
    rca #(.N(N)) dut (
        .a(a),
        .b(b),
        .cin(cin),
        .sum(sum),
        .cout(cout)
    );

    // Check the RCA against an independent
    // arithmetic reference model.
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

    // Run the same test for each requested carry-in.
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

        $display(" RCA VERIFICATION TESTBENCH");
        $display(" Width = %0d bits", N);

        a = '0;
        b = '0;
        cin = 0;

        // TEST 1: Basic Addition
        $display("TEST 1: Basic Addition");

        test_pair('d5, 'd3);
        test_pair('d10, 'd20);
        test_pair('d100, 'd200);

        // TEST 2: Boundary Conditions
        $display("TEST 2: Boundary Conditions");

        test_pair('0, '0);
        test_pair('1, '0);
        test_pair('1, '1);
        test_pair('1, '0);
        test_pair('0, '1);

        // Maximum unsigned values
        test_pair('1, '0);
        test_pair('1, '1);

       
        // TEST 3: Carry Propagation
        $display("TEST 3: Carry Propagation");

        for (int i = 1; i <= N; i++) begin
            a = {N{1'b1}} >> (N-i);
            b = 'd1;
            cin = 0;
            check_result();
        end

        // TEST 4: Subtraction
        // A - B = A + (~B) + 1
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


        // TEST 5: Randomized Testing
        $display("TEST 5: Randomized Testing");

        for (int i = 0; i < 10000; i++) begin

            a = N'($urandom);
            b = N'($urandom);
            cin = 1'($urandom);

            check_result();
        end

        // FINAL SUMMARY
        $display(" Tests Run = %0d", test_count);
        $display(" Errors    = %0d", error_count);

        if (error_count == 0)
            $display(" ALL RCA TESTS PASSED");
        else
            $display(" RCA VERIFICATION FAILED");

        $finish;

    end

endmodule
