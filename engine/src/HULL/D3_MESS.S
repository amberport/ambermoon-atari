; ***************************************************************************
; D3_MESS.S -- where a 3D frame's time goes on the real Falcon (switch D3MESS,
; test build T73, tools/d3mess_build.sh, docs/05b).  Included by D3_SUP.S.
;
; Caps Lock on starts a measuring block at the next 3D frame, Caps Lock off
; ends it and writes D3Mn.MES (n = D3MESS_FIRST..9, first 1) into the
; program's folder.  While a
; block runs, MFP Timer A samples the interrupted PC about 505 times a second,
; level 6, so also inside a VBL.  Each sample counts in one bin per 16 bytes
; of program from `start`; samples outside the program (TOS) count in
; d3m_foreign.  The timer runs only during a block, and it stops before the
; file is written, so the write is not in the numbers.
;
; The frame's cost in VBL comes without the rounding to whole VBLs: samples
; in as_warten are the wait for the next VBL, the rest is work.  So the bins
; give work per frame, d3m_hist the frame times the player sees.
;
; The samples themselves cost time: about 500 interrupts of some 40
; instructions each per second, assumed 1-2 % of the machine, plus what they
; push out of the caches.
;
; File: the format of amiga/AMIGA_MESSEN.S ("AMES", no per-second lines, no
; blit numbers), so tools/mess_auswerten.py reads it, then "VBLS", "H200" and
; "D3FR": frames.l, 16 words of frame times (VBL per frame, 15 = 15 or more).
;
; The bar of ZEIGERTAKT shows the frame times; lines 6-7 of the screen show
; the running block, one piece per block number, nothing when no block runs.
; ***************************************************************************
	IFD	D3MESS
	IFND	ZEIGERTAKT
	FAIL	"D3MESS needs ZEIGERTAKT, it uses the bar"
	ENDC
	IFD	ZIEL_ST
	FAIL	"D3MESS is for the Falcon"
	ENDC

; The first file number: two builds measured on one card write different
; files (T74: Thalion's loop from 1, ours from 5).
	IFND	D3MESS_FIRST
D3MESS_FIRST	= 1
	ENDC
	IFLT	9-D3MESS_FIRST
	FAIL	"D3MESS_FIRST: 1 to 9"
	ENDC
D3M_IERA	equ	$FFFFFA07
D3M_ISRA	equ	$FFFFFA0F
D3M_IMRA	equ	$FFFFFA13
D3M_TACR	equ	$FFFFFA19
D3M_TADR	equ	$FFFFFA1F
D3M_VECTOR	equ	$134
D3M_HZ200	equ	$4BA		; _hz_200: TOS's clock, 200 per second
D3M_DIVIDER	equ	5		; 2457600 / 64 = 38400 Hz
D3M_DATA	equ	76		; / 76 = 505 Hz
D3M_RATE	equ	505
D3M_BIN		equ	16		; bytes per bin
D3M_BINS	equ	32768		; covers 512 KB of program
D3M_HEAD	equ	36
D3M_CAPS	equ	4		; bit of Kbshift

; D3m_frame -- from Show_MOVEP_screen, once per 3D frame.  All registers stay.
D3m_frame:
	movem.l	d0-d2/a0,-(sp)
	move.w	#-1,-(sp)
	move.w	#Kbshift,-(sp)
	Bios
	addq.l	#4,sp
	btst	#D3M_CAPS,d0
	beq.b	d3f_off
	tst.b	d3m_running
	bne.b	d3f_count
	cmp.w	#10-D3MESS_FIRST,d3m_number	; up to D3M9
	bhs.b	d3f_bar
	bsr	D3m_start
	bra.b	d3f_bar
d3f_off:
	tst.b	d3m_running
	beq.b	d3f_bar
	bsr	D3m_stop
	bsr	D3m_write
	bra.b	d3f_bar
d3f_count:
	addq.l	#1,d3m_frames
	move.w	VBL_counter,d0
	move.w	d0,d1
	sub.w	d3m_last,d0		; VBL since the last frame
	move.w	d1,d3m_last
	moveq	#0,d1
	move.w	d0,d1
	add.l	d1,d3m_vbls
	cmp.w	#15,d0
	bls.b	d3f_hist
	moveq	#15,d0
d3f_hist:
	add.w	d0,d0
	lea	d3m_hist,a0
	addq.w	#1,0(a0,d0.w)
d3f_bar:
	moveq	#0,d0
	tst.b	d3m_running
	beq.b	d3f_draw
	move.w	d3m_number,d0
	addq.w	#1,d0
d3f_draw:
	moveq	#6,d1
	jsr	Zeigertakt_balken
	moveq	#7,d1
	jsr	Zeigertakt_balken
	movem.l	(sp)+,d0-d2/a0
	rts

; D3m_start -- empty the counters and start the timer.  Changes d0/a0.
D3m_start:
	lea	d3m_bins,a0
	move.w	#D3M_BINS-1,d0
d3s_clear:
	clr.l	(a0)+
	dbf	d0,d3s_clear
	lea	d3m_hist,a0
	moveq	#16-1,d0
d3s_hist:
	clr.w	(a0)+
	dbf	d0,d3s_hist
	clr.l	d3m_samples
	clr.l	d3m_foreign
	clr.l	d3m_frames
	clr.l	d3m_vbls
	move.w	VBL_counter,d3m_last
	move.w	sr,-(sp)
	or.w	#$0700,sr
	st	d3m_running
	move.l	D3M_HZ200.w,d3m_hz_start
	move.l	D3M_VECTOR.w,d3m_old_vector
	move.b	D3M_TACR.w,d3m_old_tacr
	move.b	D3M_IERA.w,d3m_old_iera
	move.b	D3M_IMRA.w,d3m_old_imra
	clr.b	D3M_TACR.w
	move.l	#D3m_timer,D3M_VECTOR.w
	move.b	#D3M_DATA,D3M_TADR.w
	bset	#5,D3M_IERA.w
	bset	#5,D3M_IMRA.w
	move.b	#D3M_DIVIDER,D3M_TACR.w
	move.w	(sp)+,sr
	rts

; D3m_stop -- stop the timer, give its vector and registers back.  Also from
; Cache030_zurueck, which runs at every end of the program, the emergency exit
; too, so no TOS here and a second call does nothing.  All registers stay.
D3m_stop:
	tst.b	d3m_running
	beq.b	d3p_out
	sf	d3m_running
	move.l	d0,-(sp)
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.l	D3M_HZ200.w,d0
	sub.l	d3m_hz_start,d0
	move.l	d0,d3m_hz_ticks
	clr.b	D3M_TACR.w
	bclr	#5,D3M_IERA.w
	bclr	#5,D3M_IMRA.w
	move.b	d3m_old_iera,d0
	and.b	#$20,d0
	or.b	d0,D3M_IERA.w
	move.b	d3m_old_imra,d0
	and.b	#$20,d0
	or.b	d0,D3M_IMRA.w
	move.l	d3m_old_vector,D3M_VECTOR.w
	move.b	d3m_old_tacr,D3M_TACR.w
	move.w	(sp)+,sr
	move.l	(sp)+,d0
d3p_out:
	rts

D3m_timer:
	movem.l	d0/a0,-(sp)
	addq.l	#1,d3m_samples
	move.l	8+2(sp),d0		; PC of the interrupted code
	sub.l	#start,d0
	cmp.l	#D3M_BINS*D3M_BIN,d0
	bhs.b	d3t_foreign
	lsr.l	#2,d0			; D3M_BIN 16: bin * 4 bytes
	and.b	#$FC,d0
	lea	d3m_bins,a0
	addq.l	#1,0(a0,d0.l)
	bra.b	d3t_out
d3t_foreign:
	addq.l	#1,d3m_foreign
d3t_out:
	move.b	#%11011111,D3M_ISRA.w	; end of interrupt (software EOI)
	movem.l	(sp)+,d0/a0
	rte

; D3m_write -- the block into D3Mn.MES, next block number.  A file error stays
; silent; the missing file shows it.  Changes d0-d2/a0.
D3m_write:
	addq.w	#1,d3m_number
	moveq	#'0'+D3MESS_FIRST-1,d0
	add.w	d3m_number,d0
	move.b	d0,d3m_name+3
	lea	d3m_head,a0
	move.l	#'AMES',(a0)+
	move.w	#D3M_RATE,(a0)+
	move.w	#D3M_BIN,(a0)+
	move.w	#D3M_BINS,(a0)+
	clr.w	(a0)+			; no lines per second
	clr.l	(a0)+			; "blits"
	clr.l	(a0)+			; "display"
	move.l	d3m_samples,(a0)+
	move.l	d3m_foreign,(a0)+
	clr.l	(a0)+			; the amiga layer's four counters
	clr.l	(a0)+
	move.l	#'VBLS',d3m_tail
	move.l	d3m_vbls,d3m_tail+4
	move.l	#'H200',d3m_tail+8
	move.l	d3m_hz_ticks,d3m_tail+12
	move.l	#'D3FR',d3m_tail+16
	move.l	d3m_frames,d3m_tail+20
	clr.w	-(sp)
	pea	d3m_name
	move.w	#Fcreate,-(sp)
	Gemdos
	addq.l	#8,sp
	move.w	d0,d1
	bmi.b	d3w_out
	pea	d3m_head
	move.l	#D3M_HEAD+4*D3M_BINS,-(sp)
	move.w	d1,-(sp)
	move.w	#Fwrite,-(sp)
	Gemdos
	lea	12(sp),sp
	pea	d3m_tail
	move.l	#24+32,-(sp)
	move.w	d1,-(sp)
	move.w	#Fwrite,-(sp)
	Gemdos
	lea	12(sp),sp
	move.w	d1,-(sp)
	move.w	#Fclose,-(sp)
	Gemdos
	addq.l	#4,sp
d3w_out:
	rts

	SECTION	Fast_DATA,data
d3m_name:	dc.b	"D3M0.MES",0
	even

	SECTION	Fast_BSS,bss
d3m_running:	ds.b	1
d3m_old_tacr:	ds.b	1
d3m_old_iera:	ds.b	1
d3m_old_imra:	ds.b	1
d3m_number:	ds.w	1		; blocks written
d3m_last:	ds.w	1
d3m_old_vector:	ds.l	1
d3m_hz_start:	ds.l	1
d3m_hz_ticks:	ds.l	1
d3m_samples:	ds.l	1
d3m_foreign:	ds.l	1
d3m_frames:	ds.l	1
d3m_vbls:	ds.l	1
d3m_head:	ds.b	D3M_HEAD	; in front of the bins: written in one go
d3m_bins:	ds.l	D3M_BINS
d3m_tail:	ds.l	6		; VBLS, H200, D3FR with the frames
d3m_hist:	ds.w	16		; right behind: written with d3m_tail
	SECTION	Program,code
	ENDC
