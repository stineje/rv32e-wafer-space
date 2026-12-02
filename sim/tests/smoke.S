.section .text.init, "ax", @progbits
.globl _start
_start:
    addi x15, x0, 40
    addi x15, x15, 2
    la   x5, scratch
    sw   x15, 0(x5)
    lw   x6, 0(x5)
    addi x7, x0, 42
    bne  x6, x7, fail
    addi x6, x0, 1
    jal  x0, report
fail:
    addi x6, x0, 3
report:
    la   x5, tohost
    sw   x6, 0(x5)
done:
    jal  x0, done

.section .data, "aw", @progbits
.balign 4
scratch:
    .word 0

.section .tohost, "aw", @progbits
.balign 8
.globl tohost
tohost:
    .dword 0
