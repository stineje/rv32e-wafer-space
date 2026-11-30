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
#define RAM_BEGIN 0x80000000u
#define RAM_END   0x80000c00u  // Leave the upper 1 KiB for the monitor stack.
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

static void modify(unsigned address)
{
    char line[24];
    while (address < RAM_END) {
        show_hex(address, 8);
        putc_uart(' ');
        show_hex(BYTE(address), 2);
        print(" ? ");
        if (!read_line(line, sizeof line)) return;
        char *rest = line;
        char *value = token(&rest);
        if (same(value, ".")) return;
        unsigned byte;
        if (!*value) {
            ++address;
        } else if (hex(value, &byte) && byte <= 255 && !*token(&rest)) {
            BYTE(address) = byte;
            ++address;
        } else {
            print("Expected a byte or .\r\n");
        }
    }
}

// Pasted S3 lines are normally sent without echo. This prevents transmit
// activity from delaying receive while a host streams a record.
static int read_record(char *line, unsigned capacity)
{
    unsigned used = 0;
    for (;;) {
        unsigned char c = getc_uart();
        if (c == 3) return 0;
        if (c == '\r' || c == '\n') {
            if (!used) continue;
            if (used >= capacity) return 0;
            line[used] = 0;
            return 1;
        }
        if (used < capacity) line[used++] = c;
    }
}

// Returns 1 for an accepted record, 2 for S7, and 0 for an invalid record.
static int record(const char *line, unsigned *entry)
{
    if (line[0] != 'S' && line[0] != 's') return 0;
    char type = line[1];
    unsigned address_bytes;
    switch (type) {
    case '0': case '5': address_bytes = 2; break;
    case '6': address_bytes = 3; break;
    case '3': case '7': address_bytes = 4; break;
    default: return 0;
    }

    unsigned char bytes[256];
    unsigned used = 0;
    unsigned sum = 0;
    const char *p = line + 2;
    while (*p && used < sizeof bytes) {
        int hi = digit(*p++);
        int lo = digit(*p++);
        if (hi < 0 || lo < 0) return 0;
        unsigned byte = (unsigned)((hi << 4) | lo);
        bytes[used++] = byte;
        sum += byte;
    }
    if (*p || used < address_bytes + 2 || used != bytes[0] + 1u ||
        (sum & 255) != 255) return 0;

    unsigned address = 0;
    for (unsigned i = 1; i <= address_bytes; ++i)
        address = (address << 8) | bytes[i];
    unsigned length = used - address_bytes - 2;
    if (type == '3') {
        if (address < RAM_BEGIN || address >= RAM_END || length > RAM_END - address)
            return 0;
        for (unsigned i = 0; i < length; ++i)
            BYTE(address + i) = bytes[5 + i];
    }
    if (type == '7') {
        if (length || (address & 3) || address < RAM_BEGIN || address >= RAM_END)
            return 0;
        *entry = address;
        return 2;
    }
    return 1;
}

static void load(unsigned *entry)
{
    char line[515];
    print("Send S3/S7 records. Ctrl-C aborts.\r\n");
    int failed = 0;
    unsigned address = 0;
    while (read_record(line, sizeof line)) {
        int result = record(line, &address);
        if (result == 2) {
            if (failed) break;
            *entry = address;
            print("Entry ");
            show_hex(address, 8);
            newline();
            return;
        }
        if (!result) failed = 1;
    }
    print("Load incomplete\r\n");
}

void monitor(unsigned baud_divisor)
{
    uart_init(baud_divisor);
    UART(2) = 0x07; // Enable and clear both UART FIFOs.
    print("\r\nCV-Wally RV32E Monitor\r\n"
          "Inspired by the Motorola 68HC11 BUFFALO monitor.\r\n"
          "Built by James Stine, Maryam Shahangian, and Landon Burleson\r\n"
          "University of Nebraska-Lincoln\r\n"
          "Type HELP for commands.\r\n\r\n");
    unsigned entry = RAM_BEGIN;

    for (;;) {
        char line[64];
        print("> ");
        if (!read_line(line, sizeof line)) continue;
        char *rest = line;
        char *cmd = token(&rest);
        char *a = token(&rest);
        char *b = token(&rest);
        char *c = token(&rest);
        if (!*cmd) continue;
        if (*token(&rest)) {
            print("? HELP\r\n");
            continue;
        }

        unsigned first, last, value;
        if ((same(cmd, "HELP") || same(cmd, "?")) && !*a) {
            print("MD addr [last]  Dump bytes\r\n"
                  "MM addr         Modify bytes (. exits)\r\n"
                  "BF first last byte\r\n"
                  "LOAD [T]        Load S3/S7 records\r\n"
                  "GO [addr]       Jump to program\r\n"
                  "CALL [addr]     Call program (ret returns)\r\n");
        } else if (same(cmd, "MD") && !*c && hex(a, &first) &&
                   (*b ? hex(b, &last) : (last = first + 15, 1)) &&
                   (in_range(first, last, ROM_BEGIN, ROM_END) ||
                    in_range(first, last, RAM_BEGIN, RAM_END))) {
            dump(first, last);
        } else if (same(cmd, "MM") && !*b && hex(a, &first) &&
                   in_range(first, first, RAM_BEGIN, RAM_END)) {
            modify(first);
        } else if (same(cmd, "BF") && hex(a, &first) && hex(b, &last) &&
                   hex(c, &value) && value <= 255 &&
                   in_range(first, last, RAM_BEGIN, RAM_END)) {
            while (first <= last) {
                BYTE(first) = value;
                ++first;
            }
        } else if (same(cmd, "LOAD") && (!*a || same(a, "T")) && !*b) {
            load(&entry);
        } else if ((same(cmd, "GO") || same(cmd, "G") || same(cmd, "CALL")) &&
                   !*b && (*a ? hex(a, &first) : (first = entry, 1)) &&
                   !(first & 3) && in_range(first, first, RAM_BEGIN, RAM_END)) {
            if (same(cmd, "CALL")) {
                ((void (*)(void))first)();
            } else {
                __asm__ volatile ("jr %0" :: "r"(first) : "memory");
                __builtin_unreachable();
            }
        } else {
            print("? Command, argument, or address. HELP\r\n");
        }
    }
}
