# Memory Wait and Forwarding

[Phase 5](plans/system/phase-5-soc-fpga.md) design note, 2026-12-12

I thought holding ID/EX would keep a stalled branch's operands stable.
Then I traced what happens when the branch gets one of its operands from WB.

```asm
add x1, x2, x3     # WB writes 10 to x1, which used to hold 3
lw  x4, 0(x5)      # MEM waits for a response
beq x1, x6, func   # EX compares x1 with x6, which holds 10
```

On the first wait cycle, WB forwards 10 and the branch compares equal.
At the clock edge, the register file gets 10 and a bubble enters MEM/WB.
The next cycle, the bypass is gone. If I hold every bit of ID/EX, the
branch sees the old value of 3 and changes its decision.

## Operand feedback

My proposal is to hold the PC, IF/ID and EX/MEM during a memory wait.
In ID/EX I'd hold everything except `rs1_val` and `rs2_val`. Those two
fields would capture the forwarding mux outputs. I'd take `rs2` before
the immediate mux so a store keeps its write data.

The older instruction in WB writes back once. While MEM waits, I insert
a bubble into MEM/WB each cycle and defer redirects. Otherwise a
`jal x1, func` in EX could redirect the PC and get flushed before it
enters EX/MEM, losing the return address.

I also considered moving forwarding to ID. Back-to-back dependent ALU
instructions would need an EX-to-ID bypass to avoid a stall. Even with
zero-wait memory, a load-use dependency would cost two stall cycles
instead of one without a load-data bypass from MEM to ID.

## One store, one UART write

A single `sb` to UART TX should enqueue one byte even if it stays in MEM
for several cycles. I assume one outstanding data request and a CPU that
can always accept the response. For a valid load or store, `mem_access_M`
stays high until the instruction leaves MEM.

```systemverilog
assign req_valid = mem_access_M && !req_sent;
assign req_fire  = req_valid && req_ready;
assign mem_wait  = mem_access_M && !rsp_valid;
```

I set `req_sent` when the peripheral accepts the request and clear it on
reset or completion. Clearing takes priority so a same-cycle response
leaves the next instruction free to issue its request.
