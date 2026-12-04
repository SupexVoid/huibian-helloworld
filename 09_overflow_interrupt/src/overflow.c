/* Open Watcom C, 8086 DOS. Arithmetic is performed by inline assembly. */
#include <dos.h>
#include <i86.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <errno.h>

typedef void (__interrupt __far *interrupt_fn)(void);
extern void __interrupt __far overflow_isr(void);
extern volatile unsigned ov_count, ov_saved_ip, ov_saved_cs, ov_saved_flags;
extern volatile unsigned ov_entry_flags, ov_frame_sp, ov_saved_ax, ov_frame_ss;

static int operand_a, operand_b;
static volatile unsigned result_low, result_high;
static volatile unsigned flags_before, flags_after, sp_before, sp_after;

/* Sign-extend both operands, trap after the low-word operation, then ADC. */
static void add_words(void)
{
    __asm {
        mov ax, operand_a
        cwd
        mov si, dx
        mov ax, operand_b
        cwd
        mov di, dx
        mov bx, ax
        mov ax, operand_a
        mov dx, si
        add ax, bx
        pushf
        pop flags_before
        mov sp_before, sp
        into
        mov sp_after, sp
        pushf
        pop flags_after
        mov result_low, ax
        adc dx, di
        mov result_high, dx
    }
}

/* SUB sets CF for borrow. IRET must preserve it until the high-word SBB. */
static void subtract_words(void)
{
    __asm {
        mov ax, operand_a
        cwd
        mov si, dx
        mov ax, operand_b
        cwd
        mov di, dx
        mov bx, ax
        mov ax, operand_a
        mov dx, si
        sub ax, bx
        pushf
        pop flags_before
        mov sp_before, sp
        into
        mov sp_after, sp
        pushf
        pop flags_after
        mov result_low, ax
        sbb dx, di
        mov result_high, dx
    }
}

/* Defined 32-bit reconstruction; no out-of-range signed narrowing cast. */
static long signed_result(void)
{
    long high = (long)result_high;
    if (high >= 32768L) high -= 65536L;
    return high * 65536L + (long)result_low;
}

static int parse_operand(const char *text, int *value)
{
    char *end;
    long parsed;
    if (*text == '\0') return 0;
    errno = 0;
    parsed = strtol(text, &end, 10);
    if (errno != 0 || *end != '\0' || parsed < -32768L || parsed > 32767L) return 0;
    *value = (int)parsed;
    return 1;
}

static int run_case(const char *operation, int a, int b)
{
    unsigned count_before, hits, cf, of, expected_cf;
    unsigned long ua, ub;
    long expected, actual;
    int expected_overflow, ok;
    operand_a = a;
    operand_b = b;
    ov_saved_ip = ov_saved_cs = ov_saved_flags = 0;
    ov_entry_flags = ov_frame_sp = ov_saved_ax = ov_frame_ss = 0;
    count_before = ov_count;
    if (strcmp(operation, "add") == 0) add_words();
    else subtract_words();
    hits = ov_count - count_before;
    cf = flags_before & 1U;
    of = (flags_before >> 11) & 1U;
    actual = signed_result();
    /* The C reference widens BEFORE arithmetic, so signed int never overflows. */
    ua = (unsigned)a;
    ub = (unsigned)b;
    if (strcmp(operation, "add") == 0) {
        expected = (long)a + (long)b;
        expected_cf = ua + ub > 65535UL;
    } else {
        expected = (long)a - (long)b;
        expected_cf = ua < ub;
    }
    expected_overflow = expected < -32768L || expected > 32767L;
    ok = actual == expected && cf == expected_cf && of == (unsigned)expected_overflow
         && hits == (unsigned)expected_overflow && flags_before == flags_after
         && sp_before == sp_after;
    if (hits != 0) {
        ok = ok && ov_saved_flags == flags_before && (ov_entry_flags & 0x0300U) == 0
             && ov_frame_sp == (unsigned)(sp_before - 6U) && ov_saved_ax == result_low;
    }
    printf("CASE op=%s a=%d b=%d raw=%04X cf=%u of=%u hits=%u result=%ld "
           "before=%04X after=%04X saved=%04X entry=%04X "
           "sp_before=%04X sp_after=%04X frame_sp=%04X cs=%04X ip=%04X isr_ax=%04X\n",
           operation, a, b, result_low, cf, of, hits, actual,
           flags_before, flags_after, ov_saved_flags, ov_entry_flags,
           sp_before, sp_after, ov_frame_sp, ov_saved_cs, ov_saved_ip, ov_saved_ax);
    return ok;
}

int main(int argc, char **argv)
{
    interrupt_fn old_vector, installed, restored;
    int a = 0, b = 0, good = 1, active, i;
    static const int left[8] = {32767, -32768, -1, 123, -32768, 32767, -1, 0};
    static const int right[8] = {1, -1, 1, 456, 1, -1, 1, 1};
    if (argc != 1 && (argc != 4 || (strcmp(argv[1], "add") != 0 && strcmp(argv[1], "sub") != 0)
         || !parse_operand(argv[2], &a) || !parse_operand(argv[3], &b))) {
        puts("Invalid input: overflow [add|sub a b], operands -32768..32767.");
        return 2;
    }
    if (sizeof(unsigned) != 2 || sizeof(long) != 4) {
        puts("This experiment requires a 16-bit int and 32-bit long DOS target.");
        return 2;
    }
    old_vector = _dos_getvect(4);
    ov_count = 0;
    _dos_setvect(4, overflow_isr);
    installed = _dos_getvect(4);
    active = installed == overflow_isr;
    printf("VECTOR old=%04X:%04X new=%04X:%04X active=%u\n",
           FP_SEG(old_vector), FP_OFF(old_vector), FP_SEG(installed), FP_OFF(installed), (unsigned)active);
    if (active) {
        if (argc == 1) {
            for (i = 0; i < 8; ++i) {
                if (!run_case(i < 4 ? "add" : "sub", left[i], right[i])) good = 0;
            }
        } else if (!run_case(argv[1], a, b)) good = 0;
    } else good = 0;
    _dos_setvect(4, old_vector);
    restored = _dos_getvect(4);
    printf("RESTORE ok=%u current=%04X:%04X\n", (unsigned)(restored == old_vector),
           FP_SEG(restored), FP_OFF(restored));
    if (restored != old_vector) good = 0;
    printf("STATUS=%s\n", good ? "PASS" : "FAIL");
    return good ? 0 : 1;
}
