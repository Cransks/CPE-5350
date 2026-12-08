`timescale 1ns / 1ps

module cordic_hybrid #(
    parameter int RCA_COUNT = 27,
    parameter bit OUTPUT_MILLI = 0
)(
    input  wire clk, rst,
    input  wire valid_in,
    input  wire [14:0] theta_in,
    output wire valid_out,
    output wire signed [15:0] cos_out, sin_out
);
    cordic #(.RCA_COUNT(RCA_COUNT), .OUTPUT_MILLI(OUTPUT_MILLI)) core (.*);
endmodule
