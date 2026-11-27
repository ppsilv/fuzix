;
;	Core floppy routines for the Microbee 2791 FDC
;	Based on the 6809 code
;
;	FIXME: double sided media
;	FIXME: correct step rates (per drive ?)
;	FIXME: precompensation
;	FIXME: density, size etc
;
	.export _fd_reset
	.export _fd_operation
	.export _fd_motor_on
	.export fd_nmi_handler

FDCREG	.equ	0x40
FDCTRK	.equ	0x41
FDCSEC	.equ	0x42
FDCDATA	.equ	0x43
FDCCTRL	.equ	0x48

;
;	interrupt register reports 0x80 for interrut, 0x40 for drq
;	(0x20 is the unrelated reset button)
;

;
;	Status register bits we report as an error, plus busy so the caller
;	sees a non zero result only when the command failed. The bits that
;	matter depend on the command class: b2 is lost data on a read or
;	write but track 00 on a type I command, and b5 is record type (a
;	deleted data mark, which is not an error) on a read but write fault
;	on a write. b7 is not ready and is only defined for type I commands.
;
FDERR_TYPE1	.equ	0x19	; busy, CRC error, seek error
FDERR_READ	.equ	0x1D	; busy, lost data, CRC error, record not found
FDERR_WRITE	.equ	0x7D	; busy, lost data, CRC error, record not
				; found, write fault, write protect

;
;	Structures we use
;
;
;	Per disk structure to hold device state
;
TRKCOPY	.equ	0

;
;	Command issue
;
CMD	.equ	0
TRACK	.equ	1
SECTOR	.equ	2
DIRECT	.equ	3		; 0 = read 2 = write 1 = status
DATA	.equ	4
USER	.equ	6

	.common
;
;	Simple routine for pauses
;
nap:	dec	bc
	ld	a, b
	or	c
	jr	nz, nap
	ret
;
;	NMI logic for DreamDisc
;
fd_nmi_handler:
	push	af
	push	bc
	ld 	a, (fdc_active)
	or	a
	jr 	z, boring_nmi
	pop	bc
	pop	af
	pop	af		; discard return address
	jp	fdio_nmiout	; and jump

;
;	FIXME: check for motor off here
;
boring_nmi:
	pop	bc
	pop	af
	retn
;
;	Wait for the drive controller to become ready
;	Preserve HL, DE
;
waitdisk:
	ld	bc, 0
waitdisk_l:
	in	a, (FDCREG)
	bit	0, a
	ret	z
	;
	;	Keep poking fdcctrl to avoid a hardware motor timeout
	;
	ld	a, (fdcctrl)
	out	(FDCCTRL), a
	djnz	waitdisk_l
	dec	c
	jr	nz, waitdisk_l
	ld	a, 0xD0			; reset
	out	(FDCREG), a
	ex	(sp),hl
	ex	(sp),hl
	ex	(sp),hl
	ex	(sp),hl
	in	a, (FDCREG)		; read to reset int status
	bit	0, a
	ret
;
;	Set up and perform a disk operation
;
;	IX points to the command block
;	HL points to the buffer
;	DE points to the track reg copy
;
fdsetup:
;
;	Are we on side 0 or side 1 ?
;
	ld	a, (ix + SECTOR)
	cp 	#11
	jr	c, side0
;
;	Set up for side 1 access
;
	sub	#10
	ld	(ix + SECTOR), a
	ld	a, (fdcctrl)
	set	2, a		; correct for standard FDC not DreamDisc
	jr	side1
side0:
	ld	a, (fdcctrl)
	res	2, a
side1:
;
;	FIXME: do we need to precompensation ?
;
	ld	(fdcctrl), a
	out	(FDCCTRL), a

	ld	a, (de)
	out	(FDCTRK), a
	cp	(ix + TRACK)
;	jr	z, fdiosetup

	;
	;	So we can verify
	;
	ld	a, (ix + TRACK)
	out	(FDCDATA), a
	ld	a, (ix + SECTOR)
	out	(FDCSEC), a
	;
	;	Need to seek the disk
	;
	ld	a, #0x19	; seek at 6ms steps. Slightly conservative
				; to allow for older drives
	out	(FDCREG), a
	ld	b, 100
seekwt:	djnz	seekwt
	call	waitdisk
	jr	nz, setuptimeout
	and	0x18		; error bits
	jr	z, fdiosetup
	; seek failed, not good
setuptimeout:			; NE = bad
	ld	a, 0xff		; we have no idea where we are, force a seek
	ld	(de), a		; zap track info
	ret
;
;	Head in the right place
;
fdiosetup:
	ld	a, (ix + TRACK)
	ld	(de), a		; save track

	ld	a, (ix + SECTOR)
	out	(FDCSEC), a
	in	a, (FDCREG)	; Clear any pending status

	ld	c, (ix + CMD)

	ld	de, #0		; timeout handling
	
	ld	a, (ix + DIRECT)
	dec	a
	push	af

	ld	a, (fdcctrl)
	ld	d, a			; we need this in a register
					; to meet timing
	ld	a, (ix + USER)
	or	a
	call	nz, map_proc_always

	ld	a, 1
	ld	(fdc_active), a		; NMI pop and jump

	pop	af			; recover operation flag

	jr	z, fdio_in
	jr	nc, fdio_out
	ld	a,c
	out	(FDCREG), a		; issue the command
	ld	a, #FDERR_TYPE1
	ld	(fdc_errmask), a
;
;	Status registers. At this point A also holds the state returned
;	from the FDCREG poll for data xfers but we dont currently use it.
;
fdxferdone:
	ei
	call	map_kernel
fdxferdone2:
	xor	a
	ld	(fdc_active), a
	ld	hl, #fdc_errmask
	in	a, (FDCREG)
	and	(hl)		; Error bits for this command + busy
	bit	0, a		; Wait for busy to drop, return in a
	ret	z
	ld	a, (fdcctrl)
	out	(FDCCTRL), a
	jr	fdxferdone2
;
;	Read from the disk - HL points to the target buffer
;
fdio_in:
	ld	a, #FDERR_READ
	ld	(fdc_errmask), a
	ld	a,c
	ld	e, #0x16		; bits to check
	ld	bc, #FDCDATA		; 512 bytes/sector, c is our port
	out	(FDCREG), a		; issue the command
	di
fdio_in1:
	in	a, (FDCREG)
	and	e
	jr	z, fdio_in1
	ini
	jr	nz, fdio_in1
fdio_in2:
	in	a, (FDCREG)
	and	e
	jr	z, fdio_in2
	ini
	jr	nz, fdio_in2
	jr	fdxferdone

;
;	Read from the disk - HL points to the target buffer
;
fdio_out:
	ld	a, #FDERR_WRITE
	ld	(fdc_errmask), a
	ld	a, c
	ld	c, #FDCDATA		; C is our port
	ld	e, #0x76
	out	(FDCREG), a		; issue the command
	di
fdio_out1:
	in	a, (FDCREG)		; Wait for DRQ (or error)
	and	e
	jr	z, fdio_out1
	outi				; Stuff byte into FDC while we think
	jr	nz,fdio_out1
fdio_out2:
	in	a, (FDCREG)		; Wait for DRQ (or error)
	and	e
	jr	z, fdio_out2
	outi				; Stuff byte into FDC while we think
	jr	nz,fdio_out2
fdio_nmiout:
;
;	Now tidy up
;
	jr	fdxferdone

fdxferbad:
	ld	a, 0xff
	ret

;
;	C glue interface.
;
;	Because of the brain dead memory paging we dump the bits into
;	kernel space always. The thought of taking an NMI while in the
;	user memory and bank flipping to recover is just too odious !
;

;
;	Reset to track 0, wait for the command then idle
;
;	fd_reset(uint8_t *drvptr)
;
_fd_reset:
	pop	de
	pop	hl
	push	hl
	push	de
	push	bc
	ld	a, (fdcctrl)
	out	(FDCCTRL), a
	ld	a, 1
	out	(FDCSEC), a
	xor	a
	out	(FDCTRK), a
	ld	a, 0x0D	; use 6ms stepping
	out	(FDCREG), a	; restore
	ld	a, #0xFF
	ld	(hl), a		; Zap track pointer
	ld	b, 0
_fdr_wait:
	djnz	_fdr_wait
	
	call	waitdisk
	pop	bc
;	cp	#0xff
;	ret	z
	and	#0x99		; Error bit from the reset
	ret	nz
	ld	(hl), a		; Track 0 correctly hit (so 0)
	ret
;
;	fd_operation(uint8_t *cmd, uint8_t *drive)
;
;	The caller must ensure the drive has been selected and the motor is
;	running.
;
_fd_operation:
	ld	hl,2
	add	hl,sp
	ld	e,(hl)
	inc	hl
	ld	d,(hl)
	inc	hl
	ld	a,(hl)
	inc	hl
	ld	h,(hl)
	ld	l,a
	; HL = cmd DE = drive
	push	bc
	push	ix
	push	hl
	pop	ix
	ld	l, (ix+DATA)
	ld	h, (ix+DATA+1)
	call	fdsetup		; Set up for a command
	ld	l, a
	ld	h, 0
	pop	ix
	pop	bc
	ret
;
;	C interface fd_motor_on(uint16_t drivesel)
;
;	Selects this drive and turns on the motors. Also pass in the
;	choice of density. For the standard uBee disk that is
;
;	bits 0-1:	select drive
;	bit 2:		side (must rewrite each drive change)
;			(handled elsewhere)
;	bit 3:		density (set = DD)
;
;
_fd_motor_on:
	pop	de
	pop	hl
	push	hl
	push	de
	push	bc
	;
	;	Select drive
	;
	ld	a, l
	out 	(FDCCTRL), a
	ld	(fdcctrl), a
	ld	bc, #0x7F00	; Long delay (may need FE or FF for some disks)
	call	nap
	; FIXME: longer motor spin up delay goes here (0.5 or 1 second)
	
	call	waitdisk
;
;	All is actually good
;
	pop	bc
	ld	hl, 0
	ret

curdrive:
	.byte	0xff
fdcctrl:
	.byte	0
fdc_active:
	.byte	0
fdc_errmask:
	.byte	FDERR_TYPE1
