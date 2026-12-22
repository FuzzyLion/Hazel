# Hazel

Hazel is a five-stage, in-order RV32I processor I'm building in SystemVerilog
to teach myself CPU design. On December 21, 2026, I ran my first bare-metal
program on a Nexys A7-100T at 50 MHz. The CPU wrote alternating patterns to
the board's 16 LEDs through a [memory-mapped register](docs/fpga-bringup.md).

I started with *Digital Design and Computer Architecture: RISC-V Edition* by
Harris and Harris. I wanted to be able to explain every control decision in
my own pipeline. I named it Hazel after the tree. I'm growing the core one
phase at a time.

## Architecture

[![Simplified five-stage datapath of Hazel with forwarding, the hazard unit, the redirect and CSR block, and memory access with MMIO and the timer](docs/Datapath_Simplified_v1.0.1.svg)](docs/Datapath_Simplified_v1.0.1.svg)

The simplified diagram groups related signals into bundles. Black lines carry
data and blue lines carry control. Both this drawing and the
[detailed datapath](docs/Datapath_v1.5.1.svg) predate the SoC split.
The [architecture notes](docs/core-architecture.md#memory-and-mmio) show
where the memories and peripherals connect now.

The core runs every RV32I instruction except `fence`, plus Zicsr and `mret`,
with eight machine-mode CSRs. Illegal instructions and misaligned branch or
jump targets, loads and stores raise precise exceptions, and the timer
interrupt is set through memory-mapped `mtimecmp`.

MEM and WB forward operands to EX. A load followed by an instruction that
uses its result needs a bubble. A separate wait holds the pipeline until
the SoC responds to a load or store. I resolve branches, jumps and traps
in EX. A taken branch or jump costs two cycles once EX can advance.

## Running the Tests

`sim/run_regression.sh` runs seven module tests, twelve smoke programs and two
register-file tests. Module tests drive one block at a time, so a failure
points at one signal. Smoke programs run through the whole pipeline and catch
problems between instructions, like the
[register-file bypass bug](docs/verification.md#two-levels-of-tests). The
register-file tests are where I learned
[Cocotb](docs/verification.md#cocotb-regfile-checks) and
[UVM](docs/verification.md#uvm-regfile-checks), and the UVM one also collects
functional and code coverage.

`sim/run_isa_lite.sh` runs 19 of the upstream `rv32ui` tests. Their official
environment needs more privileged support than my core has, so I replaced it
with a small one that reports pass or fail in `x31`.

I use Verilator and a C++ compiler. The
[LED smoke test](sim/README.md#led-smoke-test) runs from the checked-in HEX
image. Rebuilding programs takes a RISC-V GNU toolchain. ISA-lite expects
`riscv64-elf-*` commands. The Cocotb test also needs
[Cocotb 2.x in an active Python environment](sim/README.md#cocotb-regfile), the
UVM test needs the [Accellera UVM sources](tools/README.md#uvm) and
[z3](sim/README.md#uvm-regfile), and ISA-lite needs a
[riscv-tests checkout](tools/README.md#riscv-tests).

```bash
bash sim/run_regression.sh          # module, smoke, Cocotb and UVM tests
bash sim/run_smoke_led.sh           # standalone SoC test with the FPGA image
bash sim/run_reg_file_uvm.sh        # only the UVM register-file test
bash sim/run_isa_lite.sh            # the selected rv32ui tests
bash sim/run_isa_lite.sh ori        # one rv32ui test
TRACE=1 bash sim/run_data_mem.sh    # one module test, with a VCD for GTKWave
```

The [simulation guide](sim/README.md) has every runner and output path, and
[verification](docs/verification.md) says what each test covers and what it
doesn't.

## FPGA Results So Far

My first 100 MHz run missed setup by 3.975 ns after routing. I kept the
board's 100 MHz input and used an MMCM to clock the SoC at 50 MHz. With
`smoke_led.hex`, Vivado 2026.1 reported +2.688 ns worst setup slack and
+0.106 ns worst hold slack after routing. The data RAM used one `RAMB18E1`.

I expected the even-numbered LEDs to light first and the pattern to change
about every 0.8 seconds. That's what I saw after programming the FPGA over
JTAG. The [bring-up notes](docs/fpga-bringup.md) explain the estimate and
how I tracked down 17 block RAM warnings.

### Earlier implementation runs

In November I ran the same RTL with two different programs at 50 MHz.
These results come from before the SoC split, when data RAM still had a
combinational read port.

| | `smoke_alu` (2026-11-01) | `smoke_csr_trap` (2026-11-02) |
| --- | ---: | ---: |
| LUTs after synthesis, including LUTRAM | 1344 | 2298 |
| LUTRAM | 0 | 128 |
| Flip-flops after synthesis | 1451 | 1916 |
| BRAM tiles after synthesis | 0 | 0 |
| Worst setup slack after routing | +2.357 ns | +1.406 ns |
| Worst hold slack after routing | +0.130 ns | +0.114 ns |

The choice of program mattered. `smoke_alu` never used data RAM, the CSRs
or the timer, so Vivado removed them. `smoke_csr_trap` kept them, and its
data RAM used LUTRAM.

## Limitations

- Not all of RV32I (no `fence` yet) and not the privileged spec. My tests don't
  prove compliance.
- The SoC accepts every data request immediately and responds one cycle
  later. LED and timer registers are write-only. Access faults and UART TX
  are still open.
- Instruction memory holds 256 words, and ISA-lite only loads instructions, so
  the upstream load/store tests don't run yet.
- The timer interrupt is one-shot. There are no software or external
  interrupts and no nested traps.

The [phase list](docs/plans/README.md#phase-list) has what comes next, and
ideas I'm not working on yet are in the [backlog](docs/backlog.md).

## Where Things Are

| Path | What's there |
| --- | --- |
| `rtl/core/` | Stages, pipeline registers, datapath, control, CSRs and traps |
| `rtl/memory/`, `rtl/peripherals/`, `rtl/soc/` | Memories, timer, LED GPIO, SoC top and MMIO decoder |
| `fpga/` | Nexys A7 wrapper, constraints and Vivado synthesis script |
| `tb/` | SystemVerilog testbenches and the Cocotb and UVM register-file tests |
| `programs/` | My assembly test programs (`asm/`) and their images (`hex/`) |
| `sim/` | Build and test scripts |
| `software/` | Linker script, a minimal trap runtime, the ISA-lite environment and build scripts |
| `docs/` | Diagrams, design notes, verification, plans, backlog and tool notes |
| `tools/` | Upstream checkouts such as riscv-tests, not part of this repository |
| `AGENTS.md` | Rules for the AI I use as a tutor. It explains and reviews, and I write the RTL and the tests. |

My design notes are on the [core architecture](docs/core-architecture.md),
[CSRs, traps and the timer](docs/csr-trap-design.md),
[verification](docs/verification.md) and the
[phase plans](docs/plans/README.md). I also keep learning notes on
[data-memory addressing](docs/data-memory-addressing.md) and the
[tool chain](docs/tool-chain-notes/).

I use AI as a tutor and reviewer here. I lead the design, implementation and
testing, and AI explains, discusses designs with me and reviews my work. For
the docs, I write the outline and the main points of each part. AI fixes my
grammar and typos and fills in what I missed, and I review every doc before it
goes in. The rules are in [AGENTS.md](AGENTS.md).

## License

Hazel is under the [MIT License](LICENSE), so you can reuse the code as long
as you keep the copyright notice.
