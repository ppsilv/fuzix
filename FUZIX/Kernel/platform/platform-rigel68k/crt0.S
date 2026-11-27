/*
 *	Need to wipe BSS etc once we figure out our preferred boot method
 *
 *	On entry we are loaded at $0400 with the loader and the loaders
 *	supervisor stack a mystery. We are in supervisor mode and the rest
 *	is our problem.
 */
/*
 *	Startup do FUZIX para Rigel (carregado em 0x00082000 pelo bootloader FatFs)
 */
		#include "../../cpu-68000/kernel-68000.def"

		.globl __end
		.globl __bss_start

.mri 1
		long $4B524E4C		/* KERNEL_MAGIC ('KRNL') em 0x00082000 */
start:
		or #$0700,sr
		move.l #__bss_start,a0
		move.l #__end,d0
		sub.l a0,d0
		lsr.l #2,d0
wipebss:
		clr.l (a0)+
		subq.l #1,d0
		bhi wipebss

		lea udata_block0+UBLOCK_SIZE,a7
		bsr init_early
		bsr init_hardware
		bsr fuzix_main
		or #$0700,sr
stop:		bra stop
