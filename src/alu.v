`timescale 1ns/1ps
`default_nettype none

// ALU: the adder, the AND gates and the shifter each work out an answer,
// then a multiplexer picks the one the instruction asked for.
// aluopc: 0 MOV, 1 ADD, 2 SUB, 3 ADC, 4 SBC, 5 AND, 6 CMP, 7 SHIFT
//
// FLAGC and FLAGV come out for every instruction, as in the schematic.
// Instructions that don't change C or V (MOV, AND, and V for shifts)
// just don't write them into the flag registers.

module alu (
    input  wire [15:0] ra,
    input  wire [15:0] rb,
    input  wire [15:0] imm,
    input  wire        op2sel,     // 1: second operand is the immediate
    input  wire [2:0]  aluopc,
    input  wire [1:0]  shiftopc,
    input  wire [3:0]  scnt,
    input  wire        flagcin,    // the carry flag
    output reg  [15:0] out,
    output wire        flagc,
    output wire        flagv
);

    // MUX1: second operand, Rb or the immediate
    wire [15:0] op2 = op2sel ? imm : rb;

    wire        invert, addsubcin;
    wire [15:0] addsub_out, and_out, shift_out;
    wire        carryout, sftout;

    aludecode DECODE (.aluopc(aluopc), .flagcin(flagcin),
                      .invert(invert), .addsubcin(addsubcin));

    addsub ADDSUB (.ina(ra), .inb(op2), .invert(invert), .carryin(addsubcin),
                   .out(addsub_out), .carryout(carryout), .flagv(flagv));

    // AND1
    assign and_out = op2 & ra;

    // SHIFT: always shifts Rb
    shifter SHIFT (.in(rb), .scnt(scnt), .shiftopc(shiftopc), .sftin(flagcin),
                   .out(shift_out), .sftout(sftout));

    // MUX2: pick the result
    always @(*) begin
        case (aluopc)
            3'd0:    out = op2;          // MOV
            3'd5:    out = and_out;      // AND
            3'd7:    out = shift_out;    // shifts
            default: out = addsub_out;   // ADD, SUB, ADC, SBC, CMP
        endcase
    end

    // EQ1, MUX3: the carry comes from the shifter for shifts, otherwise the adder
    assign flagc = (aluopc == 3'd7) ? sftout : carryout;

endmodule
