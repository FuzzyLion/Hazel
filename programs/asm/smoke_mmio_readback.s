.section .text.start,"ax",@progbits
.globl _start

_start:
    li t0, 0x10002000       # LED
    li t1, 0x10000000       # Timer
    li t2, 0x76543210
    li t3, 0x1234abcd

    sw t2, 0(zero)
    lw a0, 0(zero)

    # LED and RAM[0] share the same low address bits.
    sw t3, 0(t0)
    lw a1, 0(t0)
    lw a2, 0(zero)
    lw a3, 0(t0)

    lw a4, 8(t1)            # mtime low
    lw a5, 12(t1)           # mtime high

    li x31, 1
    
done:
    j done
