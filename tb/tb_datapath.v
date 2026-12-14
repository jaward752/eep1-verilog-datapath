// Datapath testbench: runs four EEP1 programs, one instruction per clock cycle,
// and checks the registers and flags at the end of each one.
//   1. MOV and ADD (Lab 1, Task 3)
//   2. Add R0 to R3 into R4 (Lab 1 challenge)
//   3. 32-bit addition using ADC
//   4. AND, LSL and CMP (CMP changes the flags but not the registers)
`timescale 1ns/1ps

module tb_datapath;

    reg         clk = 0;
    reg         rst = 1;
    reg  [15:0] ins = 16'hC100;    // 0xC100 does nothing (NOP)

    datapath DUT (.clk(clk), .rst(rst), .ins(ins));

    // One clock cycle every 10 ns
    always #5 clk = ~clk;

    reg [15:0] prog [0:15];        // the program to run
    integer    errors = 0;

    // Read register n from inside the design
    function [15:0] R(input [2:0] n);
        case (n)
            3'd0: R = DUT.REGFILE.r0;  3'd1: R = DUT.REGFILE.r1;
            3'd2: R = DUT.REGFILE.r2;  3'd3: R = DUT.REGFILE.r3;
            3'd4: R = DUT.REGFILE.r4;  3'd5: R = DUT.REGFILE.r5;
            3'd6: R = DUT.REGFILE.r6;  3'd7: R = DUT.REGFILE.r7;
        endcase
    endfunction

    // Print the registers and flags after each instruction
    task show(input integer cycle);
        $display("  cycle %0d  INS=%h | R0=%h R1=%h R2=%h R3=%h R4=%h R5=%h R6=%h R7=%h | NZCV=%b%b%b%b",
                 cycle, prog[cycle], R(0), R(1), R(2), R(3), R(4), R(5), R(6), R(7),
                 DUT.flagn, DUT.flagz, DUT.flagc, DUT.flagv);
    endtask

    // Reset, then run the first n instructions, one per clock cycle.
    // Inputs change on the falling edge so they're steady at the rising edge.
    task run(input integer n);
        integer k;
        begin
            @(negedge clk) begin rst = 1; ins = 16'hC100; end
            @(negedge clk) rst = 0;
            for (k = 0; k < n; k = k + 1) begin
                ins = prog[k];
                @(negedge clk);                    // the instruction runs on the rising edge in between
                show(k);
            end
            ins = 16'hC100;
        end
    endtask

    // Check a register or the flags against the expected value
    task expect_reg(input [2:0] n, input [15:0] value);
        if (R(n) === value)
            $display("    PASS  R%0d = %h", n, value);
        else begin
            $display("    FAIL  R%0d = %h, expected %h", n, R(n), value);
            errors = errors + 1;
        end
    endtask

    task expect_flags(input [3:0] nzcv);
        if ({DUT.flagn, DUT.flagz, DUT.flagc, DUT.flagv} === nzcv)
            $display("    PASS  NZCV = %b", nzcv);
        else begin
            $display("    FAIL  NZCV = %b%b%b%b, expected %b",
                     DUT.flagn, DUT.flagz, DUT.flagc, DUT.flagv, nzcv);
            errors = errors + 1;
        end
    endtask

    initial begin
        $dumpfile("datapath.vcd");
        $dumpvars(0, tb_datapath);

        $display("\nProgram 1: Lab 1 Task 3 (Figure 5)");
        prog[0] = 16'h0103;   // MOV R0, #3
        prog[1] = 16'h0200;   // MOV R1, R0
        prog[2] = 16'h1301;   // ADD R1, #1
        prog[3] = 16'h102C;   // ADD R3, R0, R1
        run(4);
        expect_reg(0, 16'd3);
        expect_reg(1, 16'd4);
        expect_reg(3, 16'd7);

        $display("\nProgram 2: Lab 1 challenge (Figure 7) - R4 = R0 + R1 + R2 + R3");
        prog[0] = 16'h010C;   // MOV R0, #12
        prog[1] = 16'h03F9;   // MOV R1, #-7
        prog[2] = 16'h05E9;   // MOV R2, #233 (too big for the 8-bit immediate)
        prog[3] = 16'h0701;   // MOV R3, #1
        prog[4] = 16'h1030;   // ADD R4, R0, R1
        prog[5] = 16'h1850;   // ADD R4, R4, R2
        prog[6] = 16'h1870;   // ADD R4, R4, R3
        run(7);
        expect_reg(0, 16'h000C);   //  12
        expect_reg(1, 16'hFFF9);   //  -7
        expect_reg(2, 16'hFFE9);   //  233 is read as -23
        expect_reg(3, 16'h0001);   //   1
        expect_reg(4, 16'hFFEF);   //  12 - 7 - 23 + 1 = -17

        $display("\nProgram 3: 32-bit addition  R1:R0 + R3:R2 -> R5:R4");
        $display("           0x0000FFFF + 0x00000001 = 0x00010000");
        prog[0] = 16'h01FF;   // MOV R0, #-1     R1:R0 = 0x0000_FFFF
        prog[1] = 16'h0300;   // MOV R1, #0
        prog[2] = 16'h0501;   // MOV R2, #1      R3:R2 = 0x0000_0001
        prog[3] = 16'h0700;   // MOV R3, #0
        prog[4] = 16'h1050;   // ADD R4, R0, R2  low words:  FFFF + 0001 = 0000, carry C = 1
        prog[5] = 16'h3274;   // ADC R5, R1, R3  high words: 0000 + 0000 + C = 0001
        run(6);
        expect_reg(4, 16'h0000);
        expect_reg(5, 16'h0001);

        $display("\nProgram 4: AND, LSL and CMP");
        prog[0] = 16'h0105;   // MOV R0, #5
        prog[1] = 16'h0307;   // MOV R1, #7
        prog[2] = 16'h502C;   // AND R3, R0, R1   5 & 7 = 5
        prog[3] = 16'h7423;   // LSL R2, R1, #3   7 << 3 = 56 = 0x38
        prog[4] = 16'h6020;   // CMP R0, R1       5 - 7: flags only, R0 unchanged
        run(5);
        expect_reg(0, 16'd5);      // CMP didn't change R0
        expect_reg(3, 16'd5);
        expect_reg(2, 16'h0038);
        expect_flags(4'b1000);     // 5 - 7 is negative, so N = 1

        $display("\n================ EEP1 datapath programs ================");
        if (errors == 0) $display(" RESULT: PASS - all programs correct");
        else             $display(" RESULT: FAIL - %0d checks failed", errors);
        $display("=========================================================");
        $finish;
    end

endmodule