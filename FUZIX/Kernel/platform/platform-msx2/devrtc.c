#include <rp5c01.h>

#define RTC_REGSEL	0xB4
#define RTC_DATA	0xB5

uint8_t rp5c01_read_reg(uint8_t reg)
{
    out(RTC_REGSEL, reg & 0xf);
    return in(RTC_DATA);
}

void rp5c01_write_reg(uint8_t reg, uint8_t value)
{
    out(RTC_REGSEL, reg & 0xf);
    out(RTC_DATA, value);
}

uint_fast8_t plt_rtc_secs(void)
{
    return rp5c01_rtc_secs();
}
