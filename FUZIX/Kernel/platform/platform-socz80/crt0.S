; 2013-12-18 William R Sowerbutts
#if 0
        .module crt0

        ; Ordering of segments for the linker.
        ; WRS: Note we list all our segments here, even though
        ; we don't use them all, because their ordering is set
        ; when they are first seen.
        .area _CODE
	.area _HOME
        .area _CODE2
        .area _CONST
        .area _INITIALIZED
        .area _DATA
        .area _BSEG
        .area _BSS
        .area _HEAP
        ; note that areas below here may be overwritten by the heap at runtime, so
        ; put initialisation stuff in here
        .area _INITIALIZER
        .area _GSINIT
        .area _GSFINAL
	.area _DISCARD
        .area _COMMONMEM
#endif

	.code
init:
        di
        ld	sp, kstack_top

        ld	hl, __bss
        ld	de, __common
	ld	bc, __common_size
        ldir
	; TODO commondata
	; TODO lddr discard
        ld	de, __discard
        ld	bc, __discard_size
        ldir

        ; then zero the data area
        ld	hl, __bss
        ld	de, __bss + 1
        ld	bc, __bss_size - 1
        ld	(hl), 0
        ldir

        call	init_early
    
        ; Hardware setup
        call	init_hardware

        ; Call the C main routine
        call	_fuzix_main
    
        ; main shouldn't return, but if it does...
        di
	jp	_plt_monitor
