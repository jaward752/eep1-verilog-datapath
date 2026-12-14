`timescale 1ns/1ps
`default_nettype none

// EXTEND: handles the EXT prefix. EXT #x supplies the top 8 bits of the next
// instruction's immediate, which is then x:imm8 instead of being sign-extended.
// Example: EXT #0x12 then MOV R0, #0x34 puts 0x1234 in R0.

module extend (
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] imm,        // this instruction's sign-extended 8-bit immediate
    input  wire        ext,        // 1: this instruction is EXT
    output wire [15:0] immext      // the immediate the instruction should use
);

    reg       ext_last;   // the previous instruction was EXT
    reg [7:0] high;       // its 8-bit value

    always @(posedge clk) begin
        if (rst) begin
            ext_last <= 1'b0;
            high     <= 8'd0;
        end else begin
            ext_last <= ext;
            if (ext) high <= imm[7:0];
        end
    end

    assign immext = ext_last ? {high, imm[7:0]} : imm;

endmodule
