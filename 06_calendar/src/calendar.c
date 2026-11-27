/* C89 counterpart, compiled for 8086 DOS small model without optimization. */
#include <stdio.h>
#include <stdlib.h>

static int read_number(unsigned *value)
{
    int ch, count, invalid;
    unsigned number;
    count = 0;
    invalid = 0;
    number = 0;
    while ((ch = getchar()) != '\n' && ch != EOF) {
        if (ch == '\r') continue;
        ++count;
        if (count > 4 || ch < '0' || ch > '9') {
            invalid = 1;
            count = 5;
        } else {
            number = number * 10 + (unsigned)(ch - '0');
        }
    }
    if (ch == EOF && count == 0) exit(0);
    *value = number;
    return count != 0 && !invalid;
}

static int is_leap(unsigned year)
{
    return year % 400 == 0 || (year % 4 == 0 && year % 100 != 0);
}

static unsigned compute_calendar(unsigned year, unsigned month, unsigned *days)
{
    static const unsigned lengths[12] =
        {31,28,31,30,31,30,31,31,30,31,30,31};
    static const unsigned offsets[12] = {0,3,2,5,0,3,5,1,4,6,2,4};
    *days = lengths[month - 1];
    if (month == 2 && is_leap(year)) ++*days;
    if (month < 3) --year;
    return (year + year / 4 - year / 100 + year / 400 +
            offsets[month - 1] + 1) % 7;
}

int main(void)
{
    static const char *names[12] = {
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    };
    unsigned year, month, days, column, day, padding;
    for (;;) {
        printf("Year (1900-2099): ");
        if (read_number(&year) && year >= 1900 && year <= 2099) break;
        printf("\nInvalid input: enter year 1900..2099.\n");
    }
    printf("\n");
    for (;;) {
        printf("Month (1-12): ");
        if (read_number(&month) && month >= 1 && month <= 12) break;
        printf("\nInvalid input: enter month 1..12.\n");
    }
    printf("\n");
    column = compute_calendar(year, month, &days);
    printf("%u %s\nSu Mo Tu We Th Fr Sa\n", year, names[month - 1]);
    for (padding = 0; padding < column; ++padding) printf("   ");
    for (day = 1; day <= days; ++day) {
        printf("%2u", day);
        ++column;
        if (day == days || column == 7) {
            printf("\n");
            column = 0;
        } else printf(" ");
    }
    return 0;
}
