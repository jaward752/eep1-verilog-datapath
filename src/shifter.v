`timescale 1ns/1ps
`default_nettype none

// SHIFT: barrel shifter. Four stages that shift by 1, 2, 4 and 8.
// Switching stages on and off gives any shift from 0 to 15 in one step.

module shifter (
    input  wire [15:0] in,
    input  wire [3:0]  scnt,       // shift amount, 0 to 15
    input  wire [1:0]  shiftopc,
    input  wire        sftin,      // the carry flag, for XSR
    output wire [15:0] out,
    output wire        sftout      // the last bit shifted out
);

    wire [15:0] out1, out2, out4;
    wire c1, c2, c4;

    // Each bit of scnt switches on one stage. The carry chain starts at 0 (C1),
    // so a shift by 0 gives a carry of 0. Every stage gets the carry flag (SFTIN).
    shiftn #(.N(1)) SHIFT1 (.in(in),   .en(scnt[0]), .shiftopc(shiftopc), .sftin(sftin),
                            .sftout1(1'b0), .out(out1), .sftout2(c1));
    shiftn #(.N(2)) SHIFT2 (.in(out1), .en(scnt[1]), .shiftopc(shiftopc), .sftin(sftin),
                            .sftout1(c1),   .out(out2), .sftout2(c2));
    shiftn #(.N(4)) SHIFT4 (.in(out2), .en(scnt[2]), .shiftopc(shiftopc), .sftin(sftin),
                            .sftout1(c2),   .out(out4), .sftout2(c4));
    shiftn #(.N(8)) SHIFT8 (.in(out4), .en(scnt[3]), .shiftopc(shiftopc), .sftin(sftin),
                            .sftout1(c4),   .out(out),  .sftout2(sftout));

endmodule
