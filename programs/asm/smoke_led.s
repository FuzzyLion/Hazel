.section .text.start, "ax", @progbits
.globl _start

.equ LED_ADDR,  0x10002000

_start:
    li   t0, LED_ADDR
    li   t1, 0xAAAA

loop_odd:
    xori t1, t1, -1
    sw   t1, 0(t0)
    li   t2, 10000000

delay:
    addi t2, t2, -1
    bne  t2, zero, delay
    
    j loop_odd
