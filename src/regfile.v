`timescale 1ns/1ps
`default_nettype none

// Register file: 8 registers (R0 to R7), each 16 bits.
// Writing happens on the clock edge. Reading happens straight away.

module regfile (
    input  wire clk,
    input  wire rst,
    input  wire wen1,             // write enable
    input  wire [2:0] ad1,        // register to write
    input  wire [15:0] din1,      // value to write
    input  wire [2:0] ad2,        // register to read on port 2
    output wire [15:0] dout2,
    input  wire [2:0] ad3,        // register to read on port 3
    output wire [15:0] dout3
);

    reg [15:0] r0, r1, r2, r3, r4, r5, r6, r7;

    // One enable per register, so only the chosen register is written
    wire [7:0] we = wen1 ? (8'b0000_0001 << ad1) : 8'b0000_0000;

    always @(posedge clk) begin
        if (rst) begin
            r0 <= 16'd0; r1 <= 16'd0; r2 <= 16'd0; r3 <= 16'd0;
            r4 <= 16'd0; r5 <= 16'd0; r6 <= 16'd0; r7 <= 16'd0;
        end else begin
            if (we[0]) r0 <= din1;
            if (we[1]) r1 <= din1;
            if (we[2]) r2 <= din1;
            if (we[3]) r3 <= din1;
            if (we[4]) r4 <= din1;
            if (we[5]) r5 <= din1;
            if (we[6]) r6 <= din1;
            if (we[7]) r7 <= din1;
        end
    end

    // Each read port picks one of the 8 registers
    assign dout2 = (ad2 == 3'd0) ? r0 : (ad2 == 3'd1) ? r1 :
                   (ad2 == 3'd2) ? r2 : (ad2 == 3'd3) ? r3 :
                   (ad2 == 3'd4) ? r4 : (ad2 == 3'd5) ? r5 :
                   (ad2 == 3'd6) ? r6 : r7;

    assign dout3 = (ad3 == 3'd0) ? r0 : (ad3 == 3'd1) ? r1 :
                   (ad3 == 3'd2) ? r2 : (ad3 == 3'd3) ? r3 :
                   (ad3 == 3'd4) ? r4 : (ad3 == 3'd5) ? r5 :
                   (ad3 == 3'd6) ? r6 : r7;

endmodule
