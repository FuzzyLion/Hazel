# Agent Context

This file is a short orientation and routing guide. Collaboration and execution
boundaries are in [AGENTS.md](../AGENTS.md). Source code and registered test runners
are authoritative; report discrepancies and update documentation only when the
current authorization includes those edits.

## Current Work Entry Point

Start with [README.md](../README.md) for the project overview. The
[simplified](Datapath_Simplified_v1.0.1.svg) and [detailed](Datapath_v1.5.1.svg)
diagrams predate the SoC split. Check the [stage modules](core-architecture.md#stage-modules)
and [memory ports](core-architecture.md#memory-and-mmio) against the RTL.

[rtl/filelist.f](../rtl/filelist.f) lists the integrated simulation sources.
[core.sv](../rtl/core/core.sv) connects the five stages and hazard unit.
[top.sv](../rtl/soc/top.sv) owns both memories, the decoder, timer and LED
GPIO. The board wrapper adds clock generation and reset synchronization.

## Architecture Baseline and Next Step

Phase 5 is in progress. The five-stage core has machine-mode CSRs, precise
EX traps and a one-shot timer interrupt. The first Nexys A7-100T run at
50 MHz showed alternating LEDs. The button reset still needs a board check.
Use the [Phase 5 plan](plans/system/phase-5-soc-fpga.md) for exit criteria
and [verification](verification.md) for prior runs and coverage gaps.

The next task is LED readback at `0x1000_2000`. Trace the synchronous RAM
response before adding another read source. Keep the current data RAM base
at zero until the separate address migration. The
[Phase 5 discussion](phase-5-discussion.md) describes the draft map.

Cache and FPU remain later milestones, followed by lightweight RTOS integration.

## Repository Map

| Path | Responsibility |
| --- | --- |
| `rtl/core/` | Core integration and shared types; `stages/`, `pipeline/`, `datapath/`, `control/`, and `csr/` subdirectories |
| `rtl/memory/` | Synchronous instruction and data memories |
| `rtl/peripherals/` | Machine timer and LED GPIO |
| `fpga/` | Nexys A7 wrapper, XDC and synthesis Tcl |
| `rtl/soc/` | Top-level wrapper, MMIO decoder, system address map |
| `rtl/filelist.f` | Integrated RTL compilation list; packages precede their users |
| `tb/` | Directed module and processor testbenches; the Cocotb and UVM register-file tests in `tb/cocotb/reg_file/` and `tb/uvm/reg_file/` |
| `programs/` | Local assembly sources in `asm/`; instruction images in `hex/` |
| `sim/` | Test and build runners; generated output in ignored `sim/build/` |
| `software/` | Linker script, minimal trap runtime, ISA-lite environment, build scripts |
| `docs/` | Datapath diagrams (simplified and complete), architecture, verification, rationale, tool notes, backlog |
| `docs/plans/` | Roadmap, phase deliverables, exit criteria, understanding checks |
| `tools/` | External reference checkouts; not project-owned source |

## Choose the Relevant Reference

| Task | Reference |
| --- | --- |
| Public overview and quick start | [README.md](../README.md) |
| Pipeline, stage ownership, control and memory behavior | [Datapath diagram](Datapath_v1.5.1.svg); [stage modules](core-architecture.md#stage-modules); inspect `rtl/core/core.sv`, `rtl/core/stages/`, and `rtl/core/core_types_pkg.sv` |
| Board timing, reset and first LED run | [FPGA bring-up](fpga-bringup.md) |
| CSR state, precise traps, timer delivery, redirect ownership | [CSR/trap design](csr-trap-design.md) |
| Test strategy, evidence and gaps | [Verification](verification.md); ISA-lite macros and `x31` codes in [riscv_lite](../software/tests/riscv_lite/README.md) |
| Running tests and generated-file layout | [Simulation commands](../sim/README.md) |
| Goals, phase status and understanding checks | [Plans](plans/README.md) |
| Tool-specific usage | [Tool-chain notes](tool-chain-notes/) |
| Deferred ideas | [Backlog](backlog.md) |

## Important Limits to Check Before Extending the Core

Fetch has a fixed one-cycle read. The data port allows one outstanding
request. The current SoC always accepts it and responds one cycle later.
Check [wait priority](core-architecture.md#hazards-and-redirects), held
operands and duplicate side effects when changing that timing. Register
readback, access faults and UART TX are still open.

ISA-lite loads instructions only. Check the registered runners before
reporting coverage. Historical results don't establish a fresh pass or
full ISA or privileged compliance.
