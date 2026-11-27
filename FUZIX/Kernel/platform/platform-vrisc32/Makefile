CSRCS = devices.c devtty.c main.c libc.c
ASRCS = crt0.S tricks.S riscv32.S

LCSRCS = riscv32relocate.c

COBJS = $(CSRCS:.c=$(BINEXT))
AOBJS = $(ASRCS:.S=$(BINEXT))
LOBJS = $(LCSRCS:.c=$(BINEXT))
OBJS = $(COBJS) $(AOBJS) $(LOBJS)

CROSS_CCOPTS += -I../../dev

JUNK = $(CSRCS:.c=.s) $(CSRCS:.c=.lst) $(LCSRCS:.c=.s)

all:	$(OBJS)

$(COBJS): %$(BINEXT): %.c
	$(CROSS_CC) $(CROSS_CCOPTS) $(CROSS_CC_SEG1) -c $< -o $@

$(LOBJS): %$(BINEXT): ../../lib/%.c
	$(CROSS_CC) $(CROSS_CCOPTS) -c $< -o $@

$(AOBJS): %$(BINEXT): %.S
	$(CROSS_AS) $(ASOPTS) $< -o $@

clean:
	rm -f $(OBJS) $(JUNK) core *~

image:
	$(CROSS_CC) -march=rv32ima_zicsr -mabi=ilp32 -nostdlib \
	-T fuzix.ld -Wl,-Map=../../fuzix.map \
	-o ../../fuzix.bin \
	crt0$(BINEXT) tricks$(BINEXT) riscv32$(BINEXT) \
	../../start$(BINEXT) ../../version$(BINEXT) \
	../../cpu-riscv32/lowlevel-riscv32$(BINEXT) \
	../../cpu-riscv32/usermem_std-riscv32$(BINEXT) \
	../../timer$(BINEXT) ../../kdata$(BINEXT) ../../devio$(BINEXT) \
	../../filesys$(BINEXT) ../../process$(BINEXT) ../../inode$(BINEXT) \
	../../syscall_fs$(BINEXT) ../../syscall_fs2$(BINEXT) \
	../../syscall_fs3$(BINEXT) ../../syscall_proc$(BINEXT) \
	../../syscall_other$(BINEXT) ../../syscall_exec$(BINEXT) \
	../../syscall_exec32$(BINEXT) \
	../../mm$(BINEXT) ../../malloc$(BINEXT) ../../flat$(BINEXT) ../../page$(BINEXT) \
	../../swap$(BINEXT) \
	../../tty$(BINEXT) ../../devsys$(BINEXT) ../../usermem$(BINEXT) \
	../../vt$(BINEXT) ../../blk512$(BINEXT) \
	main$(BINEXT) devices$(BINEXT) devtty$(BINEXT) libc$(BINEXT) \
	riscv32relocate$(BINEXT) \
	-lgcc
