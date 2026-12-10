`timescale 1ns/1ps
`default_nettype none

// ALU: the adder, the AND gates and the shifter each work out an answer,
// then a multiplexer picks the one the instruction asked for.
// aluopc: 0 MOV, 1 ADD, 2 SUB, 3 ADC, 4 SBC, 5 AND, 6 CMP, 7 SHIFT

module alu (
    input  wire [15:0] ina,
    input  wire [15:0] inb,
    input  wire [2:0] aluopc,
    input  wire [1:0] shiftopc,
    input  wire [3:0] scnt,
    input  wire flagcin,
    output wire [15:0] out,
    output wire cout,
    output wire vout
);

    wire invert, addsubcin;
    wire [15:0] addsub_out, and_out, shift_out;
    wire addsub_c, addsub_v, shift_c;

    aludecode DECODE (.aluopc(aluopc), .flagcin(flagcin), .invert(invert), .addsubcin(addsubcin));

    addsub ADDSUB (.ina(ina), .inb(inb), .invert(invert), .carryin(addsubcin),
                   .out(addsub_out), .cout(addsub_c), .v(addsub_v));

    assign and_out = ina & inb;

    shifter SHIFT (.din(inb), .scnt(scnt), .shiftopc(shiftopc), .cin(flagcin),
                   .dout(shift_out), .cout(shift_c));

    wire is_mov   = (aluopc == 3'd0);
    wire is_and   = (aluopc == 3'd5);
    wire is_shift = (aluopc == 3'd7);

    // Pick the result
    assign out = is_mov   ? inb :
                 is_and   ? and_out :
                 is_shift ? shift_out :
                 addsub_out;

    // Pick the carry: MOV and AND leave it unchanged
    assign cout = is_shift ? shift_c :
                  (is_mov || is_and) ? flagcin :
                  addsub_c;

    // Only arithmetic can overflow
    assign vout = (is_mov || is_and || is_shift) ? 1'b0 : addsub_v;

endmodule
