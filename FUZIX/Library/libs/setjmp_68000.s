# 0 "setjmp_68000.S"
# 0 "<built-in>"
# 0 "<command-line>"
# 1 "setjmp_68000.S"





 .text
 .globl setjmp
 .globl longjmp
.mri 1

setjmp: move.l 4(sp),a0





 move.l (a7),(a0)
 movem.l d2-d7/a2-a7,4(a0) ; 12 * 4 = 48 bytes
 moveq #0,d0 ; return 0 from setjmp
 rts

longjmp:
 move.l 4(sp),a0
 move.l 8(sp),d0
 bne d0_ok
 moveq #1,d0
d0_ok:
 movem.l 4(a0),d2-d7/a2-a7
 move.l (a0),(a7)
 rts
