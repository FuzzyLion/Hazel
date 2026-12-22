# Core Architecture

Hazel's core is a 32-bit, in-order, single-issue pipeline with the usual five
stages (IF, ID, EX, MEM and WB). It decodes all of RV32I except `fence`,
which traps as an illegal instruction for now. It also has a small
machine-mode trap path with a one-shot timer interrupt. The trap side has its
own notes in [CSRs, traps and the timer](csr-trap-design.md).

I split the core into many small modules with explicit ports. `core.sv` needs
more wiring that way, but every control signal stays visible, which makes the
pipeline easier for me to check and explain.

## Datapath Overview

I keep the datapath in two versions. The
[simplified diagram](Datapath_Simplified_v1.0.1.svg) shows the main blocks of
each stage with related signals grouped into bundles, so it's the better first
read. Both diagrams predate the SoC split. Use them to follow the pipeline.
For the current memory ports and wait logic, see [Memory and MMIO](#memory-and-mmio)
and [Hazards and Redirects](#hazards-and-redirects).

[![Complete five-stage core datapath with every signal, forwarding, hazard control, CSR and trap logic, MMIO and the machine timer](Datapath_v1.5.1.svg)](Datapath_v1.5.1.svg)

The [full-size diagram](Datapath_v1.5.1.svg) shows every signal label and the
notes I put on it. Black lines carry data and blue lines carry control. The
suffixes `F`, `D`, `E`, `M` and `W` say which stage a signal belongs to.

It's easiest to read in three passes.

1. Follow one instruction from the PC and instruction memory through Decode,
   Execute, Memory and Writeback. The four vertical pipeline registers carry
   its data, control and `valid` bit between stages.
2. Trace the MEM and WB feedback paths into the EX operand muxes. The hazard
   unit at the bottom picks the forwarding sources and drives stalls and
   flushes.
3. Follow the redirect paths back to the PC mux. `pc_target_gen.sv` forms
   branch and jump targets, `trap_ctrl.sv` picks the trap, and `csr_file.sv`
   holds the state that trap entry and `mret` use.

The CSR Access Ctrl, CSR Read/Modify, CSR State & Update and MIP View boxes
show the separate jobs inside `csr_file.sv`. In the RTL they are one module.
The interrupt-enable check and trap priority live in `trap_ctrl.sv`.

## Where the RTL Lives

| Path under `rtl/` | What's there |
| --- | --- |
| `core/` | `core.sv`, which connects the stages and the hazard unit, and the shared types in `core_types_pkg.sv` |
| `core/stages/` | `if_stage`, `id_stage`, `ex_stage`, `mem_stage` and `wb_stage` |
| `core/pipeline/` | The four pipeline registers `IF_ID`, `ID_EX`, `EX_MEM` and `MEM_WB` |
| `core/datapath/` | ALU, register file, immediate and field extraction, PC logic, operand and writeback muxes, load/store formatting |
| `core/control/` | Instruction decode and the hazard unit |
| `core/csr/` | CSR state and trap priority, as two separate modules |
| `memory/` | Instruction and data memory arrays |
| `peripherals/` | Machine timer and LED GPIO |
| `soc/` | Top-level wrapper, MMIO decoder and address map |

Integrated simulations and editor lint use [rtl/filelist.f](../rtl/filelist.f).
Its paths start at the repository root, with packages first.

[top.sv](../rtl/soc/top.sv) instantiates the core alongside instruction
memory, data RAM, the MMIO decoder, the timer and the LED register. The
[Nexys A7 wrapper](../fpga/nexys_a7.sv) supplies the SoC clock and reset
and connects the LED outputs to the board.

## Pipeline Stages

| Stage | What it does | What it passes on |
| --- | --- | --- |
| IF | Holds the PC, fetches one instruction and computes `PC + 4` | PC, instruction, `PC + 4` |
| ID | Decodes control, reads the register file, extracts register fields and builds the immediate | Source values and indexes, destination index, immediate, instruction, control |
| EX | Forwards operands, runs the ALU, forms data addresses and branch/jump targets, runs CSR instructions and decides traps | ALU result, store data, destination index, `PC + 4`, CSR read data, reduced control |
| MEM | Formats stores, issues data requests, waits for responses and extends load data | ALU result, load result, destination index, `PC + 4`, CSR read data, writeback control |
| WB | Selects the final result and writes the register file | Register file update |

Every pipeline register carries a `valid` bit. A flush clears it and loads NOP
control. On a normal clock edge, each register also ANDs the side-effect
controls it carries (register write, memory write, jump, branch, `mret`) with
`valid`. A flushed instruction therefore becomes a bubble that can't write
anything or move the PC. The trap event is gated the same way. A bubble's
instruction bits are all zero, which would otherwise decode as an illegal
instruction.

### Stage Modules

Until October 2026 all the stage wiring lived in `core.sv`. Then I split it
into five plain `.sv` modules with explicit ports and no `.svh` includes.
[core.sv](../rtl/core/core.sv) now instantiates them and the hazard unit and
wires them together with the bundles from
[core_types_pkg.sv](../rtl/core/core_types_pkg.sv).

| Source | Instance | What's inside |
| --- | --- | --- |
| [if_stage.sv](../rtl/core/stages/if_stage.sv) | `if_stage1` | PC mux and register, `PC + 4`, fetch address and enable, `IF_ID` |
| [id_stage.sv](../rtl/core/stages/id_stage.sv) | `id_stage1` | Control decode, register file, instruction fields, immediate, `ID_EX` |
| [ex_stage.sv](../rtl/core/stages/ex_stage.sv) | `ex_stage1` | Forwarding muxes, ALU, target generation, `trap_ctrl`, `csr_file`, `EX_MEM` |
| [mem_stage.sv](../rtl/core/stages/mem_stage.sv) | `mem_stage1` | Load/store formatting, data request tracking, `MEM_WB` |
| [wb_stage.sv](../rtl/core/stages/wb_stage.sv) | `wb_stage1` | Final result mux, no pipeline register |

Each of the first four stages owns its output register, so `EX_MEM` sits inside
`ex_stage1`. Its outputs (the ALU and CSR results now in MEM) also feed back
into the EX forwarding muxes. `wb_stage1` sends the selected result to EX and
to the register file write port in `id_stage1`. The register file sits in the
ID module, but its write enable and destination index come from WB, so the
write itself still happens in WB.

The stage modules add hierarchy, not cycles. There are still five stages and
four pipeline registers. Signals that the testbenches and Vivado observe now
go through the stage instances, as described in
[verification](verification.md#stage-hierarchy-and-observation-paths).

## Who Decides What

I split control so that each block has one job. A block that detects an event
reports it. It doesn't also decide priority or change architectural state.

| Block | Its job |
| --- | --- |
| `control_unit.sv` | Decodes the instruction into the ID control bundle |
| `hazard_unit.sv` | Picks forwarding sources and drives stalls and flushes |
| `alu_op.sv` | Runs integer operations, compares branches, forms data addresses and flags misaligned loads and stores |
| `pc_target_gen.sv` | Forms branch and jump targets, decides normal redirects and flags misaligned targets |
| `trap_ctrl.sv` | Picks the one exception or interrupt that wins and produces its trap data and flush requests |
| `csr_file.sv` | Holds the CSR state and applies CSR instructions, trap entry and `mret` |
| `pc_mux.sv` | Selects `PC + 4`, a branch or jump target, `mepc` for `mret`, or `mtvec` on trap entry |

## Hazards and Redirects

I handle data hazards with forwarding, register-file bypass and stalls.

| Condition | How I handle it |
| --- | --- |
| EX needs an ALU or CSR result | Forward from MEM or WB. MEM wins when both match because its value is newer. |
| ID needs the result of a load in EX | Insert a bubble, then forward the load result from WB when it arrives. |
| ID reads a register that WB writes in the same cycle | [Bypass the WB value](verification.md#two-levels-of-tests) to the read port. `x0` always reads zero. |
| MEM is waiting for a response | Save the [forwarded operands](phase-5-discussion.md#what-survives-a-memory-wait) in ID/EX because the WB value can disappear during the wait. |

I resolve branches and jumps in EX. A taken branch or jump flushes the two
younger instructions and costs two cycles. `mret` redirects to `mepc`.

When conditions overlap, the first matching row wins. The
[hazard unit](../rtl/core/control/hazard_unit.sv) controls stalls and flushes
except for the EX/MEM trap flush, which comes directly from `trap_ctrl`.

| Priority | Condition | Pipeline action |
| --- | --- | --- |
| 1 | Memory wait | Hold the PC and instructions through EX/MEM. Flush MEM/WB. |
| 2 | Accepted trap | Flush IF/ID, ID/EX and EX/MEM. |
| 3 | Taken branch, jump or `mret` | Flush IF/ID and ID/EX. |
| 4 | Load-use hazard | Hold the PC and IF/ID. Flush ID/EX. |
| 5 | Normal execution | Advance the pipeline. |

## Precise Traps

EX is the precise boundary. When `trap_ctrl` accepts an exception or the timer
interrupt, the instructions in flight end up like this:

```text
older instructions in MEM and WB -> complete once
instruction in EX                -> doesn't enter MEM, doesn't commit
younger instructions in IF, ID   -> flushed
```

`mepc` gets the PC of the EX instruction. For the timer that instruction did
nothing wrong, and `mret` runs it again. An exception in the same cycle beats
the timer, and the timer request stays pending. The
[trap notes](csr-trap-design.md) have the details.

## Memory and MMIO

I moved both memories out of the core when I started building the SoC.
Each holds 256 words (1 KiB). They have separate ports, so the CPU can
fetch an instruction and access data in the same cycle.

Both memories use synchronous reads. I send the next PC to instruction
memory so that the instruction and its PC arrive together. When fetch
stalls, both keep their current values.

On the data side, the core sends one request at a time and waits for a
response. The current [SoC](../rtl/soc/top.sv) accepts every request
immediately and responds one cycle later. Once a request is accepted,
[MEM](../rtl/core/stages/mem_stage.sv) remembers it so a store doesn't
repeat while the pipeline is waiting.

CPU reset leaves data RAM untouched so Vivado can infer block RAM.

### Address Map

| Byte address | Store destination |
| --- | --- |
| `0x0000_0000` to `0x0000_03FF` | Data RAM |
| `0x1000_0000` | Low half of `mtimecmp` |
| `0x1000_0004` | High half of `mtimecmp` |
| `0x1000_2000` | LEDs |

I use aligned word stores to control the peripherals. For example, writing
`0x5555` to `0x1000_2000` lights the eight even-numbered LEDs. The
[decoder](../rtl/soc/mmio_decoder.sv) selects the LED register and leaves
data RAM untouched.

Loads still go directly to data RAM. A load from that same LED address
returns the first word of RAM because only address bits `[9:2]` select
the word. I haven't added MMIO readback or access faults yet.
