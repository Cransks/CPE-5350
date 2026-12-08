`timescale 1ns / 1ps

module tb_cordic_rca_stage;

    parameter int STAGE = 1;

    logic signed [31:0] x_in, y_in;
    logic signed [23:0] z_in;

    wire signed [31:0] x_out, y_out;
    wire signed [23:0] z_out;

    logic signed [31:0] expected_x, expected_y;
    logic signed [23:0] expected_z;

    integer high_angle, low_angle;
    integer high_th, low_th;

    integer test_count = 0;
    integer error_count = 0;

    localparam real PI = 3.14159265358979323846;

    cordic_rca_stage #(
        .STAGE(STAGE)
    ) dut (
        .x_in(x_in),
        .y_in(y_in),
        .z_in(z_in),
        .x_out(x_out),
        .y_out(y_out),
        .z_out(z_out)
    );

    task automatic check_result;

        integer angle;
        integer coeff_c, coeff_s;

        logic signed [63:0] x_rot, y_rot;

        real rad;

        begin

            // select rotation angle
            if (z_in >= high_th)
                angle = high_angle;
            else if (z_in <= -high_th)
                angle = -high_angle;
            else if (STAGE != 1 && z_in >= low_th)
                angle = low_angle;
            else if (STAGE != 1 && z_in <= -low_th)
                angle = -low_angle;
            else
                angle = 0;

            // calculate expected rotation
            if (angle == 0) begin
                expected_x = x_in;
                expected_y = y_in;
                expected_z = z_in;
            end
            else begin
                rad = real'(angle) * PI / (180.0 * 1024.0);

                coeff_c = $rtoi($cos(rad) * 32768.0 + 0.5);

                if (coeff_c > 32767)
                    coeff_c = 32767;

                coeff_s = $rtoi($sin(rad) * 32768.0 +
                          ((angle > 0) ? 0.5 : -0.5));

                x_rot = x_in * coeff_c - y_in * coeff_s;
                y_rot = y_in * coeff_c + x_in * coeff_s;

                expected_x = 32'(x_rot >>> 15);
                expected_y = 32'(y_rot >>> 15);
                expected_z = 24'(z_in - angle);
            end

            #1;

            test_count++;

            assert ((x_out === expected_x) &&
                    (y_out === expected_y) &&
                    (z_out === expected_z))
            else begin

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

    task automatic apply_test(
        input logic signed [31:0] tx,
        input logic signed [31:0] ty,
        input logic signed [23:0] tz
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
        $display("Stage = %0d", STAGE);

        x_in = '0;
        y_in = '0;
        z_in = '0;

        // rotation angles
        case (STAGE)
            1: begin
                high_angle = 16384;
                low_angle = 0;
            end
            2: begin
                high_angle = 10240;
                low_angle = 4096;
            end
            3: begin
                high_angle = 3072;
                low_angle = 1024;
            end
            4: begin
                high_angle = 1024;
                low_angle = 256;
            end
            5: begin
                high_angle = 256;
                low_angle = 64;
            end
            default:
                $fatal(1, "Invalid stage");
        endcase

        high_th = (high_angle + low_angle) / 2;
        low_th = low_angle / 2;

        // test 1: positive rotation
        $display("TEST 1: Positive Z");

        apply_test(1000, 500, high_angle);
        apply_test(2000, 1000, 2*high_angle);
        apply_test(500, 250, low_angle);

        // test 2: negative rotation
        $display("TEST 2: Negative Z");

        apply_test(1000, 500, -high_angle);
        apply_test(2000, 1000, -2*high_angle);
        apply_test(500, 250, -low_angle);

        // test 3: zero inputs and bypass
        $display("TEST 3: Zero Inputs and Bypass");

        apply_test(0, 0, 0);
        apply_test(1000, 500, 0);
        apply_test(0, 0, high_angle);
        apply_test(0, 0, -high_angle);

        // test 4: signed arithmetic
        $display("TEST 4: Signed Inputs");

        apply_test(-1000, 500, high_angle);
        apply_test(1000, -500, -high_angle);
        apply_test(-1000, -500, high_angle);
        apply_test(-1, -1, -high_angle);

        // test 5: boundary conditions
        $display("TEST 5: Boundary Conditions");

        apply_test(32'sh7FFFFFFF, 1, high_angle);
        apply_test(32'sh80000000, -1, -high_angle);

        apply_test(1000, 500, 24'sh7FFFFF);
        apply_test(1000, 500, 24'sh800000);

        // threshold boundaries
        for (int i = -1; i <= 1; i++) begin

            apply_test(1000, 500, high_th + i);
            apply_test(1000, 500, -high_th + i);

            if (STAGE != 1) begin
                apply_test(1000, 500, low_th + i);
                apply_test(1000, 500, -low_th + i);
            end

        end

        // test 6: randomized testing
        $display("TEST 6: Randomized Testing");

        for (int i = 0; i < 10000; i++) begin

            x_in = 32'($urandom);
            y_in = 32'($urandom);

            z_in = 24'(integer'(
                $urandom_range(4*high_angle, 0)
            ) - 2*high_angle);

            check_result();

        end

        $display("Tests Run = %0d", test_count);
        $display("Errors = %0d", error_count);

        if (error_count == 0)
            $display("ALL CORDIC RCA STAGE TESTS PASSED");
        else
            $fatal(1, "CORDIC RCA STAGE VERIFICATION FAILED");

        $finish;

    end

endmodule