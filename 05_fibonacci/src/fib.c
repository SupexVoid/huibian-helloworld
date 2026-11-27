/* C89 / 16-bit DOS: six base-10000 limbs; no 64-bit extensions. */
#include <stdio.h>
#include <string.h>

#define LIMBS 6
static unsigned int fib_a[LIMBS];
static unsigned int fib_b[LIMBS];

/* Recursion returns the pair (F(n), F(n+1)) in shared limb arrays.
 * Work follows the recursive call, preventing tail-call replacement.
 * Unsigned sums never exceed 19999 on a 16-bit target. */
static void fib_pair(unsigned int n)
{
    unsigned int i, carry, sum, old_b;
    if (n == 0) {
        for (i = 0; i < LIMBS; ++i) {
            fib_a[i] = 0;
            fib_b[i] = 0;
        }
        fib_b[0] = 1;
        return;
    }
    fib_pair(n - 1);
    carry = 0;
    for (i = 0; i < LIMBS; ++i) {
        old_b = fib_b[i];
        sum = fib_a[i] + old_b + carry;
        carry = (sum >= 10000U);
        if (carry) sum -= 10000U;
        fib_a[i] = old_b;
        fib_b[i] = sum;
    }
}

static int read_n(unsigned int *result)
{
    char line[82];
    unsigned int n, i, length;
    int ch;
    if (fgets(line, sizeof(line), stdin) == NULL) return -1;
    length = (unsigned int)strlen(line);
    if (length && line[length - 1] == '\n') line[--length] = '\0';
    else if (length == sizeof(line) - 1) {
        while ((ch = getchar()) != '\n' && ch != EOF) { }
        return 0;
    }
    if (length && line[length - 1] == '\r') line[--length] = '\0';
    if (length == 0 || length > 3) return 0;
    n = 0;
    for (i = 0; i < length; ++i) {
        if (line[i] < '0' || line[i] > '9') return 0;
        n = n * 10 + (unsigned int)(line[i] - '0');
    }
    if (n < 1 || n > 100) return 0;
    *result = n;
    return 1;
}

int main(void)
{
    unsigned int n;
    int status, i;
    do {
        printf("Enter n (1..100): ");
        status = read_n(&n);
        if (status < 0) return 1;
        if (!status) printf("Invalid input. Enter an integer from 1 to 100.\n");
    } while (!status);
    fib_pair(n);
    printf("F(%u) = ", n);
    i = LIMBS - 1;
    while (i > 0 && fib_a[i] == 0) --i;
    printf("%u", fib_a[i]);
    while (--i >= 0) printf("%04u", fib_a[i]);
    printf("\n");
    return 0;
}
