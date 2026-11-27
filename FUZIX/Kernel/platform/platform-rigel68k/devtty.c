#include <kernel.h>
#include <kdata.h>
#include <printf.h>
#include <stdbool.h>
#include <devtty.h>
#include <tty.h>

/* Buffers e Definições de registradores UART SCN68681 */
static unsigned char tbuf1[TTYSIZ];
static unsigned char tbuf2[TTYSIZ];

#define UART_MRA	0x01
#define UART_SRA	0x03
#define UART_CSRA	0x03
#define UART_CRA	0x05
#define UART_RHRA	0x07
#define UART_THRA	0x07
#define UART_ACR	0x09
#define UART_MRB	0x11
#define UART_SRB	0x13
#define UART_CSRB	0x13
#define UART_CRB	0x15
#define UART_RHRB	0x17
#define UART_THRB	0x17

struct s_queue ttyinq[NUM_DEV_TTY + 1] = {	/* ttyinq[0] is never used */
	{NULL, NULL, NULL, 0, 0, 0},
	{tbuf1, tbuf1, tbuf1, TTYSIZ, 0, TTYSIZ / 2},
	{tbuf2, tbuf2, tbuf2, TTYSIZ, 0, TTYSIZ / 2},
};

static uint8_t sleeping;
static volatile uint8_t *uart_base = (volatile uint8_t *)0x00FF9000;

#define GETB(x)		(uart_base[(x)])
#define PUTB(x,y)	uart_base[(x)] = (y)

/* Funções de saída do console e controle TTY */
void kputchar(uint8_t c)
{
	if (c == '\n') {
		while(!(GETB(UART_SRA) & 4));
		PUTB(UART_THRA, '\r');
	}
	while(!(GETB(UART_SRA) & 4));
	PUTB(UART_THRA, c);
}

ttyready_t tty_writeready(uint8_t minor)
{
	uint8_t c = GETB(0x10 * (minor - 1) + UART_SRA);
	return (c & 4) ? TTY_READY_NOW : TTY_READY_SOON;
}

void tty_putc(uint8_t minor, unsigned char c)
{
	PUTB(0x10 * (minor - 1) + UART_THRA, c);
}

/* Configuração de Baud Rate e Paridade */
static const uint8_t baudsrc[] = {
	0x07, 0x01, 0x03, 0x03, 0x03, 0x02, 0x03, 0x03,
	0x03, 0x03, 0x07, 0x07, 0x06, 0x05, 0x04, 0x04,
};

static const uint8_t baudset[3][16] = {
	{0xDD, 0x00, 0x00, 0x11, 0x22, 0x22, 0x44, 0x55, 0x66, 0x88, 0x99, 0xBB, 0xBB, 0xCC, 0xCC, 0xCC},
	{0xDD, 0x00, 0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x88, 0x99, 0xBB, 0xCC, 0xCC, 0xCC, 0xCC},
	{0xDD, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xBB, 0x33, 0xCC, 0x55, 0x66}
};

void tty_setup(uint8_t minor, uint8_t flags)
{
	struct termios *t = &ttydata[minor].termios;
	uint8_t baud = t->c_cflag & CBAUD;
	uint8_t base = (minor - 1) * 0x10;
	uint8_t table = baudsrc[baud];

	if (table != 4) {
		PUTB(UART_ACR, (table & 2) ? 0xF0 : 0x70);
	}
	PUTB(base + UART_CSRA, baudset[table & 3][baud]);
	t->c_cflag &= ~CBAUD;
	t->c_cflag |= baud;
}

int tty_carrier(uint8_t minor) { return 1; }
void tty_sleeping(uint8_t minor) { sleeping |= 1 << minor; }
void tty_data_consumed(uint8_t minor) {}

/* Polling das portas A e B e rotina de interrupção */
static void tty_poll(void)
{
	uint8_t sra = GETB(UART_SRA);
	uint8_t srb = GETB(UART_SRB);

	while (sra & 0x01) {
		tty_inproc(1, GETB(UART_RHRA));
		sra = GETB(UART_SRA);
	}
	if ((sra & 0x04) && (sleeping & 2)) {
		sleeping &= ~2;
		tty_outproc(1);
	}

	while (srb & 0x01) {
		tty_inproc(2, GETB(UART_RHRB));
		srb = GETB(UART_SRB);
	}
	if ((srb & 0x04) && (sleeping & 4)) {
		sleeping &= ~4;
		tty_outproc(2);
	}
}

tcflag_t termios_mask[NUM_DEV_TTY + 1] = {
	0,
	_CSYS|CBAUD|PARENB|PARODD|CSTOPB|CSIZE|CRTSCTS,
	_CSYS|CBAUD|PARENB|PARODD|CSTOPB|CSIZE|CRTSCTS,
};


void plt_interrupt(void)
{
	tty_poll();
	timer_interrupt();
}
