# Backlog

## Traps and the Timer

- Expose both halves of `mtime` through MMIO. Write a bare-metal RV32
  `read_mtime()` that reads high, low, then high again and retries if the
  high words differ. Force a low-word rollover between reads in simulation
  and check that the routine retries and returns a consistent value.
- Test repeated timer ticks. For a slower tick I'd use a
  clock enable or a prescaler instead of a second clock.
- Add software and external interrupts to `mip` and `mie`, with a clear
  priority between sources. Exceptions still go ahead of every interrupt.
- Decide when an interrupt counts as accepted during stalls, memory waits,
  cache misses and `wfi`. For `wfi` the boundary can't depend on a valid
  instruction in EX.
- Add vectored `mtvec` once something needs it. Direct mode is enough for my
  handler.
- Define a real trap frame (stack, saved registers, nested traps, recovery
  rules) before the trap handler turns into a general runtime.

## SoC bus naming

- Keep `imem_*` and `dmem_*` for now. When I introduce a bus interconnect,
  consider renaming both Core interfaces together to `ibus_*` and `dbus_*`.
  The data port already carries both RAM and MMIO traffic. Keep `ram_rdata`
  for the RAM output before the response mux.

## RTOS bring-up

- Size IMEM and DMEM for the firmware and task stacks. Extend
  [core.ld](../software/linker/core.ld) to keep code and trap handlers in
  IMEM, put constants where loads can reach them and reserve DMEM for
  `.data`, `.bss`, stacks and any heap the kernel needs.
- Decide how the FPGA loads the initial data image. Set up the stack in
  startup code, copy `.data` if needed and clear `.bss` before entering C.
- Put `read_mtime()` in the board support package and link it with the
  kernel and application. Check the linker map and run a task that calls
  it as an ordinary function with timer interrupts disabled.

## Compare trap and CSR placement on FPGA

Use A as the starting point for the comparison. All three are proposals.

| Option | Trap arbitration | CSR read | CSR write | What to check |
| --- | --- | --- | --- | --- |
| A | EX | EX | EX | Route older MEM faults and their metadata back to EX. Check timing from the response to CSR enables, flush and redirect. |
| B | MEM | EX | MEM | Carry EX exceptions into MEM. Bypass the pending CSR value to a younger read of the same CSR, or stall it. |
| C | MEM | MEM | MEM | Consecutive CSR accesses see the previous write on the next cycle. Check the path from CSR read through GPR forwarding to the EX ALU. |

For B and C, keep early exception detection where the inputs are available.
Carry the faulting instruction's PC and exception details with it. Suppress
younger side effects until the older instruction's outcome is known.

Before comparing performance, run the same directed checks on each design.

- Hold a load in MEM with a younger `csrrw` in EX. On success, the CSR
  changes once and `rd` gets the old value. On an error response, take the
  load fault with the load's PC in `mepc`. Neither instruction writes a GPR,
  and the younger CSR write is discarded.
- Check an older MEM fault against a younger `ecall`, then an `ecall`
  against a pending timer interrupt. The older fault wins the first case
  and the synchronous exception wins the second.
- Test consecutive accesses to `mscratch` separately from an ALU instruction
  consuming the preceding CSR instruction's `rd`. They need different values.

Use the same Nexys A7, Vivado settings, clock constraints and program for
each build. Check timing coverage, then record post-route WNS, critical paths
and LUT/FF use. On the board, compare the result signature and cycle count
at a common clock frequency. Record any extra stalls alongside the timings.

## Verification

- Load ELF data sections, or a separate data-memory image, so the upstream
  load/store tests can run.
- Make instruction memory bigger or configurable per testbench, or write small
  local programs for the upstream R-type tests that don't fit yet.
- Broaden trap coverage: unsupported CSR access through the other CSR forms,
  more exception and timer collisions, and more older side effects in flight.

## Extensions

- RISC-V cryptographic accelerator
