; FUZIX boot sector for MSX2 using MegaFlashROM_SCC+_SD
;
	.abs
	.org	0xc000

BDOS	.equ	0xF37D
ENASLT	.equ	0x0024

	.byte	0xeb, 0xfe, 0x90; MSDOS boot signature
	.ascii	'FUZIX   '	; disk name
	.word	512		; sector size (in bytes)
	.byte	16		; cluster size (in sectors)
	.word	1		; unused sectors
	.byte	2		; FATs
	.word	1		; directory entries (avoid garbage)
	.word	2047		; disk size (in sectors)
	.byte	0xf0		; media id
	.word	3		; FAT size (in sectors)
	.word	0		; sectors per track
	.word	0		; sides
	.word	0		; hidden sectors
	jr	boot		; MSXDOS2 boot signature
        .ascii	'VOL_ID'
        .byte	0x00, 0x52, 0x34, 0xd6, 0xf8
        .ascii	'NEXTOR 2.0 FAT12   '
boot:	ret	nc
	ld	hl, load
	ld	de, 0xc100
	ld	bc, end-load
	ldir
	jp	0xc100
load:	ld	sp, 0xf51f
	ld	a, (0xF342)
	ld	h, 0x40
	call	ENASLT		; RAM in slot 1
	ld	de, 0x100
	ld	c, 0x1A
	call	BDOS		; set disk transfer address
	ld	c, 0x19		; get current drive
	call	BDOS
	ld	l, a
	ld	de, 1		; start of fuzix.com
	ld	h, 96		; size of fuzix.com
	ld	c, 0x2F
	call	BDOS
	jp	0x100
end:
