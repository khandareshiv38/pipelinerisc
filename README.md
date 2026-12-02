# Pipelined SimpleRISC Processor

A 5-stage pipelined 32-bit **SimpleRISC** processor implemented in Verilog HDL with full data forwarding, load-use hazard stalling, and branch flush control.

---

## Architecture Overview

The processor implements the SimpleRISC ISA (see `simpleRisc_Assembly_Language.pdf`) across 5 classic pipeline stages:

1. **IF (Instruction Fetch)** — `IF_unit.v` maintains `PC` (word-addressed, 1024-word `instruction_memory`) and updates `IF_OF_PC` / `IF_OF_instruction`.
2. **OF (Operand Fetch & Decode)** — Decodes the 5-bit opcode into 22 control signals, computes `OF_EX_branchTarget`, extracts modified immediates (`sign-extended`, `u`-unsigned, `h`-high-16), and reads `reg_file` (`r0`–`r15`, with `r15` as return address `ra`) with `RW -> OF` forwarding (`M1`, `M2`).
3. **EX (Execute)** — Executes ALU/shift/multiply/divide operations with `MA -> EX` and `RW -> EX` forwarding (`M3`, `M4`), updates `flags_E` and signed `flags_GT` on `cmp`, evaluates branch/jump targets (`beq`, `bgt`, `b`, `call`, `ret`), and forwards `st` write data (`M5`).
4. **MA (Memory Access)** — Reads/writes 1024-word `data_memory` for `ld`/`st`, with `RW -> MA` store-data forwarding (`M6`).
5. **RW (Register Writeback)** — Writes ALU result, loaded data, or `PC + 1` (for `call` into `r15`) back to `reg_file`.

---

## Repository Structure

| File | Description |
| --- | --- |
| `pipelined_simpleRisc_processor.v` | Top-level 5-stage pipelined processor (`clk`, `reset`), pipeline registers, hazard/stall logic, ALU, memory arrays, and register file. |
| `IF_unit.v` | Program counter register with synchronous `reset`, `stall` hold, and branch target mux. |
| `forwarding_conflict_detector_on_first_operand.v` | Detects RAW register dependencies on source operand 1 (`rs1` or `ra` for `ret`). |
| `forwarding_conflict_detector_on_second_operand.v` | Detects RAW register dependencies on source operand 2 (`rs2` or `rd` for `st`). |
| `simpleRisc_Assembly_Language.pdf` | SimpleRISC ISA and assembly language reference specification. |

---

## Supported Instructions (21 Opcodes)

| Opcode | Mnemonic | Description |
| --- | --- | --- |
| `00000` | `add` | `rd = rs1 + op2` |
| `00001` | `sub` | `rd = rs1 - op2` |
| `00010` | `mul` | `rd = rs1 * op2` |
| `00011` | `div` | `rd = rs1 / op2` (signed) |
| `00100` | `mod` | `rd = rs1 % op2` (signed) |
| `00101` | `cmp` | Sets `flags_E` (`rs1 == op2`) and `flags_GT` (signed `rs1 > op2`) |
| `00110` | `and` | `rd = rs1 & op2` |
| `00111` | `or` | `rd = rs1 | op2` |
| `01000` | `not` | `rd = ~op2` |
| `01001` | `mov` | `rd = op2` |
| `01010` | `lsl` | `rd = rs1 << op2` |
| `01011` | `lsr` | `rd = rs1 >> op2` (logical) |
| `01100` | `asr` | `rd = rs1 >>> op2` (arithmetic) |
| `01101` | `nop` | No operation |
| `01110` | `ld` | `rd = data_memory[rs1 + imm]` |
| `01111` | `st` | `data_memory[rs1 + imm] = rd` |
| `10000` | `beq` | Branch if `flags_E` is set |
| `10001` | `bgt` | Branch if `flags_GT` is set |
| `10010` | `b` | Unconditional branch (`PC + offset`) |
| `10011` | `call` | `r15 = PC + 1`, branch to `PC + offset` |
| `10100` | `ret` | Branch to `r15` (`ra`) |

### Immediate Modifiers (`I = instruction[26] == 1`)
- `instruction[17:16] == 2'b00`: Sign-extended 16-bit immediate
- `instruction[17:16] == 2'b01` (`u`): Zero-extended 16-bit unsigned immediate
- `instruction[17:16] == 2'b10` (`h`): Shifted left by 16 bits (`{imm[15:0], 16'b0}`)

---

## Hazard Handling

- **Data Forwarding (`M1`–`M6`)**:
  - `M1`, `M2`: `RW -> OF` forwarding (including `st` store-data `OF_EX_op2`).
  - `M3`, `M4`: `MA -> EX` and `RW -> EX` forwarding for ALU operands `A` and `B` (including `call` return address `PC + 1`).
  - `M5`: `RW -> EX` forwarding for `st` store-data (`EX_MA_op2`).
  - `M6`: `RW -> MA` forwarding for back-to-back `ld`/`ALU -> st` store-data.
- **Load-Use Stall**: When `ld` is in `OF_EX` and `IF_OF` has a dependent operand (excluding `st` store-data, which resolves via `M6`), `stall` holds `IF_unit` and `IF_OF` for 1 cycle and injects a `nop` bubble into `OF_EX`.
- **Control Hazard Flush**: When `isBranchTaken` is asserted in `EX`, `bubble_branch_lock` flushes `IF_OF` and `OF_EX` to `nop` and redirects `PC` to the branch target.

---

## Simulation

Instantiate `pipelined_simpleRisc_processor` in a Verilog testbench:
1. Assert `reset = 1` for at least one rising `clk` edge to clear `PC`, `reg_file`, flags, and pipeline registers.
2. Preload `dut.instruction_memory[...]` (and optionally `dut.data_memory[...]`) with assembled 32-bit SimpleRISC machine code.
3. Deassert `reset = 0` and drive `clk`.

Example with Icarus Verilog:
```sh
iverilog -o sim.out pipelined_simpleRisc_processor.v <your_testbench>.v
vvp sim.out
```
