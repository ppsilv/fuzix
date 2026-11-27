;
;	We have a custom implementation of usermem. We really need
;	to optimize ldir_to/from_user.
;
        .module usermem

	.include "kernel.def"
        .include "../../cpu-z80/kernel-z80.def"

        ; exported symbols
        .export __uget
        .export __ugetc
        .export __ugetw

        .export __uput
        .export __uputc
        .export __uputw
        .export __uzero

	.export ldir_from_user
	.export	ldir_to_user

	.common

uputget:
	ld	ix,8
	add	ix,sp
        ld	c, (ix + 4) ; byte count
        ld	b, (ix + 5)
	ld	a, b
	or	c
	ret	z		; no work
        ; load HL with the source address
        ld	l, (ix + 0) ; src address
        ld	h, (ix + 1)
        ; load DE with destination address
        ld	e, (ix + 2)
        ld	d, (ix + 3)
	push	de
	pop	ix
	ret

__uget:
	push	bc
	push	ix
	call	uputget
	call	uputget
	jr	z, uget_out
	call	ldir_from_user
uget_out:
	pop	ix
	pop	bc
	ld	hl, 0
	ret

__uput:
	push	bc
	push	ix
	call	uputget
	jr	z, uget_out
	call	ldir_to_user
	jr	uget_out

;
;	The kernel IRQ code will restore the bank if it interrupts this
;	logic
;
__uzero:
	push	bc
	ld	hl, 7
	add	hl, sp
	
	ld	b, (hl)
	dec	hl
	ld	c, (hl)
	dec	hl
	ld	a, (hl)
	dec	hl
	ld	l, (hl)
	ld	h, a

	ld	a, b
	or	c
	jr	z, uout2
	ld	a, (_udata + U_DATA__U_PAGE)
	out	(0x40), a		; user bank
	ld	(hl), 0
	dec	bc
	ld	a, b
	or	c
	jr	z, uout
	ld	e, l
	ld	d, h
	inc	de
	ldir
uout:
	ld	a, 1
	out	(0x40), a
uout2:
	pop	bc
	ret

__ugetc:
	ld	a,(_udata + U_DATA__U_PAGE)
	out	(0x40), a
	ld	l, (hl)
	ld	h, 0
	jr	mout	

__ugetw:
	ld	a, (_udata + U_DATA__U_PAGE)
	out	(0x40), a
	ld	a, (hl)
	inc	hl
	ld	h, (hl)
	ld	l,a
	jr	mout
	
__uputc:
	ld	hl,2
	add	hl,sp
	ld	e, (hl)
	inc	hl
	inc	hl
	ld	a, (hl)
	inc	hl
	ld	h, (hl)
	ld	l,a
	ld	a, (_udata + U_DATA__U_PAGE)
	out	(0x40), a
	ld	(hl), e
zout:
	ld	hl, 0
mout:
	lda	a, 1
	out	(0x40), a
	ret

__uputw:
	ld	hl,2
	add	hl,sp
	ld	e, (hl)
	inc	hl
	ld	d, (hl)
	inc	hl
	ld	a, (hl)
	inc	hl
	ld	h, (hl)
	ld	l,a
	ld	a, (_udata + U_DATA__U_PAGE)
	out	(0x40), a
	ld	(hl), e
	inc	hl
	ld	(hl), d
zout:
	ld	hl, 0
mout:
	lda	a, 1
	out	(0x40), a
	ret
