`timescale 1ns/1ps
`default_nettype none

// ALUDECODE: tells the adder whether to invert b and what carry to add,
// so one adder can do every arithmetic instruction.
//   ADD: a + b        SUB, CMP: a + ~b + 1
//   ADC: a + b + C    SBC:      a + ~b + C
// Like the schematic, it's two 8-entry lookups indexed by ALUOPC.

module aludecode (
    input  wire [2:0] aluopc,
    input  wire       flagcin,
    output wire       invert,
    output wire       addsubcin
);

    //                         7     6     5      4        3        2     1     0
    //                       SHIFT  CMP   AND    SBC      ADC      SUB   ADD   MOV
    wire [7:0] cin_table = {1'b0, 1'b1, 1'b0, flagcin, flagcin, 1'b1, 1'b0, 1'b0};   // MUX1
    wire [7:0] inv_table = {1'b0, 1'b1, 1'b0, 1'b1,    1'b0,    1'b1, 1'b0, 1'b0};   // MUX2

    assign addsubcin = cin_table[aluopc];
    assign invert    = inv_table[aluopc];

endmodule
