#ifndef __ZRC_H__
#define __ZRC_H__

/* 0 = ZRC, 1 = 3vZ80. Set by crt0.S, used to pick the RAM size and the
   devices that are actually fitted. */
extern uint8_t machtype;
extern uint8_t plt_tick_present;

#endif
