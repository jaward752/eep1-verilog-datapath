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

    reg [7:0] reg1;   // REG1: the previous instruction's 8-bit immediate
    reg       ff1;    // FF1: 1 if the previous instruction was EXT

    // Both load on every clock edge
    always @(posedge clk) begin
        if (rst) begin
            reg1 <= 8'd0;
            ff1  <= 1'b0;
        end else begin
            reg1 <= imm[7:0];
            ff1  <= ext;
        end
    end

    // MW1, MUX1: after an EXT, the top 8 bits come from REG1
    assign immext = ff1 ? {reg1, imm[7:0]} : imm;

endmodule
