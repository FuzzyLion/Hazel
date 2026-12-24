.section .text.start,"ax",@progbits
.globl _start

_start:
    li t0, 0x10000000
    jal ra, read_mtime
    mv s0, a0
    mv s1, a1

    # The testbench injects a rollover during the second call.
    jal ra, read_mtime
    li x31, 1
    
done:
    j done

# Return a consistent 64-bit timestamp in a1:a0.
read_mtime:
    lw a1, 12(t0)
    lw a0, 8(t0)
    lw t1, 12(t0)
    bne a1, t1, read_mtime
    ret
