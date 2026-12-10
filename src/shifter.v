`timescale 1ns/1ps
`default_nettype none

// Barrel shifter: four stages that shift by 1, 2, 4 and 8.
// Switching stages on and off gives any shift from 0 to 15 in one step.

module shifter (
    input  wire [15:0] din,
    input  wire [3:0] scnt,       // shift amount, 0 to 15
    input  wire [1:0] shiftopc,
    input  wire cin,
    output wire [15:0] dout,
    output wire cout
);

    wire [15:0] d1, d2, d4;
    wire c1, c2, c4;

    // Each bit of scnt switches on one stage
    shiftn #(.N(1)) SHIFT1 (.din(din), .en(scnt[0]), .shiftopc(shiftopc), .cin(cin), .dout(d1),   .cout(c1));
    shiftn #(.N(2)) SHIFT2 (.din(d1),  .en(scnt[1]), .shiftopc(shiftopc), .cin(c1),  .dout(d2),   .cout(c2));
    shiftn #(.N(4)) SHIFT4 (.din(d2),  .en(scnt[2]), .shiftopc(shiftopc), .cin(c2),  .dout(d4),   .cout(c4));
    shiftn #(.N(8)) SHIFT8 (.din(d4),  .en(scnt[3]), .shiftopc(shiftopc), .cin(c4),  .dout(dout), .cout(cout));

endmodule
