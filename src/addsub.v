`timescale 1ns/1ps
`default_nettype none

// ADDSUB: one adder does ADD, SUB, ADC, SBC and CMP.
// To subtract, it adds the inverted second input.

module addsub (
    input  wire [15:0] ina,
    input  wire [15:0] inb,
    input  wire        invert,
    input  wire        carryin,
    output wire [15:0] out,
    output wire        carryout,
    output wire        flagv
);

    // NOT1, MUX1: invert the second input for subtraction
    wire [15:0] b = invert ? ~inb : inb;

    // ADD1: 17 bits wide so the carry out lands in bit 16
    wire [16:0] sum = {1'b0, ina} + {1'b0, b} + {16'd0, carryin};

    assign out      = sum[15:0];
    assign carryout = sum[16];

    // G1 (XNOR), G2 (XOR), G3 (AND): overflow when both inputs have the
    // same sign but the result's sign is different
    assign flagv = ~(b[15] ^ ina[15]) & (ina[15] ^ out[15]);

endmodule
