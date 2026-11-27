;
;	The bit bang support routines for the Z180 Mini-ITX
;	(Keyboard)
;

	.export _ps2kbd_get
	.export _ps2kbd_put
	.export _ps2kbd_beep

	.export _kbsave

	.export abort_sp

	.data

abort_sp:
	.word	0
_kbsave:
	.byte	0

	.code

_ps2kbd_beep:
	ret

;
;	This lets us avoid worrying about timeouts everywhere, instead
;	we throw an exception. Basically in a,(c) with a timeout.
;
;	C is the port, returns in A. Other registers preserved
;
read_port:
	exx
	dec hl
	ld a,h
	or l
	jp z, ps2kbd_timeout
	exx
	in a,(0x85)
	ret


;	bit_in
;	passed a port in C, shifts E left, adds the bit to the E register and
;	preserves the previous top bit in carry.
;
;	bit_out
;	sends the low bit of l shifts l right.
;
;	In both cases you need to wait for the clock to go low, act and wait
;	for the clock to return
;
;	On entry the clock and data lines will be floating and the clock
;	should be left floating.
;
;	Register usage
;	C is PORT
;	D is 0xFF (for converting bits to carry)
;	E is the data on receive
;	L is the data on send
;
;	B, E, H, L should be preserved or modified as stated
;	A is scratch. HL' is used by the timeout code.
;
;	-------------------------------------------------
;
;
;	Receive a bit. Wait for the clock to go low, collect the bit, and
;	then wait fro the clock to go high. We add the bit to high and take
;	care to preserve the carry from that shift
;
;	C is the port, IX holds the control structure
;

kbd_bit_in:
	; Step 1: Wait for clock to go low
	call	read_port
	bit	1,a	
	jr nz,  kbd_bit_in
	rra
	rr	e		; into the result
	push	af		; save the carry bit for the caller
kbd_bit_in_2:
	call	read_port
	bit	1,a
	jr z,	kbd_bit_in_2
	pop	af		; recover carry
	ret
;
;	The transmit protocol is basically the same except that we are the
;	one who puts a bit on the bus during low clock and the device
;	samples it on the high clock
;
kbd_bit_out:
	call	read_port
	bit 	1,a
	jr 	nz, kbd_bit_out
	in	a,(0x86)		; get the state of the other bits
	and	0xDF
	or	0x20			; we need to leave the clock floating
	rr	l
	jr	nc, kbdout0		; write a 0 bit then
	or	1			; write a 1 bit
kbdout0:
	out	(0x86),a
	; Now wait until we enter clock high
kbd_bit_out_2:
	call	read_port
	bit	1,a
	jr	z, kbd_bit_out_2
	ret
;	PS/2 protocol bit bang framework
;
;	To make it easy to read only a few simple substitutions are done
;	If two are present then one will need to be generated per file as
;	only globally needed names will be unique
;
;	abort_sp can be shared.
;
;	%1	rest of function name (usually kbd or mouse)
;	%2	read port
;	%3	write port
;	%4	response delay
;	%5	poll delay
;	%6	bit in function
;	%7	bit out function
;	%8	hold off inline code
;	%9	get clock bit inline
;	%10	float clock
;	%11	lower clock
;	%12	lower data
;
;	Must preseve registers
;
set_timeout:
	exx
	ld hl,0x4000		; hard coded for now
	exx
	ret

ps2kbd_timeout:
	exx
	ld hl, 0xFFFD
	ld sp, (abort_sp)
	; Jam the clock
		in	a, (0x86)
	and	0xDF
	or	0x10
	out	(0x86), a

	ret

;
;	We order the failure handling code first up here as we need
;	a tight fast path on the non error bits
;
;	Ugly but hard to avoid on a slower processor
;
receive_timeout_loop:
	djnz receive_wait

	; Keyboard is not talking to us
	; Stop it from talking until the next poll
receive_timeout:
	ld de, -1		; error code for 'nowt received'

receive_done:
		in	a, (0x86)
	and	0xDF
	or	0x10
	out	(0x86), a


	ex de,hl		; error into HL
	ret

	; The keyboard lowered the clock - that means it will be sending
	; us a code. Each code it sends consists of
	;
	; start bit 0
	; 8 data bits low-high order
	; parity (odd)
	; stop bit (1)
;
;	The higher level protocol
;
_ps2kbd_get:
	; This entry point is used when we are doing a send/receive pair
	; Get the bit receiving function into IY

	ld c, 0x84
	ld (abort_sp),sp

	ld b, 255

	; We have some tight timings ahead - pull what we can early

	ld d, 0xFF
	call set_timeout

	; Float the clock
		in	a, (0x86)
	or	0x20
	out	(0x86), a


	; Allow the keyboard time to respond
	; This is our tightest timing path: the moment we see the clock go
	; low to reading the bits is very very tight indeed. We cheat on
	; the start bit
receive_wait:
		in	a, (0x85)
	and	2

	jr nz, receive_timeout_loop

	; Now wait for it to go high again

	ld b,255
receive_wait_2:
		in	a, (0x85)
	and	2

	jr nz, receive_go
	djnz receive_wait_2
	jr receive_timeout
receive_go:
	ld e,0
	ld b,8
	; In the after_tx case this will be 9 as we have the time
receive_after_tx:
read_bits:
	call kbd_bit_in	; call the bit in function
	djnz read_bits
	; Carry is now the start bit (must be 0)
	jr c, bad_start_bit
	; Check what parity should be
	ld a,e
	or a
	ld l,e			; save character
	ld h,0x80		; expect a 1 bit for even
	jp pe, even_parity
	ld h,0x00
even_parity:
	call kbd_bit_in		; read the parity bit
	ld a,e
	and 0x80
	cp h			; check as expected
	jr z, parity_good
	ld de,-2		; parity error
	jr receive_done

parity_good:
	call kbd_bit_in		; we must read the stop bit or the keyboard
				; will think we failed the receive
	ld h,0
	ex de,hl		; save char in DE
	jr receive_done

bad_start_bit:
	ld de,-3
	jr receive_done

;
;	The transmit protocol for sending data to the keyboard
;
_ps2kbd_put:
	ld c, 0x86

	ld (abort_sp),sp

	ld d, l
	call set_timeout
	;
	; Pull the clock low to get attention
	;
		in	a, (0x86)
	and	0xDF
	out	(0x86), a

	;
	;	Wait 100us with the clock pulled low for the other end to
	;	notice the fact we are banging on the door

	ld b, 255
send_wait_1:
	djnz send_wait_1
	;
	;	Pull data low as well
	;
		in	a, (0x86)
	and	0xFD
	out	(0x86), a

	;
	;	Release the clock
	;
		in	a, (0x86)
	or	0x20
	out	(0x86), a

	;
	;	The host will now start sending us clocks and we send bits
	;
	;	The data pull down will act as the start bit
	;
	ld b,8		;	Send 8 data bits
	ld l, d		;	save byte we are sending

send_byte:
	call kbd_bit_out	;	send a bit
	djnz send_byte
	ld a, d
	or a		;	Which parity ?
	ld l, 1
	jp pe, out_parity_1
	dec l
out_parity_1:
	call kbd_bit_out	;	Send the parity bit
	ld l, 1
	call kbd_bit_out	;	Send the stop bit

	;
	;	We should now receive a handshake from the other
	;	end. We know the data line is floating as we sent a 1
	;

	call kbd_bit_in
	rl e		;	check received bit (top bit)

	jr c, receive_no_ack
	ld de, 0
	jp receive_done

receive_no_ack:
	;	The keyboard did not ack our request. So we are dome
	ld de, -4
	jp receive_done
