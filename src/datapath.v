`timescale 1ns/1ps
`default_nettype none

// Datapath: connects the decoder, register file, ALU and flags.
// One instruction runs every clock cycle.

module datapath (
    input  wire clk,
    input  wire rst,
    input  wire [15:0] ins
);

    wire [2:0] aluopc, a, b, c;
    wire [1:0] shiftopc;
    wire [3:0] scnt;
    wire [15:0] imm;
    wire op2sel, ad1sel, wen1, wen_nz, wen_cv;

    wire [15:0] reg_a, reg_b;
    wire [15:0] alu_out;
    wire alu_c, alu_v;

    reg flagn, flagz, flagc, flagv;

    dpdecode DPDECODE (.ins(ins), .aluopc(aluopc), .a(a), .b(b), .c(c),
                       .shiftopc(shiftopc), .scnt(scnt), .imm(imm),
                       .op2sel(op2sel), .ad1sel(ad1sel), .wen1(wen1),
                       .wen_nz(wen_nz), .wen_cv(wen_cv));

    // Write the result to Rc or Ra
    wire [2:0] ad1 = ad1sel ? c : a;

    regfile REGFILE (.clk(clk), .rst(rst), .wen1(wen1), .ad1(ad1), .din1(alu_out),
                     .ad2(a), .dout2(reg_a),
                     .ad3(b), .dout3(reg_b));

    // Second ALU input: the immediate or Rb
    wire [15:0] op2 = op2sel ? imm : reg_b;

    alu ALU (.ina(reg_a), .inb(op2), .aluopc(aluopc), .shiftopc(shiftopc), .scnt(scnt),
             .flagcin(flagc), .out(alu_out), .cout(alu_c), .vout(alu_v));

    // The flags update on the clock edge
    always @(posedge clk) begin
        if (rst) begin
            flagn <= 1'b0; flagz <= 1'b0; flagc <= 1'b0; flagv <= 1'b0;
        end else begin
            if (wen_nz) begin
                flagn <= alu_out[15];          // negative
                flagz <= (alu_out == 16'd0);   // zero
            end
            if (wen_cv) begin
                flagc <= alu_c;   // carry
                flagv <= alu_v;   // overflow
            end
        end
    end

endmodule
