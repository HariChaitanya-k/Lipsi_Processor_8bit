# Lipsi 8-bit Processor — Verilog Implementation on Basys 3

> **Author:** Komarina S Hari Chaitanya SivaRamaKrishna (`25EC01013`)
> **Institute / Department:** Indian Institute of Technology Bhubaneswar, ECE
> **Supervisor:** Dr. Srinivas Boppu
> **Date:** 19 November 2026

---

## Table of Contents

1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Repository Structure](#repository-structure)
4. [Memory Organisation](#memory-organisation)
5. [Instruction Set](#instruction-set)
6. [Control Unit (FSM)](#control-unit-fsm)
7. [Fibonacci Demo Program](#fibonacci-demo-program)
8. [Verification: Testbench and Simulation](#verification-testbench-and-simulation)
9. [Board Setup (Basys 3)](#board-setup-basys-3)
10. [How to Run](#how-to-run)
11. [Module Descriptions](#module-descriptions)
12. [References](#references)
13. [License](#license)

---

## Overview

This repository contains a Verilog implementation of **Lipsi**, a tiny 8-bit accumulator-based processor proposed by Martin Schoeberl in *"Lipsi: Probably the Smallest Processor in the World"* (ARCS 2018).

Lipsi is built for FPGAs where area matters more than speed. Instructions and data share one 512-byte memory, which maps onto a single block RAM, so the whole processor stays very small.

This implementation adds the following on top of the base architecture:

- A modular Verilog design (13 modules)
- A multi-cycle FSM control unit with 14 states
- Memory-mapped-style **IN / OUT** instructions wired to the Basys 3 switches and LEDs
- A **Fibonacci program** preloaded into program memory on reset
- A 100 MHz → 1 Hz **clock divider**, so execution is slow enough to watch
- A 4-digit **seven-segment display** driver with binary-to-BCD conversion
- A self-contained **testbench (`tb.v`)** and **simulation screenshots** that verify the Fibonacci result

---

## Architecture

| Feature          | Detail                                                                              |
| ---------------- | ----------------------------------------------------------------------------------- |
| Data width       | 8-bit                                                                               |
| Architecture     | Accumulator-based, unified memory (von Neumann)                                     |
| Memory           | 512 × 8-bit (instructions + data)                                                   |
| Register file    | 16 bytes (`r0`–`r15`), the lowest 16 data addresses                                 |
| Program counter  | 8-bit                                                                               |
| Control unit     | 14-state FSM (`FETCH` plus 13 execute/halt states)                                  |
| Instruction size | 1 or 2 bytes                                                                        |
| Execution        | Multi-cycle, non-pipelined; next instruction is prefetched during execute           |
| ALU operations   | 12 (`ADD`, `SUB`, `ADC`, `SBB`, `AND`, `OR`, `XOR`, `LD`, `SL`, `SR`, `ASL`, `ASR`) |
| Flags            | Carry / borrow (registered)                                                         |
| CPU clock        | 1 Hz (from 100 MHz board clock, configurable via `DIV`)                             |
| Target board     | Digilent Basys 3 (Xilinx Artix-7), Vivado                                           |

### Block diagram (data flow)

```
                 +--------------------------------------------+
   clk (100MHz)  |  clock_divider --> cpu_clk (1 Hz)          |
                 +--------------------------------------------+
                                   |
        +--------------------------+---------------------------+
        |                                                      |
   +----v-----+   control signals   +-------------------------------+
   | ctrl_unit|-------------------->|           Datapath            |
   |  (FSM)   |<--- A, instruction--|  memory  PC  +1  mux2 mux4    |
   +----------+                     |  ALU  accumulator (I / O)     |
                                    +---------------+---------------+
                                                    | r2 (mem[2])
                                      binary_to_bcd --> seven_segment_display
```

---

## Repository Structure

```
.
├── design sources/
│   ├── top_module.v              # Top level: module `cpu` (clock divider + FSM + datapath + display)
│   ├── DATAPATH.v                # Datapath: memory, PC, muxes, ALU, accumulator
│   ├── control_unit.v            # Module `ctrl_unit`: 14-state FSM
│   ├── ALU.v                     # 12-operation ALU with registered carry flag
│   ├── accumulator.v             # Accumulator + IN/OUT port logic
│   ├── PC.v                      # 8-bit program counter
│   ├── add1.v                    # PC + 1 incrementer
│   ├── memory.v                  # 512-byte memory, Fibonacci program preloaded on reset
│   ├── 2by1mux.v                 # 8-bit 2:1 mux  (module `mux_2x1`)
│   ├── 4by1mux.v                 # 8-bit 4:1 mux  (module `mux_4x1`)
│   ├── clock_divider.v           # 100 MHz -> CPU clock (parameter DIV)
│   ├── binary_to_bcd.v           # Binary -> 4 BCD digits
│   └── seven_segment_display.v   # 4-digit multiplexed display driver
├── constriant/
│   └── Basys-3-Master.xdc        # Basys 3 pin constraints
├── tb.v                          # Testbench (module `tb_lipsi_r2`): N = 6 and N = 12
├── Screenshot 2026-12-04 2258*.png / 2259*.png   # Simulation waveforms (see Verification)
└── README.md
```

---

## Memory Organisation

The 512-byte memory is split by the MSB of the 9-bit address.

| Region           | Address range   | Size      | Purpose                                   |
| ---------------- | --------------- | --------- | ----------------------------------------- |
| Data / registers | `0x000 – 0x0FF` | 256 bytes | `r0`–`r15` at `0x00–0x0F`, general data   |
| Program          | `0x100 – 0x1FF` | 256 bytes | Instruction memory (PC value 0 = `0x100`) |

Three access modes are selected by the control unit:

| Mode              | Control signals     | Address used                       |
| ----------------- | ------------------- | ---------------------------------- |
| Instruction fetch | `fetch = 1`         | `{1'b1, rd_addr}` (program region) |
| Register access   | `small_address = 1` | `{5'b0, addr[3:0]}` (`r0`–`r15`)   |
| Data access       | both `0`            | `{1'b0, addr}` (full data region)  |

The memory contents are **initialised on `reset`**, not through an init file. Reset therefore has to be asserted at least once after configuring the FPGA (and at the start of every simulation).

---

## Instruction Set

`A` = accumulator, `m[x]` = data memory, `r` = 4-bit register number, `n` / `a` = second instruction byte.

| Encoding              | Mnemonic   | Operation                                 | Cycles |
| --------------------- | ---------- | ----------------------------------------- | ------ |
| `0fff rrrr`           | `f rx`     | `A = A f m[r]` (register ALU op)          | 2      |
| `1000 rrrr`           | `st rx`    | `m[r] = A`                                | 2      |
| `1001 rrrr`           | `brl rx`   | `m[r] = PC + 1; PC = A` (branch and link) | 2      |
| `1010 rrrr`           | `ldind rx` | `A = m[m[r]]`                             | 3      |
| `1011 rrrr`           | `stind rx` | `m[m[r]] = A`                             | 3      |
| `1100 -fff nnnn nnnn` | `fi n`     | `A = A f n` (immediate ALU op)            | 2      |
| `1101 --00 aaaa aaaa` | `br a`     | `PC = a`                                  | 2      |
| `1101 --10 aaaa aaaa` | `brz a`    | `if A == 0: PC = a`                       | 2      |
| `1101 --11 aaaa aaaa` | `brnz a`   | `if A != 0: PC = a`                       | 2      |
| `1110 ---- --ff`      | `sh`       | `A = shift(A)`                            | 2      |
| `1111 ---- ---0`      | `out`      | `O = A` (write output port)               | 2      |
| `1111 ---- ---1`      | `in`       | `A = I` (read input port)                 | 2      |
| `1111 1111`           | `exit`     | Halt (FSM stays in `EXIT`)                | —      |

Cycle counts are measured in CPU clock cycles, including the `FETCH` decode cycle. The next instruction is prefetched during the execute cycle.

### ALU function codes

| `fff` (reg / imm) | Operation | Description                   |
| ----------------- | --------- | ----------------------------- |
| `000`             | `ADD`     | `A + operand`, updates carry  |
| `001`             | `SUB`     | `A - operand`, updates borrow |
| `010`             | `ADC`     | `A + operand + carry`         |
| `011`             | `SBB`     | `A - operand - carry`         |
| `100`             | `AND`     | bitwise AND                   |
| `101`             | `OR`      | bitwise OR                    |
| `110`             | `XOR`     | bitwise XOR                   |
| `111`             | `LD`      | `A = operand`                 |

| `ff` (shift) | Operation | Description                                 |
| ------------ | --------- | ------------------------------------------- |
| `00`         | `SL`      | logical shift left                          |
| `01`         | `SR`      | logical shift right                         |
| `10`         | `ASL`     | arithmetic shift left                       |
| `11`         | `ASR`     | arithmetic shift right (sign bit preserved) |

---

## Control Unit (FSM)

`ctrl_unit` steps on every CPU clock edge and keeps a copy of the instruction in an internal instruction register (`ir`), because the memory output is overwritten each cycle.

| State | Name               | Role                                                      |
| ----- | ------------------ | --------------------------------------------------------- |
| 0     | `FETCH`            | Decode the prefetched instruction; start its first action |
| 1     | `ALU`              | `A = A f m[r]`, advance PC, prefetch next                 |
| 2     | `STORE`            | Finish `st`, advance PC                                   |
| 3     | `BRLINK`           | `PC = A` after the return address is written              |
| 4–5   | `LDIND1/2`         | Indirect load, two-phase                                  |
| 6–7   | `STIND1/2`         | Indirect store, two-phase                                 |
| 8     | `ALUI`             | `A = A f immediate`                                       |
| 9     | `BRANCH_TAKEN`     | `PC = address byte`                                       |
| 10    | `BRANCH_NOT_TAKEN` | Skip the address byte                                     |
| 11    | `ALU_SHIFT`        | Apply the selected shift                                  |
| 12    | `IO`               | `IN` (`A = I`) or `OUT` (`O = A`) depending on `ir[0]`    |
| 13    | `EXIT`             | Halt (absorbing state)                                    |

Branch conditions (`brz` / `brnz`) are evaluated in `FETCH` using the live accumulator value.

---

## Fibonacci Demo Program

`memory.v` loads this program at address `0x100` on reset:

| Addr | Byte | Instruction | Comment                |
| ---- | ---- | ----------- | ---------------------- |
| 256  | `70` | `ld r0`     | A = F(n-1)             |
| 257  | `01` | `add r1`    | A = F(n-1) + F(n)      |
| 258  | `82` | `st r2`     | r2 = new value         |
| 259  | `71` | `ld r1`     |                        |
| 260  | `80` | `st r0`     | r0 = r1                |
| 261  | `72` | `ld r2`     |                        |
| 262  | `81` | `st r1`     | r1 = r2                |
| 263  | `73` | `ld r3`     | loop counter           |
| 264  | `14` | `sub r4`    | counter - 1            |
| 265  | `83` | `st r3`     |                        |
| 266  | `D2` | `brz`       | counter == 0 ?         |
| 267  | `0E` |             | -> PC 14 (address 270) |
| 268  | `D3` | `brnz`      | otherwise loop         |
| 269  | `00` |             | -> PC 0 (address 256)  |
| 270  | `72` | `ld r2`     | result into A          |
| 271  | `FF` | `exit`      | halt                   |

### Register usage (initial values set on reset)

| Register | Purpose                  | Initial value  |
| -------- | ------------------------ | -------------- |
| `r0`     | previous term            | 0              |
| `r1`     | current term             | 1              |
| `r2`     | new term (**displayed**) | 0              |
| `r3`     | loop counter             | `N` (switches) |
| `r4`     | constant 1               | 1              |

### Expected output

The loop runs `N` times and leaves `F(N+1)` in `r2`, where `F(1) = F(2) = 1`. The seven-segment display always shows `r2` (`mem[2]`), so you can watch it update every iteration.

| N  | 1 | 2 | 3 | 4 | 5 | 6  | 7  | 8  | 9  | 10 | 11  | 12  |
| -- | - | - | - | - | - | -- | -- | -- | -- | -- | --- | --- |
| r2 | 1 | 2 | 3 | 5 | 8 | 13 | 21 | 34 | 55 | 89 | 144 | 233 |

- **Use `N` between 1 and 12.** Registers are 8 bits wide, so values above 255 wrap around.
- **Avoid `N = 0`.** The counter would underflow to 255 and the loop would run about 256 times.

These values are confirmed by simulation; see the next section.

---

## Verification: Testbench and Simulation

### Testbench (`tb.v`)

The testbench `tb_lipsi_r2` instantiates the top-level `cpu` module with `DIV = 2`, so the CPU runs fast enough to simulate in microseconds instead of seconds. It uses a 100 MHz clock (10 ns period) and drives the following sequence:

| Step | Input         | Wait      | Expected `r2_out`     |
| ---- | ------------- | --------- | --------------------- |
| 1    | `N = 6`, reset released after 40 ns  | 15 000 ns | `13` (`0x0D`) |
| 2    | `N = 12`, reset pulsed again         | 20 000 ns | `233` (`0xE9`) |

During the run, `$monitor` prints the time, `N`, `acc_out`, `r2_out` (decimal and hex) and the four BCD digits whenever a value changes. At the end of each step a summary line reports the final `r2_out`. The testbench also writes a waveform file, `lipsi_tb.vcd`, which can be opened in GTKWave.

### Running the simulation

**Vivado**

1. Add `tb.v` to the project as a *simulation source*.
2. Set `tb_lipsi_r2` as the simulation top module.
3. Click **Run Simulation → Run Behavioral Simulation**, then run until the `$finish` (about 35 µs of simulated time).
4. Add `uut.r2_out` to the waveform window and set its radix to hexadecimal.

**Icarus Verilog + GTKWave (alternative)**

```
iverilog -o lipsi_sim tb.v "design sources"/*.v
vvp lipsi_sim
gtkwave lipsi_tb.vcd
```

### Simulation results

The screenshots below show `r2_out` for the `N = 12` run. They capture the last four updates of `r2`, where the value changes on the rising edge of the divided clock (`clk_out`). Waveform values are in hexadecimal.

**(a)** `0x22` → `0x37`

![r2_out changes from 0x22 to 0x37](Screenshot%202026-12-04%20225837.png)

**(b)** `0x37` → `0x59`

![r2_out changes from 0x37 to 0x59](Screenshot%202026-12-04%20225855.png)

**(c)** `0x59` → `0x90`

![r2_out changes from 0x59 to 0x90](Screenshot%202026-12-04%20225906.png)

**(d)** `0x90` → `0xE9`

![r2_out changes from 0x90 to 0xE9](Screenshot%202026-12-04%20225921.png)

Converting the hexadecimal values to decimal confirms the Fibonacci sequence:

| Loop iteration | `r2_out` (hex) | Decimal | Fibonacci number |
| -------------- | -------------- | ------- | ---------------- |
| 8              | `0x22`         | 34      | F(9)             |
| 9              | `0x37`         | 55      | F(10)            |
| 10             | `0x59`         | 89      | F(11)            |
| 11             | `0x90`         | 144     | F(12)            |
| 12             | `0xE9`         | 233     | F(13)            |

The final value for `N = 12` is `0xE9` = 233 = F(13), which matches the expected output table above.

---

## Board Setup (Basys 3)

| Signal                      | Direction | Basys 3 resource                                                   |
| --------------------------- | --------- | ------------------------------------------------------------------ |
| `clk`                       | in        | 100 MHz oscillator (`W5`)                                          |
| `reset`                     | in        | Switch SW0 (`V17`)                                                 |
| `N[3:0]`                    | in        | Switches SW1–SW4 (`V16`, `W16`, `W17`, `W15`)                      |
| `I[7:0]`                    | in        | Switches (`W13`, `T3`, `T2`, `R3`, `W2`, `U1`, `T1`, `R2`)         |
| `O[7:0]`                    | out       | LED0–LED7 (`U16`, `E19`, `U19`, `V19`, `W18`, `U15`, `U14`, `V14`) |
| `seg[6:0]`, `dp`, `an[3:0]` | out       | Seven-segment display                                              |

`N` is sampled into `r3` **when reset is applied**, so set the switches first, then toggle reset.

---

## How to Run

### Prerequisites

- Xilinx **Vivado** (any recent version)
- **Digilent Basys 3** board (only needed for the hardware demo; simulation needs no board)

### Steps

1. **Clone the repository**

   ```
   git clone https://github.com/HariChaitanya-k/Lipsi_Processor_8bit
   cd Lipsi_Processor_8bit
   ```

2. **Create a Vivado project**
   - Add every `.v` file in `design sources/` as a design source.
   - Add `constriant/Basys-3-Master.xdc` as the constraints file.
   - Add `tb.v` as a simulation source (optional, for simulation).
   - Set module **`cpu`** (in `top_module.v`) as the top module.
3. **Simulate (optional)** — follow [Running the simulation](#running-the-simulation) to check the result before programming the board.
4. **Synthesise, implement and generate the bitstream**
   `Run Synthesis -> Run Implementation -> Generate Bitstream`
5. **Program the board**
   `Open Hardware Manager -> Program Device`
6. **Run the demo**
   - Set `N` on SW1–SW4 (1–12 recommended).
   - Raise SW0 (reset), then lower it.
   - Watch `r2` change on the seven-segment display once per CPU clock.

### Speeding up the CPU / simulation

The CPU clock is `100 MHz / DIV`. The default `DIV = 100_000_000` gives 1 Hz. Override the parameter for faster hardware runs or short simulations, as `tb.v` does:

```verilog
cpu #(.DIV(2)) uut ( ... );
```

---

## Module Descriptions

| Module                  | File                      | Description                                                                 |
| ----------------------- | ------------------------- | --------------------------------------------------------------------------- |
| `cpu`                   | `top_module.v`            | Top level; connects clock divider, FSM, datapath, BCD converter and display |
| `Datapath`              | `DATAPATH.v`              | Instantiates memory, PC, `add1`, muxes, ALU and accumulator                 |
| `ctrl_unit`             | `control_unit.v`          | 14-state FSM; decodes instructions and drives all control signals           |
| `alu`                   | `ALU.v`                   | 12-operation ALU with a registered carry/borrow flag                        |
| `accumulator`           | `accumulator.v`           | Accumulator register and input/output port handling                         |
| `pc`                    | `PC.v`                    | 8-bit program counter with enable and synchronous reset                     |
| `add1`                  | `add1.v`                  | Combinational `PC + 1`                                                      |
| `memory`                | `memory.v`                | 512-byte memory; registers, data, program and Fibonacci preload             |
| `mux_2x1`               | `2by1mux.v`               | Selects write address (0 or `rd_data`) and write data (`A` or `PC+1`)       |
| `mux_4x1`               | `4by1mux.v`               | Selects read address / next PC (`0`, `PC+1`, `A`, `rd_data`)                |
| `clock_divider`         | `clock_divider.v`         | Divides the 100 MHz board clock to the CPU clock (1 Hz by default)          |
| `binary_to_bcd`         | `binary_to_bcd.v`         | Converts `r2` to thousands / hundreds / tens / ones digits                  |
| `seven_segment_display` | `seven_segment_display.v` | Multiplexed 4-digit driver, about 763 Hz full-frame refresh                 |
| `tb_lipsi_r2`           | `tb.v`                    | Testbench: runs the Fibonacci program for `N = 6` and `N = 12`              |

---

## References

1. Martin Schoeberl, *"Lipsi: Probably the Smallest Processor in the World"*, Architecture of Computing Systems (ARCS), Springer, 2018.
2. Original Lipsi reference implementation (Chisel): <https://github.com/schoeberl/lipsi>
3. Digilent, *Basys 3 Reference Manual*.
4. IEEE Std 1364-2005, Verilog HDL Reference Manual.

---

## License

This project is submitted as part of the ECE curriculum at IIT Bhubaneswar. For academic use only.
