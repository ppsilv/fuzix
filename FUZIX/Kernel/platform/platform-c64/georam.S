;
;	GEORAM copier. Provides us with a better swap option if
;	present. Can't use this with the IDE64 however so for now
;	this is just a sketch of what would be needed for GEORAM task
;	switching or GEORAM swap
;
	.discard

_geo_detect:
	lda	0xDEFF
	tax
	eor	#0xFF
	sta	0xDEFF
	cmp	0xDEFF
	beq	geo_maybe
geo_not:
	stx	0xDEFF		; just in case
	rts
geo_maybe:
	tax
	lda	#0x00
	sta	0xDFFF
	sta	0xDFFE
	sta	0xDE00
	lda	#0x01
	sta	0xDFFE
	sta	0xDFFF
	sta	0xDE00
	lda	#0x00
	sta	0xDFFF
	sta	0xDFFE
	cpx	0xDE00
	bne	geo_not
	;	Looks like it might be a GeoRAM
	lda	#0xFF
	sta	0xDEFF
	cmp	0xDEFF
	bne	geo_maybe
	;
	;	Ok size it
	;
	ldx	#1
nextbank:
	stx	0xDFFF		; Move to this 16K bank
	stx	0xDEFF		; Write bank number into bank
	cpx	0xDEFF		; If it didn't write we sized it
	bne	nobank
	lda	#0		; Switch to bank 0
	sta	0xDFFF
	cmp	0xDEFF		; Check bank 0 wasn't overwritten by
				; the bank register wrapping
	bne	nobank
	inx
	bne	nextbank
	;	256 x 16K banks - max with deal with
	ldx	#1
	lda	#0
	stx	_georam
	stx	_geosize+1
	sta	_geosize
	rts
nobank:
	cmp	#8		; At least 128K
	bcs	geofail
	ldx	#1
	stx	_georam
	dex
	stx	_geosize+1
	sta	_geosize
	rts

;
;	Copy X pages sequentially from the GeoRAM bank selected and
;	following pages
;
	.common

geo_get:
	lda	#0
	sta	@tmp2
geo_get_more:
	ldy	#0
	lda	@tmp2
	sta	0xDFFE
getl:
	lda	0xDE00,y
	sta	(@tmp),y
	iny
	bne	putl
	inc	@tmp+1
	inc	@tmp2
	lda	@tmp2
	sta	0xDFFE		; Move GeoRAM on (W/O)
	dex
	bne	getl
	rts
;
;	Copy X pages sequentially from the GeoRAM bank selected and
;	following pages
;
geo_put:
	lda	#0
	sta	@tmp2
geo_put_more:
	ldy	#0
	lda	@tmp2)
	sta	0xDFFE
putl:
	lda	(@tmp),y
	sta	0xDE00,y
	iny
	bne	putl
	inc	@tmp+1
	inc	@tmp2
	lda	@tmp2
	sta	0xDFFE		; Move GeoRAM on (W/O)
	dex
	bne	putl
	rts

#ifdef CONFIG_GEORAM_RD

geo_iosetup:
	jsr	__pop		; address to use
	stx	@tmp+1
	sta	@tmp
	jsr	__pop		; 512 byte block number
	; We need to work out the 16K segment and the page
	stx	@tmp3
	lsl	a
	rol	@tmp3		; Now a 24 bit value in  bytes (@tmp A 0)
	tax
	and	#63		; Page index
	sta	@tmp2		; Page for transfer
	txa			;
	lsl	a		; Get the number of 16K banks into tmp3
	rol	@tmp3
	lsl	a
	rol	@tmp3
	lda	@tmp3
	sta	0xDFFF		; Set 16K page for transfer
	ldd	_td_raw
	beq	ioset
	jmp	map_kernel
ioset:	rts


_geo_read:
	jsr	geo_iosetup
	ldx	#2		; 2 pages
	jsr	geo_put_more
	jmp	map_kernel

_geo_write:
	jsr	geo_iosetup
	ldx	#2
	jsr	geo_put_more
	jmp	map_kernel


#endif



#ifdef CONFIG_GEORAM_SWAP
;
;	Exchange X pages sequentially with the GeoRAM bank selected and
;	following pages
;
geo_swap:
	lda	#0
	sta	@tmp2
geo_swap_more:
	ldy	#0
	stx	@tmp2+1
	lda	@tmp2
	sta	0xDFFE
swapl:
	lda	(@tmp),y
	ldx	0xDE00,y
	sta	0xDE00,y
	stx	(@tmp),y
	iny
	bne	putl
	inc	@tmp+1
	inc	@tmp2+1
	inc	@tmp2
	lda	@tmp2
	sta	0xDFFE		; Move GeoRAM on (W/O)
	dec	@tmp2+1
	bne	swapl
	rts

;
;	This knows our range is 0x4000 to FDFF so that we can align it into
;	3 x 16K banks nicely
;
geo_copyout:
	; On entry A is the target bank
	sta	0xDFFF		; Set 16K bank
	sta	@tmp3
	lda	#<PROGLOAD
	sta	@tmp
	lda	#>PROGLOAD
	sta	@tmp+1
	ldx	#64
	jsr	geo_put
	ldx	#64
	inc	@tmp3
	lda	@tmp3
	sta	0xDFFF		; Next bank
	ldx	#64
	jsr	geo_put
	inc	@tmp3
	lda	@tmp3
	sta	0xDFFF		; Next bank
	ldx	#62		; Skip FE00-FFFF
	jsr	geo_put
	lda	#0
	sta	@tmp
	sta	@tmp+1
	ldx	#2		; Z and S fit in the end
	jmp	geo_put_more

geo_switch:
	; On entry A is the bank to switch with
	sta	0xDFFF
	sta	@tmp3
	lda	#<PROGLOAD
	sta	@tmp
	lda	#>PROGLOAD
	sta	@tmp+1
	ldx	#64
	jsr	geo_swap
	inc	@tmp3
	lda	@tmp3
	sta	0xDFFF		; Next bank
	ldx	#64
	jsr	geo_swap	
	inc	@tmp3
	lda	@tmp3
	sta	0xDFFF		; Next bank
	ldx	#62
	jsr	geo_put
	; Final 512 bytea are done inline by the tricks.s loader due to all
	; magic needed with ZP and for the stack swap. Set it all up though
	; DFFE/F are ready, tmp2 indicates the correct place. On return
	; the DExx page is pointing at ZP copy
	rts

#endif

	.commondata

	.export	_geoswap

_geoswap:
	.byte	0
_georam:
	.byte	0
_geosize:		; 16K banks
	.word	0
