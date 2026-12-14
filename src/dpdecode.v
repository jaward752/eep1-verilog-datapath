`timescale 1ns/1ps
`default_nettype none

// DPDECODE: the datapath decoder. Splits the 16-bit instruction into fields
// and works out the control signals. Matches the DPDECODE sheet in Issie.

module dpdecode (
    input  wire [15:0] ins,
    output wire [2:0]  a,          // Ra, bits 11:9
    output wire [2:0]  b,          // Rb, bits 7:5
    output wire [2:0]  c,          // Rc, bits 4:2
    output wire [2:0]  aluopc,     // ALU operation, bits 14:12
    output wire [3:0]  scnt,       // shift count, bits 3:0
    output wire [1:0]  shiftopc,   // shift type, bits 8 and 4
    output wire [15:0] imms8,      // 8-bit immediate, sign-extended
    output wire [15:0] imms5,      // 5-bit memory offset, sign-extended
    output wire        op2sel,     // 1: use the immediate instead of Rb
    output wire        ad1selc,    // 1: write to Rc instead of Ra
    output wire        wen1,       // 1: write a register
    output wire        pcwrite,    // 1: JSR, write the return address
    output wire        ext,        // 1: EXT instruction
    output wire        memldr,     // 1: LDR
    output wire        memstr      // 1: STR
);

    // G1: bit 15 is 0 for ALU instructions
    wire is_alu = ~ins[15];

    // DM1: one line per ALU instruction. Each line is 1 only for an ALU
    // instruction with that ALUOPC. (MOV's line isn't needed by any output.)
    wire is_add   = is_alu & (ins[14:12] == 3'd1);
    wire is_sub   = is_alu & (ins[14:12] == 3'd2);
    wire is_adc   = is_alu & (ins[14:12] == 3'd3);
    wire is_sbc   = is_alu & (ins[14:12] == 3'd4);
    wire is_and   = is_alu & (ins[14:12] == 3'd5);
    wire is_cmp   = is_alu & (ins[14:12] == 3'd6);
    wire is_shift = is_alu & (ins[14:12] == 3'd7);

    // The fields are just wires taken from the right bits
    assign a        = ins[11:9];
    assign b        = ins[7:5];
    assign c        = ins[4:2];
    assign aluopc   = ins[14:12];
    assign scnt     = ins[3:0];
    assign shiftopc = {ins[8], ins[4]};           // MW2: split across bits 8 and 4

    // MW3, S1 and MW1, S2: sign-extend by copying the top bit upwards
    assign imms8 = {{8{ins[7]}},  ins[7:0]};
    assign imms5 = {{11{ins[4]}}, ins[4:0]};

    // G14, G13: bit 8 selects the immediate, except for shifts,
    // where bit 8 is part of the shift type
    assign op2sel = ins[8] & ~is_shift;

    // G8, G7, G6, G5, then G11 (NOT) and G12 (NOR): only the register forms
    // of ADD, SUB, ADC, SBC and AND write to Rc
    wire three_reg_op = is_add | is_sub | is_adc | is_sbc | is_and;
    assign ad1selc = ~(ins[8] | ~three_reg_op);

    // EQ4, EQ1, EQ2, EQ3: other instruction types
    wire jsr = (ins[15:8]  == 8'b1100_1110);      // JSR, 0xCE
    assign pcwrite = jsr;
    assign ext     = (ins[15:8]  == 8'hD0);       // EXT, 0xD0
    assign memldr  = (ins[15:13] == 3'd4);        // LDR, 0x8 or 0x9
    assign memstr  = (ins[15:13] == 3'd5);        // STR, 0xA or 0xB

    // G3, G4, G2, G10: write a register for every ALU instruction except CMP,
    // and for JSR and LDR
    assign wen1 = (is_alu & ~is_cmp) | jsr | memldr;

endmodule
