`timescale 1ns / 1ps

module tb_cordic_rca_stage;

    parameter int N = 18;
    parameter int ITER = 3;
    parameter logic [N-1:0] ATAN_CONST = 18'd128;

    logic signed [N-1:0] x_in, y_in, z_in;
    wire signed [N-1:0] x_out, y_out, z_out;

    logic signed [N-1:0] expected_x, expected_y, expected_z;
    logic signed [N-1:0] x_shift, y_shift;

    integer test_count = 0;
    integer error_count = 0;

    // Device Under Test
    cordic_rca_stage #(
        .N(N),
        .ITER(ITER),
        .ATAN_CONST(ATAN_CONST)
    ) dut (
        .x_in(x_in),
        .y_in(y_in),
        .z_in(z_in),
        .x_out(x_out),
        .y_out(y_out),
        .z_out(z_out)
    );

    // Compare DUT results against behavioral arithmetic
    task automatic check_result;
        begin
            x_shift = x_in >>> ITER;
            y_shift = y_in >>> ITER;

            if (z_in >= 0) begin
                expected_x = x_in - y_shift;
                expected_y = y_in + x_shift;
                expected_z = z_in - $signed(ATAN_CONST);
            end
            else begin
                expected_x = x_in + y_shift;
                expected_y = y_in - x_shift;
                expected_z = z_in + $signed(ATAN_CONST);
            end

            #1;
            test_count++;

            if ((x_out !== expected_x) ||
                (y_out !== expected_y) ||
                (z_out !== expected_z)) begin

                $error("FAIL: X=%0d Y=%0d Z=%0d",
                       x_in, y_in, z_in);

                $display("Expected: X=%0d Y=%0d Z=%0d",
                         expected_x, expected_y, expected_z);

                $display("Actual: X=%0d Y=%0d Z=%0d",
                         x_out, y_out, z_out);

                error_count++;
            end
        end
    endtask

    // Apply one test case
    task automatic apply_test(
        input logic signed [N-1:0] tx,
        input logic signed [N-1:0] ty,
        input logic signed [N-1:0] tz
    );
        begin
            x_in = tx;
            y_in = ty;
            z_in = tz;
            check_result();
        end
    endtask

    initial begin
        $display("CORDIC RCA STAGE VERIFICATION");
        $display("Width = %0d, Iteration = %0d", N, ITER);

        x_in = '0;
        y_in = '0;
        z_in = '0;

        // TEST 1: Positive rotation direction
        $display("TEST 1: Positive Z");

        apply_test(1000, 500, 256);
        apply_test(2000, 1000, 512);
        apply_test(500, 250, 128);

        // TEST 2: Negative rotation direction
        $display("TEST 2: Negative Z");

        apply_test(1000, 500, -256);
        apply_test(2000, 1000, -512);
        apply_test(500, 250, -128);

        // TEST 3: Zero inputs
        $display("TEST 3: Zero Inputs");

        apply_test(0, 0, 0);

        // TEST 4: Signed arithmetic
        $display("TEST 4: Signed Inputs");

        apply_test(-1000, 500, 256);
        apply_test(1000, -500, -256);
        apply_test(-1000, -500, 256);
        apply_test(-1, -1, -1);

        // TEST 5: Boundary conditions
        $display("TEST 5: Boundary Conditions");

        apply_test({1'b0, {(N-1){1'b1}}}, 1, 1);
        apply_test({1'b1, {(N-1){1'b0}}}, -1, -1);

        // TEST 6: Randomized testing
        $display("TEST 6: Randomized Testing");

        for (int i = 0; i < 10000; i++) begin
            x_in = N'($urandom);
            y_in = N'($urandom);
            z_in = N'($urandom);

            check_result();
        end

        // Final verification summary
        $display("Tests Run = %0d", test_count);
        $display("Errors = %0d", error_count);

        if (error_count == 0)
            $display("ALL CORDIC STAGE TESTS PASSED");
        else
            $display("CORDIC STAGE VERIFICATION FAILED");

        $finish;
    end

endmodule
