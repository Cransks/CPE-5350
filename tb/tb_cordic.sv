`timescale 1ns / 1ps

module tb_cordic;

    localparam real PI = 3.14159265358979323846;
    localparam real MAX_ERROR = 0.0015;
    localparam real MAX_RMSE = 0.00048;
    localparam int LATENCY = 6;

    logic clk = 0;
    logic rst = 1;
    logic valid_in = 0;
    logic [14:0] theta_in = 0;

    wire [3:0] valid_out;

    wire signed [15:0] cos_out [0:3];
    wire signed [15:0] sin_out [0:3];

    wire milli_valid;
    wire signed [15:0] milli_cos, milli_sin;

    logic [LATENCY-1:0] expected_valid = '0;
    integer angle_pipe [0:LATENCY-1];

    logic [LATENCY-1:0] sweep_pipe = '0;
    logic mark_sweep = 0;

    integer checked = 0;
    integer sweep_checked = 0;
    integer csv_file;

    real squared_error = 0.0;
    real worst_error = 0.0;

    always #5 clk = ~clk;

    // rca architecture
    cordic_rca rca_dut (
        .clk(clk),
        .rst(rst),
        .valid_in(valid_in),
        .theta_in(theta_in),

        .valid_out(valid_out[0]),
        .cos_out(cos_out[0]),
        .sin_out(sin_out[0])
    );

    // cla architecture
    cordic_cla cla_dut (
        .clk(clk),
        .rst(rst),
        .valid_in(valid_in),
        .theta_in(theta_in),

        .valid_out(valid_out[1]),
        .cos_out(cos_out[1]),
        .sin_out(sin_out[1])
    );

    // hybrid 27 rca and 27 cla
    cordic_hybrid #(
        .RCA_COUNT(27)
    ) hybrid27_dut (
        .clk(clk),
        .rst(rst),
        .valid_in(valid_in),
        .theta_in(theta_in),

        .valid_out(valid_out[2]),
        .cos_out(cos_out[2]),
        .sin_out(sin_out[2])
    );

    // hybrid 36 rca and 18 cla
    cordic_hybrid #(
        .RCA_COUNT(36)
    ) hybrid36_dut (
        .clk(clk),
        .rst(rst),
        .valid_in(valid_in),
        .theta_in(theta_in),

        .valid_out(valid_out[3]),
        .cos_out(cos_out[3]),
        .sin_out(sin_out[3])
    );

    // scaled integer output
    cordic_cla #(
        .OUTPUT_MILLI(1)
    ) milli_dut (
        .clk(clk),
        .rst(rst),
        .valid_in(valid_in),
        .theta_in(theta_in),

        .valid_out(milli_valid),
        .cos_out(milli_cos),
        .sin_out(milli_sin)
    );

    function automatic signed [15:0] milli_reference(
        input logic signed [15:0] q
    );
        integer scaled;

        begin
            scaled = int'(q) * 1000;

            scaled = (scaled >= 0) ?
                scaled + 16383 :
                scaled - 16383;

            milli_reference = 16'(scaled / 32767);
        end
    endfunction

    function automatic real abs_real(input real v);
        abs_real = (v < 0.0) ? -v : v;
    endfunction

    task automatic drive(
        input integer angle,
        input logic v,
        input logic reset_now,
        input logic sweep
    );
        @(negedge clk);

        theta_in = 15'(angle);
        valid_in = v;
        rst = reset_now;
        mark_sweep = sweep;
    endtask

    // pipeline scoreboard
    always @(posedge clk) begin : scoreboard

        real rad, ec, es;
        integer theta;

        if (rst) begin

            expected_valid = '0;
            sweep_pipe = '0;

            for (int j = 0; j < LATENCY; j++)
                angle_pipe[j] = 0;

        end else begin

            for (int j = LATENCY-1; j > 0; j--) begin

                expected_valid[j] = expected_valid[j-1];
                angle_pipe[j] = angle_pipe[j-1];
                sweep_pipe[j] = sweep_pipe[j-1];

            end

            expected_valid[0] = valid_in && theta_in < 360;
            angle_pipe[0] = int'(theta_in);
            sweep_pipe[0] = mark_sweep;

        end

        #1;

        // architecture comparison
        for (int d = 0; d < 4; d++) begin

            assert (valid_out[d] ===
                    expected_valid[LATENCY-1])
            else $fatal(1,
                "Pipeline valid failure: architecture=%0d", d);

            if (!expected_valid[LATENCY-1]) begin

                assert (cos_out[d] === 16'sd0 &&
                        sin_out[d] === 16'sd0)
                else $fatal(1,
                    "Invalid output: architecture=%0d", d);

            end else begin

                assert (cos_out[d] === cos_out[0] &&
                        sin_out[d] === sin_out[0])
                else $fatal(1,
                    "Architecture mismatch: architecture=%0d", d);

                assert (!$isunknown({
                    cos_out[d], sin_out[d]
                }))
                else $fatal(1,
                    "Unknown output: architecture=%0d", d);

            end

        end

        // scaled output verification
        assert (milli_valid === expected_valid[LATENCY-1])
        else $fatal(1, "Scaled output valid failure");

        assert (milli_cos === milli_reference(cos_out[0]) &&
                milli_sin === milli_reference(sin_out[0]))
        else $fatal(1, "Scaled output mismatch");

        // numerical verification
        if (expected_valid[LATENCY-1]) begin

            theta = angle_pipe[LATENCY-1];
            rad = real'(theta) * PI / 180.0;

            ec = real'($signed(cos_out[0])) /
                 32768.0 - $cos(rad);

            es = real'($signed(sin_out[0])) /
                 32768.0 - $sin(rad);

            assert (abs_real(ec) <= MAX_ERROR &&
                    abs_real(es) <= MAX_ERROR)
            else $fatal(1,
                "Numerical failure: theta=%0d cos_err=%g sin_err=%g",
                theta, ec, es);

            checked++;

            if (sweep_pipe[LATENCY-1]) begin

                squared_error += ec*ec + es*es;

                if (abs_real(ec) > worst_error)
                    worst_error = abs_real(ec);

                if (abs_real(es) > worst_error)
                    worst_error = abs_real(es);

                sweep_checked++;

                $fdisplay(csv_file, "%0d,%0d,%0d",
                    theta,
                    $signed(cos_out[0]),
                    $signed(sin_out[0]));

            end

        end

    end

    initial begin : stimulus

        real rmse;

        csv_file = $fopen("cordic_sweep.csv", "w");

        if (!csv_file)
            $fatal(1, "Cannot open cordic_sweep.csv");

        $fdisplay(csv_file, "theta,cos,sin");

        // initial reset
        repeat (2)
            drive(0, 0, 1, 0);

        // full angle sweep
        $display("TEST 1: Full Angle Sweep");

        for (int a = 0; a < 360; a++)
            drive(a, 1, 0, 1);

        repeat (LATENCY)
            drive(0, 0, 0, 0);

        @(negedge clk);

        assert (sweep_checked == 360)
        else $fatal(1, "Incomplete angle sweep");

        rmse = $sqrt(
            squared_error / (2.0*sweep_checked)
        );

        assert (rmse <= MAX_RMSE)
        else $fatal(1, "RMSE exceeds target: %g", rmse);

        $display("RMSE = %g", rmse);
        $display("Maximum Absolute Error = %g", worst_error);

        // reset with samples in flight
        $display("TEST 2: Pipeline Reset");

        drive(90, 1, 0, 0);
        drive(270, 1, 0, 0);
        drive(180, 1, 1, 0);

        repeat (LATENCY)
            drive(0, 0, 0, 0);

        // invalid angles
        $display("TEST 3: Invalid Angles");

        drive(360, 1, 0, 0);
        drive(32767, 1, 0, 0);

        // valid bubbles
        $display("TEST 4: Pipeline Valid Signals");

        drive(0, 1, 0, 0);
        drive(90, 0, 0, 0);
        drive(180, 1, 0, 0);
        drive(270, 1, 0, 0);

        // randomized testing
        $display("TEST 5: Randomized Testing");

        for (int j = 0; j < 1000; j++) begin

            drive(
                int'($urandom_range(359, 0)),
                ($urandom_range(3, 0) != 0),
                0,
                0
            );

        end

        repeat (LATENCY+1)
            drive(0, 0, 0, 0);

        @(negedge clk);

        $fclose(csv_file);

        $display("Valid Samples Checked = %0d", checked);
        $display("ALL CORDIC TESTS PASSED");

        $finish;

    end

    initial begin
        #100000;
        $fatal(1, "Simulation timeout");
    end

endmodule