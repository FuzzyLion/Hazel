# Phase 5 discussion

[Phase 5 plan](plans/system/phase-5-soc-fpga.md) · December 12 to 14, 2026

I'm keeping Hazel's five stages and moving both memories and the timer
out of the core. Fetch gets a fixed one-cycle read. A load or store can
wait in MEM for as long as the device needs. I haven't implemented or
verified these changes yet.

## One address map, two ports

I kept getting stuck on how both memories could start at zero. In the
current RTL, [IF](../rtl/core/stages/if_stage.sv) drives one array and
[MEM](../rtl/core/stages/mem_stage.sv) drives another. Both arrays have
a word at index zero. I want each word to have its own system address.

Here's my draft map. The two ports can still access separate BRAMs in
the same cycle. Fetch goes to instruction BRAM. Loads and stores go
through the SoC decoder to data BRAM or a peripheral.

| Target | Byte range, inclusive | Registers in the draft |
| --- | --- | --- |
| Instruction BRAM | `0x0000_0000` to `0x0000_03FF` | |
| Data BRAM | `0x0001_0000` to `0x0001_03FF` | |
| Timer | `0x1000_0000` to `0x1000_0FFF` | `mtimecmp` low at +0, high at +4, both R/W |
| UART | `0x1000_1000` to `0x1000_1FFF` | TX data at +0 (W), status at +4 (R) |
| GPIO | `0x1000_2000` to `0x1000_2FFF` | LEDs at +0 (R/W) |

Each BRAM holds 256 words. For a load from `0x0001_0008`, the decoder
matches bits `[31:10]` against the data BRAM base. Bits `[9:2]` already
give me word 2 because the base is aligned to 1 KiB. I only need the
low two bits to pick the byte or halfword inside it.

The [current decoder](../rtl/soc/mmio_decoder.sv) recognizes two timer
writes and sends other stores to RAM. I kept the timer addresses.
Readback would be new. A 4 KiB window reserves addresses for the device.
An unmapped address or an unused offset should return an access fault.
Otherwise a typo in a UART address could write to RAM.

For the zero-wait adapter I'd keep the old RAM mapping so I can check
the port split against the existing regression. A program that stores
to address zero needs a different data address under the draft map.

### What crosses the core boundary

| Port | Core outputs | Core inputs |
| --- | --- | --- |
| System | | `clk`, `reset` |
| Fetch | `imem_addr[31:0]`, `imem_en` | `imem_rdata[31:0]`, `imem_error` |
| Data request | `dmem_req_valid`, `dmem_req_addr[31:0]`, `dmem_req_write`, `dmem_req_wdata[31:0]`, `dmem_req_wstrb[3:0]` | `dmem_req_ready` |
| Data response | | `dmem_rsp_valid`, `dmem_rsp_rdata[31:0]`, `dmem_rsp_error` |
| Interrupt | | `timer_irq` |

I kept the write bit separate from the byte enables. A store with no
lanes selected would otherwise look like a read. Reads use zero strobes
and return the aligned 32-bit word. The core keeps `store_data` and
`load_data` because only the core needs to know whether to sign-extend
a byte. This interface assumes word reads are safe for the MMIO registers.

A loop of adds and jumps can run forever without a data response.
That's why [the timer](../rtl/peripherals/machine_timer.sv) drives
`timer_irq` directly into the core even though software programs
`mtimecmp` over the data port.

## How I fetch address zero

With `pc_F` at zero, the sequential `pc_pre` is already four. If I wait
until the first edge after reset to enable BRAM, I skip the first
instruction. I can read address zero on the reset edge itself.

```systemverilog
assign imem_en   = reset || !stall_F;
assign imem_addr = reset ? 32'b0 : pc_pre;
```

I assume synchronous read with no extra output register. The PC and BRAM
sample the same address on each enabled edge. Reset clears IF/ID and
leaves the memory contents alone.

| Edge | PC after edge | BRAM output after edge | IF/ID after edge |
| --- | --- | --- | --- |
| Reset asserted | 0 | Instruction at 0 | Bubble |
| First advance | 4 | Instruction at 4 | Instruction at 0 |
| Stall | 4 | Instruction at 4 | Instruction at 0 |
| Redirect to 0x40 | 0x40 | Instruction at 0x40 | Bubble |
| Next advance | 0x44 | Instruction at 0x44 | Instruction at 0x40 |

On the redirect edge, IF/ID discards the old BRAM output. The target
instruction is ready for the next edge. The same timing applies to
`mret`. If the handler leaves `mepc` unchanged, I fetch that PC again.

The last word at `0x03FC` is where a combinational error signal would
get me in trouble. While that instruction is on the output, the input
already points to `0x0400`. I register `imem_error` with the same enable
as the data so the fault belongs to `0x0400`.

I carry the fault and PC through IF/ID and ID/EX. An older taken branch
can flush them both. If the fault reaches EX on a valid path, it takes
priority over anything decoded from the returned bits. The [current
array index](../rtl/memory/instr_mem.sv) wraps to word zero at `0x0400`.
Whether word zero contains a legal store or an illegal encoding, the
cause is instruction access fault (`mcause = 1`).

## One store, one UART write

I first wanted the UART to respond after the last bit went out. At
100 MHz and 115200 baud, one 8N1 character takes about 8,681 cycles.
An unrelated `addi` behind the store would wait that long too.

I'd complete the store as soon as the transmitter takes the byte.
With no FIFO, the second store waits if the first byte is still going
out. Here I use the data port names without the `dmem_` prefix.

| TX data write | req_valid | req_ready | rsp_valid |
| --- | --- | --- | --- |
| UART accepts A | 1 | 1 | 1 |
| CPU offers B while A is on the wire | 1 | 0 | 0 |
| UART accepts B once idle | 1 | 1 | 1 |

Only a TX data write waits for the transmitter. Software can still read
`UART_STATUS[0]` while busy and do other work. Three consecutive stores
also work without polling because the CPU holds each request until the
UART accepts it.

### A delayed response

I allow one outstanding request. The core can always take the response.
For a valid load or store, `mem_access_M` stays high until it leaves MEM.

```systemverilog
assign req_valid = mem_access_M && !req_sent;
assign req_fire  = req_valid && req_ready;
assign mem_wait  = mem_access_M && !rsp_valid;
```

Until `req_fire`, the core holds the address, direction, data and strobes
steady. After acceptance, `req_sent` stops the core from issuing the same
store again. Reset or `rsp_valid` clears it. Clearing wins if acceptance
and response happen together.

The SoC mux selects the response from the addressed device. EX/MEM
holds the address stable through a delayed response. I sample
`rsp_error` only with `rsp_valid`. Both success and failure end the wait.
I left out a timeout because a store may already have reached the device.
Retrying it could send the same byte twice.

## What survives a memory wait

I thought holding ID/EX would keep a stalled branch's operands stable.
Then I traced a branch that gets one operand from WB.

```asm
add x1, x2, x3     # WB writes 10 to x1, which used to hold 3
lw  x4, 0(x5)      # MEM waits for a response
beq x1, x6, func   # EX compares x1 with x6, which holds 10
```

On the first wait cycle, WB forwards 10 and the branch compares equal.
At the edge, the register file gets 10 and a bubble enters MEM/WB.
On the next cycle the bypass is gone. If I hold every bit of ID/EX,
the branch sees 3 again and changes its decision.

I'd let `rs1_val` and `rs2_val` capture the forwarding mux outputs while
the rest of ID/EX holds. I take `rs2` before the immediate mux so a store
keeps its write data. Moving forwarding to ID would need an EX-to-ID
bypass for consecutive dependent ALU instructions. Without a MEM-to-ID
load bypass, even a zero-wait load-use pair would stall twice.

### A valid instruction can spend several cycles in EX

```asm
lw    x1, 0(x2)
csrrw x5, mscratch, x6   # mscratch starts at 100 and x6 holds 200
```

In [csr_file.sv](../rtl/core/csr/csr_file.sv), the read is combinational
and the write happens on the rising edge. If I only hold the pipeline
registers, the first wait edge writes 200. By the time EX/MEM can
capture the old value for x5, that value is gone.

Here's the trace I want when the load succeeds.

| Cycle | mem_wait | valid_E | CSR read before edge | mscratch after edge | EX/MEM action |
| --- | --- | --- | --- | --- | --- |
| C4 | 1 | 1 | 100 | 100 | Hold load |
| C5 | 1 | 1 | 100 | 100 | Hold load |
| C6 | 0 | 1 | 100 | 200 | Capture 100 for x5 |

A fault also makes `ex_fire = valid_E && !mem_wait` true in C6.
In that case `mscratch` must stay at 100 and x5 must keep its old value.
I need the arbitration result before enabling a CSR write or `mret`.
The existing zero-source rules for CSR set and clear still apply.

I chose [option A](backlog.md#compare-trap-and-csr-placement-on-fpga)
as the starting point. Arbitration and CSR access stay in EX. If I move
only the write to MEM, an `add` reading x5 needs 100 while a second
`csrrw` reading `mscratch` needs 200. The GPR bypass only carries 100.
Moving both CSR accesses to MEM avoids that dependency but puts the CSR
read mux on the path back to the EX ALU. I haven't measured these paths.

## Which instruction gets to finish?

I use the first applicable row. Each column describes what the register
takes at the edge. A bubble clears valid. Outside reset, an older
instruction in WB can write back once even when MEM/WB takes a bubble.

| Event | PC | IF/ID | ID/EX | EX/MEM | MEM/WB |
| --- | --- | --- | --- | --- | --- |
| Reset | 0 | Bubble | Bubble | Bubble | Bubble |
| MEM waiting | Hold | Hold | Hold with operand feedback | Hold | Bubble |
| MEM access fault | mtvec | Bubble | Bubble | Bubble | Bubble |
| EX synchronous exception | mtvec | Bubble | Bubble | Bubble | Advance |
| Enabled timer interrupt taken in EX | mtvec | Bubble | Bubble | Bubble | Advance |
| Taken branch or aligned JAL/JALR | Target | Bubble | Bubble | Advance | Advance |
| MRET | mepc | Bubble | Bubble | Advance | Advance |
| Load-use stall | Hold | Hold | Bubble | Advance | Advance |
| Normal | Advance | Advance | Advance | Advance | Advance |

A wait and a fault response are mutually exclusive. While MEM waits,
EX can detect an exception but must defer trap entry, CSR writes,
`mret`, redirects and flushes together. [trap_ctrl.sv](../rtl/core/csr/trap_ctrl.sv)
sets flushes in individual cause branches. Gating only `trap_entry_E`
would still let those branches discard the waiting instruction.
A held `jal x1, func` also needs to reach EX/MEM before it can write
its return address.

Suppose a load at PC `0x0104` is in MEM, an `ecall` is in EX and an
enabled timer interrupt is pending. If the load succeeds, MEM/WB takes
its result and the `ecall` wins over the timer. If the load fails,
the load fault wins and neither instruction advances. A MEM fault
also has to reach the trap controller when EX contains a bubble.

For that fault I need `mepc = 0x0104`, the effective data address in
`mtval` and 5 in `mcause` (7 for a store). That's why I'd carry `pc`
alongside `pc_plus4` in [ex_mem_data_t](../rtl/core/core_types_pkg.sv).
It costs up to 32 extra flip-flops before optimization and lets me keep
the fault PC separate from the jump link address.
