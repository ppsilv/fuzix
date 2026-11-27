#include "socz80.def"
#include "../../cpu-z80u/kernel-z80.def"
#include "kernelu.def"

        ; exported symbols
        .export __uget
        .export __ugetc
        .export __ugetw

        .export __uput
        .export __uputc
        .export __uputw
        .export __uzero

	.export _int_disabled

	; FIXME: can we now get rid of the IRQ disables ?

	.code

__uput:
        push	ix
        ; stack has: ix, return address, source, dest, count. 
        ;                                ix+4    ix+6  ix+8
        ld	ix, 0   ; load ix with stack pointer
        add	ix, sp
        ; store interrupt state, disable interrupts
        ld	a, (_int_disabled)
        di
        push	af
        ; load DE with destination address (in userspace)
        ld	e, (ix + 6)
        ld	d, (ix + 7)
        call	ugetputsetup
        ; load HL with the source address
        ld	l, (ix + 4) ; src address
        ld	h, (ix + 5)
        ; load DE with the byte count
        ld	e, (ix + 8) ; byte count
        ld	d, (ix + 9)
        call	page17out
        jp	ugetputret

__uputc:
        push	ix
        ; stack has: ix, return address, char, dest
        ;                                ix+4  ix+6,7
        ld	ix, 0   ; load ix with stack pointer
        add	ix, sp
        ; store interrupt state, disable interrupts
        ld	a, (_int_disabled)
        di
        push	af
        ; load DE with destination address (in userspace)
        ld	e, (ix + 6)
        ld	d, (ix + 7)
        call	ugetputsetup
        ld	a, (ix + 4)
        out	(MMU_PAGE17), a
        jr	ugetputret

__uputw:
        push	ix
        ; stack has: ix, return address, word, dest
        ;                                ix+4  ix+6
        ld	ix, 0   ; load ix with stack pointer
        add	ix, sp
        ; store interrupt state, disable interrupts
        ld	a, (_int_disabled)
        di
        push	af
        ; load DE with destination address (in userspace)
        ld	e, (ix + 6)
        ld	d, (ix + 7)
        call	ugetputsetup
        ld	a, (ix + 4)
        out	(MMU_PAGE17), a
        ld	a, (ix + 5)
        out	 (MMU_PAGE17), a
        jr	ugetputret

__ugetc:
        ; store interrupt state, disable interrupts
        ld	a, (_int_disabled)
        di
        push	af
        ; load DE with source address (in userspace)
	ex	de,hl
        call	ugetputsetup
        in	a, (MMU_PAGE17)
        ld	l, a
        ld	h, 0
ugetfret:
        pop	af
	or	a
        ret	nz
        ei
        ret

__ugetw:
        ; store interrupt state, disable interrupts
        ld	a, (_int_disabled)
        di
        push	af
        ; load DE with source address (in userspace)
	ex	de,hl
        call	ugetputsetup
        in	 a, (MMU_PAGE17)
        ld	l, a
        in	a, (MMU_PAGE17)
        ld	h, a
	jr	ugetfret

__uget:
        push	ix
        ; stack has: ix, return address, source, dest, count. 
        ;                                ix+4    ix+6  ix+8
        ld	ix, 0   ; load ix with stack pointer
        add	ix, sp
        ; store interrupt state, disable interrupts
        ld	a, (_int_disabled)
        di
        push	af
        ; load DE with source address (in userspace)
        ld	e, (ix + 4)
        ld	d, (ix + 5)
        call ugetputsetup
        ; load HL with destination address
        ld	l, (ix + 6)
        ld	h, (ix + 7)
        ; load DE with the byte count
        ld	e, (ix + 8) ; byte count
        ld	d, (ix + 9)
        call	page17in
ugetputret: ; this is shared with the other routines, above and below
        pop	af
        pop	ix
	or	a
        ret	nz
        ei
        ret

ugetputsetup:
        ; compute 32-bit dest address based on process MMU page and userspace address in DE
        ld	hl, (_udata + U_DATA__U_PAGE) ; load 4K page address

        ; we shift HL 4 bits to the left (would need to handle overflow for future hardware with >16MB RAM)
        add	hl, hl
        add	hl, hl
        add	hl, hl
        add	hl, hl

        ld	a, d         ; high byte of userspace address
        add	a, l        ; add with L
        jr	nc, ugetputsetupnoadd
        inc	h        ; handle overflow into H
ugetputsetupnoadd:
        ld	l, a      ; update L

        ; now configure the MMU page17 pointer
        ld	a, MMU_SELECT_PAGE17
        out	(MMU_SELECT), a
        xor	a
        out	(MMU_PTR_VAL0), a
        ld	a, h
        out	(MMU_PTR_VAL1), a
        ld	a, l
        out	(MMU_PTR_VAL2), a
        ld	a, e        ; low byte of userspace address
        out	(MMU_PTR_VAL3), a
        ret

__uzero:
        push	ix
        ; stack has: ix, return address, dest, count. 
        ;                                ix+4  ix+6
        ld	ix, 0
        add	ix, sp
	push	bc
        ; store interrupt state, disable interrupts
        ld	a, (_int_disabled)
        di
        push	af
        ; load DE with dest address (in userspace)
        ld	e, (ix + 4)
        ld	d, (ix + 5)
        call	ugetputsetup
        ; load byte count
        ld	e, (ix + 6)
        ld	d, (ix + 7)
        ; write 0s to page17 for DE bytes
        ld	bc, #MMU_PAGE17 ; also loads B=0
        jr	checkzero ; just to be safe against DE=0
nextbyte:
        out	(c), b ; write zero
        dec	de
checkzero:
        ld	a, d
        or	e
        jr	nz, nextbyte
	pop	bc
        jr	ugetputret
