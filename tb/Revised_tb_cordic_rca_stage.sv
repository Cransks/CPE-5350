`timescale 1ns / 1ps

// Verification method inspired by:
// https://github.com/efedemi/cordic-sincos/blob/main/tb/cordic_tb.sv
// Adapted for five-stage RCA CORDIC verification,
// Q1.15 arithmetic, threshold selection, and randomized testing.

module revised_cordic_stage_checker #(
    parameter int STAGE = 1
)(
    output logic done,
    output integer test_count,
    output integer error_count
);

    localparam real PI = 3.14159265358979323846;

    localparam int HIGH_ANGLE =
        (STAGE == 1) ? 16384 :
        (STAGE == 2) ? 10240 :
        (STAGE == 3) ? 3072  :
        (STAGE == 4) ? 1024  : 256;

    localparam int LOW_ANGLE =
        (STAGE == 1) ? 0    :
        (STAGE == 2) ? 4096 :
        (STAGE == 3) ? 1024 :
        (STAGE == 4) ? 256  : 64;

    localparam int HIGH_TH = (HIGH_ANGLE + LOW_ANGLE) / 2;
    localparam int LOW_TH = LOW_ANGLE / 2;

    logic signed [31:0] x_in, y_in;
    logic signed [23:0] z_in;

    wire signed [31:0] x_out, y_out;
    wire signed [23:0] z_out;

    cordic_rca_stage #(.STAGE(STAGE)) dut (
        .x_in(x_in), .y_in(y_in), .z_in(z_in),
        .x_out(x_out), .y_out(y_out), .z_out(z_out)
    );

    // Convert real coefficient to Q1.15
    function automatic integer quantize_q15(input real value);
        integer q;

        q = $rtoi(value * 32768.0 +
                  ((value >= 0.0) ? 0.5 : -0.5));

        if (q > 32767)
            q = 32767;
        if (q < -32768)
            q = -32768;

        return q;
    endfunction

    // Independent mathematical reference
    task automatic check_result;

        integer angle, c, s;
        real rad;

        logic signed [63:0] xr, yr;
        logic signed [31:0] expected_x, expected_y;
        logic signed [23:0] expected_z;

        // Rotation selection
        if (z_in >= HIGH_TH)
            angle = HIGH_ANGLE;
        else if (z_in <= -HIGH_TH)
            angle = -HIGH_ANGLE;
        else if (STAGE != 1 && z_in >= LOW_TH)
            angle = LOW_ANGLE;
        else if (STAGE != 1 && z_in <= -LOW_TH)
            angle = -LOW_ANGLE;
        else
            angle = 0;

        // Reference rotation
        if (angle == 0) begin
            expected_x = x_in;
            expected_y = y_in;
            expected_z = z_in;
        end
        else begin
            rad = real'(angle) * PI / (180.0 * 1024.0);

            c = quantize_q15($cos(rad));
            s = quantize_q15($sin(rad));

            xr = 64'(x_in) * c - 64'(y_in) * s;
            yr = 64'(y_in) * c + 64'(x_in) * s;

            expected_x = 32'(xr >>> 15);
            expected_y = 32'(yr >>> 15);
            expected_z = 24'(z_in - angle);
        end

        #1;
        test_count++;

        if ((x_out !== expected_x) ||
            (y_out !== expected_y) ||
            (z_out !== expected_z)) begin

            error_count++;

            if (error_count <= 10) begin
                $error("FAIL Stage=%0d X=%0d Y=%0d Z=%0d",
                       STAGE, x_in, y_in, z_in);

                $display("Expected: X=%0d Y=%0d Z=%0d",
                         expected_x, expected_y, expected_z);

                $display("Actual: X=%0d Y=%0d Z=%0d",
                         x_out, y_out, z_out);
            end
        end
    endtask

    task automatic apply_test(
        input logic signed [31:0] tx, ty,
        input logic signed [23:0] tz
    );
        x_in = tx;
        y_in = ty;
        z_in = tz;
        check_result();
    endtask

    initial begin

        done = 0;
        test_count = 0;
        error_count = 0;

        $display("CORDIC RCA STAGE %0d VERIFICATION", STAGE);

        // TEST 1: High-angle rotations
        apply_test(1000, 500, HIGH_ANGLE);
        apply_test(2000, 1000, 2*HIGH_ANGLE);
        apply_test(1000, 500, -HIGH_ANGLE);
        apply_test(2000, 1000, -2*HIGH_ANGLE);

        // TEST 2: Low-angle rotations
        if (STAGE != 1) begin
            apply_test(1000, 500, LOW_ANGLE);
            apply_test(1000, 500, -LOW_ANGLE);
            apply_test(500, 250, LOW_TH);
            apply_test(500, 250, -LOW_TH);
        end

        // TEST 3: Zero and bypass
        apply_test(0, 0, 0);
        apply_test(1000, 500, 0);
        apply_test(1000, 500, 1);
        apply_test(1000, 500, -1);

        // TEST 4: Signed inputs
        apply_test(-1000, 500, HIGH_ANGLE);
        apply_test(1000, -500, -HIGH_ANGLE);
        apply_test(-1000, -500, HIGH_ANGLE);
        apply_test(-1, -1, -HIGH_ANGLE);

        // TEST 5: Boundary conditions
        apply_test(32'sh7FFFFFFF, 1, HIGH_ANGLE);
        apply_test(32'sh80000000, -1, -HIGH_ANGLE);
        apply_test(1000, 500, 24'sh7FFFFF);
        apply_test(1000, 500, 24'sh800000);

        // TEST 6: Rotation thresholds
        for (int i = -1; i <= 1; i++) begin
            apply_test(1000, 500, HIGH_TH + i);
            apply_test(1000, 500, -HIGH_TH + i);

            if (STAGE != 1) begin
                apply_test(1000, 500, LOW_TH + i);
                apply_test(1000, 500, -LOW_TH + i);
            end
        end

        // TEST 7: Randomized testing
        for (int i = 0; i < 10000; i++) begin
            x_in = $urandom;
            y_in = $urandom;

            if (i % 2 == 0)
                z_in = 24'($urandom);
            else
                z_in = 24'(integer'(
                    $urandom_range(4*HIGH_ANGLE, 0)
                ) - 2*HIGH_ANGLE);

            check_result();
        end

        done = 1;
    end

endmodule


module revised_tb_cordic_rca_stage;

    wire [4:0] done;
    wire [31:0] tests [1:5];
    wire [31:0] errors [1:5];

    integer total_tests = 0;
    integer total_errors = 0;

    // Test all five stages in parallel
    generate
        for (genvar s = 1; s <= 5; s++) begin : stage_tests
            revised_cordic_stage_checker #(.STAGE(s)) stage_check (
                .done(done[s-1]),
                .test_count(tests[s]),
                .error_count(errors[s])
            );
        end
    endgenerate

    initial begin
        wait (&done);

        $display("CORDIC RCA STAGE VERIFICATION SUMMARY");

        for (int i = 1; i <= 5; i++) begin
            $display("Stage %0d: Tests=%0d Errors=%0d",
                     i, tests[i], errors[i]);

            total_tests += tests[i];
            total_errors += errors[i];
        end

        $display("Total Tests = %0d", total_tests);
        $display("Total Errors = %0d", total_errors);

        if (total_errors == 0)
            $display("ALL CORDIC RCA STAGE TESTS PASSED");
        else
            $fatal(1, "CORDIC RCA STAGE VERIFICATION FAILED");

        $finish;
    end

endmodule
