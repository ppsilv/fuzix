#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "mouse.h"

static char mstr[6] = "\033[MXXX";
static char mbtrack;
static char mdrag;

int getch(void)
{
	static unsigned m, mr;
	static char mc;
	char c;

	if (m < mr)
		return mstr[m++];

	/* Done any queued bits */
	if (mr) {
		m = 0;
		mr = 0;
		return mc;
	}
	do {
		if (read(0, &c, 1) < 1)
			return 0;
		if (m >= 3 && m < 6) {
			mstr[m++] = c;
			if (m == 6) {
				/* Codes 3 and 4 are wheel moves */
				mbtrack &= 0xE7;
				if ((mstr[3] & 96) == 64) {
					mdrag = 1;
					/* Drag */
				} else {
					mdrag = 0;
					if ((mstr[3] & 0x43) == 3)
						mbtrack = 0;
					else {
						c = mstr[3] & 3;
						if (mstr[3] & 64)
							c += 3;
						mbtrack |= (1 << c);
					}
				}
				/* Mouse */
				m = 0;
				return 0xFF;	/* Mouse event */
			}
			continue;
		}
		if (c == mstr[m]) {
			m++;
			continue;
		}
		break;
	} while (m < 6);

	if (m) {
		/* Sequence partial match */
		mr = m;
		mc = c;
		m = 1;
		return mstr[0];
	}
	/* No match */
	mr = 0;
	return c;
}

unsigned mouse_x(void)
{
	return mstr[4] - 33;
}

unsigned mouse_y(void)
{
	return mstr[5] - 33;
}

unsigned mouse_buttons(void)
{
	return mbtrack;
}

unsigned mouse_drag(void)
{
	return mdrag;
}
