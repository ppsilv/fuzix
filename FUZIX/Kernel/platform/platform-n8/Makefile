ASRCS = crt0.S z180.S commonmem.S n8.S ds1302-n8.S monitor.S vdp.S
ASRCS += keyboard.S mouse.S
CSRCS += devices.c main.c devtty.c devsdspi.c devinput.c
DISCARD_CSRCS = discard.c
DISCARD_DSRCS = ../../dev/ds1302_discard.c ../../dev/tinydisk_discard.c
DISCARD_DSRCS += ../../dev/tinysd_discard.c ../../dev/tinyide_discard.c
DSRCS = ../../dev/tinydisk.c ../../dev/devfd.c
DSRCS += ../../dev/tinysd.c ../../dev/tinyide.c ../../dev/ds1302.c
DSRCS += ../../dev/ps2kbd.c ../../dev/ps2mouse.c
DASRCS = ../../dev/devfd_hw.S ../../dev/tinyide_ppide_rbc.S
DASRCS += ../../dev/devsd_z180_csio.S
AOBJS = $(ASRCS:.S=.o)
COBJS = $(CSRCS:.c=.o)
DISCARD_COBJS = $(DISCARD_CSRCS:.c=.o)
DISCARD_DOBJS = $(patsubst ../../dev/%.c,%.o, $(DISCARD_DSRCS))
DOBJS = $(patsubst ../../dev/%.c,%.o, $(DSRCS))
DAOBJS = $(patsubst ../../dev/%.S,%.o, $(DASRCS))

OBJS  = $(AOBJS) $(COBJS) $(DOBJS) $(DISCARD_DOBJS) $(DISCARD_COBJS) $(DAOBJS)

CROSS_CCOPTS += -I../../dev/

all:	$(OBJS)

keyboard.S: keyboard.hdr bitbanggen ../../dev/ps2bitbang-z80.tmpl
	sh ./bitbanggen

mouse.S: mouse.hdr bitbanggen ../../dev/ps2bitbang-z80.tmpl
	sh ./bitbanggen

$(AOBJS): %.o: %.S
	$(CROSS_AS) $(ASOPTS) $< -o $@

$(COBJS): %.o: %.c
	$(CROSS_CC) $(CROSS_CCOPTS) -c $< -o $@

$(DOBJS): %.o: ../../dev/%.c
	$(CROSS_CC) $(CROSS_CCOPTS) -c $< -o $@

$(DAOBJS): %.o: ../../dev/%.S
	$(CROSS_AS) $(ASOPTS) $@ $< -o $@

$(DISCARD_COBJS): %.o: %.c
	$(CROSS_CC) $(CROSS_CCOPTS) $(CROSS_CC_SEGDISC) -c $< -o $@

$(DISCARD_DOBJS): %.o: ../../dev/%.c
	$(CROSS_CC) $(CROSS_CCOPTS) $(CROSS_CC_SEGDISC) -c $< -o $@

clean:
	rm -f *.o *.tmp *.bin core *~
	rm -f fuzix.romwbw fuzix fuzix.tmpmap
	rm -f vdp.font vdpfont keyboard.S mouse.S

z180.o: z180.S kernelu.def ../../cpu-z180/z180.S

#
#	Compile up the boot block
#
image: bootblock vdp.font
	$(CROSS_LD) -b -C 0x0100 -S 0xF400 -f CLDBbXSs -o ../../fuzix.bin \
	crt0.o commonmem.o z180.o n8.o ds1302-n8.o monitor.o vdp.o \
	keyboard.o mouse.o devices.o main.o discard.o devtty.o devsdspi.o \
	devinput.o ds1302.o ds1302_discard.o tinydisk.o tinydisk_discard.o \
	tinyide.o tinyide_discard.o tinysd.o tinysd_discard.o \
	ps2kbd.o ps2mouse.o devfd_hw.o tinyide_ppide_rbc.o \
	devfd.o devsd_z180_csio.o \
	../../libfuzix.a ../../libfuzix.a /opt/fcc/lib/z80/libz80.a -m fuzix.tmpmap
	perl -lpe '$$_=hex' fuzix.tmpmap | paste -d" " - fuzix.tmpmap  |  sort -n |  cut -d" " -f 2- >../../fuzix.map
	../../tools/pack85 ../../fuzix.bin fuzix.bin <../../fuzix.map
	dd if=boot-romwbw.bin of=fuzix.romwbw bs=1024 count=1 conv=sync
	cat vdp.font >>fuzix.romwbw
	dd if=fuzix.bin >>fuzix.romwbw

bootblock:
	fcc -mz180 -c boot-romwbw.S
	# This makes us a binary from physical 0
	ldz80 -b  boot-romwbw.o -o boot-romwbw.tmp
	# Chop off the leading 61440 bytes we don't want
	dd if=boot-romwbw.tmp of=boot-romwbw.bin bs=512 count=2 skip=120

IMAGES = $(FUZIX_ROOT)/Images/$(TARGET)

vdpfont: vdpfont.c

vdp.font: vdpfont
	./vdpfont > vdp.font

diskimage: image
	# Make a blank disk image with partition
	dd if=$(FUZIX_ROOT)/Standalone/filesystem-src/parttab.40M of=$(IMAGES)/disk.img bs=40017920 conv=sync
	# Add the file system
	dd if=$(IMAGES)/filesys.img of=$(IMAGES)/disk.img bs=512 seek=2048 conv=notrunc
	# Add the kernel
	dd if=fuzix.romwbw of=$(IMAGES)/disk.img bs=512 seek=2 conv=notrunc
	# Make an emulator image of it
	cat $(FUZIX_ROOT)/Standalone/filesystem-src/idehdr.40M $(IMAGES)/disk.img > $(IMAGES)/emu-ide.img
