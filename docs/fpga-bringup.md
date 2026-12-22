# FPGA Bring-up Notes (Nexys A7-100T)

On December 21, 2026, I ran Hazel on my Nexys A7-100T (`xc7a100tcsg324-1`)
for the first time. At 50 MHz, a bare-metal RV32I loop alternated the 16 LEDs
between `0x5555` and `0xAAAA`.

## How I Built the Bitstream

I wrote [nexys_a7.sv](../fpga/nexys_a7.sv), [nexys_a7.xdc](../fpga/nexys_a7.xdc)
and [build.tcl](../fpga/build.tcl) and ran Vivado 2026.1 in non-project mode
from `fpga/build/` so checkpoints and logs stay out of git. `build.tcl` can
synthesize either `nexys_a7` with [smoke_led.hex](../programs/hex/smoke_led.hex)
or `core` alone out of context.

For the board run, I took the synthesis checkpoint through `opt_design`,
`place_design` and `route_design`. I checked timing and DRC before running
`write_bitstream`.

With this program, Vivado inferred one `RAMB18E1` for the whole design.
It went to `soc/data_mem1/mem_reg`, the data RAM.

## Dropping from 100 MHz to 50 MHz

I first clocked the SoC directly from the board's 100 MHz oscillator.
After routing, 606 endpoints failed setup.

| Routed timing | 100 MHz (`sys_clk`) | 50 MHz (`clk_mmcm`) |
| --- | ---: | ---: |
| Worst setup slack (WNS) | -3.975 ns | +2.688 ns |
| Total negative slack (TNS) | -2082.317 ns | 0.000 ns |
| Failing setup endpoints | 606 | 0 |
| Worst hold slack (WHS) | +0.160 ns | +0.106 ns |

At 100 MHz, routing accounted for 76.06% of the 13.378 ns delay on the
worst setup path. It started at `MEM/WB rd_idx[4]` and ended at
`EX/MEM rf_write/R`. The `/R` pin is the flip-flop's synchronous reset input.
In [EX_MEM.sv](../rtl/core/pipeline/EX_MEM.sv), either `reset` or
`trap_flush_M` can clear `rf_write`.

I wanted to see the LEDs blink before spending time on 100 MHz pipeline tuning.
Changing the period in XDC only tells Vivado what to check and doesn't slow the
real oscillator, so I added `MMCME2_BASE` and `BUFG` in
[nexys_a7.sv](../fpga/nexys_a7.sv) to divide 100 MHz down to 50 MHz. At 50 MHz
timing closed with +2.688 ns setup slack and +0.106 ns hold slack.

## Fixing the Reset DRC Warnings

My first 50 MHz wrapper used an async-assert, sync-release reset synchronizer.
Timing passed, but Vivado reported 18 DRC warnings. One was `CFGBVS-1`.
The other 17 were `REQP-1840` warnings on the data RAM. Vivado traced 16
address pins and the port B enable pin (`ENBWREN`) back to `reset_sync_reg[1]`.

In [mem_stage.sv](../rtl/core/stages/mem_stage.sv), `reset` feeds
`dmem_req_addr` and `dmem_req_valid` combinationally. When `reset_sync` can
assert asynchronously between clock edges, those BRAM control pins can move
outside normal clock timing.

I changed `reset_sync` in [nexys_a7.sv](../fpga/nexys_a7.sv) to a plain
synchronous 2-FF synchronizer clocked by `clk_global`, driven by
`!reset_n || !mmcm_locked`. All 17 `REQP-1840` warnings went away. The synchronizer
needs a rising edge of `clk_global` to sample the request. If the entire request
falls between edges, it can be missed. I haven't tested the
physical `CPU_RESETN` button on the board yet.

Then I checked the Nexys A7 schematic for bank 0 (3.3 V), added `CFGBVS VCCO`
and `CONFIG_VOLTAGE 3.3` to [nexys_a7.xdc](../fpga/nexys_a7.xdc), and reran
DRC. The final routed design had zero DRC warnings.

## Predicting and Checking the LED Blink

In [smoke_led.s](../programs/asm/smoke_led.s), I load `0xAAAA` into `t1`,
then run `xori t1, t1, -1` before the first store to `0x1000_2000`. The LEDs
use the low 16 bits, so I expected the even-numbered LEDs to light first.
The [Verilator testbench](../tb/core_smoke_led_tb.sv) checked the first three
patterns (`0x5555`, `0xAAAA`, `0x5555`). It doesn't count cycles between changes.

The delay loop counts down from 10,000,000:

```asm
delay:
    addi t2, t2, -1
    bne  t2, zero, delay
```

Hazel resolves the branch in EX. Each taken `bne` flushes two younger
instructions, so I counted four cycles per taken iteration. The last branch
falls through. Ignoring that difference and the few instructions outside the
delay loop, I expected a change every `10,000,000 × 4 / 50,000,000 = 0.8` seconds.

After I programmed the FPGA over JTAG, Vivado reported
`End of startup status: HIGH`. The even-numbered LEDs came on first,
then the two groups alternated.
By eye, the interval looked close to 0.8 seconds. I didn't measure it.
