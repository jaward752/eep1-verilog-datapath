# EEP1 CPU Datapath in Verilog

A Verilog implementation of the datapath of **EEP1**, a 16-bit RISC CPU used in the Digital Electronics and Computer Architecture course at Imperial College London.

In the lab, I worked with the EEP1 datapath as a schematic in Issie. In this project I rebuilt it in Verilog sheet by sheet, with the same blocks and signal names, and verified it with self-checking testbenches.

## Results

| Testbench | What it tests | Result |
|---|---|---|
| `tb_alu.v` | 100,000 randomised ALU tests against an independent reference model, every output checked | **0 mismatches** |
| `tb_dpdecode.v` | Every one of the 65,536 possible instructions through the decoder | **0 mismatches** |
| `tb_regfile.v` | Reset, write/read-back, write enable, both read ports | **PASS** (18 checks) |
| `tb_datapath.v` | 7 EEP1 machine-code programs, including 32-bit addition, `LDR`/`STR`, `EXT` and `JSR` | **PASS** (26 checks) |

---

## Contents

1. [The EEP1 CPU](#1-the-eep1-cpu)
2. [Instruction set](#2-instruction-set)
3. [What this project implements](#3-what-this-project-implements)
4. [Design: module by module](#4-design-module-by-module)
5. [Verification](#5-verification)
6. [Running it](#6-running-it)
7. [Repository structure](#7-repository-structure)
8. [Next steps](#8-next-steps)

---

## 1. The EEP1 CPU

EEP1 is a teaching CPU designed around the same principles as Arm processors.

| Feature | EEP1 |
|---|---|
| Word size | 16 bits (data, registers and instructions) |
| Architecture | **Harvard**: separate memories for code and data |
| Instruction style | **RISC**: simple, regular instructions |
| Execution | **Single-cycle**: every instruction completes in one clock cycle |
| Registers | 8 general-purpose registers, R0–R7 |
| Memory access | **Load/store**: only `LDR`/`STR` touch memory; everything else works on registers |
| Condition flags | N (negative), Z (zero), C (carry), V (signed overflow) |
| Reset state | All registers and flags start at 0 |

**RISC vs CISC.** In a RISC design every instruction does one simple job, such as one add or one load. That makes the hardware simpler and lets each instruction finish in a single cycle. CISC designs (like x86) have complex instructions that can, for example, read memory and do arithmetic at once.

**Harvard architecture.** Instructions and data sit in separate memories with separate buses, so the CPU can fetch an instruction and access data in the same cycle.

**A CPU has two halves:**
- The **datapath** moves and transforms data: the decoder, the register file, the ALU, the address and data paths for `LDR` and `STR`, and the logic that picks what gets written back. **This is what this project implements.**
- The rest of the CPU decides which instruction runs next and holds the CPU's state outside the registers: the program counter and jump logic, the flag registers, and the code and data memories.

---

## 2. Instruction set

Every EEP1 instruction is 16 bits. The top bits select the instruction type:

| Top bits | Type |
|---|---|
| `0xxx` | ALU instruction |
| `100x` | `LDR` (load) |
| `101x` | `STR` (store) |
| `1100` | Jump. `JSR` is `0xCE..` |
| `1101 0000` | `EXT` (`0xD0..`) |

### ALU instruction formats

```
 bit:     15 | 14 13 12 | 11 10 9 |  8   | 7 6 5 |  4   | 3 2 1 0
 reg-reg:  0 |  ALUOPC  |    a    |  0   |   b   |    c       | 0 0
 reg-imm:  0 |  ALUOPC  |    a    |  1   |      Imms8 (IMM)
 shift:    0 |    7     |    a    | sop1 |   b   | sop0 |  SCNT
```

- `a`, `b`, `c` are 3-bit register numbers (Ra, Rb, Rc).
- `Imms8` is an 8-bit **signed** immediate (−128 to 127), sign-extended to 16 bits.
- For shifts, the 2-bit shift opcode is split across bits 8 and 4, and `SCNT` is a 4-bit shift amount (0–15).

### ALU operations

| ALUOPC | Instruction | Register form | Immediate form | Result | Writes to | Flags written |
|---|---|---|---|---|---|---|
| 0 | MOV | `MOV Ra, Rb` | `MOV Ra, #IMM` | B | Ra | N, Z |
| 1 | ADD | `ADD Rc, Ra, Rb` | `ADD Ra, #IMM` | Ra + B | Rc (Ra if imm) | N, Z, C, V |
| 2 | SUB | `SUB Rc, Ra, Rb` | `SUB Ra, #IMM` | Ra − B | Rc (Ra if imm) | N, Z, C, V |
| 3 | ADC | `ADC Rc, Ra, Rb` | `ADC Ra, #IMM` | Ra + B + C | Rc (Ra if imm) | N, Z, C, V |
| 4 | SBC | `SBC Rc, Ra, Rb` | `SBC Ra, #IMM` | Ra − B + (C − 1) | Rc (Ra if imm) | N, Z, C, V |
| 5 | AND | `AND Rc, Ra, Rb` | `AND Ra, #IMM` | Ra & B | Rc (Ra if imm) | N, Z |
| 6 | CMP | `CMP Ra, Rb` | `CMP Ra, #IMM` | Ra − B | *nothing* | N, Z, C, V |
| 7 | SHIFT | `LSL/LSR/ASR/XSR Ra, Rb, #SCNT` | — | Rb shifted | Ra | N, Z, C (last bit out) |

B is either Rb or the sign-extended immediate.

### Shift types

| SHIFTOPC | Shift | Fills with | Use |
|---|---|---|---|
| 0 | LSL | 0 | Multiply by 2ⁿ |
| 1 | LSR | 0 | Unsigned divide by 2ⁿ |
| 2 | ASR | the sign bit | Signed divide by 2ⁿ (negative numbers stay negative) |
| 3 | XSR | the carry flag | Shifting numbers that span several registers |

### Flags

| Flag | Meaning | Set when |
|---|---|---|
| N | Negative | Result bit 15 is 1 |
| Z | Zero | Result is 0 |
| C | Carry | Carry out of the adder (for subtraction: 1 = no borrow, i.e. Ra ≥ B unsigned), or the last bit shifted out |
| V | Overflow | A signed result didn't fit in −32768..32767 |

Flags are only changed by ALU instructions. ADC and SBC **read** the carry flag, which is what allows arithmetic on numbers wider than 16 bits.

### Memory, JSR and EXT

```
 bit:              15 14 13 12 | 11 10 9 |  8  | 7 6 5 | 4 3 2 1 0
 LDR/STR offset:    1  0  S  0 |    a    |  0  |   b   |   Imms5
 LDR/STR direct:    1  0  S  0 |    a    |  1  |       Imms8
 JSR:               1  1  0  0 |  1 1 1  |  0  |   jump offset
 EXT:               1  1  0  1 |  0 0 0  |  0  |   top 8 bits
```

S is 0 for `LDR` and 1 for `STR`.

| Instruction | Example | What the datapath does |
|---|---|---|
| `LDR Ra, [Rb, #Imms5]` | `LDR R4, [R1, #-1]` | Address = Rb + Imms5 (−16 to 15). Ra = the word read from memory |
| `LDR Ra, [#Imms8]` | `LDR R2, [#8]` | Address = the immediate on its own |
| `STR Ra, [...]` | `STR R0, [R1, #3]` | Same addresses. Writes Ra to memory |
| `JSR` | `JSR sub` | R7 = the return address (PC + 1), supplied by the control path |
| `EXT #x` | `EXT #0x12` | The next instruction's immediate becomes x:imm8 instead of being sign-extended |

The jump itself (changing the PC) is done by the control path. The datapath gives it Ra (`RAOUT`, used by `RET`) and the immediate after `EXT` (`IMMEXT`, so jumps can use 16-bit offsets).

---

## 3. What this project implements

The whole EEP1 datapath sheet:

![Datapath schematic](images/datapath_issie.png)

| Port | Direction | Meaning |
|---|---|---|
| `INS` | in | The instruction |
| `DPEN` | in | Datapath enable: 0 stops register writes |
| `FLAGCIN` | in | The carry flag, for ADC, SBC and XSR |
| `PCIN` | in | The return address that `JSR` writes to R7 |
| `MEMDOUT` | in | The word read from data memory |
| `FLAGN`, `FLAGZ`, `FLAGC`, `FLAGV` | out | The new flag values |
| `RAOUT` | out | Ra, for the control path (`RET` jumps to R7) |
| `IMMEXT` | out | The immediate after `EXT`, for jumps |
| `MEMADDR`, `MEMDIN`, `MEMWEN` | out | Data memory address, the word to write (Ra), and write enable (`STR`) |

The Verilog also has `clk` and `rst`. In Issie every register starts at 0 when the simulation starts; the reset input does the same job.

**One instruction, one cycle.** Take `ADD R3, R0, R1`:

1. **Decode:** DPDECODE splits the instruction into a = R0, b = R1, c = R3, ALUOPC = ADD.
2. **Read:** the register file outputs R0 and R1 straight away (combinational read).
3. **Select:** `OP2SEL = 0`, so the ALU's second input is R1 rather than an immediate.
4. **Compute:** the ALU adds them, and NZGEN and the ALU work out the new N, Z, C and V (all combinational).
5. **Write back:** on the **rising clock edge**, the result is stored in R3 (`AD1SELC = 1` selects field c), and the flag registers outside the datapath take the new flags.

A load works the same way. For `LDR R4, [R1, #-1]`, ADD1 adds R1 and −1, MUX4 sends that to `MEMADDR`, the memory answers on `MEMDOUT`, MUX2 picks it instead of the ALU result, and R4 is written at the clock edge.

Everything except the final write is combinational, which is why a register's new value appears one clock edge after the instruction that writes it.

---

## 4. Design: module by module

Each Verilog module corresponds to a sheet in the lab's Issie design, with the same blocks and signal names. The comments in the Verilog use the schematic's labels (`MUX1`, `G12` and so on), so each line can be traced back to the sheet.

```
datapath.v            DATAPATH: top level
├── dpdecode.v        DPDECODE: instruction decoder
├── extend.v          EXTEND: the EXT prefix
├── regfile.v         REG16X8: R0..R7
├── alu.v             ALU
│   ├── aludecode.v     ALUDECODE: controls the adder
│   ├── addsub.v        ADDSUB: adder / subtractor
│   └── shifter.v       SHIFT: barrel shifter
│       └── shiftn.v      SHIFT1, SHIFT2, SHIFT4, SHIFT8: one stage
└── nzgen.v           NZGEN: the N and Z flags
```

Where the Verilog is written differently from the schematic, the hardware it describes is the same:
- The `rst` input replaces Issie's registers starting at 0.
- The four shifter stages are one module with a `parameter`, used four times.
- The decoder's demultiplexer `DM1` is written as comparisons (`ALUOPC == 6`).

### `datapath.v`: the top level

| Schematic | Verilog | Job |
|---|---|---|
| `DECODE` (DPDECODE) | `dpdecode DECODE` | Instruction fields and control signals |
| `EXTEND` | `extend EXTEND` | The immediate, with the top 8 bits from a previous `EXT` |
| `MUX1` | `ad1 = ad1selc ? c : a` | Write to Rc or Ra |
| `G1` | `regwen = dpen & wen1` | Only write a register when the datapath is enabled |
| `REGFILE` (REG16X8) | `regfile REGFILE` | R0–R7. Port 2 reads Ra, port 3 reads Rb |
| `ALU` | `alu ALU` | The result, C and V |
| `MUX2` | `result = memldr ? memdout : alu_out` | `LDR` writes back the memory word instead |
| `NZGEN` | `nzgen NZGEN` | N and Z from the result |
| `MUX3` | `din1 = pcwrite ? pcin : result` | `JSR` writes the return address instead |
| `ADD1`, `MUX4` | `memaddr = op2sel ? immext : rb + imms5` | The memory address |
| `MEMWEN`, `MEMDIN`, `RAOUT` | `memstr`, `ra`, `ra` | Outputs to the memory and control path |

The flag registers aren't on this sheet. The datapath only works out the new flag values. The registers that hold them, and the rules for which instructions write which flags, sit outside it.

### `regfile.v`: the register file

![Register file schematic](images/regfile_issie.png)

- 8 registers × 16 bits = 128 D flip-flops (`REG0`–`REG7`).
- **One write port** (`AD1`, `DIN1`, `WEN1`), clocked: a register only changes on the rising clock edge, and only if its enable is 1.
- **Two read ports** (`AD2 → DOUT2`, `AD3 → DOUT3`), combinational. Two ports are needed so instructions like `ADD Rc, Ra, Rb` can read both operands in one cycle.

| Schematic | Verilog |
|---|---|
| `REG0`–`REG7` (16-bit registers with enable) | `reg [15:0] r0 ... r7;` updated in `always @(posedge clk)` |
| Demultiplexer `DM1`: `WEN1` on DATA, `AD1` on SEL, one output per register enable | `we = wen1 ? (8'b1 << ad1) : 8'b0;` |
| 8-to-1 multiplexers `MUX1` (SEL = `AD2`) and `MUX2` (SEL = `AD3`) | Two `assign dout2 = ...` / `assign dout3 = ...` multiplexer chains |

### `dpdecode.v`: the instruction decoder

![Datapath decoder schematic](images/dpdecode_issie.png)

Splits the instruction into fields (pure wiring) and generates the control signals:

| Signal | Meaning | Logic (schematic gates) |
|---|---|---|
| `A`, `B`, `C`, `ALUOPC`, `SCNT` | Instruction fields | Wires from bits 11:9, 7:5, 4:2, 14:12 and 3:0 |
| `SHIFTOPC` | Shift type | Bits 8 and 4 joined (`MW2`) |
| `IMMS8` | 8-bit immediate, sign-extended | Bit 7 copied into the top 8 bits (`S1`, `MW3`) |
| `IMMS5` | 5-bit memory offset, sign-extended | Bit 4 copied into the top 11 bits (`S2`, `MW1`) |
| `OP2SEL` | Use the immediate (or a direct address) | Bit 8 AND NOT SHIFT (`G14`, `G13`) |
| `AD1SELC` | Write to Rc instead of Ra | NOT (bit 8 OR NOT (ADD or SUB or ADC or SBC or AND)): OR chain `G8`–`G5`, `G11`, NOR `G12`. In other words, the register form of ADD, SUB, ADC, SBC or AND |
| `WEN1` | Write a register | (ALU AND NOT CMP) OR JSR OR LDR (`G3`, `G4`, `G2`, `G10`) |
| `PCWRITE` | `JSR`: write the return address | Bits 15:8 = `0xCE` (`EQ4`) |
| `EXT` | `EXT` instruction | Bits 15:8 = `0xD0` (`EQ1`) |
| `MEMLDR` | `LDR` | Bits 15:13 = 4 (`EQ2`) |
| `MEMSTR` | `STR` | Bits 15:13 = 5 (`EQ3`) |

The demultiplexer `DM1` turns ALUOPC into one wire per ALU instruction, active only when bit 15 = 0 (`G1`). In Verilog each wire is written as, for example, `is_cmp = is_alu & (ins[14:12] == 3'd6)`.

**CMP vs SUB:** both do exactly the same subtraction. CMP sets `WEN1 = 0`, so the result is discarded and only the flags change.

### `extend.v`: the EXT prefix

![EXTEND schematic](images/extend_issie.png)

On every clock edge, the 8-bit register `REG1` stores the low 8 bits of the instruction's immediate, and the flip-flop `FF1` stores whether the instruction was `EXT`. So during the next instruction they hold the previous one's immediate and whether it was `EXT`:

- **After an `EXT`:** `MUX1` picks `REG1` joined to this instruction's 8 bits (`MW1`), so `IMMEXT` = x:imm8.
- **Otherwise:** `IMMEXT` is the normal sign-extended immediate.

For example, `EXT #0x12` then `MOV R0, #0x34` puts `0x1234` in R0. The same works for `LDR`/`STR` direct addresses and for jump offsets.

### `nzgen.v`: the N and Z flags

![NZGEN schematic](images/nzgen_issie.png)

N is bit 15 of the result, and Z is 1 when all 16 bits are 0 (`EQ1`). Because NZGEN sits after `MUX2`, the result it sees is the loaded word for `LDR` and the ALU output for everything else.

### `alu.v`: the ALU

![ALU schematic](images/alu_issie.png)

`MUX1` picks the second operand: Rb, or the immediate when `OP2SEL = 1`. The adder, the 16-bit AND and the barrel shifter then all compute in parallel every cycle, and an 8-to-1 output multiplexer (`MUX2`, selected by ALUOPC) picks the result:

| ALUOPC | Output from |
|---|---|
| 0 (MOV) | the second operand, passed through |
| 1, 2, 3, 4, 6 | adder / subtractor |
| 5 (AND) | AND gates |
| 7 (SHIFT) | barrel shifter |

- **Carry flag:** `MUX3` takes the carry from the shifter when ALUOPC = 7 (`EQ1`), otherwise from the adder.
- **Overflow flag:** comes straight from the adder.
- **The shifter always shifts Rb**, not the immediate (bit 8 is part of the shift type).

C and V come out of the ALU for every instruction. For MOV and AND (and V for shifts) they are whatever the adder produced, and the flag registers simply don't take them.

CMP is identical to SUB inside the ALU. The difference is in the decoder.

### `aludecode.v`: controls the adder

![ALU decoder schematic](images/aludecode_issie.png)

The schematic is two 8-input lookup multiplexers with constant inputs (0, 1 or FLAGCIN), both selected by ALUOPC. The Verilog is the same two lookup tables:

| ALUOPC | Instruction | INVERT | ADDSUBCIN | Adder computes |
|---|---|---|---|---|
| 1 | ADD | 0 | 0 | a + b |
| 2 | SUB | 1 | 1 | a + ~b + 1 = a − b |
| 3 | ADC | 0 | FLAGCIN | a + b + C |
| 4 | SBC | 1 | FLAGCIN | a + ~b + C = a − b + (C − 1) |
| 6 | CMP | 1 | 1 | a − b |
| 0, 5, 7 | MOV, AND, SHIFT | 0 | 0 | a + b (not selected as the result) |

### `addsub.v`: one adder for five instructions

![Adder/subtractor schematic](images/addsub_issie.png)

Computes `INA + (INVERT ? ~INB : INB) + CARRYIN` (`NOT1`, `MUX1`, `ADD1`).

In two's complement, −b = ~b + 1, so subtraction is just addition with b inverted and a carry-in of 1. This lets ADD, SUB, ADC, SBC and CMP share a single adder.

- The sum is 17 bits wide, so the carry out of bit 15 lands in bit 16.
- **Overflow:** if both adder inputs have the same sign but the result's sign differs, the true answer didn't fit (e.g. `0x7FFF + 1 = 0x8000`). `G1` (XNOR) checks the inputs' signs match, `G2` (XOR) checks the result's sign changed, and `G3` (AND) combines them.

### `shifter.v`: the barrel shifter

![Barrel shifter schematic](images/shifter_issie.png)

Four stages in series that shift by 1, 2, 4 and 8. Each is enabled by one bit of SCNT, so any shift from 0 to 15 takes **one cycle** and only **four levels of logic**:

```
SCNT = 5 = 0101b   ->   SHIFT1 on, SHIFT2 off, SHIFT4 on, SHIFT8 off   ->   1 + 4 = 5 bits
```

Using 15 single-bit stages instead would need 15 levels of logic.

- **Carry:** chained from stage to stage, so the final carry out is the last bit shifted out overall. The chain starts at constant 0 (`C1`), so a shift by 0 gives a carry of 0.
- **XSR:** the carry flag (`SFTIN`) goes to every stage, so every bit shifted in by XSR is the carry flag.

In the schematic the stages are four separate sheets. In Verilog, one module (`shiftn.v`) is written once with a `parameter N` and used four times with N = 1, 2, 4 and 8.

### `shiftn.v`: one shifter stage

![SHIFT1 stage schematic](images/shift1_issie.png)

When `EN = 0` the stage passes its input and carry straight through (`MUX1`, `MUX5`). When `EN = 1` it shifts by N bits:

| SHIFTOPC | Shift | Direction | Bits shifted in (`MUX4`) |
|---|---|---|---|
| 0 | LSL | left | 0 |
| 1 | LSR | right | 0 |
| 2 | ASR | right | the sign bit, so negative numbers stay negative |
| 3 | XSR | right | the carry flag (`SFTIN`) |

`MUX2` selects the shifted word and `MUX3` selects the bit that falls off the end, which becomes the carry out.

SHIFT2, SHIFT4 and SHIFT8 are the same circuit with wider fields: the bit from `MUX4` is copied N times (`S1`), and N zeros fill the right-hand end for LSL (`C1`). That's why one Verilog module with `parameter N` covers all four.

<details>
<summary>SHIFT2, SHIFT4 and SHIFT8 schematics</summary>

![SHIFT2 stage schematic](images/shift2_issie.png)

![SHIFT4 stage schematic](images/shift4_issie.png)

![SHIFT8 stage schematic](images/shift8_issie.png)

</details>

XSR is meant to be used as a 1-bit shift: `XSR` then moves the bit that fell out of one register into the top of the next, for numbers wider than 16 bits.

### Verilog concepts used

| Hardware (Issie) | Verilog |
|---|---|
| A schematic sheet | `module ... endmodule` |
| Placing a sub-sheet | Module instantiation, e.g. `addsub ADDSUB ( ... );` |
| Wire / bus | `wire [15:0] name;` |
| Gates, multiplexers, adders | `assign` or `always @(*)` (combinational) |
| D flip-flops | `always @(posedge clk)` with non-blocking `<=` |
| Four near-identical sheets | One module with a `parameter` |
| Multiplexer with constant inputs | A lookup table indexed by the select, e.g. `inv_table[aluopc]` |
| Bus splitting and joining | Bit slices `ins[11:9]`, concatenation `{a, b}`, replication `{8{x}}` |

`` `default_nettype none `` is used in every design file, so a misspelt wire name becomes a compile error instead of silently creating a new, unconnected wire.

---

## 5. Verification

All testbenches are **self-checking**: they compare outputs against expected values and report PASS/FAIL themselves, rather than relying on reading waveforms by eye.

### `tb_alu.v`: randomised testing against a reference model

```
repeat 100,000 times:
    1. pick random inputs (biased towards edge cases)
    2. wait for the ALU to settle
    3. compute the expected result with a reference model
    4. compare the result, carry and overflow; count mismatches
```

- **Edge-case bias:** 5 out of 8 random values are forced to `0x0000`, `0x0001`, `0x7FFF`, `0x8000` or `0xFFFF`, where carry and overflow bugs hide. Purely random 16-bit values almost never hit these.
- **Independent reference model:** expected results are computed with ordinary integer arithmetic rather than hardware tricks. For example, the hardware detects overflow from sign bits, while the reference simply checks whether the true answer lies outside −32768..32767. Because the two use different methods, a mistake in one is very unlikely to be repeated in the other.
- **Every output, every test:** the result, C and V are checked for every instruction and every shift type, including XSR by more than 1 bit and shifts by 0.
- **Fixed seed:** the random sequence is repeatable, so any failure can be reproduced exactly.

**Result:**

```
========== EEP1 ALU random test ==========
 Tests run : 100000
 MOV 12481 | ADD 12334 | SUB 12376 | ADC 12530 | SBC 12587 | AND 12485 | CMP 12568 | SHIFT 12639
 Shifts: LSL 3169 | LSR 3209 | ASR 3183 | XSR 3078
 Mismatches: 0
 RESULT: PASS
==========================================
```

### `tb_dpdecode.v`: every possible instruction

A 16-bit instruction has only 65,536 possible values, so the decoder is tested on all of them. Each output is checked against a reference written from the instruction set: which top bits mean ALU, `LDR`, `STR`, `JSR` and `EXT`, and which instructions write a register.

```
========== EEP1 decoder: every instruction ==========
 Instructions tried: 65536  (ALU 32768, LDR 8192, STR 8192, JSR 256, EXT 256)
 Mismatches: 0
 RESULT: PASS
=====================================================
```

### `tb_regfile.v`: register file

Uses a generated clock, changing inputs on the falling edge so they are stable when the register file samples on the rising edge. It checks:

1. All 8 registers are 0 after reset, even after being filled with other values.
2. Written values read back correctly, and the other 6 registers are unaffected.
3. Nothing is written when `WEN1 = 0` (the mechanism CMP relies on).
4. Both read ports work at the same time.

### `tb_datapath.v`: real EEP1 programs

Feeds machine code into the datapath one instruction per clock cycle, prints the registers and flags each cycle, and checks the final state.

The datapath is only part of a CPU, so the testbench also stands in for the rest of it:
- a **program counter**, which gives `JSR` its return address;
- a **64K-word data memory**, read straight away and written on the clock edge;
- the four **flag registers**, written with the EEP1 rules: every ALU instruction writes N and Z, MOV and AND don't write C, and only arithmetic writes V.

| Program | Instructions | Checks |
|---|---|---|
| MOV/ADD (lab Task 3) | `MOV R0,#3` · `MOV R1,R0` · `ADD R1,#1` · `ADD R3,R0,R1` | R0 = 3, R1 = 4, R3 = 7 |
| Sum four registers (lab challenge) | 4 × `MOV`, 3 × `ADD` | R4 = 0xFFEF (−17) |
| 32-bit addition | `ADD R4,R0,R2` then `ADC R5,R1,R3` | 0x0000FFFF + 1 = 0x00010000 |
| AND / LSL / CMP | `AND R3,R0,R1` · `LSL R2,R1,#3` · `CMP R0,R1` | R3 = 5, R2 = 0x38, R0 unchanged, NZCV = 1000 |
| Load and store | `STR R0,[R1,#3]` · `LDR R2,[#8]` · `STR R3,[R1,#-1]` · `LDR R4,[R1,#-1]` | Both address types, negative offsets, values in memory and in R2, R4 |
| EXT | `EXT #0x12` · `MOV R0,#0x34`, then `EXT` before `STR`, `LDR` and `ADD` | R0 = 0x1234, a store and load at address 0x0400, EXT only affects the next instruction |
| JSR and DPEN | `JSR` at address 2, then `ADD R6,#1` with DPEN = 0 and DPEN = 1 | R7 = 3 (the return address), R6 written only once |

Two details these programs show:

- **`MOV R2, #233` loads −23, not 233.** Immediates are signed 8-bit, so 233 (`0xE9`) is sign-extended to `0xFFE9`. `EXT` is how you get a constant outside −128..127.
- **32-bit arithmetic on a 16-bit CPU:** `ADD` on the low halves sets the carry flag, and `ADC` on the high halves adds it in on the next cycle.

### Do the tests catch bugs?

To check, I broke the design on purpose in eight different ways, one at a time: XSR filling from the wrong carry, a shift by 0 keeping the old carry, the shifter reading the immediate instead of Rb, V forced to 0 on shifts, `JSR` not writing R7, `EXT` ignored, the two memory address sources swapped, and `DPEN` ignored. Every one made a testbench fail.

---

## 6. Running it

Requires [Icarus Verilog](https://bleyer.org/icarus/). Waveforms (`.vcd` files) can be viewed with GTKWave or the WaveTrace extension for VS Code.

```bash
# ALU: 100,000 randomised tests
iverilog -o alu_test src/addsub.v src/aludecode.v src/shiftn.v src/shifter.v src/alu.v tb/tb_alu.v
vvp alu_test

# Decoder: all 65,536 instructions
iverilog -o dec_test src/dpdecode.v tb/tb_dpdecode.v
vvp dec_test

# Register file
iverilog -o reg_test src/regfile.v tb/tb_regfile.v
vvp reg_test

# Datapath: EEP1 programs
iverilog -o dp_test src/addsub.v src/aludecode.v src/shiftn.v src/shifter.v src/alu.v src/regfile.v src/dpdecode.v src/extend.v src/nzgen.v src/datapath.v tb/tb_datapath.v
vvp dp_test
```

`tb_datapath.v` writes `datapath.vcd`, which shows every register and flag changing cycle by cycle.

---

## 7. Repository structure

```
.
├── src/
│   ├── addsub.v        adder / subtractor
│   ├── aludecode.v     ALU decoder
│   ├── shiftn.v        one barrel shifter stage
│   ├── shifter.v       4-stage barrel shifter
│   ├── alu.v           ALU
│   ├── regfile.v       register file R0..R7
│   ├── dpdecode.v      instruction decoder
│   ├── extend.v        EXT prefix
│   ├── nzgen.v         N and Z flags
│   └── datapath.v      top level
├── tb/
│   ├── tb_alu.v        randomised ALU test
│   ├── tb_dpdecode.v   every-instruction decoder test
│   ├── tb_regfile.v    register file test
│   └── tb_datapath.v   machine-code program tests
├── images/             Issie schematics of each block
└── README.md
```

---

## 8. Next steps

- **Control path:** program counter, jump-condition logic, the flag registers, and the code and data memories, completing the full CPU. The datapath testbench stands in for these at the moment.
- **Hardware multiply:** add a `MUL` instruction using an unused opcode and measure the cycle saving against a software multiply loop.
- **Random program testing:** generate random instruction sequences and compare every register, every cycle, against an instruction-level reference model.
- **Synthesis:** run the design through Yosys to measure FPGA resource usage per block.
