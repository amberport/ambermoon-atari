; ***************************************************************************
; DRAW_MO.S -- the drawing of the mono fantasy intro (FANTSYMO.TOS, the SM124
; in ST high; docs/12a section 11).  Only with ZIEL_MONO, in place of the
; same names' routines in FANTASY_ST.S.
;
; **Layout.**  An Amiga point is 2x2 dots.  A screen line of the colour ST
; (160 bytes) holds a line's two dot rows here, the upper one first (MO_HALF
; bytes each), so ST_LINE, the lines and Plot_target stay; 16 points are a
; long (4 bytes) where the colour ST has 8.  A set bit is white.  The
; buffers hold Amiga rows 22..255 as there; the screen shows the first
; ST_SHOWN lines (LOWER_BORDER=CLOSED, D14).
;
; **No colours to fade**: Fade_in and Fade_out show the dots of Fade_masks
; (cells of 2x2 points, tools/mono_hatch.py), 16 levels in Thalion's time.
;
; What moves is white with a black rim of one dot, cut out of whatever is
; behind.  A rim of the lower band's first line reaches one dot row up, so
; Lower_restore starts one line earlier.
;
; DEVIATION (goals 1 and 2) D3: our drawing instead of Thalion's.
; ***************************************************************************
MO_HALF		equ	80		; a line's lower dot row
ST_SHOWN	equ	200		; lines the screen shows
ST_WORDS	equ	40		; words a dot row

; ***************************************************************************
; Lower_restore -- ($BC0) the lower band from the background into the work
; screen, as far as it shows; ten registers at a time.
; ***************************************************************************
Lower_restore:
	lea	St_background+(ST_SPLIT-1)*ST_LINE,a0
	move.l	St_work,a1
	lea	(ST_SPLIT-1)*ST_LINE(a1),a1
	move.w	#(ST_SHOWN-ST_SPLIT+1)*ST_LINE/40-1,d7
.k:	movem.l	(a0)+,d0-d6/a2-a4
	movem.l	d0-d6/a2-a4,(a1)
	lea	40(a1),a1
	dbf	d7,.k
	rts

; ***************************************************************************
; Fade_in -- one of Thalion's 15 steps from black, d6 = 14..0: the dots the
; new level adds, out of the background into the screen shown.  Each level
; adds cells in one row of four, so only those lines are touched.
; Changes d0-d5/a0-a4.
; ***************************************************************************
Fade_in:
	moveq	#15,d0
	sub.w	d6,d0			; step 1..15
	lsl.w	#4,d0
	addq.w	#7,d0
	ext.l	d0
	divu	#15,d0			; level 1..16
	move.w	Fade_level,d1
	move.w	d0,Fade_level
	lea	Fade_masks,a2
	move.l	a2,a3
	lsl.w	#4,d0
	add.w	d0,a2			; the new level's four longs
	lsl.w	#4,d1
	add.w	d1,a3			; the old one's
	moveq	#0,d5			; the row & 3
.row:	move.l	(a2)+,d1
	move.l	(a3)+,d0
	not.l	d0
	and.l	d0,d1			; the cells that are new
	beq.b	.next
	move.w	d5,d0
	mulu	#ST_LINE,d0
	lea	St_background,a0
	add.l	d0,a0
	move.l	St_show,a1
	add.l	d0,a1
	moveq	#ST_SHOWN/4-1,d3
.line:	moveq	#ST_LINE/8-1,d4
.long:	move.l	(a0)+,d0
	and.l	d1,d0
	or.l	d0,(a1)+
	move.l	(a0)+,d0
	and.l	d1,d0
	or.l	d0,(a1)+
	dbf	d4,.long
	lea	3*ST_LINE(a0),a0
	lea	3*ST_LINE(a1),a1
	dbf	d3,.line
.next:	addq.w	#1,d5
	cmp.w	#4,d5
	bne.b	.row
	rts

; ***************************************************************************
; Fade_out -- the work screen, drawn in full, at Fade_level: nothing at 16.
; A level's cells lie within those of the one above, so the upper band,
; which nobody draws again, may be masked in place.  Changes d0-d1/a0-a2.
; ***************************************************************************
Fade_out:
	move.w	Fade_level,d0
	cmp.w	#16,d0
	bcc.b	.out
	lsl.w	#4,d0
	lea	Fade_masks,a2
	add.w	d0,a2
	move.l	St_work,a0
	moveq	#ST_SHOWN/4-1,d1
.four:
	rept	4
	move.l	(a2)+,d0
	bsr.b	.line
	endr
	lea	-16(a2),a2
	dbf	d1,.four
.out:	rts
.line:	cmp.l	#-1,d0
	beq.b	.whole
	rept	ST_LINE/4
	and.l	d0,(a0)+
	endr
	rts
.whole:	lea	ST_LINE(a0),a0
	rts

; Screen_black -- the screen shown black.  Changes d0-d1/a0.
Screen_black:
	move.l	St_show,a0
	moveq	#0,d0
	move.w	#ST_SHOWN*ST_LINE/4-1,d1
.c:	move.l	d0,(a0)+
	dbf	d1,.c
	rts

; ***************************************************************************
; Fairy_shift_begin -- Fairy_shifts: per frame and shift where its rows
; start in Fairy_buffer.  Eight shifts of one point (two dots): the figure is
; drawn from a word on.  A row is St_fairy_groups (4 or 5) times two longs:
; what stays of the picture, the white dots.
; ***************************************************************************
Fairy_shift_begin:
	clr.w	Shift_row
	move.l	Fairy_buffer,d0
	bne.b	.found
	move.w	#ST_FAIRY_FRAMES*ST_FAIRY_ROWS,Shift_row	; no memory: no fairy
	rts
.found:	lea	Fairy_shifts,a0
	lea	St_fairy_groups,a1
	moveq	#ST_FAIRY_FRAMES-1,d7
.b:	moveq	#0,d1
	move.b	(a1)+,d1
	mulu	#ST_FAIRY_ROWS*8,d1
	moveq	#8-1,d6
.s:	move.l	d0,(a0)+
	add.l	d1,d0
	dbf	d6,.s
	dbf	d7,.b
	rts

; ***************************************************************************
; Fairy_shift_step -- row Shift_row of St_fairy (frame-major) in all eight
; shifts.  The mask is stored inverted and shifts in ones.  All registers
; stay.
; ***************************************************************************
SHIFT_MO	macro			; \1 = groups (4/5), \2 = 0 mask, 4 dots
	move.l	a1,a6
	move.l	\2(a0),d0
	move.l	\2+8(a0),d1
	move.l	\2+16(a0),d2
	move.l	\2+24(a0),d3
	move.l	\2+32(a0),d4
	ifeq	\2
	not.l	d0
	not.l	d1
	not.l	d2
	not.l	d3
	not.l	d4
	endc
	moveq	#8-1,d7
.s\@:	move.l	d0,\2(a6)
	move.l	d1,\2+8(a6)
	move.l	d2,\2+16(a6)
	move.l	d3,\2+24(a6)
	ifeq	\1-5
	move.l	d4,\2+32(a6)
	endc
	add.l	a5,a6
	rept	2
	ifeq	\2
	move.w	#$10,ccr		; X: a one comes in
	roxr.l	#1,d0
	else
	lsr.l	#1,d0
	endc
	roxr.l	#1,d1
	roxr.l	#1,d2
	roxr.l	#1,d3
	ifeq	\1-5
	roxr.l	#1,d4
	endc
	endr
	dbf	d7,.s\@
	endm

Fairy_shift_step:
	movem.l	d0-d7/a0-a1/a5-a6,-(sp)
	moveq	#0,d0
	move.w	Shift_row,d0
	addq.w	#1,Shift_row
	lea	St_fairy,a0
	move.w	d0,d1
	mulu	#ST_FAIRY_GROUPS*8,d1
	add.l	d1,a0
	divu	#ST_FAIRY_ROWS,d0	; row : frame
	lea	St_fairy_groups,a1
	moveq	#0,d5
	move.b	0(a1,d0.w),d5
	move.w	d5,d1
	mulu	#ST_FAIRY_ROWS*8,d1
	move.l	d1,a5			; from one shift to the next
	move.w	d0,d1
	lsl.w	#5,d1			; frame * 8 shifts * 4
	lea	Fairy_shifts,a1
	move.l	0(a1,d1.w),a1
	swap	d0
	mulu	d5,d0
	lsl.l	#3,d0
	add.l	d0,a1			; the row
	cmp.w	#5,d5
	beq.w	.five
	SHIFT_MO 4,0
	SHIFT_MO 4,4
	bra.w	.done
.five:	SHIFT_MO 5,0
	SHIFT_MO 5,4
.done:
	movem.l	(sp)+,d0-d7/a0-a1/a5-a6
	rts

; ***************************************************************************
; Fairy_draw -- the fairy into the work screen, once a frame, as the colour
; ST's: frame and place from the sprite pointers and control words level3
; wrote.  Her data start two dots left of and one above her first point.
; Clipped below by lines, at the sides (she flies in and out) by words.
; ***************************************************************************
Fairy_draw:
	movem.l	d0-d7/a0-a3,-(sp)
	cmp.w	#ST_FAIRY_FRAMES*ST_FAIRY_ROWS,Shift_row
	bcs	.out			; not preshifted yet (or no memory)
	tst.l	Fairy_buffer
	beq	.out
	move.l	Amiga_register+AR_SPR0PT,d0
	move.l	d0,a0
	sub.l	#elfe,d0
	bcs	.out
	cmp.l	#ST_FAIRY_FRAMES*ST_FAIRY_FRAME,d0
	bcc	.out
	divu	#ST_FAIRY_FRAME,d0
	move.l	d0,d1
	swap	d1
	tst.w	d1
	bne	.out			; not the start of a frame
	move.w	(a0),d1
	move.w	2(a0),d2
	moveq	#0,d3
	move.b	d1,d3			; HSTART 1-8
	add.w	d3,d3
	btst	#0,d2
	beq.b	.h0
	addq.w	#1,d3
.h0:	sub.w	#$80+1,d3		; x of the data's first dot
	lsr.w	#8,d1			; VSTART
	btst	#2,d2
	beq.b	.v8
	bset	#8,d1
.v8:	sub.w	#$28+AMIGA_FIRST,d1	; the line of her row 0
	cmp.w	#ST_SPLIT,d1
	blt	.out			; (the build checks the flight path)
	add.w	d1,d1
	subq.w	#1,d1			; the first dot row
	move.w	#2*ST_SHOWN,d5
	sub.w	d1,d5
	ble	.out
	cmp.w	#ST_FAIRY_ROWS,d5
	bls.b	.rows
	move.w	#ST_FAIRY_ROWS,d5
.rows:	subq.w	#1,d5			; dot rows drawn - 1
	move.l	St_work,a2
	mulu	#MO_HALF,d1
	add.l	d1,a2
	lea	St_fairy_groups,a1
	moveq	#0,d6
	move.b	0(a1,d0.w),d6		; longs a row
	moveq	#7,d7
	and.w	d3,d7			; the shift
	lsl.w	#3,d0
	add.w	d7,d0
	lsl.w	#2,d0
	lea	Fairy_shifts,a1
	move.l	0(a1,d0.w),a1
	asr.w	#3,d3			; the first word
	move.w	d3,d0
	add.w	d0,d0
	add.w	d0,a2
	tst.w	d3
	bmi.b	.clip
	move.w	d6,d0
	add.w	d0,d0
	add.w	d3,d0
	cmp.w	#ST_WORDS,d0
	bhi.b	.clip
	cmp.w	#5,d6
	beq.b	.five
.r4:
	rept	4
	move.l	(a1)+,d0
	and.l	(a2),d0
	or.l	(a1)+,d0
	move.l	d0,(a2)+
	endr
	lea	MO_HALF-16(a2),a2
	dbf	d5,.r4
	bra	.out
.five:
	rept	5
	move.l	(a1)+,d0
	and.l	(a2),d0
	or.l	(a1)+,d0
	move.l	d0,(a2)+
	endr
	lea	MO_HALF-20(a2),a2
	dbf	d5,.five
	bra.b	.out
	; ---- partly outside: the words i with 0 <= d3+i < 40 ----
.clip:	moveq	#0,d1			; the first
	tst.w	d3
	bpl.b	.c1
	sub.w	d3,d1
.c1:	moveq	#ST_WORDS,d2		; behind the last
	sub.w	d3,d2
	move.w	d6,d0
	add.w	d0,d0
	cmp.w	d0,d2
	ble.b	.c2
	move.w	d0,d2
.c2:	sub.w	d1,d2			; words a row
	ble.b	.out
	subq.w	#1,d2
	lsl.w	#3,d6			; the data's row
	moveq	#1,d7
	and.w	d1,d7
	lsl.w	#2,d7
	addq.w	#2,d7			; 2 from a long's first word, 6 from its second
	add.w	d1,d1
	add.w	d1,a2
	move.w	d1,d0
	add.w	d0,d0			; 4 * i
	btst	#1,d1
	beq.b	.c3
	subq.w	#2,d0
.c3:	add.w	d0,a1
.cr:	move.l	a1,a0
	move.l	a2,a3
	move.w	d7,d3
	move.w	d2,d4
.cw:	move.w	(a0),d0
	and.w	(a3),d0
	or.w	4(a0),d0
	move.w	d0,(a3)+
	add.w	d3,a0
	eor.w	#4,d3
	dbf	d4,.cw
	add.w	d6,a1
	lea	MO_HALF(a2),a2
	dbf	d5,.cr
.out:	movem.l	(sp)+,d0-d7/a0-a3
	rts

; ***************************************************************************
; Plot_setup -- the hooks for Thalion's sparks (make_funkel, plot_5p2).
; Plot_table: for each byte of workbase from row 134 on, the offset of the
; same 8 points (a word) from Plot_target.  plot_jmptab: per Amiga colour the
; routine of its brightness (Dust_levels).
; ***************************************************************************
Plot_setup:
	lea	Plot_table,a0
	moveq	#0,d0			; offset of the line
	move.w	#AMIGA_ROWS-SPLIT_ROW-1,d7
.z:	moveq	#planes-1,d6
.e:	move.w	d0,d1
	moveq	#bpscanl/planes-1,d5
.b:	move.w	d1,(a0)+
	addq.w	#2,d1
	dbf	d5,.b
	dbf	d6,.e
	add.w	#ST_LINE,d0
	dbf	d7,.z
	lea	plot_jmptab,a0
	lea	Dust_levels,a1
	lea	Plot_routines,a2
	moveq	#32-1,d7
.j:	moveq	#0,d0
	move.b	(a1)+,d0
	lsl.w	#2,d0
	move.l	0(a2,d0.w),(a0)+
	dbf	d7,.j
	rts

; Plot_mo0..3 -- for .plot00-.plot31: a0 = byte in workbase, d0 = its points
; (one or two side by side).  White as \2 and \3 say (the upper and lower
; dots of a point), a black rim.  The rim stays within the word: where a
; spark spans two bytes, plot_5p2 calls twice, and the second call must
; leave the first one's dots.  All registers stay.
PLOT_MO	macro
Plot_mo\1:
	movem.l	d1-d3/a0,-(sp)
	move.l	a0,d2
	sub.l	#Amiga_screen+SPLIT_ROW*bpscanl,d2
	cmp.l	#PLOT_BYTES,d2
	bcc.b	.out\@
	add.l	d2,d2
	lea	Plot_table,a0
	move.w	0(a0,d2.l),d2
	moveq	#0,d3
	move.b	d0,d3
	add.w	d3,d3
	lea	Double_table,a0
	move.w	0(a0,d3.w),d3		; the points' dots
	move.l	Plot_target,a0
	add.w	d2,a0
	move.w	d3,d1			; what stays
	add.w	d1,d1
	or.w	d3,d1
	move.w	d3,d2
	lsr.w	#1,d2
	or.w	d2,d1
	not.w	d1
	and.w	d1,-MO_HALF(a0)
	and.w	d1,2*MO_HALF(a0)
	move.w	(a0),d2
	and.w	d1,d2
	and.w	MO_HALF(a0),d1
	move.w	d3,-(sp)
	and.w	#\2,d3
	or.w	d3,d2
	move.w	(sp)+,d3
	and.w	#\3,d3
	or.w	d3,d1
	move.w	d2,(a0)
	move.w	d1,MO_HALF(a0)
.out\@:	movem.l	(sp)+,d1-d3/a0
	rts
	endm

	PLOT_MO	0,$AAAA,0
	PLOT_MO	1,$AAAA,$5555
	PLOT_MO	2,$FFFF,$AAAA
	PLOT_MO	3,$FFFF,$FFFF

Plot_routines:
	dc.l	Plot_mo0,Plot_mo1,Plot_mo2,Plot_mo3

; Blitter_wait -- waitblit: Thalion's own blits are not called here (Dust_st,
; Magic_st).
Blitter_wait:
	rts

; ***************************************************************************
; Fairy_vbl -- the VBL.  The SM124 shows 71.47 frames a second, Thalion
; counts 50: Thalion's VBL (level3, FAIRY.S, ends with rte) comes in 50 of
; 71.47 of them.
; ***************************************************************************
Fairy_vbl:
	addq.l	#1,FRCLOCK.w		; TOS waits on it, after bombs too (T16)
	ifd	ABSTURZTEST
	addq.l	#1,Absturz_zaehler
	endc
	move.l	d0,-(sp)
	move.l	Display_next,d0
	beq.b	.none			; no screen chosen yet
	lsr.w	#8,d0
	move.b	d0,VBASE_MID.w
	swap	d0
	move.b	d0,VBASE_HIGH.w
.none:	move.l	(sp)+,d0
	add.w	#45849,Vbl_share	; 65536 * 50 / 71.47
	bcs.b	.thalion
	rte
.thalion:
	jmp	level3

	SECTION	Fee_bss,bss
Vbl_share:		ds.w	1	; carries when Thalion's VBL is due
Fade_level:		ds.w	1	; 0 black .. 16 all of the picture
	SECTION	Fee_code,code
