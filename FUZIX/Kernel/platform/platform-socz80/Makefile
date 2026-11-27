
CSRCS = devlpr.c devtty.c devrd.c devsdspi.c ethernet.c
CSRCS += devices.c main.c

ASRCS = crt0.S devrd_hw.S socz80.S
ASRCS += tricks.S usermem.S commonmem.S

DSRCS = ../../dev/devsd.c ../../dev/mbr.c ../../dev/blkdev.c ../../dev/devsd_discard.c
DOBJS = $(patsubst ../../dev/%.c,%.o, $(DSRCS))

COBJS = $(CSRCS:.c=.o)
AOBJS = $(ASRCS:.S=.o)
OBJS  = $(COBJS) $(AOBJS) $(DOBJS)

CROSS_CCOPTS += -I../../dev/

all:	$(OBJS)

$(AOBJS): %.o: %.S
	$(CROSS_AS) $(ASOPTS) $< -o $@

$(COBJS): %.o: %.c
	$(CROSS_CC) $(CROSS_CCOPTS) -c $< -o $@

$(DOBJS): %.o: ../../dev/%.c
	$(CROSS_CC) $(CROSS_CCOPTS) -c $< -o $@

clean:
	rm -f *.o core *~ 

image:
	../../cpm-loader/makecpmloader ../../cpm-loader/cpmload.bin ../../fuzix.bin 0x88 fuzix.com
