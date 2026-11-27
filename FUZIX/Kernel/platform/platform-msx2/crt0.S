#if 0
	        ; Ordering of segments for the linker.
	        ; WRS: Note we list all our segments here, even though
	        ; we don't use them all, because their ordering is set
	        ; when they are first seen.	
	        .area _CODE
		.area _CODE1
	        .area _CODE2
		.area _VIDEO
	        .area _CONST
	        .area _INITIALIZED
	        .area _DATA
	        .area _BSEG
	        .area _BSS
	        .area _HEAP
	        ; note that areas below here may be overwritten by the heap at runtime, so
	        ; put initialisation stuff in here
	        .area _INITIALIZER
	        .area _GSINIT
	        .area _GSFINAL
	        .area _COMMONMEM
		.area _FONT
		.area _DISCARD
#endif
	        ; startup code 0x0 : runs from 0x0100
		.code

#include "msx2.def"

;
; Execution begins with us correctly mapped and at 0x0x100. However the
; 4000-7FFF bank may not be mapped to the mapper on entry.
;
; We assume here that the kernel packs below 48K for now we've got a few
; KBytes free but revisit as needed
;
; On entry the bootstrap stack holds the following we load into registers
;
;		IX	Number of 16K banks in the mapper
;		DE	D = RAM bank E = ROM bank
;		BC	MSX system info bits
;		HL	VDP Port Info
;		AF	Machine Type
;
;
start:
		di
		ld	a, 0x23
		out	(OPENMSX_DEBUG1), a
		ld	a, '@'
		out	(OPENMSX_DEBUG2), a
		;
		; unstash info bits and memory size
		;
		pop	af
		pop	hl
		pop	bc
		pop	de
		pop	ix

		ld	sp, kstack_top
		;
		; set ram in slot_page1
		;
		ex	af,af'
		ld	a,d
		exx
		ld	hl, PAGE1_BASE
		call	enaslt

		; move the common memory where it belongs
		ld	hl, __bss
		ld	de, __common
		ld	bc, __common_size
		ldir

		; move font where it belongs
		; FIXME: font isn't packed separately TODO

		; FIXME: font6x8 is shifted the wrong way for msx vdp
		;        so correct it here for now
		;	commondata ?
		ld	de, s__FONT
		ld	bc, l__FONT
cpfont:
		sla	(hl)
		sla	(hl)
		ldi
		ld	a,b
		or	c
		jr	nz, cpfont

		; move the discardable memory where it belongs
		ld	de, __discard
		ld	bc, __discard_size
		ldir

		exx
		ex	af,af'
		ld	(_infobits),bc
		ld	(_vdpport),hl
		ld	(_machine_type),a
		; restore slot data
		ld	a,d
		ld	(_slotram),a
		ld	a,e
		ld	(_slotrom),a

		; then zero the data area
		ld	hl, __bss
		ld	de, __bss + 1
		ld	bc, __bss_size - 1
		ld	(hl), 0
		ldir

		; finally update memory size
		;
		push	ix
		pop	hl
		ld	(_msxmaps), hl
		add	hl, hl			; x 16 for Kb
		add	hl, hl
		add	hl, hl
		add	hl, hl

		; set system RAM size in KB
		ld	(_ramsize), hl
		ld	de, 0xFFD0
		add	hl, de			; subtract 48K for the kernel
		ld	(_procmem), hl

		call	init_early
		call	init_hardware
		call	_fuzix_main
		di
stop:		halt
		jr stop

