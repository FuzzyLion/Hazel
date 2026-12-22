# Simulation Scripts

These scripts build and run my tests in Verilator: the module testbenches, the
Cocotb and UVM register-file tests, the smoke programs and the ISA-lite tests.
What each test checks is in [verification](../docs/verification.md).

## Common Commands

```bash
bash sim/run_regression.sh      # module tests, smoke programs, Cocotb and UVM runners
bash sim/run_reg_file_uvm.sh    # only the UVM register-file test
bash sim/run_isa_lite.sh        # the 19 default rv32ui tests
bash sim/run_isa_lite.sh ori    # one rv32ui test
```

The regression needs the [Cocotb environment](#cocotb-regfile) active, plus
the [UVM sources and z3](#uvm-regfile), and it stops at the first runner that
fails.

Each runner keeps its Verilator build in `sim/build/<test>/obj_dir/` and
reuses it on the next run. After creating its build directory, it also sends
standard output and standard error to both the terminal and
`sim/build/<test>/run.log`. Each invocation overwrites that log; a multi-seed
runner keeps all of its seeds in the same log. For example:

```bash
less -R sim/build/reg_file_uvm/run.log
less -R sim/build/regression/run.log
```

The regression log includes output from all runners it calls, and each child
runner also keeps its own log. ISA-lite uses `sim/build/riscv_lite/run.log`,
including when called through `run_isa_lite_addi.sh`; Cocotb uses
`sim/build/cocotb_reg_file/run.log`. The two assembly build scripts save
`<source-name>.log` alongside their ELF and dump files. Setup errors before
the logging redirection remain terminal-only. The sourced helper `trace.sh`
uses its caller's output and does not create a separate log.

When I upgraded Verilator from 5.046 to 5.054, the
first runner stopped with `No rule to make target` and a path into the removed
5.046 install, because the make dependency files in `obj_dir/` still pointed
there. After an upgrade I delete the build folder once, and the next run
rebuilds everything with the new version:

```bash
rm -rf sim/build
```

## Script Groups

| Scripts | What they run |
| --- | --- |
| `run_control_unit.sh`, `run_imm_ext.sh`, `run_alu_op.sh` | Decode and datapath module tests |
| `run_pc_target_gen.sh`, `run_hazard_unit.sh` | Redirect and hazard-control module tests |
| `run_reg_file.sh`, `run_data_mem.sh` | Storage module tests |
| `run_reg_file_cocotb.sh` | The Cocotb register-file test, once per stimulus seed |
| `run_reg_file_uvm.sh`, `uvm_coverage_analysis.sh` | The UVM register-file test and its coverage reports |
| `run_basic_smoke.sh`, `run_smoke_*.sh` | Smoke programs on the whole core |
| `run_isa_lite.sh` | The selected upstream `rv32ui` tests |
| `run_regression.sh` | Everything above except ISA-lite and the coverage report |

Integrated processor tests compile the RTL through
[`rtl/filelist.f`](../rtl/filelist.f), whose paths start at the repository
root. Module tests list only the files they need. When I move a source file, I
update both the filelist and any module test that names it directly.

## LED Smoke Test

I use the same [HEX image](../programs/hex/smoke_led.hex) for the
[board run](../docs/fpga-bringup.md) and this standalone SoC test.
From the repository root, run the following with Verilator and a C++ compiler.

```bash
bash sim/run_smoke_led.sh
```

The [runner](run_smoke_led.sh) loads the image as-is, including the full
10,000,000-iteration delay. If the image is missing or you've edited
[smoke_led.s](../programs/asm/smoke_led.s), rebuild it first with
`bash sim/build_hex.sh programs/asm/smoke_led.s`.

The [testbench](../tb/core_smoke_led_tb.sv) clocks `top` directly at 100 MHz.
The board wrapper runs the same SoC at 50 MHz. Look for these lines in
`sim/build/smoke_led/run.log`.

```text
led = 0x5555  0101010101010101
led = 0xaaaa  1010101010101010
led = 0x5555  0101010101010101
SMOKE PASS: LED patterns alternated and repeated
```

This runner is separate from `run_regression.sh` and doesn't use `TRACE`.

## Cocotb Regfile

Besides Verilator and a C++ compiler, the test needs GNU Make and Cocotb 2.x.
I run it with Cocotb 2.1.0 and Verilator 5.054. The Makefile asks
`cocotb-config` where Cocotb's makefiles are, so activate the Python
environment first. With a virtual environment in `.venv/`, which Git ignores:

```bash
source .venv/bin/activate
bash sim/run_reg_file_cocotb.sh
```

The runner calls `make sim` once per stimulus seed, in the order `1`, `42`,
`2026`, and stops at the first failure. To replay one seed from the
repository root:

```bash
RF_SEED=42 make -C tb/cocotb/reg_file sim
```

Only `RF_SEED` affects this test. It seeds the test's own `random.Random`,
defaults to `2026` and shows up in the log as `Stimulus seed=...`. The
`Seeding Python random module with ...` line comes from Cocotb, which takes
that seed from the current time unless `COCOTB_RANDOM_SEED` is set. The test
never draws from the global `random` module. Assertion messages in the random
loops start with `seed=... cycle=...`, so a failure already names the seed to
replay.

Build output and `results.xml` go to `sim/build/cocotb_reg_file/`. Each
`make sim` rewrites `results.xml`, so after a full batch it only describes the
seed `2026` run. Its `random_seed` property is Cocotb's seed, not `RF_SEED`.

Cocotb only rebuilds the Verilator model when a listed source is newer than
the build. If you point `VERILOG_SOURCES` at another file, such as a mutated
RTL copy, run `make -C tb/cocotb/reg_file clean` after switching back.

## UVM Regfile

Besides Verilator, this test needs the Accellera UVM 2020.3.1 sources in
`tools/`, set up as in [tools/README](../tools/README.md#uvm), and an SMT
solver for the random constraints. Verilator calls `z3 --in` unless
`VERILATOR_SOLVER` names another one. Before I installed z3 on my Mac with
`brew install z3`, the first `randomize()` failed and the sequence stopped
with `$fatal` right after the directed part. I run it with Verilator 5.054,
with z3 4.13.3 on my Linux laptop and z3 5.5.0 on my Mac.

```bash
bash sim/run_reg_file_uvm.sh
TRACE=1 bash sim/run_reg_file_uvm.sh
```

The runner builds `regfile_top` from the
[RegFile file list](../tb/uvm/reg_file/filelist.f), the same list the
[editor setup](../.slang/README.md#uvm) reads. The executable goes to
`sim/build/reg_file_uvm/obj_dir/regfile_top`, and `TRACE=1` writes
`sim/build/reg_file_uvm/regfile_top_seed<seed>.vcd`. The runner compiles once
and runs seeds `1`, `42`, and `2026` in order. Each seed runs the directed
checks, random stimulus, and readback from the beginning. To replay only one
seed, keep just that value in the script's `for seed in ...` list.

Every run prints two UVM warnings, `NO_DPI_USED` and `NO_VISIT_CHECK`. Both
come from loading UVM with `UVM_NO_DPI`, and neither affects the checks.

The build always has `--coverage` on, and each seed writes
`sim/build/reg_file_uvm/coverage_seed<seed>.dat`. After a run, the report
script turns them into reports:

```bash
bash sim/uvm_coverage_analysis.sh
```

It needs `verilator_coverage`, which comes with Verilator, and stops if a
seed's file is missing or empty. For each seed it keeps only the points in
`reg_file.sv` and writes `sim/build/reg_file_uvm/report_seed<seed>/`. In
there, `summary.txt` covers every coverage type, and `branch/`, `expr/`,
`line/` and `toggle/` hold annotated copies of `reg_file.sv`. The register
file has no state machine, so `fsm_state` and `fsm_arc` show 0/0. The bypass
covergroup is left out. Its result is the `Bypass functional coverage` line at
the end of each seed in `run.log`.

The script always reads all three seeds. After replaying only one, the other
two files come from an earlier run and get reported anyway, so rerun all three
before comparing reports.

## Waveforms

For runners that source `trace.sh`, tracing is off by default.
`TRACE=1` turns on Verilator tracing and the
testbench's `$dumpfile`/`$dumpvars` block, `TRACE=0` turns it off, and any
other value is rejected.

```bash
TRACE=1 bash sim/run_data_mem.sh
gtkwave sim/build/data_mem/data_mem_tb.vcd
```

Each runner prints the VCD path and saves the file in its own
`sim/build/<test>/` folder next to `obj_dir/`. The basic and hazard smokes
write `sim/build/basic_smoke/basic_smoke.vcd` and
`sim/build/smoke_hazard/hazard_smoke.vcd`.

The same switch works for the whole regression, where the Cocotb step ignores
it, and for ISA-lite. ISA-lite writes one VCD per case, so trace only the case
you're debugging.

```bash
TRACE=1 bash sim/run_regression.sh
TRACE=1 bash sim/run_isa_lite.sh ori
gtkwave sim/build/riscv_lite/verilator/ori/rv32ui_ori.vcd
```

A run without tracing leaves old VCD files in place, so a VCD on disk doesn't
mean the last run wrote it.

[`trace.sh`](trace.sh) adds the compile flag and passes the output path as
`+trace=<path>`. Each testbench has a `waveform_dump` block inside
`` `ifdef TRACE_VCD ``. A new test should follow the same pattern and call
`run_verilator` and `run_simulation` from its runner.

## Building Programs

```bash
bash sim/build_hex.sh programs/asm/smoke_basic.s programs/hex/smoke_basic.hex
bash sim/build_hex.sh <main.s> <output.hex> <extra.s> ...   # several sources, one image
```

`build_hex.sh` looks for GCC, objdump and objcopy under one prefix. It tries
`riscv64-elf-` first, then `riscv64-unknown-elf-`. The ISA-lite builder
still requires `riscv64-elf-`.

Without an output argument, `build_hex.sh` writes
`programs/hex/<source-name>.hex`. My assembly sources live in `programs/asm/`,
and the shared trap handler stays in `software/runtime/`.

```text
assembly sources
  -> RISC-V GCC (rv32i_zicsr, my linker script)
  -> ELF, plus dump and map files
  -> objcopy writes Verilog hex for .text and .trap
  -> $readmemh loads instr_mem
```

[`core.ld`](../software/linker/core.ld) puts `.text` at `0x00000000` and
`.trap` at the next aligned address after it. My notes on GCC, ld, the linker
script, objcopy, objdump and Verilator are in
[docs/tool-chain-notes](../docs/tool-chain-notes/).

## Generated Files

| Path | Contents |
| --- | --- |
| `programs/asm/` | My hand-written assembly sources |
| `programs/hex/` | Instruction images of those programs, tracked in Git |
| `programs/hex/riscv_lite/` | Generated ISA-lite images, ignored by Git |
| `sim/build/programs/` | Preprocessed assembly, ELF, dump and map files for my programs |
| `sim/build/<test>/obj_dir/` | Verilator's C++ and the simulation executables |
| `sim/build/<test>/*.vcd` | Waveforms from `TRACE=1` |
| `sim/build/<test>/run.log` | Runner output and errors from the latest invocation |
| `sim/build/regression/run.log` | Combined output of the latest regression |
| `sim/build/programs/<source-name>.log` | Smoke/trap program build output |
| `sim/build/riscv_lite/<source-name>.log` | ISA-lite program build output |
| `sim/build/cocotb_reg_file/` | The Cocotb Verilator build and the last run's `results.xml` |
| `sim/build/riscv_lite/` | ISA-lite ELF, dump and Verilator output |
| `sim/build/riscv_lite/verilator/<case>/rv32ui_<case>.vcd` | Per-case ISA-lite waveforms from `TRACE=1` |

Everything under `sim/build/` is ignored and can be regenerated. Edit the
assembly sources, never the generated images.

## Two Build Paths

- `sim/build_hex.sh` builds my smoke and trap programs. It uses my linker
  script and keeps `.text` and `.trap` at separate addresses.
- `software/scripts/build_riscv_lite_test.sh` builds the ISA-lite tests. It
  links at address 0 and copies one continuous run of instruction words out of
  the dump, with no trap or data sections.

A change to one of them doesn't carry over to the other.
