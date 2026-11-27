/*-----------------------------------------------------------------------*/
/* N8 Z180 CSI/O SPI SD driver                                           */
/* Heavily based on the Mark4 driver					 */
/* 2014-12-27 Will Sowerbutts                                            */
/* 2014-12-29 Optimised for size/speed                                   */
/*-----------------------------------------------------------------------*/

#include <kernel.h>
#include <kdata.h>
#include <printf.h>
#include <timer.h>
#include <stdbool.h>
#include "config.h"
#include <z180.h>
#include <blkdev.h>

uint8_t rtc_shadow;			/* so we can stop the rtc messing us up */

#define RTC_LATCH	0x88

#define CSIO_CNTR_TE           (1<<4)   /* tx enable */
#define CSIO_CNTR_RE           (1<<5)   /* rx enable */
#define CSIO_CNTR_END_FLAG     (1<<7)   /* operation completed flag */

void sd_spi_fast(void)
{
    unsigned char c;

    c = in(CSIO_CNTR) & 0xf8; /* clear low three bits, gives fastest rate (clk/20) */
    out(CSIO_CNTR, c);
}

void sd_spi_slow(void)
{
    unsigned char c;

    c = in(CSIO_CNTR) & 0xf8; /* clear low three bits, gives fastest rate (clk/20) */
    c = c | 0x03;     /* set low two bits, clk/160 (can go down to clk/1280, see data sheet) */
    out(CSIO_CNTR, c);
}

static void rtc_config(uint8_t m, uint8_t v)
{
    irqflags_t irq = di();
    rtc_shadow &= ~m;
    rtc_shadow |= v;
    out(RTC_LATCH, rtc_shadow);
    irqrestore(irq);
}

void sd_spi_raise_cs(void)
{
    /* wait for idle */
    while(in(CSIO_CNTR) & (CSIO_CNTR_TE | CSIO_CNTR_RE));
    /* Raise CS */
    rtc_config(0x04, 0x00);
}

void sd_spi_lower_cs(void)
{
    /* wait for idle */
    while(in(CSIO_CNTR) & (CSIO_CNTR_TE | CSIO_CNTR_RE));
    /* Lower CS */
    rtc_config(0x04, 0x04);
}
