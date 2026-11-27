;
;	TRS80 bootblock (256 bytes)
;
;	The model 3 bootblock is loaded at 0x4300 not 0x4200 as the model 1
;	does. It's also double density and sector counts start at 1.
;
;	As we are going to blow away the existing setup and it's damned
;	inconvenient have different load OS addresses by model we relocate
;	ourselves down to 0x4200 and run from there
;
;
;	We load from 0x4300-0xFFFF into common and bank 0, then switch
;	to loading from 0x8000-0xFFFF in bank1. That takes 320 sectors
;	at 10 sectors per track so 32 tracks of those available (which may
;	only be 35). Track 0 holds the boot block.
;
;	We could optimize this once we have the layout better planned so we
;	load less empty space. On the other hand we've only got 256 bytes
;	of space to play in.
;
	.abs
	.org	0
;
;	The 1791 is I/O mapped but has halt logic to meeting timings.
;
FDCREG	.equ	0xF0
FDCTRK	.equ	0xF1
FDCSEC	.equ	0xF2
FDCDATA	.equ	0xF3

FDCSEL	.equ	0xF4			; and watch errata

start:
	ld	a, (4)			; Grab ROM info early
	ld	(0x4300),a		; Write over our first op
	call	0x04C3
	ld	a, 0x11			; ROM out, I/O in video F800
	out	(0x3F), a
	ld	hl,0x4300		; Migrate
	ld	de,0x0000
	ld	bc,0x0100		; Also put the model info into
	ldir				; address 0
	jp	go

go:
	ld	sp, go
	ld	de, 0xF800
	call	prints
	.ascii	'TRS80Load 0.5VID80'
	.byte	0

	exx
	ld	de, 0x0200	; target
	exx

lastsec:ld a, 0			; self modifying to save space
	inc a
	ld (lastsec+1), a	; track number... (start on 1)
	out (FDCDATA),a		; Desired track into data
	ld a,0x81
	out (FDCSEL),a		; MFM drive 1 no halt
	ld a,0x1B
	out (FDCREG),a		; seek, lowest step speed
	ex (sp),hl
	ex (sp),hl
	ex (sp),hl
	ex (sp),hl
seekstat:
	in a,(FDCREG)		; Wait for busy to drop
	rra
	jr c,  seekstat
	in a,(FDCREG)		; Did it work ?
	and 0x18
	jr z, secmove
	call printse
	.ascii 'seek'
	.byte 0
bad2:	jr bad2

secmove:xor a
	ld (nextsec+1), a
nextsec:
	ld a, 0		; self modifying sector count
	inc a
	ld (nextsec+1), a
	cp 19
	jr z, lastsec
	call floppy_read
	exx
	ld l,d
	ld h,0xF9
	inc (hl)
	exx
	jr nextsec
;
;	Assume the boot ROM left us on track 0 and motor on
;
floppy_read:
	ld	hl, 0x0100	; work buffer
	out	(FDCSEC), a	; sector please
	ld	a, 0x81		; drive 1 select, dd, side 0
	out	(FDCSEL), a	; keep motor on
	ld	a, 0x80		; READ
	out	(FDCREG), a
	ex	(sp),hl		; 19: We need to wait 58 clocks
	ex	(sp),hl		; 38: not a lot more, no less
	ld	de,0xC102	; 48: D is used for the select
				; drive 1, double density, side 0.
				; wait
	ld	bc,FDCDATA	; 58: For the ini
flopin:	in	a, (FDCREG)
	and	e
	jr	z, flopin
	ini			; First data byte
	di
	ld	a,d		; drive/density etc
flopinl:
	out	(FDCSEL),a	; stall for byte
	ini			; fetch
	jp	nz, flopinl

	exx
	ld	a, 0x17		; RAM map base bank
	out	(0x3F), a
	ld	hl, 0x0100
	ld	b, h
	ld	c, l
	ldir
	ld	a, 0x11		; Put the video and I/O back
	out	(0x3F), a
	ld	a,d
	or	e
	exx
	jr	z, booted	; passed FFFF ?
flopstat:
	in	a, (FDCREG)
	and	0x19
	rra			; test bit 0
	jr	nc, flopdone
	ld	a,d
	out	(FDCSEL),a
	jr	flopstat
flopdone:
	or	a		; safe even though we rotated right
	ret	z
	call printse
	.ascii 'Read'
	.byte 0
fail:	jr fail

printse:
	ld de, 0xF840
prints:
	pop hl
printsl:
	ld a, (hl)
	inc hl
	or a
	jr z, out
	ld (de), a
	inc de
	jr printsl
out:	jp (hl)

booted:	call printse
	.ascii 'Booting..'
	.byte 0
	; I/O unmapped
	ld	a, 0x17
	out	(0x3F), a
	jp	0x0200

