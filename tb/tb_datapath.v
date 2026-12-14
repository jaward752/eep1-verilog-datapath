// Datapath testbench: runs seven EEP1 programs, one instruction per clock cycle,
// and checks the registers, flags and data memory at the end of each one.
//   1. MOV and ADD (Lab 1, Task 3)
//   2. Add R0 to R3 into R4 (Lab 1 challenge)
//   3. 32-bit addition using ADC
//   4. AND, LSL and CMP (CMP changes the flags but not the registers)
//   5. LDR and STR, with both kinds of address
//   6. EXT: 16-bit constants and addresses
//   7. JSR saves the return address, and DPEN = 0 stops a write
//
// The datapath is only part of the CPU, so this testbench also stands in for
// the rest: the program counter, the data memory and the flag registers.
`timescale 1ns/1ps

module tb_datapath;

    localparam [15:0] NOP = 16'hC100;   // a jump that is never taken

    reg         clk = 0;
    reg         rst = 1;
    reg  [15:0] ins = NOP;
    reg         dpen = 1;

    // One clock cycle every 10 ns
    always #5 clk = ~clk;

    // ---------- Stand-ins for the rest of the CPU ----------
    reg  [15:0] pc = 0;                        // address of the current instruction
    reg  [15:0] dmem [0:65535];                // data memory
    reg         n = 0, z = 0, c = 0, v = 0;    // flag registers

    wire        flagn, flagz, flagc, flagv, memwen;
    wire [15:0] raout, immext, memdin, memaddr;
    wire [15:0] memdout = dmem[memaddr];       // memory reads straight away

    datapath DUT (.clk(clk), .rst(rst), .ins(ins), .dpen(dpen), .flagcin(c),
                  .pcin(pc + 16'd1), .memdout(memdout),
                  .flagn(flagn), .flagz(flagz), .flagc(flagc), .flagv(flagv),
                  .raout(raout), .immext(immext),
                  .memwen(memwen), .memdin(memdin), .memaddr(memaddr));

    // STR writes memory on the clock edge
    always @(posedge clk)
        if (memwen) dmem[memaddr] <= memdin;

    // Which flags each instruction writes (the EEP1 instruction set):
    // every ALU instruction writes N and Z; C is not written by MOV or AND;
    // V is only written by arithmetic (not MOV, AND or shifts).
    wire       is_alu = ~ins[15];
    wire [2:0] op     = ins[14:12];
    wire write_nz = is_alu;
    wire write_c  = is_alu && (op != 3'd0) && (op != 3'd5);
    wire write_v  = is_alu && (op != 3'd0) && (op != 3'd5) && (op != 3'd7);

    always @(posedge clk) begin
        if (rst) begin
            n <= 1'b0; z <= 1'b0; c <= 1'b0; v <= 1'b0;
        end else if (dpen) begin
            if (write_nz) begin n <= flagn; z <= flagz; end
            if (write_c) c <= flagc;
            if (write_v) v <= flagv;
        end
    end
    // --------------------------------------------------------

    reg [15:0] prog [0:15];        // the program to run
    reg        en   [0:15];        // DPEN for each instruction
    integer    errors = 0, checks = 0, k;

    // Read register r from inside the design
    function [15:0] R(input [2:0] r);
        case (r)
            3'd0: R = DUT.REGFILE.r0;  3'd1: R = DUT.REGFILE.r1;
            3'd2: R = DUT.REGFILE.r2;  3'd3: R = DUT.REGFILE.r3;
            3'd4: R = DUT.REGFILE.r4;  3'd5: R = DUT.REGFILE.r5;
            3'd6: R = DUT.REGFILE.r6;  3'd7: R = DUT.REGFILE.r7;
        endcase
    endfunction

    // Print the registers and flags after each instruction
    task show(input integer cycle);
        $display("  cycle %0d  INS=%h | R0=%h R1=%h R2=%h R3=%h R4=%h R5=%h R6=%h R7=%h | NZCV=%b%b%b%b",
                 cycle, prog[cycle], R(0), R(1), R(2), R(3), R(4), R(5), R(6), R(7), n, z, c, v);
    endtask

    // Start a new program: every instruction enabled
    task clear;
        for (k = 0; k < 16; k = k + 1) begin prog[k] = NOP; en[k] = 1'b1; end
    endtask

    // Reset, empty the data memory, then run the first m instructions,
    // one per clock cycle. Inputs change on the falling edge so they're
    // steady at the rising edge.
    task run(input integer m);
        integer i;
        begin
            for (i = 0; i < 65536; i = i + 1) dmem[i] = 16'h0000;
            @(negedge clk) begin rst = 1; ins = NOP; dpen = 1; pc = 0; end
            @(negedge clk) rst = 0;
            for (i = 0; i < m; i = i + 1) begin
                pc = i; ins = prog[i]; dpen = en[i];
                @(negedge clk);                    // the instruction runs on the rising edge in between
                show(i);
            end
            ins = NOP; dpen = 1;
        end
    endtask

    // Check a register, the flags or a memory word against the expected value
    task expect_reg(input [2:0] r, input [15:0] value);
        begin
            checks = checks + 1;
            if (R(r) === value) $display("    PASS  R%0d = %h", r, value);
            else begin
                $display("    FAIL  R%0d = %h, expected %h", r, R(r), value);
                errors = errors + 1;
            end
        end
    endtask

    task expect_flags(input [3:0] nzcv);
        begin
            checks = checks + 1;
            if ({n, z, c, v} === nzcv) $display("    PASS  NZCV = %b", nzcv);
            else begin
                $display("    FAIL  NZCV = %b%b%b%b, expected %b", n, z, c, v, nzcv);
                errors = errors + 1;
            end
        end
    endtask

    task expect_mem(input [15:0] addr, input [15:0] value);
        begin
            checks = checks + 1;
            if (dmem[addr] === value) $display("    PASS  mem[%h] = %h", addr, value);
            else begin
                $display("    FAIL  mem[%h] = %h, expected %h", addr, dmem[addr], value);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("datapath.vcd");
        $dumpvars(0, tb_datapath);

        $display("\nProgram 1: Lab 1 Task 3 (Figure 5)");
        clear;
        prog[0] = 16'h0103;   // MOV R0, #3
        prog[1] = 16'h0200;   // MOV R1, R0
        prog[2] = 16'h1301;   // ADD R1, #1
        prog[3] = 16'h102C;   // ADD R3, R0, R1
        run(4);
        expect_reg(0, 16'd3);
        expect_reg(1, 16'd4);
        expect_reg(3, 16'd7);

        $display("\nProgram 2: Lab 1 challenge (Figure 7) - R4 = R0 + R1 + R2 + R3");
        clear;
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
        clear;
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
        clear;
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

        $display("\nProgram 5: LDR and STR");
        clear;
        prog[0] = 16'h0112;   // MOV R0, #0x12
        prog[1] = 16'h0305;   // MOV R1, #5        base address
        prog[2] = 16'hA023;   // STR R0, [R1, #3]  mem[5 + 3] = 0x12
        prog[3] = 16'h8508;   // LDR R2, [#8]      R2 = mem[8]
        prog[4] = 16'h07FE;   // MOV R3, #-2
        prog[5] = 16'hA63F;   // STR R3, [R1, #-1] mem[5 - 1] = 0xFFFE
        prog[6] = 16'h883F;   // LDR R4, [R1, #-1] R4 = mem[4]
        run(7);
        expect_mem(16'h0008, 16'h0012);
        expect_mem(16'h0004, 16'hFFFE);
        expect_reg(2, 16'h0012);
        expect_reg(4, 16'hFFFE);

        $display("\nProgram 6: EXT supplies the top 8 bits of the next immediate");
        clear;
        prog[0] = 16'hD012;   // EXT #0x12
        prog[1] = 16'h0134;   // MOV R0, #0x34     R0 = 0x1234, not sign-extended
        prog[2] = 16'h0380;   // MOV R1, #0x80     no EXT this time: R1 = 0xFF80
        prog[3] = 16'hD004;   // EXT #0x04
        prog[4] = 16'hA100;   // STR R0, [#0x00]   address 0x0400
        prog[5] = 16'hD004;   // EXT #0x04
        prog[6] = 16'h8500;   // LDR R2, [#0x00]   R2 = mem[0x0400]
        prog[7] = 16'h8700;   // LDR R3, [#0x00]   no EXT: R3 = mem[0x0000]
        prog[8] = 16'hD001;   // EXT #0x01
        prog[9] = 16'h1300;   // ADD R1, #0x00     R1 = 0xFF80 + 0x0100 = 0x0080, carry out
        run(10);
        expect_reg(0, 16'h1234);
        expect_mem(16'h0400, 16'h1234);
        expect_reg(2, 16'h1234);
        expect_reg(3, 16'h0000);
        expect_reg(1, 16'h0080);
        expect_flags(4'b0010);     // positive, not zero, carry, no overflow

        $display("\nProgram 7: JSR and DPEN");
        clear;
        prog[0] = 16'h0F00;   // MOV R7, #0
        prog[1] = 16'h0D09;   // MOV R6, #9
        prog[2] = 16'hCE05;   // JSR (at address 2): R7 = return address 3
        prog[3] = 16'h1D01;   // ADD R6, #1        with DPEN = 0: not written
        prog[4] = 16'h1D01;   // ADD R6, #1        R6 = 10
        en[3]   = 1'b0;
        run(5);
        expect_reg(7, 16'h0003);
        expect_reg(6, 16'h000A);

        $display("\n================ EEP1 datapath programs ================");
        if (errors == 0) $display(" RESULT: PASS - all %0d checks correct", checks);
        else             $display(" RESULT: FAIL - %0d of %0d checks failed", errors, checks);
        $display("=========================================================");
        $finish;
    end

endmodule
