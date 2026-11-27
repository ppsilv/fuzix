#include <kernel.h>
#include <version.h>
#include <kdata.h>
#include <devlpr.h>

#define LPSTAT	0x90
#define LPDATA	0x91

int lpr_open(uint_fast8_t minor, uint16_t flag)
{
	return 0;
}

int lpr_close(uint_fast8_t minor)
{
	return 0;
}

static uint8_t iopoll(void)
{
	/* Ought to be a core helper for this lot ? */
	if (need_reschedule())
		_sched_yield();
	if (chksigs()) {
		if (!udata.u_done) {
			udata.u_error = EINTR;
			udata.u_done = (usize_t)-1;
                }
                return 1;
	}
	return 0;
}

int lpr_write(uint_fast8_t minor, uint_fast8_t rawflag, uint_fast8_t flag)
{
	char *p = udata.u_base;
	uint8_t c;

	while (udata.u_done < udata.u_count) {
		/* Try and balance polling and sleeping */
		while (in(LPSTAT) & 2) {
			if (iopoll())
				return udata.u_done;
		}
		/* Data */
		out(LPDATA, ugetc(p++));
		/* Strobe */
		c = in(LPSTAT);
		out(LPSTAT, c | 1);
		out(LPSTAT, c);
		udata.u_done++;
	}
	return udata.u_done;
}
