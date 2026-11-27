; 2013-12-18 William R Sowerbutts
; socz80 hardware specific code (no doubt there's lots more of it elsewhere!)

	; exported symbols
	.export init_early
	.export init_hardware
	.export page17in
	.export page17out
	.export interrupt_handler
	.export _program_vectors
	.export _tty_putc
	.export _tty_writeready
	.export _tty_outproc
	.export map_kernel
	.export map_proc
	.export map_proc_always
	.export map_kernel_di
	.export map_proc_di
	.export map_proc_always_di
	.export map_kernel_restore
	.export map_save_kernel
	.export map_restore
	.export plt_interrupt_all
	.export _need_resched
	.export _irqwork
	.export _int_disabled

	; exported debugging tools
	.export _plt_monitor
	.export _plt_reboot
	.export outchar

#include "socz80.def"
#include "kernelu.def"
#include "../../cpu-z80u/kernel-z80.def"

; -----------------------------------------------------------------------------
; COMMON MEMORY BANK (0xF000 upwards)
; -----------------------------------------------------------------------------
	.common

_need_resched:
	.byte	0
_int_disabled:
	.byte	1
trapmsg:
	.ascii	"Trapdoor: SP="
	.byte	0
trapmsg2:
	.ascii ", PC="
	.byte	0
tm_user_sp:
	.word	0

tm_stack:
	.byte 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
tm_stack_top:

; For now both hit monitor
_plt_reboot:
_plt_monitor:
	; stash SP
	ld	(tm_user_sp), sp
	; switch to temporary stack
	ld	sp, tm_stack_top
	call	outnewline
	ld	hl, trapmsg
	call	outstring
	ld	hl, (tm_user_sp)
	call	outhl
	ld	hl, #trapmsg2
	call	outstring
	ld	hl, (tm_user_sp)
	ld	e, (hl)
	inc	hl
	ld	d, (hl)
	call	outde
	call	outnewline
	; dump MMU
	call	mmu_state_dump
	; map ROM
	xor	a
	out	(MMU_SELECT), a
	ld	a, 0x20
	out	(MMU_FRAMEHI), a
	xor	a
	out	(MMU_FRAMELO), a
	; jump into to ROM, lovely ROM. come and give us a cuddle, ROM.
	jp	0x0000
	; it's never a dull day with ROM around!

plt_interrupt_all:
	ld	hl, _irqwork
	in	a,(TIMER_STATUS)
	bit	7, a
	jr	z, not_timer
	set	0, (hl)
	xor	a
	out	(TIMER_COMMAND),a
not_timer:
	in	a,(UART0_STATUS)
	ld	b, a
	and	0xC0
	ret	z
	ld	a, 0xfc
	and	b
	out	(UART0_STATUS),a
	and	0xC0
	or	(hl)
	ld	(hl),a
	ret

; FIXME: this in common is not ideal but not clear where it should go
; to allow queued stuff to be handled reliably
_irqwork:
	.word 0

; -----------------------------------------------------------------------------
; KERNEL MEMORY BANK (below 0xF000, only accessible when the kernel is mapped)
; -----------------------------------------------------------------------------
	.code

;
;	FIXME: the old code used the SRAM bank for bits but in fact if
;	anything we want to use it for part of the kernel
;
init_early:
	ret

init_hardware:
	; set system RAM size
	ld	hl, 8192
	ld	(_ramsize), hl
	; 6MB is reserved for the RAM disks, and 64K for the kernel, so ...
	ld	hl, 1984		; (8192-4096-2048-64)
	ld	(_procmem), hl

	; set up timer hardware to interrupt us at 100Hz
	ld	a, TIMCMD_SEL_DOWNRESET
	out	(TIMER_COMMAND), a

	; (1000000 / 50) - 1 = 0x00004e1f
	; (1000000 / 100) - 1 = 0x0000270f
	; (1000000 / 250) - 1 = 0x0000049f
	ld	a, 0x0F
	out	(TIMER_VAL0), a
	ld	a, 0x27
	out	(TIMER_VAL1), a
	xor	a
	out	(TIMER_VAL2), a
	out	(TIMER_VAL3), a

	; reset downcounter
	ld	a, TIMCMD_DOWNRESET
	out	(TIMER_COMMAND), a

	; program timer control register
	in	a, (TIMER_STATUS)
	set	6, a ; enable interrupt generation
	res	7, a ; clear any outstanding interrupt
	out	(TIMER_STATUS), a

	; program UART0 for interrupts on RX (not TX ... yet)
	in	a, (UART0_STATUS)
	and	0xF0 ; clear bottom four bits only
	or	0x08 ; enable RX   // TX & RX ints was 0xc
	out	(UART0_STATUS), a

	; program UART1 similarly
	in	a, (UART1_STATUS)
	and	0xF0 ; clear bottom four bits only
	or	0x0c ; enable TX & RX ints
	out	(UART1_STATUS), a

	; set up interrupt vectors for the kernel (also sets up common memory in page 0x000F which is unused)
	ld	hl, 0
	push	hl
	call	_program_vectors
	pop	hl

	im	1 ; set CPU interrupt mode
	ret


; tty_writeready(uint_fast8_t minor)
_tty_writeready:
	; stack has: return address, minor
	;	       0 1      2    
	; set HL to point to character on stack
	ld	hl, 2
	add	hl,sp
	ld	a, (hl) ; load tty device minor number
	cp	1
	jr	z, uart0wr
	cp	2
	jr	z, uart1wr
	call	_plt_monitor
	ret	; not a console we recognise
uart1wr:
	in	a, (UART1_STATUS)
	jr	testready
uart0wr:
	in	a, (UART0_STATUS)
	; fall through
testready:
	bit	6, a ; transmitter busy?
	jr	nz, notready ; 0=idle, 1=busy
	ld	l, 1
	ret
notready:
	ld	l, 0	; FIXME: sort IRQ return -1 (Don't spin, fast CPU, enormous FIFO
	ld	h, l
	ret


; tty_putc(uint_fast8_t minor, uint_fast8_t char)
_tty_putc:
	; stack has: return address, minor, character
	;	       0 1      2      4
	; set HL to point to minor on stack
	ld	hl, 2
	add	hl,sp
	ld	a, (hl)
	inc	hl ; advance HL to point to character
	inc	hl
	cp	1
	jr	z, uart0putc
	cp	2
	jr	z, uart1putc
	ret ; not a console we recognise
uart0putc:
tpc0loop:   ; wait for transmitter to be idle
	in	a, (UART0_STATUS)
	bit	6, a
	jr	nz, tpc0loop
	; output character
	ld	a, (hl)
	out	(UART0_DATA), a
	ret
uart1putc:
tpc1loop:   ; wait for transmitter to be idle
	in	a, (UART1_STATUS)
	bit	6, a
	jr	nz, tpc1loop
	; output character
	ld	a, (hl)
	out	(UART1_DATA), a
	ret

; write out DE bytes to MMU page17 register from (HL)
page17out:
	ld	bc, MMU_PAGE17 ; also loads B=0
	jr	next256write
dowrite:
	; register B contains number of bytes to write
	otir    ; writes B bytes (B=0 means 256)
	; setup for next write
next256write:
	ld	a, d
	or	a
	jr	z, writelastbytes
	; D>0 so we do another 256 bytes
	dec	d
	jr	dowrite
writelastbytes:
	; now D=0, just write E bytes
	ld	a, e
	or	a
	ret	z
	ld	b, e
	otir
	ret

; read in DE bytes to MMU page17 register to (HL)
page17in:
	ld	bc, MMU_PAGE17 ; also loads B=0
	; read in DE bytes from MMU page17 register (in C) to (HL); B contains 0
	jr	next256read
doread:
	; register B contains number of bytes to read
	inir    ; reads B bytes (B=0 means 256)
	; setup for next read
next256read:
	ld	a, d
	or	a
	jr	z, readlastbytes
	; D>0 so we do another 256 bytes
	dec	d
	jr	doread
readlastbytes:
	; now D=0, just read E bytes
	ld	a, e
	or	a
	ret	z
	ld	b, e
	inir
	ret

mmu_state_dump:
	push	bc
	push	hl
	ld	c, 0
	ld	b, 16
dumpnextframe:
	ld	hl, mmumsg
	call	outstring
	ld	a, c
	out	(MMU_SELECT), a
	call	outnibble
	ld	a, ':'
	call	outchar
	ld	a, #' '
	call	outchar
	in	a, (MMU_FRAMEHI)
	ld	h, a
	in	a, (MMU_FRAMELO)
	ld	l, a
	call	outhl
	call	outnewline
	inc	c
	djnz	dumpnextframe
	pop	hl
	pop	bc
	ret


;------------------------------------------------------------------------------
; COMMON MEMORY PROCEDURES FOLLOW

	.common

_program_vectors:
	; we are called, with interrupts disabled, by both newproc() and crt0
	di ; just to be sure
	pop	de ; temporarily store return address
	pop	hl ; function argument -- page table of this process
	push	hl ; put stack back as it was
	push	de

	call	map_proc

	; write zeroes across all vectors
	ld	hl, 0x0
	ld	de, 0x1
	ld	bc, 0x7f ; program first 0x80 bytes only
	ld	(hl), 0x00
	ldir

	; now install the interrupt vector at 0x0038
	ld	a, 0xC3 ; JP instruction
	ld	(0x38), a
	ld	hl, interrupt_handler
	ld	(0x39), hl

	ld	(0x00), a
	ld	hl, null_handler   ;   to Our Trap Handler
	ld	(0x01), hl

	ld	(0x66), a  ; Set vector for NMI
	ld	hl, nmi_handler
	ld	(0x67), hl

	jp	map_kernel

mmumsg:
	.ascii "MMU page "
	.byte 0


;
; Mapping routines. Not yet all fixed up for the new style memory management
;
; Note: we don't flip the common space here, it's handled on task switch and
; in some cases in the swap driver
;
; HL points to the page array for this task, or NULL for kernel
; Preserve all but a, hl

map_proc:
map_proc_di:
	ld	a, h
 	or	l
	jr	nz, map_loadhl
	ld	hl, os_bank
	jr	map_loadhl

;
; map the current process, preserves all registers
;
map_proc_always:
map_proc_always_di:
	push	hl
	ld	hl, _udata + U_DATA__U_PAGE
	call	map_loadhl
	pop	hl
	ret
;
; map the kernel. preserves all registers
;
map_kernel:
map_kernel_di:
map_kernel_restore:
	push	hl
	ld	hl, os_bank
	call	map_loadhl
	pop	hl
	ret
os_bank:
	.byte 0, 1, 2, 3	; first 64K

map_restore:
	push	hl
	ld	hl, saved_map
	call	map_loadhl
	pop	hl
	ret

map_save_kernel:
	; FIXME: Save the current mapping registers. Preserves all
	; registers
	push	hl
	ld	hl, (map_current)
	ld	(saved_map), hl
	ld	hl, (map_current + 2)
	ld	(saved_map + 2), hl
	ld	hl, os_bank
	call	map_loadhl
	pop	hl
	ret

map_loadhl:
	;
	;	Switch all but the top page frame according to the passed
	;	page set. We have to do some work as we've got a rather
	;	fancy MMU while Fuzix is expecting simple banks
	;
	;	FIXME: IRQ handling review ?
	;
	push	af
	push	bc
	push	de
	ld	de, map_current
	ldi
	ldi
	ldi
	ldi
	; We must map from the copy, the original may be unmapped as we
	; process it !
	ld	hl, map_current
	ld	bc, MMU_SELECT	; 	MMU select for port
	call	map4
	call	map4
	call	map4
	call	map3		;	top 4K is common memory
	pop	de
	pop	bc
	pop	af
	ret

;
;	Map the 4 pages indicated by the 16K page number at (hl)
;	into the banks starting at B. The caller must point C at
;	MMU_SELECT (where it will remain)
;
;	Returns hl pointing to the next page number, B indexing the next bank
;

map3:	push	hl
	ld	a, 3
	jr	map3or4

map4:	push	hl
	ld	a, 4
map3or4:
	; Load the frame pointer first to free up a register
	ld	e, (hl)		;	pageframe (in 16K terms)
	add	a, b
	ld	l, a		; 	save stop marker

	; Convert the frame pointer to something useful
	sla	e		;	into 8K
	rla
	sla	e		;	into 4K pages
	rla			;
	and	0x03		;	clean top bits
	ld	d, a
map4loop:
	out	(c), b		;	page to update
	ld	a, d
	out	(MMU_FRAMEHI), a
	ld	a, e
	out	(MMU_FRAMELO), a
	inc	b		;	next frame in the MMU
	inc e		;	next 4K page
				;	A 16K block will never span
				;	a higher power of 2, so d never
				;	needs to change
	ld	a, b
	cp	l
	jr	nz, map4loop
	pop	hl
	inc	hl
	ret

saved_map:
	.byte 0, 0, 0, 0
map_current:
	.byte 0, 0, 0, 0

; outchar: Wait for UART TX idle, then print the char in A
outchar:
	push	bc
	push	af
	ld	b, a
	; wait for transmitter to be idle
ocloop: 
	in	a, (UART0_STATUS)
	bit	6, a
	jr	nz, ocloop   ; loop while busy
	; now output the char to serial port
	ld	a, b
	out	(UART0_DATA), a
	pop	af
	pop	bc
	ret
