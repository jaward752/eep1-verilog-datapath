`timescale 1ns/1ps
`default_nettype none

// DATAPATH: the top level. Connects the decoder, register file and ALU, works
// out memory addresses for LDR and STR, and picks what gets written back.
// One instruction runs every clock cycle.
//
// The program counter, the code and data memories and the flag registers are
// outside the datapath, as in the schematic.

module datapath (
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] ins,        // the instruction
    input  wire        dpen,       // datapath enable: 0 stops register writes
    input  wire        flagcin,    // the carry flag, for ADC, SBC and XSR
    input  wire [15:0] pcin,       // return address, written to R7 by JSR
    input  wire [15:0] memdout,    // data read from memory, for LDR
    output wire        flagn,      // the new flag values
    output wire        flagz,
    output wire        flagc,
    output wire        flagv,
    output wire [15:0] raout,      // Ra, for the control path (e.g. RET)
    output wire [15:0] immext,     // the immediate after EXT, for jumps
    output wire        memwen,     // 1: write data memory (STR)
    output wire [15:0] memdin,     // data to write (Ra)
    output wire [15:0] memaddr     // memory address for LDR and STR
);

    wire [2:0]  a, b, c, aluopc;
    wire [3:0]  scnt;
    wire [1:0]  shiftopc;
    wire [15:0] imms8, imms5;
    wire        op2sel, ad1selc, wen1, pcwrite, ext, memldr, memstr;

    dpdecode DECODE (.ins(ins), .a(a), .b(b), .c(c), .aluopc(aluopc), .scnt(scnt),
                     .shiftopc(shiftopc), .imms8(imms8), .imms5(imms5),
                     .op2sel(op2sel), .ad1selc(ad1selc), .wen1(wen1), .pcwrite(pcwrite),
                     .ext(ext), .memldr(memldr), .memstr(memstr));

    // EXTEND: the immediate, with the top 8 bits from an EXT just before
    extend EXTEND (.clk(clk), .rst(rst), .imm(imms8), .ext(ext), .immext(immext));

    // MUX1: write to Rc or Ra
    wire [2:0] ad1 = ad1selc ? c : a;

    // G1: only write a register when the datapath is enabled
    wire regwen = dpen & wen1;

    wire [15:0] ra, rb, din1;

    regfile REGFILE (.clk(clk), .rst(rst), .wen1(regwen), .ad1(ad1), .din1(din1),
                     .ad2(a), .dout2(ra),
                     .ad3(b), .dout3(rb));

    wire [15:0] alu_out;

    alu ALU (.ra(ra), .rb(rb), .imm(immext), .op2sel(op2sel), .aluopc(aluopc),
             .shiftopc(shiftopc), .scnt(scnt), .flagcin(flagcin),
             .out(alu_out), .flagc(flagc), .flagv(flagv));

    // MUX2: the result is the ALU output, or the memory data for LDR
    wire [15:0] result = memldr ? memdout : alu_out;

    // NZGEN: N and Z come from the result
    nzgen NZGEN (.data(result), .flagn(flagn), .flagz(flagz));

    // MUX3: JSR writes the return address instead
    assign din1 = pcwrite ? pcin : result;

    // ADD1, MUX4: the memory address is Rb + offset, or the immediate on its own
    wire [15:0] offset_addr = rb + imms5;
    assign memaddr = op2sel ? immext : offset_addr;

    assign memwen = memstr;
    assign memdin = ra;
    assign raout  = ra;

endmodule
