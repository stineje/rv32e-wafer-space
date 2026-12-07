/*
 * CV-Wally RV32E Serial Monitor
 *
 * Developed by James Stine, Maryam Shahangian, and Landon Burleson
 * University of Nebraska-Lincoln
 *
 * Inspired by the Motorola 68HC11 BUFFALO monitor.
 *
 * Boots from ROM and provides a polling UART console for memory inspection
 * and a scratchpad test. The 256-byte on-chip DFF scratchpad holds the
 * monitor stack and a reserved test word. Builds with EXTERNAL_SRAM=1
 * add S-record uploads and execution from off-chip SRAM.
 */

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

#define ROM_BEGIN 0x00001000u
#define ROM_END   0x00002000u
#define SCRATCH_TEST_WORD (*(volatile unsigned *)0x80000000u)
#define BYTE(addr) (*(volatile unsigned char *)(addr))

static void newline(void)
{
    print("\r\n");
}

static int read_line(char *line, unsigned capacity)
{
    unsigned used = 0;
    for (;;) {
        unsigned char c = getc_uart();
        if (c == '\n' && used == 0) continue; // Ignore LF after a CR.
        if (c == '\r' || c == '\n') {
            line[used] = 0;
            newline();
            return 1;
        }
        if (c == 3) {
            newline();
            return 0;
        }
        if (c == 8 || c == 127) {
            if (used) {
                --used;
                print("\b \b");
            }
        } else if (c >= 32 && c < 127) {
            if (used + 1 < capacity) {
                line[used++] = c;
                putc_uart(c);
            } else {
                putc_uart(7);
                do { c = getc_uart(); } while (c != '\r' && c != '\n' && c != 3);
                newline();
                return 0;
            }
        }
    }
}

static char *token(char **rest)
{
    char *p = *rest;
    while (*p == ' ') ++p;
    char *begin = p;
    while (*p && *p != ' ') {
        if (*p >= 'a' && *p <= 'z') *p -= 'a' - 'A';
        ++p;
    }
    if (*p) *p++ = 0;
    *rest = p;
    return begin;
}

static int same(const char *a, const char *b)
{
    while (*a && *a == *b) { ++a; ++b; }
    return *a == *b;
}

static int digit(char c)
{
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    return -1;
}

static int hex(const char *s, unsigned *out)
{
    if (s[0] == '0' && s[1] == 'X') s += 2;
    unsigned value = 0;
    unsigned count = 0;
    while (*s) {
        int d = digit(*s++);
        if (d < 0 || ++count > 8) return 0;
        value = (value << 4) | (unsigned)d;
    }
    *out = value;
    return count != 0;
}

static void show_hex(unsigned value, unsigned digits)
{
    while (digits) {
        unsigned nibble = (value >> (--digits << 2)) & 15;
        putc_uart(nibble < 10 ? '0' + nibble : 'A' + nibble - 10);
    }
}

static int in_range(unsigned first, unsigned last, unsigned begin, unsigned end)
{
    return first >= begin && first <= last && last < end;
}

static void dump(unsigned first, unsigned last)
{
    while (first <= last) {
        show_hex(first, 8);
        putc_uart(' ');
        for (unsigned column = 0; column < 16 && first <= last; ++column) {
            putc_uart(' ');
            show_hex(BYTE(first), 2);
            ++first;
        }
        newline();
    }
}

// The linker reserves this word below the stack.
static void test_scratchpad(void)
{
    SCRATCH_TEST_WORD = 0xA55A3CC3u;
    unsigned first = SCRATCH_TEST_WORD;
    SCRATCH_TEST_WORD = 0x5AA5C33Cu;
    unsigned second = SCRATCH_TEST_WORD;
    print(first == 0xA55A3CC3u && second == 0x5AA5C33Cu
          ? "Scratchpad test passed\r\n" : "Scratchpad test failed\r\n");
}

#if EXTERNAL_SRAM
#define APP_BEGIN 0x80008000u
#define APP_END   0x80010000u
#define RECORD_DATA_MAX 8u

static int record_byte(const char *text)
{
    int high = digit(text[0]), low = digit(text[1]);
    return high < 0 || low < 0 ? -1 : high * 16 + low;
}

// Accept checked S3 records of up to eight data bytes and an S7 terminator.
static unsigned load(void)
{
    char line[14 + 2 * RECORD_DATA_MAX];
    int wrote_data = 0;
    print("Send S3/S7 records (8 data bytes max). Ctrl-C aborts.\r\n");
    for (;;) {
        unsigned len = 0;
        unsigned char c;
        do {
            c = getc_uart();
            if (c == 3) goto bad_record;
            if (c == '\r' || c == '\n') break;
            if (len == sizeof line) goto bad_record;
            line[len++] = c;
        } while (1);
        if (len == 0) continue;
        if (len < 14 || (len & 1) || line[0] != 'S' ||
            (line[1] != '3' && line[1] != '7')) goto bad_record;
        unsigned count = (len - 4) / 2;
        if (record_byte(line + 2) != (int)count || count > 5 + RECORD_DATA_MAX)
            goto bad_record;
        unsigned address = 0, sum = count;
        unsigned char data[RECORD_DATA_MAX];
        for (unsigned i = 0; i < count; ++i) {
            int byte = record_byte(line + 4 + 2 * i);
            if (byte < 0) goto bad_record;
            sum += (unsigned)byte;
            if (i < 4) address = address * 256 + (unsigned)byte;
            else if (i + 1 < count) data[i - 4] = byte;
        }
        if ((sum & 255) != 255 || address < APP_BEGIN || address >= APP_END)
            goto bad_record;
        unsigned length = count - 5;
        if (line[1] == '7') {
            if (!wrote_data || length || (address & 3)) goto bad_record;
            print("Entry ");
            show_hex(address, 8);
            newline();
            return address;
        }
        if (length > APP_END - address) goto bad_record;
        for (unsigned i = 0; i < length; ++i) BYTE(address + i) = data[i];
        wrote_data |= length != 0;
    }

bad_record:
    print("Load incomplete\r\n");
    return 0;
}
#endif

void monitor(unsigned baud_divisor)
{
    uart_init(baud_divisor);
    UART(2) = 0x07; // Enable and clear both UART FIFOs.
    print("\r\nCV-Wally RV32E Monitor\r\n"
          "Inspired by the Motorola 68HC11 BUFFALO monitor.\r\n"
          "Built by James Stine, Maryam Shahangian, and Landon Burleson\r\n"
          "University of Nebraska-Lincoln\r\n"
          "Type HELP for commands.\r\n\r\n");

#if EXTERNAL_SRAM
    unsigned entry = 0;
#endif
    for (;;) {
        char line[40];
        print("> ");
        if (!read_line(line, sizeof line)) continue;
        char *rest = line;
        char *cmd = token(&rest);
        char *a = token(&rest);
        char *b = token(&rest);
        char *c = token(&rest);
        if (!*cmd) continue;
        if (*c) {
            print("? HELP\r\n");
            continue;
        }

        unsigned first, last;
        if ((same(cmd, "HELP") || same(cmd, "?")) && !*a) {
            print("MD addr [last]  Dump memory bytes\r\n"
                  "TEST            Check scratchpad test word\r\n"
#if EXTERNAL_SRAM
                  "LOAD [T]        Load S3/S7 into SRAM\r\n"
                  "GO [addr]       Jump to SRAM program\r\n"
                  "CALL [addr]     Call SRAM routine\r\n"
#endif
                  );
        } else if (same(cmd, "MD") && hex(a, &first) &&
                   (*b ? hex(b, &last) : (last = first + 15, 1)) &&
                   (in_range(first, last, ROM_BEGIN, ROM_END)
#if EXTERNAL_SRAM
                    || in_range(first, last, APP_BEGIN, APP_END)
#endif
                   )) {
            dump(first, last);
        } else if (same(cmd, "TEST") && !*a) {
            test_scratchpad();
#if EXTERNAL_SRAM
        } else if (same(cmd, "LOAD") && (!*a || same(a, "T")) && !*b) {
            entry = load();
        } else if ((same(cmd, "GO") || same(cmd, "CALL")) && !*b &&
                   (*a ? hex(a, &first) : (first = entry, 1)) &&
                   !(first & 3) && in_range(first, first, APP_BEGIN, APP_END)) {
            // RV32E profile used here fetches through uncached AHB.
            if (same(cmd, "CALL")) {
                unsigned result = ((unsigned (*)(void))first)();
                print("Returned ");
                show_hex(result, 8);
                newline();
            } else {
                __asm__ volatile ("jr %0" :: "r"(first) : "memory");
                __builtin_unreachable();
            }
#endif
        } else {
            print("? Command, argument, or address. HELP\r\n");
        }
    }
}
