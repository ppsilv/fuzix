; 2013-12-18 William R Sowerbutts
#if 0
        .module crt0

        ; Ordering of segments for the linker.
        ; WRS: Note we list all our segments here, even though
        ; we don't use them all, because their ordering is set
        ; when they are first seen.
        .area _CODE
        .area _CODE2
        .area _CONST
        .area _INITIALIZED
	.area _INTDATA
        .area _DATA
        .area _BSEG
        .area _BSS
        .area _HEAP
        ; note that areas below here may be overwritten by the heap at runtime, so
        ; put initialisation stuff in here
        .area _GSINIT
        .area _GSFINAL
	.area _BUFFERS
	.area _DISCARD
        .area _INITIALIZER
        .area _COMMONMEM
	.area _BOOT
	.area _SERIAL
#endif

	; For the boot vector
	.export init

#include "kernelu.def"
#include "../../cpu-z80u/kernel-z80.def"

	.abs
	.org	0x100
	; boot code (overlaps serial buffers to be)
	jp init

	.code
init:
        di
        ld sp, #kstack_top

        ; Configure memory map
        call init_early

	ld a,#0x81		; Every memory writeable, read kernel
	out (0x40),a		; MMU set

	; move the common memory where it belongs in all banks

	ld hl, #__bss
	ld de, #__common
	ld bc, #__common_size
	ldir
	; TODO: commondata ?

	ld a,#0x01		; Kernel mapping only
	out (0x40),a		; MMU set

	; and the discard to the kernel
	; TODO use lddr for big loads
	ld de, #__discard
	ld bc, #__discard_size
	ldir

	; then zero the data area
	ld hl, #__bss
	ld de, #__bss + 1
	ld bc, #__bss_size - 1
	ld (hl), #0
	ldir

        ; Hardware setup
        call init_hardware

        ; Call the C main routine
        call _fuzix_main
    
        ; main shouldn't return, but if it does...
        di
stop:   halt
        jr stop


	.buffers
;
; Buffers (we use asm to set this up as we need them in a special segment
; so we can recover the discard memory into the buffer pool
;
	.export _bufpool

_bufpool:
	.ds BUFSIZE * NBUFS
