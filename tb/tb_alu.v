`timescale 1ns/1ps

// ALU testbench: 100,000 random tests, each checked against a reference model.
// Every output (OUT, FLAGC, FLAGV) is checked on every test.

module tb_alu;

    reg  [15:0] ra, rb, imm;
    reg         op2sel;
    reg  [2:0]  aluopc;
    reg  [1:0]  shiftopc;
    reg  [3:0]  scnt;
    reg         flagcin;

    wire [15:0] out;
    wire        flagc, flagv;

    alu DUT (.ra(ra), .rb(rb), .imm(imm), .op2sel(op2sel), .aluopc(aluopc),
             .shiftopc(shiftopc), .scnt(scnt), .flagcin(flagcin),
             .out(out), .flagc(flagc), .flagv(flagv));

    reg [15:0] op2, exp_out, add_out, sh_out;
    reg        exp_c, exp_v, add_c, add_v, sh_c;

    integer i, j, errors, seed;
    integer count [0:7];   // tests per opcode
    integer shifts [0:3];  // shift tests per shift type
    integer ux, uy, sx, sy, cf, full;
    reg [31:0] t32;

    // Random value, often an edge case like 0, 1, 7FFF, 8000 or FFFF
    task pick(output [15:0] x);
        begin
            case ($random(seed) & 7)
                0: x = 16'h0000;
                1: x = 16'h0001;
                2: x = 16'h7FFF;
                3: x = 16'h8000;
                4: x = 16'hFFFF;
                default: x = $random(seed);
            endcase
        end
    endtask

    // Reference model: works out the right answers using ordinary maths
    task reference;
        begin
            op2 = op2sel ? imm : rb;
            ux = ra;  uy = op2;
            sx = $signed(ra);  sy = $signed(op2);
            cf = flagcin;

            // The adder. For MOV, AND and shifts it just adds, and its carry and
            // overflow still come out of the ALU (the CPU ignores them).
            case (aluopc)
                3'd2, 3'd6: begin //SUB, CMP
                    full = ux - uy; add_out = full; add_c = (ux >= uy);
                    full = sx - sy; add_v = (full > 32767) || (full < -32768);
                end
                3'd3: begin //ADC
                    full = ux + uy + cf; add_out = full; add_c = (full > 65535);
                    full = sx + sy + cf; add_v = (full > 32767) || (full < -32768);
                end
                3'd4: begin //SBC
                    full = ux - uy + cf - 1; add_out = full; add_c = (full >= 0);
                    full = sx - sy + cf - 1; add_v = (full > 32767) || (full < -32768);
                end
                default: begin //ADD, and MOV, AND, shifts
                    full = ux + uy; add_out = full; add_c = (full > 65535);
                    full = sx + sy; add_v = (full > 32767) || (full < -32768);
                end
            endcase

            // The shifter always shifts Rb. The carry is the last bit shifted out,
            // or 0 for a shift by 0.
            case (shiftopc)
                2'd0: begin t32 = {16'd0, rb} << scnt; sh_out = t32[15:0]; sh_c = t32[16]; end //LSL
                2'd1: begin t32 = {rb, 16'd0} >> scnt; sh_out = t32[31:16]; sh_c = t32[15]; end //LSR
                2'd2: begin t32 = $signed({rb, 16'd0}) >>> scnt; sh_out = t32[31:16]; sh_c = t32[15]; end //ASR
                2'd3: begin //XSR: every bit shifted in is the carry flag
                    t32 = {rb, 16'd0} >> scnt; sh_out = t32[31:16]; sh_c = t32[15];
                    for (j = 0; j < scnt; j = j + 1) sh_out[15 - j] = flagcin;
                end
            endcase
            if (scnt == 0) sh_c = 1'b0;

            case (aluopc)
                3'd0:    exp_out = op2;          //MOV
                3'd5:    exp_out = ra & op2;     //AND
                3'd7:    exp_out = sh_out;       //SHIFTS
                default: exp_out = add_out;      //ADD, SUB, ADC, SBC, CMP
            endcase
            exp_c = (aluopc == 3'd7) ? sh_c : add_c;
            exp_v = add_v;
        end
    endtask

    initial begin
        seed = 2026; errors = 0;
        for (i = 0; i < 8; i = i + 1) count[i] = 0;
        for (i = 0; i < 4; i = i + 1) shifts[i] = 0;

        for (i = 0; i < 100000; i = i + 1) begin
            pick(ra); pick(rb); pick(imm);   // 1. random inputs
            op2sel = $random(seed); aluopc = $random(seed); shiftopc = $random(seed);
            scnt = $random(seed); flagcin = $random(seed);
            #1;                              // 2. let the ALU settle
            reference;                       // 3. work out the right answers
            count[aluopc] = count[aluopc] + 1;
            if (aluopc == 3'd7) shifts[shiftopc] = shifts[shiftopc] + 1;
            if ((out !== exp_out) || (flagc !== exp_c) || (flagv !== exp_v)) begin   // 4. compare
                errors = errors + 1;
                if (errors <= 10)
                    $display("MISMATCH opc=%0d sop=%0d scnt=%0d cin=%b op2sel=%b ra=%h rb=%h imm=%h | got %h c=%b v=%b | expected %h c=%b v=%b",
                             aluopc, shiftopc, scnt, flagcin, op2sel, ra, rb, imm, out, flagc, flagv, exp_out, exp_c, exp_v);
            end
        end

        $display("");
        $display("========== EEP1 ALU random test ==========");
        $display(" Tests run : %0d", i);
        $display(" MOV %0d | ADD %0d | SUB %0d | ADC %0d | SBC %0d | AND %0d | CMP %0d | SHIFT %0d",
                 count[0], count[1], count[2], count[3], count[4], count[5], count[6], count[7]);
        $display(" Shifts: LSL %0d | LSR %0d | ASR %0d | XSR %0d", shifts[0], shifts[1], shifts[2], shifts[3]);
        $display(" Mismatches: %0d", errors);
        if (errors == 0) $display(" RESULT: PASS");
        else             $display(" RESULT: FAIL");
        $display("==========================================");
        $finish;
    end

endmodule
