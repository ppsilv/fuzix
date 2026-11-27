#include "../../cpu-68000/kernel-68000.def"

		.globl plt_reboot
		.globl init_early
		.globl init_hardware
		.globl program_vectors
		.globl plt_idle
		.globl outchar
		.globl plt_monitor
		.globl udata_block0
		.globl devide_read_data
		.globl devide_write_data

		/* Handlers definidos em Kernel/cpu-68000/lowlevel-68000.S */
		.globl bus_error
		.globl addr_error
		.globl illegal
		.globl divzero
		.globl chk
		.globl trapv
		.globl priv
		.globl trace
		.globl linea
		.globl linef
		.globl uninit
		.globl spurious
		.globl unix_syscall_entry
		.globl trap14

.mri 1
plt_monitor:
plt_reboot:
	    or #$0700,sr
	    bra plt_monitor

init_early:
	    lea.l udata_block0,a5	; udata ptr
	    move.l a5,udata_shadow	; shadow copy for entry/exit
            rts

plt_idle:
	    stop #($2000+EI_MASK)
	    rts

init_hardware:
        ; 4096 KB de RAM física (0x080000 até 0x47FFFF)
        move.w  #4096,ramsize

        ; Calcula procmem = (0x0047F000 - __end) / 1024
        move.l  #$0047F000,d0
        sub.l   #__end,d0
        lsr.l   #8,d0
        lsr.l   #2,d0
        move.w  d0,procmem

        ; Instala os trampolins JMP (0x4EF9 + addr) em 0x080000..0x08010E
        bsr     install_rigel_vectors

        ; Desabilita interrupções da SCN68681 (serial por polling, systick via IRQ2)
        move.b  #$00,$00FF900B      ; IMR = 0
        rts

;
; Preenche a tabela de trampolins JMP na RAM (0x080000, espaçados de 6 bytes)
;
install_rigel_vectors:
        lea.l   rigel_vec_table,a0
        lea.l   $00080000,a1
        move.w  #45,d0              ; 46 entradas: de 0x080000 (BusError) até 0x08010E (TrapF)
inst_loop:
        move.w  #$4EF9,(a1)+        ; Opcode JMP abs.l
        move.l  (a0)+,(a1)+         ; Endereço do handler
        dbra    d0,inst_loop
        rts

rigel_vec_table:
        long    e_bus_error         ; 0x080000 - Vec 2  (0x0008) Bus Error
        long    e_addr_error        ; 0x080006 - Vec 3  (0x000C) Address Error
        long    e_illegal           ; 0x08000C - Vec 4  (0x0010) Illegal Instruction
        long    e_divzero           ; 0x080012 - Vec 5  (0x0014) Zero Divide
        long    e_chk               ; 0x080018 - Vec 6  (0x0018) CHK
        long    e_trapv             ; 0x08001E - Vec 7  (0x001C) TRAPV
        long    e_priv              ; 0x080024 - Vec 8  (0x0020) Privilege Violation
        long    e_trace             ; 0x08002A - Vec 9  (0x0024) Trace
        long    e_unimpa            ; 0x080030 - Vec 10 (0x0028) Line 1010
        long    e_unimpf            ; 0x080036 - Vec 11 (0x002C) Line 1111
        long    e_unexpected        ; 0x08003C - Vec 12 (0x0030)
        long    e_unexpected        ; 0x080042 - Vec 13 (0x0034)
        long    e_unexpected        ; 0x080048 - Vec 14 (0x0038)
        long    e_uninit            ; 0x08004E - Vec 15 (0x003C) Uninitialized Interrupt
        long    e_unexpected        ; 0x080054 - Vec 16 (0x0040)
        long    e_unexpected        ; 0x08005A - Vec 17 (0x0044)
        long    e_unexpected        ; 0x080060 - Vec 18 (0x0048)
        long    e_unexpected        ; 0x080066 - Vec 19 (0x004C)
        long    e_unexpected        ; 0x08006C - Vec 20 (0x0050)
        long    e_unexpected        ; 0x080072 - Vec 21 (0x0054)
        long    e_unexpected        ; 0x080078 - Vec 22 (0x0058)
        long    e_unexpected        ; 0x08007E - Vec 23 (0x005C)
        long    e_spurious          ; 0x080084 - Vec 24 (0x0060) Spurious Interrupt
        long    e_unexpected        ; 0x08008A - Vec 25 (0x0064) Int1
        long    timer_irq           ; 0x080090 - Vec 26 (0x0068) Int2 (Systick 10ms)
        long    e_unexpected        ; 0x080096 - Vec 27 (0x006C) Int3
        long    e_unexpected        ; 0x08009C - Vec 28 (0x0070) Int4
        long    e_unexpected        ; 0x0800A2 - Vec 29 (0x0074) Int5
        long    e_unexpected        ; 0x0800A8 - Vec 30 (0x0078) Int6
        long    e_unexpected        ; 0x0800AE - Vec 31 (0x007C) Int7
        long    e_trap0             ; 0x0800B4 - Vec 32 (0x0080) TRAP #0
        long    e_trap1             ; 0x0800BA - Vec 33 (0x0084) TRAP #1
        long    e_trap2             ; 0x0800C0 - Vec 34 (0x0088) TRAP #2
        long    e_trap3             ; 0x0800C6 - Vec 35 (0x008C) TRAP #3
        long    e_trap4             ; 0x0800CC - Vec 36 (0x0090) TRAP #4
        long    e_trap5             ; 0x0800D2 - Vec 37 (0x0094) TRAP #5
        long    e_trap6             ; 0x0800D8 - Vec 38 (0x0098) TRAP #6
        long    e_trap7             ; 0x0800DE - Vec 39 (0x009C) TRAP #7
        long    e_trap8             ; 0x0800E4 - Vec 40 (0x00A0) TRAP #8
        long    e_trap9             ; 0x0800EA - Vec 41 (0x00A4) TRAP #9
        long    e_trap10            ; 0x0800F0 - Vec 42 (0x00A8) TRAP #10
        long    e_trap11            ; 0x0800F6 - Vec 43 (0x00AC) TRAP #11
        long    e_trap12            ; 0x0800FC - Vec 44 (0x00B0) TRAP #12
        long    e_trap13            ; 0x080102 - Vec 45 (0x00B4) TRAP #13
        long    e_trap14            ; 0x080108 - Vec 46 (0x00B8) TRAP #14 (Fuzix Syscalls)
        long    e_trap15            ; 0x08010E - Vec 47 (0x00BC) TRAP #15

timer_irq:
	    ; Se o seu circuito de IRQ2 precisa de ACK em hardware, faça aqui antes de tudo
	    movem.l a0-a1/a5/d0-d1,-(sp)
	    move.l udata_shadow,a5	; set up the register global
	    move.b #1,U_DATA__U_ININTERRUPT(a5)
	    jsr plt_interrupt
	    clr.b U_DATA__U_ININTERRUPT(a5)

	    tst.b U_DATA__U_INSYS(a5)
	    bne no_preempt
	    tst.b need_resched
	    beq no_preempt
	    move.l U_DATA__U_PTAB(a5),a0
	    cmp.b #P_RUNNING,P_TAB__P_STATUS_OFFSET(a0)
	    bne no_ready
	    move.b #P_READY,P_TAB__P_STATUS_OFFSET(a0)
	    ori.b #PFL_BATCH,P_TAB__P_FLAGS_OFFSET(a0)
no_ready:
	    bsr switchout
no_preempt:
	    tst.b U_DATA__U_CURSIG(a5)
	    beq no_signal
	    movem.l (sp)+,a0-a1/a5/d0-d1
	    move.w sr,-(sp)
	    move.w #0,-(sp)
	    movem.l a0-a6/d0-d7,-(sp)
	    move.l (sp),-(sp)
	    bsr exception
	    addq #4,sp
	    movem.l (sp)+,a0-a6/d0-d7
	    addq #4,sp
	    rte
no_signal:
	    movem.l (sp)+,a0-a1/a5/d0-d1
	    rte

program_vectors:
	rts

map_process_always:
map_process:
map_kernel:
map_restore:
map_save:
	rts

; outchar: Wait for UART TX idle, then print the char in d0 (SCN68681 @ 0x00FF9000)
outchar:
outcharw:
	btst #2,$00FF9003
	beq outcharw
	move.b d0,$00FF9007
	rts

;
;	IDE @ 0x00FF4400
;
devide_read_data:
	move.l blk_op,a0
	move.l #$00FF4400,a1
	move.w #255,d0
devide_read_l:
	move.w (a1),(a0)+
	dbra d0,devide_read_l
	rts

devide_write_data:
	move.l blk_op,a0
	move.l #$00FF4400,a1
	move.w #255,d0
devide_write_l:
	move.w (a0)+,(a1)
	dbra d0,devide_write_l
	rts
