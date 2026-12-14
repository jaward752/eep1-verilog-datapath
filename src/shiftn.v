`timescale 1ns/1ps
`default_nettype none

// One stage of the barrel shifter: shifts by N bits when en is 1,
// otherwise passes the data straight through.

module shiftn #(parameter N = 1) (
    input  wire [15:0] din,
    input  wire en,
    input  wire [1:0] shiftopc,   // 0 LSL, 1 LSR, 2 ASR, 3 XSR
    input  wire cin,
    output wire [15:0] dout,
    output wire cout
);

    // What fills the empty bits: the sign bit (ASR), the carry (XSR), or 0
    wire fill = (shiftopc == 2'd2) ? din[15] :
                (shiftopc == 2'd3) ? cin :
                1'b0;

    wire left = (shiftopc == 2'd0);

    wire [15:0] left_out  = {din[15-N:0], {N{fill}}};
    wire [15:0] right_out = {{N{fill}}, din[15:N]};

    assign dout = !en ? din :
                  left ? left_out : right_out;

    // The carry out is the last bit to fall off the end
    assign cout = !en ? cin :
                  left ? din[16-N] : din[N-1];

endmodule
