#ifndef __DEVTTY_DOT_H__
#define __DEVTTY_DOT_H__

extern void tty_poll(void);
extern uint8_t keybrk;
extern uint8_t keyrx;
extern uint8_t vbticks;

extern void vtputchar(uint8_t c);

#endif
