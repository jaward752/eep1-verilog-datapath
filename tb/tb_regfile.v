`timescale 1ns/1ps

// Register file testbench: checks reset, writing, reading and write enable.

module tb_regfile;

    reg clk = 0;
    reg rst = 1;
    reg wen1 = 0;
    reg [2:0] ad1 = 0, ad2 = 0, ad3 = 0;
    reg [15:0] din1 = 0;
    wire [15:0] dout2, dout3;
    integer errors = 0, checks = 0, n;

    regfile DUT (.clk(clk), .rst(rst), .wen1(wen1), .ad1(ad1), .din1(din1),
                 .ad2(ad2), .dout2(dout2), .ad3(ad3), .dout3(dout3));

    always #5 clk = ~clk;   // one clock cycle every 10 ns

    // Write a value to register n
    task write(input [2:0] r, input [15:0] value);
        begin
            @(negedge clk);   // change inputs on the falling edge
            wen1 = 1; ad1 = r; din1 = value;
            @(negedge clk);   // the write happens on the rising edge in between
            wen1 = 0;
        end
    endtask

    // Read register r and check its value
    task check(input [2:0] r, input [15:0] expected);
        begin
            ad2 = r; #1;
            checks = checks + 1;
            if (dout2 === expected) $display("PASS  R%0d = %h", r, dout2);
            else begin $display("FAIL  R%0d = %h, expected %h", r, dout2, expected); errors = errors + 1; end
        end
    endtask

    initial begin
        $dumpfile("regfile.vcd"); $dumpvars(0, tb_regfile);

        // Put junk in every register, then reset
        @(negedge clk); rst = 0;
        for (n = 0; n < 8; n = n + 1) write(n, 16'hDEAD);
        @(negedge clk); rst = 1;
        @(negedge clk); rst = 0;

        $display("-- after reset, all registers 0");
        for (n = 0; n < 8; n = n + 1) check(n, 16'h0000);

        $display("-- write and read back");
        write(3, 16'h1234);
        write(7, 16'hBEEF);
        check(3, 16'h1234);
        check(7, 16'hBEEF);

        $display("-- the other registers are unaffected");
        for (n = 0; n < 8; n = n + 1)
            if (n != 3 && n != 7) check(n, 16'h0000);

        $display("-- wen1 = 0 must NOT write");
        @(negedge clk); wen1 = 0; ad1 = 3; din1 = 16'hFFFF;
        @(negedge clk);
        check(3, 16'h1234);   // still the old value

        $display("-- both read ports at once");
        ad2 = 3; ad3 = 7; #1;
        checks = checks + 1;
        if (dout2 === 16'h1234 && dout3 === 16'hBEEF) $display("PASS  dout2=%h dout3=%h", dout2, dout3);
        else begin $display("FAIL  dout2=%h dout3=%h", dout2, dout3); errors = errors + 1; end

        if (errors == 0) $display("RESULT: PASS (%0d checks)", checks);
        else             $display("RESULT: FAIL (%0d of %0d checks failed)", errors, checks);
        $finish;
    end

endmodule
