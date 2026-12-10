`timescale 1ns/1ps
`default_nettype none

// ALU decoder: tells the adder whether to invert b and what carry to add,
// so one adder can do every arithmetic instruction.
//   ADD: a + b        SUB, CMP: a + ~b + 1
//   ADC: a + b + C    SBC:      a + ~b + C

module aludecode (
    input  wire [2:0] aluopc,
    input  wire flagcin,
    output wire invert,
    output wire addsubcin
);

    wire is_sub = (aluopc == 3'd2) || (aluopc == 3'd6);     // SUB or CMP
    wire is_carry = (aluopc == 3'd3) || (aluopc == 3'd4);   // ADC or SBC

    assign invert = is_sub || (aluopc == 3'd4);

    assign addsubcin = is_sub ? 1'b1 :
                       is_carry ? flagcin :
                       1'b0;

endmodule
