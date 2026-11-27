;
;	Banking logic for the Holmes VID80/VX-3
;
;	0x3F
;	6:		set to use alt bank 0000-BFFF
;	4:		ROM 1 = base 0 = Holmes
;	3:		set to map usual trs80 video
;	2:		clear to make video at F800-FFFF
;	1:		clear for keyboard at usual trs80 location
;	0:		clear to map ROM
;
;	TODO: verify FDC mapping for model 1 version
;

        ; exported symbols
        .export init_early
        .export init_hardware
	.export _plt_reboot
	.export map_kernel
	.export map_kernel_di
	.export map_kernel_restore
	.export map_buffers
	.export map_proc
	.export map_proc_di
	.export map_proc_always
	.export map_proc_always_di
	.export map_proc_noio
	.export map_for_swap
	.export map_save_kernel
	.export map_restore
	.export map_io
	.export _ioread
	.export _iowrite

#include "kernelu.def"
#include "../../cpu-z80u/kernel-z80.def"

	.common
;
;	Needs to be outside of the ROM range
;
_plt_reboot:
	di
	ld	sp,0
	xor	a
	out	(0x3F),a
	rst	0		; into HOLMES ROM


	.discard
;
;	Model 1 or Model 3 ?
;
init_early:
	ld	a,(0)		; identify machine (saved earlier)
	cp	0x30
	jr	nz, not_m3
	ld	a,1
	ld	(_trs80_model),a
	ld	a,0x64
	out	(0xE0),a	; Mask iobus, cassette
	xor	a
	out	(0xE4),a	; and NMI sources
not_m3:
	;	We need the tty type set before interrupts enable
	jp	_trstty_probe
;
;	These live above 0xC000 so they are not switched out
;
	.common

init_hardware:
	; write zeroes across all vectors
        ld	hl, 0
        ld	de, 1
        ld	bc, 0x007f ; program first 0x80 bytes only
        ld	(hl), 0x00
        ldir

        ; now install the interrupt vector at 0x0038
        ld	a, 0xC3 ; JP instruction
        ld	(0x0038), a
        ld	hl, interrupt_handler
        ld	(0x0039), hl

        ; Set vector for jump to NULL
        ld	(0x0000), a
        ld	hl, null_handler  ;   to Our Trap Handler
        ld	(0x0001), hl

        ld	(0x0066), a  ; Set vector for NMI
        ld	hl, nmi_handler
        ld	(0x0067), hl

	;	We have 112K
	;	- 16K base memory in unit + 32K expansion
	;	- 16K to map over the ROMs for CP/M
	;	- 48K bankable over 0000-BFFF
	ld	hl,112
	ld	(_ramsize),hl
	;	TODO set properly for final map
	ld	hl,48
	ld	(_procmem),hl
        im	1 ; set CPU interrupt mode

	jp	_vt_check_lower
;
;	Mapping for us is fairly simple but it's not blank because we do
;	some mapping.
;
map_buffers:
map_kernel:
map_kernel_di:
map_kernel_restore:
	push	af
	;	banked off, video off, rom off, i/o off
	ld	a,0x17
	ld	(map_state),a
	out	(0x3F),a
	pop	af
	ret
map_proc:
map_proc_di:
map_for_swap:
map_proc_always:
map_proc_always_di:
	push af
	;	banked on, video F800, rom off, i/o off
	ld	a, 0x53
	ld	(map_state),a	; (so we can do screen mapping)
	out	(0x3F),a
	pop	af
	ret
; Used for user-kernel copies only (see tricks.S)
map_proc_noio:
	push	af
	ld	a,0x57		; External memory, ROM unmapped, IO unmapped
	ld	(map_state),a
	out	(0x3F),a
	pop	af
	ret
map_save_kernel:
	push	af
	ld	a,(map_state)
	ld	(map_save_val),a
	ld	a,0x17		; Internal memory, ROM unmapped, IO unmapped
	ld	(map_state),a
	out	(0x3F),a
	pop	af
	ret
map_restore:
	push	af
	ld	a,(map_save_val)
	ld	(map_state),a
	out	(0x3F),a
	pop	af
	ret

map_io:
	push	af
	ld	a,0x11		; Internal memory, ROM unmapped, IO mapped
	ld	(map_state),a
	out	(0x3F),a
	pop	af
	ret

_iowrite:
	ld	hl, 2
	add	hl, sp
	ld	e, (hl)
	inc	hl
	ld	d, (hl)
	inc	hl
	ld	a, (hl)
	call	map_io
	ld	(de), a
	jp	map_kernel

_ioread:
	pop	de
	pop	hl
	push	hl
	push	de
	call	map_io
	ld	l, (hl)
	jp	map_kernel

	.commondata

map_state:
	.byte 0
map_save_val:
	.byte 0

