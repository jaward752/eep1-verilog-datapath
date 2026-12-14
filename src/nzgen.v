`timescale 1ns/1ps
`default_nettype none

// NZGEN: works out the N and Z flags from the value being written back.

module nzgen (
    input  wire [15:0] data,
    output wire        flagn,      // negative: bit 15 is 1
    output wire        flagz       // zero: every bit is 0
);

    assign flagn = data[15];            // bit 15
    assign flagz = (data == 16'd0);     // EQ1: equal to 0

endmodule
