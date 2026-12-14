`timescale 1ns/1ps

// Decoder testbench: tries all 65,536 possible instructions and checks every
// output against a reference written from the EEP1 instruction set.

module tb_dpdecode;

    reg  [15:0] ins;
    wire [2:0]  a, b, c, aluopc;
    wire [3:0]  scnt;
    wire [1:0]  shiftopc;
    wire [15:0] imms8, imms5;
    wire        op2sel, ad1selc, wen1, pcwrite, ext, memldr, memstr;

    dpdecode DUT (.ins(ins), .a(a), .b(b), .c(c), .aluopc(aluopc), .scnt(scnt),
                  .shiftopc(shiftopc), .imms8(imms8), .imms5(imms5),
                  .op2sel(op2sel), .ad1selc(ad1selc), .wen1(wen1), .pcwrite(pcwrite),
                  .ext(ext), .memldr(memldr), .memstr(memstr));

    integer i, errors, n_alu, n_ldr, n_str, n_jsr, n_ext;
    integer x;
    reg is_alu, is_shift, is_ldr, is_str, is_jsr, is_ext, three_reg;
    reg [15:0] e_imms8, e_imms5;

    task check(input ok, input [8*8-1:0] name);
        if (!ok) begin
            errors = errors + 1;
            if (errors <= 10) $display("MISMATCH ins=%h  %0s", ins, name);
        end
    endtask

    initial begin
        errors = 0; n_alu = 0; n_ldr = 0; n_str = 0; n_jsr = 0; n_ext = 0;

        for (i = 0; i < 65536; i = i + 1) begin
            ins = i;
            #1;

            // Instruction types, from the top bits
            is_alu = (ins[15] == 1'b0);                            // 0xxx
            is_ldr = (ins[15:12] == 4'h8) || (ins[15:12] == 4'h9);  // LDR
            is_str = (ins[15:12] == 4'hA) || (ins[15:12] == 4'hB);  // STR
            is_jsr = (ins[15:8] == 8'hCE);                         // JSR
            is_ext = (ins[15:8] == 8'hD0);                         // EXT
            is_shift  = is_alu && (ins[14:12] == 3'd7);
            three_reg = is_alu && (ins[8] == 1'b0) && (ins[14:12] >= 1) && (ins[14:12] <= 5);

            // Immediates: the top bit tells you if the number is negative
            x = ins[7:0]; if (x >= 128) x = x - 256; e_imms8 = x;
            x = ins[4:0]; if (x >= 16)  x = x - 32;  e_imms5 = x;

            if (is_alu) n_alu = n_alu + 1;
            if (is_ldr) n_ldr = n_ldr + 1;
            if (is_str) n_str = n_str + 1;
            if (is_jsr) n_jsr = n_jsr + 1;
            if (is_ext) n_ext = n_ext + 1;

            check(a == ins[11:9],                      "a");
            check(b == ins[7:5],                       "b");
            check(c == ins[4:2],                       "c");
            check(aluopc == ins[14:12],                "aluopc");
            check(scnt == ins[3:0],                    "scnt");
            check(shiftopc == {ins[8], ins[4]},        "shiftopc");
            check(imms8 === e_imms8,                   "imms8");
            check(imms5 === e_imms5,                   "imms5");
            check(op2sel === (ins[8] && !is_shift),    "op2sel");
            check(ad1selc === three_reg,               "ad1selc");
            check(wen1 === ((is_alu && ins[14:12] != 3'd6) || is_ldr || is_jsr), "wen1");
            check(pcwrite === is_jsr,                  "pcwrite");
            check(ext === is_ext,                      "ext");
            check(memldr === is_ldr,                   "memldr");
            check(memstr === is_str,                   "memstr");
        end

        $display("");
        $display("========== EEP1 decoder: every instruction ==========");
        $display(" Instructions tried: %0d  (ALU %0d, LDR %0d, STR %0d, JSR %0d, EXT %0d)",
                 i, n_alu, n_ldr, n_str, n_jsr, n_ext);
        $display(" Mismatches: %0d", errors);
        if (errors == 0) $display(" RESULT: PASS");
        else             $display(" RESULT: FAIL");
        $display("=====================================================");
        $finish;
    end

endmodule
