;
;	MSX2 hardware support
;

	; exported symbols
	.export init_early
	.export init_hardware
	.export interrupt_handler
	.export plt_interrupt_all
	.export _program_vectors
	.export map_kernel
	.export map_kernel_restore
	.export map_proc
	.export _map_kernel
	.export map_proc_always
	.export map_kernel_di
	.export map_proc_di
	.export map_proc_always_di
	.export map_save_kernel
	.export map_restore
	.export enaslt
	.export _mapslot_bank1
	.export _mapslot_bank2
	.export _need_resched
	.export _bufpool
	.export _int_disabled
	.export _udata
	.export _plt_idle
	; video driver
	.export _vtinit

	; exported debugging tools
	.export _plt_monitor
	.export outchar

	.export _tty_inproc
	.export unix_syscall_entry
	.export _plt_reboot
	.export nmi_handler
	.export null_handler

	 ; debug symbols
	.export outcharhex
	.export outhl, outde, outbc
	.export outnewline
	.export outstring
	.export outstringhex

	; machine bits
	.export _slotrom
	.export _slotram
	.export _vdpport
	.export _infobits
	.export _machine_type

	; IDE driver
	.export _ide_slot
	.export _ide_error
	.export _ide_base
	.export _ide_addr
	.export _ide_lba
	.export _ide_is_read

	;
	; vdp - we must initialize this bit early for the vt
	;
	.export _vdpinit

#include "kernelu.def"
#include "../../cpu-z80u/kernel-z80.def"

	.buffers

_bufpool:
	.ds	BUFSIZE * NBUFS
; -----------------------------------------------------------------------------
; COMMON MEMORY BANK (0xF000 upwards)
; -----------------------------------------------------------------------------
	.common

; Ideally return to any debugger/monitor
_plt_monitor:
	di
	halt

_plt_reboot:
	di
	halt

_need_resched:
	.byte	0
_int_disabled:
	.byte	1

; -----------------------------------------------------------------------------
; KERNEL MEMORY BANK (below 0xF000, only accessible when the kernel is mapped)
; -----------------------------------------------------------------------------
	.code

_plt_idle:
	halt
init_early:
	ret

init_hardware:
	; set up interrupt vectors for the kernel mapped low page and
	; data area
	ld	hl, 0
	push	hl
	call	_program_vectors
	pop	hl

	ld	a, 'Z'
	out	(0x2F), a

	call	_vdpinit

	ld	a, 'I'
	out	(0x2F), a

	im	1 		; set CPU interrupt mode
	call	_vtinit		; init the console video

	ld a, 'X'
	out	(0x2F), a
	ret


;------------------------------------------------------------------------------
; COMMON MEMORY PROCEDURES FOLLOW

	.common

plt_interrupt_all:
	ld bc,(_vdpport)
	in a, (c)
	ret

_program_vectors:
	; we are called, with interrupts disabled, by both newproc() and crt0
	; will exit with interrupts off
	di ; just to be sure
	pop	de ; temporarily store return address
	pop	hl ; function argument -- base page number
	push	hl ; put stack back as it was
	push	de

	; At this point the common block has already been copied
	call	map_proc

	; write zeroes across all vectors
	; on MSX this is probably the wrong thing to do!!! FIXME
	ld	hl, 0
	ld	de, 1
	ld	bc, 0x007f ; program first 0x80 bytes only
	ld	(hl), 0x00
	ldir

	; now install the interrupt vector at 0x0038
	ld a, #0xC3 ; JP instruction
	ld (0x0038), a
	ld hl, #interrupt_handler
	ld (0x0039), hl

	ld	(0x0000), a
	ld	hl, null_handler   ;   to Our Trap Handler
	ld	(0x0001), hl

	ld	(0x0066), a  ; Set vector for NMI
	ld	hl, nmi_handler
	ld	(0x0067), hl

	jr	map_kernel

;
;	All registers preserved
;
map_proc_always:
map_proc_always_di:
	push	hl
	ld	hl, _udata + U_DATA__U_PAGE
	call	map_proc_2
	pop	hl
	ret
;
;	HL is the page table to use, A is eaten, HL is eaten
;
map_proc:
map_proc_di:
	ld	a, h
	or	l
	jr	nz, map_proc_2
;
;	Map in the kernel below the current common, go via the helper
;	so our cached copy is correct.
;
_map_kernel:
map_kernel_restore:
map_kernel_di:
map_kernel:
	push	hl
	ld	hl, map_kernel_data
	call	map_proc_2
	pop	hl
	ret

map_proc_2:
	push	de
	push	bc
	push	af
	ld	de, map_table	; Write only so cache in RAM
	ld	(de), a
	ld	bc, #4
	ldir
	dec	hl
	dec	hl
	dec	hl
	dec	hl
	ld	c, #0xFC
	ld	b, #4
	outi
	inc	c
	outi
	inc	c
	outi
	pop	af
	pop	bc
	pop	de
	ret
;
;	Restore a saved mapping. We are guaranteed that we won't switch
;	common copy between save and restore. Preserve all registers
;
map_restore:
	push	hl
	ld	hl,map_savearea
	call	map_proc_2	; Put the mapper back right
	pop	hl
	ret
;
;	Save the current mapping.
;
map_save_kernel:
	push	hl
	ld	hl, (map_table)
	ld	(map_savearea), hl
	ld	hl, (map_table + 2)
	ld	(map_savearea + 2), hl
	ld	hl, map_kernel_data
	call	map_proc_2
	pop	hl
	ret

	.code

;
;	Slot mapping functions.
;
;   necessary to access memory mapped io ports used by certain devices
;   (e.g ide, sd devices)
;
;   These need to go in bank0; cannot be in the common area because
;   they do switch bank3 to access the subslot register. And neither
;   can be in bank1 or 2 because those are the ones usually used to
;   map the io ports.
;

_mapslot_bank1:
	ld	hl, 0x4000
	jr	enaslt
_mapslot_bank2:
	ld hl, 0x8000
enaslt:
	call	setprm		; calculate bit pattern and mask code
	jp	m, mapsec	; if expanded set secondary first
	in	a,(0xa8)
	and	c
	or	b
	out	(0xa8),a	; set primary slot
	ret
mapsec:
	push	hl
	; here need to store the slot that is being set....
	call	setexp         ; set secondary slot
	pop	hl
	jr	enaslt

	; calculate bit pattern and mask
setprm:
	di
	push	af
	ld	a,h
	rlca
	rlca
	and	3
	ld	e,a		; bank number
	ld	a,0xC0
setprm1:
	rlca
	rlca
	dec	e
	jp	p, setprm1
	ld	e,a		; mask pattern
	cpl
	ld	c,a		; inverted mask pattern
	pop	af
	push	af
	and	3		; extract xxxxxxPP
	inc	a
	ld	b,a
	ld	a,0xAB
setprm2:
	add	a,0x55
	djnz	setprm2
	ld	d,a		; primary slot bit pattern
	and	e
	ld	b,a
	pop	af
	and	a		; if expanded slot set sign flag
	ret

; set secondary slot
setexp:
	push	af
	ld	a,d
	and	0xC0		; get slot number for bank 3
	ld	c,a
	pop	af
	push	af
	ld	d,a
	in	a, (0xa8)
	ld	b,a
	and	0x3F
	or	c
	out	(0xa8),a	; set bank 3 to target slot
	ld	a,d
	rrca
	rrca
	and	3
	ld	d,a
	ld	a, 0xAB		; secondary slot to bit pattern
setexp1:
	add	a, 0x55
	dec	d
	jp	p,setexp1
	and	e
	ld	d,a
	ld	a,e
	cpl
	ld	h,a
	ld	a,(0xffff)	; read and update secondary slot register
	cpl
	ld	l,a
	and	h		; strip off old bits
	or	d		; add new bits
	ld	(0xffff),a
	ld	a,b
	out	(0xa8),a        ; restore status
	pop	af
	and	3
	ret

	.common		; commondata ?

map_table:
	.byte	0,0,0,0
map_savearea:
	.byte	0,0,0,0
map_kernel_data:
	.byte	3,2,1,4
_slotrom:
	.byte	0
_slotram:
	.byte	0
_ide_slot:
	.byte	0
_ide_error:
	.word	0
_ide_base:
	.word	0
_ide_addr:
	.word	0
_ide_lba:
	.word	0
	.word	0
_ide_is_read:
	.byte	0
_vdpport:
	.word	0
_infobits:
	.word	0
_machine_type:
	.byte	0

; emulator debug port for now
outchar:
	push	af
	out	(0x2F), a
	pop	af
	ret
