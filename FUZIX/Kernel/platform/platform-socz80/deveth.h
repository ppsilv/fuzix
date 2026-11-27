#ifndef _SOCZ80_DEVETH_H
#define _SOCZ80_DEVETH_H

extern int eth_write(uint_fast8_t minor, uint_fast8_t rawflag, uint_fast8_t flag);
extern int eth_read(uint_fast8_t minor, uint_fast8_t rawflag, uint_fast8_t flag);
extern int eth_open(uint_fast8_t minor, uint16_t flag);
extern int eth_close(uint_fast8_t minor);
extern int eth_ioctl(uint_fast8_t minor, uarg_t arg, char *data);

extern void deveth_init(void);

extern void eth_poll(void);

#endif