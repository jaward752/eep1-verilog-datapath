`timescale 1ns/1ps
`default_nettype none

// Decoder: splits the 16-bit instruction into its fields and works out
// the control signals.
//   op2sel: use the immediate instead of Rb
//   ad1sel: write the result to Rc instead of Ra
//   wen1:   write the result to a register (CMP doesn't)
//   wen_nz, wen_cv: which flags this instruction updates

module dpdecode (
    input  wire [15:0] ins,
    output wire [2:0] aluopc,
    output wire [2:0] a,
    output wire [2:0] b,
    output wire [2:0] c,
    output wire [1:0] shiftopc,
    output wire [3:0] scnt,
    output wire [15:0] imm,
    output wire op2sel,
    output wire ad1sel,
    output wire wen1,
    output wire wen_nz,
    output wire wen_cv
);

    wire is_alu = ~ins[15];   // bit 15 is 0 for ALU instructions

    // The fields are just wires taken from the right bits
    assign aluopc = ins[14:12];
    assign a = ins[11:9];
    assign b = ins[7:5];
    assign c = ins[4:2];
    assign shiftopc = {ins[8], ins[4]};   // split across bits 8 and 4
    assign scnt = ins[3:0];

    // Sign-extend the 8-bit immediate by copying bit 7 into the top 8 bits
    assign imm = {{8{ins[7]}}, ins[7:0]};

    assign op2sel = ins[8] && (aluopc != 3'd7);   // bit 8 means something else for shifts

    assign ad1sel = ~ins[8] && (aluopc >= 3'd1) && (aluopc <= 3'd5);   // three-register forms write to Rc

    assign wen1 = is_alu && (aluopc != 3'd6);

    assign wen_nz = is_alu;
    assign wen_cv = is_alu && (aluopc != 3'd0) && (aluopc != 3'd5);   // MOV and AND don't change C or V

endmodule
