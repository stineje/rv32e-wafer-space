.section .text.start,"ax",@progbits
.globl _start
.type _start,@function
_start:
    la sp, __stack_top
    li a0, UART_DIVISOR
    call monitor
1:  j 1b
.size _start, .-_start
