#include <kernel.h>
#include <devhd.h>
#include <devtty.h>
#include <tty.h>
#include <kdata.h>
#include "trs80.h"

static const char *model[] = {
	"TRS80 Model 1",
	"TRS80 Model 3",
	"LNW-80",
	"Video Genie",
};

void device_init(void)
{
	kprintf("Machine detected: %s\n", model[trs80_model]);
#ifdef CONFIG_RTC
	/* Time of day clock */
	inittod();
#endif
	hd_probe();
}

void map_init(void)
{
}

uint_fast8_t plt_param(char *p)
{
	return 0;
}
