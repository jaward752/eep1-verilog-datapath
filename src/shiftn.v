`timescale 1ns/1ps
`default_nettype none

// One stage of the barrel shifter: shifts by N bits when en is 1,
// otherwise passes the data and the carry straight through.
// Matches the SHIFT1, SHIFT2, SHIFT4 and SHIFT8 sheets, with N = 1, 2, 4 and 8.

module shiftn #(parameter N = 1) (
    input  wire [15:0] in,
    input  wire        en,
    input  wire [1:0]  shiftopc,   // 0 LSL, 1 LSR, 2 ASR, 3 XSR
    input  wire        sftin,      // the carry flag, shifted in by XSR
    input  wire        sftout1,    // carry from the stage before
    output wire [15:0] out,
    output wire        sftout2     // carry to the next stage
);

    // MUX4: the bit shifted in on the left for right shifts (S1 copies it N times)
    wire fill = (shiftopc == 2'd2) ? in[15] :   // ASR: the sign bit
                (shiftopc == 2'd3) ? sftin  :   // XSR: the carry flag
                1'b0;                           // LSR

    // MUX2: the shifted word. LSL fills with 0 on the right.
    wire [15:0] shifted = (shiftopc == 2'd0) ? {in[15-N:0], {N{1'b0}}}
                                             : {{N{fill}}, in[15:N]};

    // MUX3: the last bit to fall off the end
    wire lastout = (shiftopc == 2'd0) ? in[16-N] : in[N-1];

    // MUX1, MUX5: when the stage is off, pass everything straight through
    assign out     = en ? shifted : in;
    assign sftout2 = en ? lastout : sftout1;

endmodule
