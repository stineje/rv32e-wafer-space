#define UART(reg) (*(volatile unsigned char *)(0x10000000u + (reg)))

static void uart_init(unsigned divisor)
{
    UART(1) = 0;
    UART(3) = 0x80;
    UART(0) = divisor & 0xff;
    UART(1) = divisor >> 8;
    UART(3) = 0x03;
}

static void putc_uart(unsigned char c)
{
    while (!(UART(5) & 0x20)) {}
    UART(0) = c;
}

static unsigned char getc_uart(void)
{
    while (!(UART(5) & 0x01)) {}
    return UART(0);
}

static void print(const char *s)
{
    while (*s) putc_uart(*s++);
}

void monitor(unsigned baud_divisor)
{
    uart_init(baud_divisor);
    print("\r\nCV-Wally RV32E. Press ? for help.\r\n");

    for (;;) {
        print("wally> ");
        unsigned char c;
        do {
            c = getc_uart();
        } while (c == '\r' || c == '\n');

        putc_uart(c);
        print("\r\n");
        switch (c) {
        case '?': print("?  Help\r\nv  Version\r\n"); break;
        case 'v': print("CV-Wally RV32E monitor 0.1\r\n"); break;
        default:  print("Unknown command\r\n"); break;
        }
    }
}
