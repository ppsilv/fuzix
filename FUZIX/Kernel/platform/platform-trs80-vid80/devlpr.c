#include <kernel.h>
#include <version.h>
#include <kdata.h>
#include <devlpr.h>
#include <trs80.h>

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
			udata.u_done = (usize_t) - 1;
		}
		return 1;
	}
	return 0;
}

int lpr_write(uint_fast8_t minor, uint_fast8_t rawflag, uint_fast8_t flag)
{
	char *p = udata.u_base;
	minor;
	rawflag;
	flag;			// shut up compiler

	while (udata.u_done < udata.u_count) {
		while (in(0xF8) & 0x80) {
			if (iopoll())
				return udata.u_done;
		}
		out(0xF8, ugetc(p++));
		udata.u_done++;
	}
	return udata.u_done;
}
