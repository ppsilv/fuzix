# Notes for the VID80 VX-3

## The Hardware

Port 0x3F

6:	If set low 48K is replaced with the alternate bank
4:	Comnbines with bit 0
3:	If set the usual 3C00 - 3FFF TRS80 video window applies
2:	If clear video is visible at F800-FFFF (2K)
1:	If clear the keyboard is visible at 3800-3FFF

4/0:
00:	VID80 ROM
01:	Model III ROM
10:	VID80 ROM
11:	RAM

## Bugs

## Memory Map

Kernel:
0000-BFFF	Kernel code, discard, space
C000-FFFF	Kernel data, bss, common etc (so we can fast usercopy)

3800-38FF	Overlaid during I/O
F800-FFFF	Overlaid with screen

User:
0000-BFFF	User
F800-FFFF	Screen

