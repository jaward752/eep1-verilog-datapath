`timescale 1ns/1ps
`default_nettype none

// Adder/subtractor: one adder does ADD, SUB, ADC, SBC and CMP.
// To subtract, it adds the inverted second input.

module addsub (
    input  wire [15:0] ina,
    input  wire [15:0] inb,
    input  wire invert,
    input  wire carryin,
    output wire [15:0] out,
    output wire cout,
    output wire v
);

    wire [15:0] inb2 = invert ? ~inb : inb;

    // 17 bits wide so the carry out lands in bit 16
    wire [16:0] sum = {1'b0, ina} + {1'b0, inb2} + carryin;

    assign out  = sum[15:0];
    assign cout = sum[16];

    // Overflow: both inputs have the same sign, but the result's sign is different
    assign v = (ina[15] == inb2[15]) && (out[15] != ina[15]);

endmodule
