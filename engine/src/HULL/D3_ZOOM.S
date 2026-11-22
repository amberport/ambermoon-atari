; ***************************************************************************
; D3_ZOOM.S -- objects of the 3D view: draw_zoomshape and its loops (D12).
; Falcon Tempo's file (E31, 2026-11-18, cut out of D3_WALLS.S).  Unit
; "bibliothek" (engine.s), included by D3_WALLS.S.
; ***************************************************************************

; ***************************************************************************
; Objects: draw_zoomshape (D12).
;
; DEVIATION (goal 1), docs/17-deviations.md D12: our loops instead of
; Thalion's for the objects of the 3D view.  The picture stays the same,
; point for point (D3CHECK, D3_FRAME.S, compares whole frames).
;
; **What stays Thalion's:** our draw_zoomshape replaces Thalion's whole (it
; takes Thalion's name, am2cpu_3d.py UMBENENNEN); its head does what
; Thalion's does, instruction for instruction (clipping, the step tables,
; draw_zoomshape_steps stays Thalion's code).  Behind the head three loops
; are ours, all planar on Thalion's block (on the ST E12's copy):
; - Zoom_small, an object drawn smaller than its source (or as large),
;   straight into the 3D buffer (Thalion's draw_zoomshape_small);
; - Zoom_columns, an enlarged object's horizontal step: each source row
;   scaled across into zoom_screen (72 bytes a row; Thalion's
;   draw_zoomshape_hscale);
; - Zoom_copy, behind it the mask of a see-through object and the copy down
;   into the 3D buffer (Thalion's draw_zoomshape_hdone).
; An object is enlarged when it is taller on the screen than in its graphic.
; Thalion's draw_zoomshape stays in the program unchanged
; (draw_zoomshape_thalion: D3_thalion, D3CHECK).
;
; **Why:** with an object close by Thalion's horizontal step is the largest
; item of a 3D frame on the ST, up to 0.5 M cycles at 99 a point (docs/05c,
; "Objects in 3D"); the shrunk way costs about 100 a point.
;
; **How (Zoom_columns).**  Enlarged, neighbouring destination columns mostly take the same
; source column.  Such a run, as far as it stays in one longword, is one
; segment: per row one fetch, one shift, one mask, the bit spread over the
; run, and one write.  The first segment of a longword moves, the others or.
; The bits of a longword outside the object's columns become 0, where Thalion
; leaves what was there; the mask and the copy never take them (edge masks).
;
; IN (Zoom_columns, from the head of draw_zoomshape): a0 source at the first visible
;   row, a1 zoom_screen at the longword of the rightmost column, a2 column
;   steps (Am2cpu_9_0E29C), a5.w source bytes per row, d3.w bit number of
;   the rightmost column, d4 its mask in all four bytes.
; OUT: on to Zoom_copy; registers do not matter there (it loads what it
;   needs).
; ***************************************************************************

	SECTION	Fast_BSS,bss
zc_rows:	ds.w	1		; source rows - 1 (dbf)
zc_cols:	ds.w	1		; destination columns still to come
zc_bit:		ds.w	1		; the next segment's first bit
zc_first:	ds.b	1		; $FF: the next segment opens a longword
	even

	SECTION	Program,code

; Thalion's variables of draw_zoomshape (1.20 names, docs/02 A7)
ZC_SW		equ	Am2cpu_9_0E27C	; source width
ZC_SH		equ	Am2cpu_9_0E27E	; source height
ZC_X		equ	Am2cpu_9_0E278	; destination x, clipped
ZC_W		equ	Am2cpu_9_0E286	; destination columns, clipped
ZC_TOP		equ	Am2cpu_9_0E28A	; source rows cut at the top
ZC_RIGHT	equ	Am2cpu_9_0E28E	; source columns cut at the right
ZC_BOTTOM	equ	Am2cpu_9_0E290	; source rows cut at the bottom
ZC_VARS_END	equ	Am2cpu_9_0E51C+2*WC_BUFFER_ROWS	; behind the row steps

; ---------------------------------------------------------------------------
; draw_zoomshape and Zoom_columns (see above).
; ---------------------------------------------------------------------------
; ZC_DONE -- on to the vertical copy (Zoom_copy); in the measuring build to
; the clock first (Zoom_columns).
ZC_DONE	MACRO
	IFD	FRAME_CLOCK
	rts
	ELSE
	jmp	Zoom_copy
	ENDC
	ENDM

	IFD	FRAME_CLOCK
	ENDC

; ***************************************************************************
; draw_zoomshape -- one object into the 3D buffer, in place of Thalion's
;   draw_zoomshape (AM2_CPU; Thalion's piece is draw_zoomshape_thalion,
;   am2cpu_3d.py UMBENENNEN).  Called from Thalion's make_3dzoom2 (3D_MAP.S,
;   "jsr draw_zoomshape").
;
; Thalion's head, instruction for instruction (AM2_CPU 0:$2A036 of 1.20):
; the object's place and sizes, clipped against cx1/cx2/cy1/cy2.  An object
; drawn smaller than its source goes on in Zoom_small; an enlarged one gets
; Thalion's step tables (draw_zoomshape_steps) and its start in zoom_screen
; as Thalion's, then our horizontal scaling (Zoom_columns), then our
; vertical copy (Zoom_copy).  D9: while a floor or ceiling waits for the walls,
; Floor_zoom gives it the cover first (D3_FLOOR.S).
;
; IN: Thalion's contract (d0/d1 place, d2, d4/d5 source size, d6/d7 size on
;   screen, a0 graphics).  OUT: nothing; Thalion keeps no registers.
; ***************************************************************************
dz_out:	rts				; draw_zoomshape: nothing visible

draw_zoomshape:
	D3_ENTRY			; the frame start (D3_FRAME.S)
	move.l	sp,fl_caller		; D9: make_3dzoom2's frame (Floor_zoom)
	IFD	FRAME_CLOCK		; measuring build: section 9 (FRAME_CLOCK.S)
	FC_DIRECT	9,dz_timed
dz_timed:
	ENDC
	IFD	D3_WAYS			; Thalion's way (D3_FRAME.S)
	tst.b	D3_thalion
	beq.s	dz_ours
	IFD	D3CHECK
	addq.l	#1,d3c_ways+4
	ENDC
	jmp	draw_zoomshape_thalion
dz_ours:
	ENDC
	move.w	d0,Am2cpu_9_0E278
	tst.b	fl_pending		; D9: a surface waits for the walls
	beq.s	dz_floor
	jsr	Floor_zoom		; (D3_FLOOR.S) all registers stay
dz_floor:
	move.w	d1,Am2cpu_9_0E27A
	move.w	d2,Am2cpu_9_0E294
	move.w	d4,Am2cpu_9_0E27C
	move.w	d5,Am2cpu_9_0E27E
	move.l	a0,Am2cpu_9_0E298
	move.w	d7,d0
	move.w	d6,d7
	move.w	d0,Am2cpu_9_0E280
	move.w	d7,Am2cpu_9_0E282
	clr.w	Am2cpu_9_0E292
	clr.w	Am2cpu_9_0E290
	move.w	Am2cpu_9_0E278,d2	; left
	sub.w	cx1,d2
	bpl.s	dz_1
	add.w	d2,d7
	ble	dz_out
	move.w	cx1,Am2cpu_9_0E278
	neg.w	d2
	mulu.w	Am2cpu_9_0E27C,d2
	divu.w	Am2cpu_9_0E282,d2
	and.w	#-16,d2
	move.w	d2,Am2cpu_9_0E292
dz_1:	move.w	Am2cpu_9_0E27A,d2	; bottom
	add.w	d0,d2
	subq.w	#1,d2
	sub.w	cy2,d2
	ble.s	dz_2
	sub.w	d2,d0
	ble	dz_out
	mulu.w	Am2cpu_9_0E27E,d2
	divu.w	Am2cpu_9_0E280,d2
	move.w	d2,Am2cpu_9_0E290
dz_2:	clr.w	Am2cpu_9_0E28C
	clr.w	Am2cpu_9_0E288
	move.w	Am2cpu_9_0E27A,d2	; top
	sub.w	cy1,d2
	bpl.s	dz_3
	add.w	d2,d0
	ble	dz_out
	neg.w	d2
	move.w	d2,Am2cpu_9_0E288
	clr.w	Am2cpu_9_0E27A
dz_3:	move.w	Am2cpu_9_0E278,d2	; right
	add.w	d7,d2
	subq.w	#1,d2
	sub.w	cx2,d2
	ble.s	dz_4
	sub.w	d2,d7
	ble	dz_out
	move.w	d2,Am2cpu_9_0E28C
dz_4:	move.w	d0,Am2cpu_9_0E284
	move.w	d7,Am2cpu_9_0E286
	move.w	Am2cpu_9_0E280,d0
	cmp.w	Am2cpu_9_0E27E,d0
	bgt.s	dz_enlarged
	bra	Zoom_small		; smaller than the source
dz_enlarged:
	move.w	#72,Am2cpu_9_0E296
	jsr	draw_zoomshape_steps
	movea.l	Am2cpu_9_0E298,a0
	movea.l	zoom_screen,a1
	lea	Am2cpu_9_0E29C,a2
	move.w	Am2cpu_9_0E27C,d5
	and.w	#-16,d5
	lsr.w	#1,d5
	movea.w	d5,a5
	mulu.w	Am2cpu_9_0E28A,d5
	adda.w	d5,a0
	moveq	#0,d3
	move.w	Am2cpu_9_0E278,d0
	and.w	#7,d0
	add.w	Am2cpu_9_0E286,d0
	subq.w	#1,d0
	moveq	#7,d3
	and.w	d0,d3
	sub.w	d3,d0
	lsr.w	#1,d0
	adda.w	d0,a1
	eor.w	#7,d3
	moveq	#1,d4
	lsl.w	d3,d4
	move.w	d4,d0
	lsl.l	#8,d4
	move.b	d0,d4
	lsl.l	#8,d4
	move.b	d0,d4
	lsl.l	#8,d4
	move.b	d0,d4
	; on into the horizontal scaling

Zoom_columns:
	IFD	FRAME_CLOCK		; measuring build: section 19 (FRAME_CLOCK.S)
	bsr	zc_timed
	jmp	Zoom_copy
zc_timed:
	FC_DIRECT	19,zc_body
zc_body:
	ENDC
	bsr	zoom_ours
	ZC_DONE

; zc_thalion_regs -- d5 and d6 as Thalion sets them for his step.
zc_thalion_regs:
	move.w	ZC_SH,d5
	sub.w	ZC_TOP,d5
	sub.w	ZC_BOTTOM,d5
	moveq	#0,d6
	move.w	ZC_SW,d6
	subq.w	#1,d6
	sub.w	ZC_RIGHT,d6
	rts

; ---------------------------------------------------------------------------
; zoom_ours -- the step, by segments.  Registers outside the loops: a0
; source row 0, a1 the longword of this segment in row 0, a2 column steps,
; a5 source row bytes, a6 the loop table, d3 bit number of the segment's
; first (rightmost) column, d6 its source column.
; In the loops: d0 point, d1 shift, d2 the segment's first bit in all four
; bytes, d4 spread, d5 the run's bits (5 or more columns), d7 rows, a3
; source, a4 zoom_screen.
; ---------------------------------------------------------------------------
zoom_ours:
	move.w	ZC_SH,d0
	sub.w	ZC_TOP,d0
	sub.w	ZC_BOTTOM,d0
	subq.w	#1,d0
	bmi	zc_out			; no row (Thalion's dbf would run 65536)
	move.w	d0,zc_rows
	move.w	ZC_SW,d6
	subq.w	#1,d6
	sub.w	ZC_RIGHT,d6		; source column of the rightmost column
	move.w	ZC_W,zc_cols
	st	zc_first
	lea	zc_tab(pc),a6
zc_segment:
	; the segment: further columns in this longword whose source column
	; stays the same (step 0) or is the next one (step 1)
	moveq	#1,d1			; d1 = columns of the segment
	move.w	(a2)+,d0		; step behind its first column
	move.w	d0,d7			; the steps, summed
	move.w	d0,d5			; its kind: step 0 or 1
	cmp.w	#1,d5
	bhi.s	zc_seg_end		; 2 or more: a column alone
	move.w	zc_cols,d2
zc_seg:
	cmp.w	d2,d1
	bge.s	zc_seg_end		; no column left
	cmp.w	d5,d0
	bne.s	zc_seg_end		; another step
	move.w	d3,d4
	add.w	d1,d4
	cmp.w	#8,d4
	bge.s	zc_seg_end		; the next longword
	addq.w	#1,d1
	move.w	(a2)+,d0
	add.w	d0,d7
	bra.s	zc_seg
zc_seg_end:
	move.w	d6,d4			; source column of the segment's first
	sub.w	d7,d6			; ... and of the next segment's
	moveq	#7,d0
	and.w	d4,d0
	sub.w	d0,d4
	lsr.w	#1,d4
	moveq	#0,d7
	move.w	d4,d7			; unsigned, as Thalion adds it
	lea	0(a0,d7.l),a3		; its longword in the first row
	eor.w	#7,d0			; d0 = bit number of the source point
	move.w	d3,d7
	add.w	d1,d7
	move.w	d7,zc_bit		; the next segment's first bit
	sub.w	d1,zc_cols
	cmp.w	#2,d1
	blt.s	zc_same			; one column
	tst.w	d5
	bne	zc_span
; ---- the same source point: shift, mask, spread over the columns ----
zc_same:
	sub.w	d3,d0			; shift right by d0 (left if < 0)
	move.l	#$01010101,d2
	lsl.l	d3,d2			; the segment's first bit
	moveq	#4,d4
	cmp.w	d4,d1
	bgt.s	zc_s1			; 5 or more columns
	move.w	d1,d4
	subq.w	#1,d4
zc_s1:	lsl.w	#2,d4
	tst.w	d0
	bpl.s	zc_s2
	neg.w	d0
	addq.w	#2,d4
zc_s2:	cmp.w	#5,d1
	blt.s	zc_go
	bsr	zc_bits			; d5 = the columns' bits
	bra.s	zc_go
; ---- consecutive source points: one or two longwords, shifted ----
zc_span:
	bsr	zc_bits
	move.w	d0,d7
	sub.w	d3,d0			; shift right by d0 (left if < 0)
	bmi.s	zc_sp_left
	add.w	d1,d7
	subq.w	#1,d7
	cmp.w	#7,d7
	bgt.s	zc_sp_two		; reaches into the longword to the left
	moveq	#20,d4
	bra.s	zc_go
zc_sp_left:
	neg.w	d0
	moveq	#22,d4
	bra.s	zc_go
zc_sp_two:
	moveq	#-1,d2
	lsr.b	d0,d2			; the right longword's bits in a byte
	move.b	d2,d7
	lsl.w	#8,d2
	move.b	d7,d2
	move.w	d2,d7
	swap	d2
	move.w	d7,d2
	moveq	#8,d3
	sub.w	d0,d3			; the left one shifts left by 8 - d0
	moveq	#24,d4
zc_go:	tst.b	zc_first
	bne.s	zc_g1
	addq.w	#1,d4
zc_g1:	add.w	d4,d4
	move.w	d0,d1
	move.l	a1,a4
	move.w	zc_rows,d7
	move.w	0(a6,d4.w),d4
	jsr	0(a6,d4.w)
	move.w	zc_bit,d3
	sf	zc_first
	cmp.w	#8,d3
	blt.s	zc_g2
	moveq	#0,d3			; on in the longword to the left
	subq.l	#4,a1
	st	zc_first
zc_g2:	tst.w	zc_cols
	bgt	zc_segment
zc_out:	rts

; zc_bits -- d5 = the bits of d1 columns from bit d3, in all four bytes.
zc_bits:
	moveq	#1,d5
	lsl.w	d1,d5
	subq.w	#1,d5
	lsl.w	d3,d5
	move.b	d5,d7
	lsl.w	#8,d5
	move.b	d7,d5
	move.w	d5,d7
	swap	d5
	move.w	d7,d5
	rts

; ZC_LOOP -- the rows of one segment.  \1 lsr or lsl, \2 the run's length
; (1-4, 5 for 5 to 8 columns), \3 move or or.
ZC_LOOP	MACRO
zcl\@:	move.l	(a3),d0
	\1.l	d1,d0
	and.l	d2,d0
	IFGE	\2-2
	move.l	d0,d4			; the point to the next column
	add.l	d4,d4
	or.l	d4,d0
	ENDC
	IFEQ	\2-3
	move.l	d0,d4
	add.l	d4,d4
	or.l	d4,d0
	ENDC
	IFGE	\2-4
	move.l	d0,d4			; ... to the next two
	lsl.l	#2,d4
	or.l	d4,d0
	ENDC
	IFEQ	\2-5
	move.l	d0,d4			; ... to the next four, then cut
	lsl.l	#4,d4
	or.l	d4,d0
	and.l	d5,d0
	ENDC
	\3.l	d0,(a4)
	lea	WC_ROW_BYTES(a4),a4
	adda.w	a5,a3
	dbf	d7,zcl\@
	rts
	ENDM

; ZC_SPAN -- the rows of consecutive source points in one longword.  \1
; lsr or lsl, \2 move or or.
ZC_SPAN	MACRO
zcs\@:	move.l	(a3),d0
	\1.l	d1,d0
	and.l	d5,d0
	\2.l	d0,(a4)
	lea	WC_ROW_BYTES(a4),a4
	adda.w	a5,a3
	dbf	d7,zcs\@
	rts
	ENDM

; ZC_TWO -- the same, from this source longword and the one to the left:
; ((right >> d1) and d2) or ((left << d3) and not d2), then the columns' bits.
ZC_TWO	MACRO
zct\@:	move.l	(a3),d0
	lsr.l	d1,d0
	move.l	-4(a3),d4
	lsl.l	d3,d4
	eor.l	d4,d0
	and.l	d2,d0
	eor.l	d4,d0
	and.l	d5,d0
	\1.l	d0,(a4)
	lea	WC_ROW_BYTES(a4),a4
	adda.w	a5,a3
	dbf	d7,zct\@
	rts
	ENDM

zc_tab:
	dc.w	zc_1rm-zc_tab,zc_1ro-zc_tab,zc_1lm-zc_tab,zc_1lo-zc_tab
	dc.w	zc_2rm-zc_tab,zc_2ro-zc_tab,zc_2lm-zc_tab,zc_2lo-zc_tab
	dc.w	zc_3rm-zc_tab,zc_3ro-zc_tab,zc_3lm-zc_tab,zc_3lo-zc_tab
	dc.w	zc_4rm-zc_tab,zc_4ro-zc_tab,zc_4lm-zc_tab,zc_4lo-zc_tab
	dc.w	zc_5rm-zc_tab,zc_5ro-zc_tab,zc_5lm-zc_tab,zc_5lo-zc_tab
	dc.w	zc_rm-zc_tab,zc_ro-zc_tab,zc_lm-zc_tab,zc_lo-zc_tab
	dc.w	zc_tm-zc_tab,zc_to-zc_tab
zc_1rm:	ZC_LOOP	lsr,1,move
zc_1ro:	ZC_LOOP	lsr,1,or
zc_1lm:	ZC_LOOP	lsl,1,move
zc_1lo:	ZC_LOOP	lsl,1,or
zc_2rm:	ZC_LOOP	lsr,2,move
zc_2ro:	ZC_LOOP	lsr,2,or
zc_2lm:	ZC_LOOP	lsl,2,move
zc_2lo:	ZC_LOOP	lsl,2,or
zc_3rm:	ZC_LOOP	lsr,3,move
zc_3ro:	ZC_LOOP	lsr,3,or
zc_3lm:	ZC_LOOP	lsl,3,move
zc_3lo:	ZC_LOOP	lsl,3,or
zc_4rm:	ZC_LOOP	lsr,4,move
zc_4ro:	ZC_LOOP	lsr,4,or
zc_4lm:	ZC_LOOP	lsl,4,move
zc_4lo:	ZC_LOOP	lsl,4,or
zc_5rm:	ZC_LOOP	lsr,5,move
zc_5ro:	ZC_LOOP	lsr,5,or
zc_5lm:	ZC_LOOP	lsl,5,move
zc_5lo:	ZC_LOOP	lsl,5,or
zc_rm:	ZC_SPAN	lsr,move
zc_ro:	ZC_SPAN	lsr,or
zc_lm:	ZC_SPAN	lsl,move
zc_lo:	ZC_SPAN	lsl,or
zc_tm:	ZC_TWO	move
zc_to:	ZC_TWO	or

; ZS_COLUMNS -- the columns from right to left.  \1 0 opaque, 1 see-through.
; A column whose next one cannot join it runs as Thalion's (d4 its bit,
; d2 not d4); a segment of two or more: d2 its bits, d4 not d2 in the
; loop, d4 made again from d3 behind it; see-through, the fold takes d3 and
; d4 (d3 kept in a6).  d5 rows in the loops.
ZS_COLUMNS	MACRO
zsc\@:	move.l	d6,d0			; source column of the segment's first
	move.w	(a2)+,d1
	sub.w	d1,d6
	moveq	#7,d5
	and.w	d0,d5
	sub.w	d5,d0
	lsr.w	#1,d0
	add.l	a0,d0
	movea.l	d0,a3			; its source longword in the first row
	eor.w	#7,d5
	sub.w	d3,d5			; shift right by d5 (left if < 0)
	move.l	d4,d2			; the segment's bits
zse\@:	cmp.w	#1,d1			; the next column joins: step 1,
	bne.s	zsg\@
	tst.w	d7			;  a column left,
	beq.s	zsg\@
	cmp.w	#7,d3			;  the destination longword goes on,
	beq.s	zsg\@
	move.w	d6,d0
	not.w	d0
	and.w	#7,d0			;  and the source longword too
	beq.s	zsg\@
	addq.w	#1,d3
	add.l	d4,d4
	or.l	d4,d2
	subq.w	#1,d7
	move.w	(a2)+,d1
	sub.w	d1,d6
	bra.s	zse\@
zsg\@:	move.l	a1,a4
	lea	Am2cpu_9_0E51C,a5	; row steps
	move.w	d5,d1
	move.w	zc_rows,d5
	cmp.l	d2,d4
	bne	zsm\@
	; ---- one column: Thalion's loop ----
	move.l	d4,d2
	not.l	d2
	tst.w	d1
	bmi.s	zl1\@
zr1\@:	move.l	(a3),d0
	lsr.l	d1,d0
	and.l	d4,d0
	IFNE	\1
	beq.s	zr1n\@
	ENDC
	and.l	d2,(a4)
	or.l	d0,(a4)
zr1n\@:	adda.w	(a5)+,a3
	lea	72(a4),a4
	dbf	d5,zr1\@
	bra	zsd\@
zl1\@:	neg.w	d1
zl1l\@:	move.l	(a3),d0
	lsl.l	d1,d0
	and.l	d4,d0
	IFNE	\1
	beq.s	zl1n\@
	ENDC
	and.l	d2,(a4)
	or.l	d0,(a4)
zl1n\@:	adda.w	(a5)+,a3
	lea	72(a4),a4
	dbf	d5,zl1l\@
	bra	zsd\@
	; ---- a segment: one fetch, shift and mask for its columns ----
zsm\@:	IFEQ	\1
	move.l	d2,d4
	not.l	d4
	tst.w	d1
	bmi.s	zsl\@
zsr\@:	move.l	(a3),d0
	lsr.l	d1,d0
	and.l	d2,d0
	and.l	d4,(a4)
	or.l	d0,(a4)
	adda.w	(a5)+,a3
	lea	72(a4),a4
	dbf	d5,zsr\@
	bra.s	zsb\@
zsl\@:	neg.w	d1
zsll\@:	move.l	(a3),d0
	lsl.l	d1,d0
	and.l	d2,d0
	and.l	d4,(a4)
	or.l	d0,(a4)
	adda.w	(a5)+,a3
	lea	72(a4),a4
	dbf	d5,zsll\@
	ELSE
	movea.w	d3,a6
	tst.w	d1
	bmi.s	zsl\@
zsr\@:	move.l	(a3),d0
	lsr.l	d1,d0
	and.l	d2,d0
	beq.s	zsrn\@			; all four bits 0: the buffer stays
	move.l	d0,d4			; the points that are set, in all bytes
	swap	d4
	or.l	d0,d4
	move.l	d4,d3
	ror.l	#8,d3
	or.l	d3,d4
	not.l	d4
	and.l	d4,(a4)
	or.l	d0,(a4)
zsrn\@:	adda.w	(a5)+,a3
	lea	72(a4),a4
	dbf	d5,zsr\@
	bra.s	zsa\@
zsl\@:	neg.w	d1
zsll\@:	move.l	(a3),d0
	lsl.l	d1,d0
	and.l	d2,d0
	beq.s	zsln\@
	move.l	d0,d4
	swap	d4
	or.l	d0,d4
	move.l	d4,d3
	ror.l	#8,d3
	or.l	d3,d4
	not.l	d4
	and.l	d4,(a4)
	or.l	d0,(a4)
zsln\@:	adda.w	(a5)+,a3
	lea	72(a4),a4
	dbf	d5,zsll\@
zsa\@:	move.w	a6,d3
	ENDC
zsb\@:	move.l	#$01010101,d4		; the last column's bit again
	lsl.l	d3,d4
zsd\@:	addq.w	#1,d3			; the next column, as Thalion's
	add.l	d4,d4
	bcc.s	zsx\@
	move.l	#$01010101,d4
	moveq	#0,d3
	subq.l	#4,a1
zsx\@:	dbf	d7,zsc\@
	rts
	ENDM

; ***************************************************************************
; Zoom_small -- an object drawn smaller than its source (or as large), from
;   the head of draw_zoomshape (D12, E31 phase 3).
;
; Thalion's way (draw_zoomshape_small, AM2_CPU 0:$2A13E of 1.20) writes
; straight into the 3D buffer, one destination column after the other and
; each point on its own: fetch the source longword, shift the point onto
; the column's bit, and.l/or.l into the buffer (about 100 cycles a point on
; the 68000).  A see-through object (Am2cpu_9_0E294 not 0) leaves a point
; whose four bits are 0; an opaque one writes it.
;
; **How.**  Destination columns that take consecutive source columns (step
; 1), as far as they stay in one destination and one source longword, are
; one segment: per row one fetch, one shift and one mask for all of them,
; then the buffer once.  See-through, a segment of two or more columns
; folds its four plane bytes into the mask of the points that are set
; (swap, or, ror #8, or); one column alone needs no fold.  The picture is
; Thalion's point for point (D3CHECK).
;
; Thalion's head of the small way comes first, instruction for instruction
; (the step tables, the source and buffer places).
;
; Registers outside the loops: a0 source row 0, a1 the buffer longword of
; the segment in its first row, a2 column steps, d3 bit number of the
; segment's first (rightmost) column, d6 its source column.  In the loops:
; d0 point, d1 shift, d2 the segment's bits in all four bytes, d4 not d2
; (or the fold), d5 fold, d7 rows, a3 source, a4 buffer, a5 row steps.
; ***************************************************************************
Zoom_small:
	move.w	ZC_SW,d0
	and.w	#-7,d0
	lsr.w	#1,d0
	move.w	d0,Am2cpu_9_0E296	; source bytes a row
	jsr	draw_zoomshape_steps
	movea.l	Am2cpu_9_0E298,a0
	movea.l	MOVEP_ptr,a1
	lea	Am2cpu_9_0E29C,a2
	move.w	ZC_SW,d5
	and.w	#-7,d5
	lsr.w	#1,d5
	mulu.w	ZC_TOP,d5
	adda.w	d5,a0
	moveq	#0,d3
	move.w	ZC_X,d0
	add.w	ZC_W,d0
	subq.w	#1,d0
	moveq	#7,d3
	and.w	d0,d3
	sub.w	d3,d0
	lsr.w	#1,d0
	move.w	Am2cpu_9_0E27A,d1
	mulu.w	#72,d1
	add.w	d1,d0
	adda.w	d0,a1
	eor.w	#7,d3
	moveq	#1,d4
	lsl.w	d3,d4
	move.w	d4,d0
	lsl.l	#8,d4
	move.b	d0,d4
	lsl.l	#8,d4
	move.b	d0,d4
	lsl.l	#8,d4
	move.b	d0,d4			; d4 = the column's bit in all four bytes
	move.w	Am2cpu_9_0E284,d5
	subq.w	#1,d5
	move.w	d5,zc_rows		; rows - 1 (dbf)
	moveq	#0,d6
	move.w	ZC_SW,d6
	subq.w	#1,d6
	sub.w	ZC_RIGHT,d6		; source column of the rightmost column
	move.w	ZC_W,d7
	subq.w	#1,d7			; columns - 1 (dbf)
	tst.w	Am2cpu_9_0E294
	bne	zs_seethrough
	ZS_COLUMNS	0
zs_seethrough:
	ZS_COLUMNS	1

; ***************************************************************************
; Zoom_copy -- an enlarged object from zoom_screen down into the 3D buffer,
;   in place of Thalion's draw_zoomshape_hdone (AM2_CPU 0:$2A3CE of 1.20).
;
; Thalion's way: a see-through object first gets its mask in zoom_screen2
; (each longword's four plane bytes or'ed, the result in all four bytes);
; then each destination row takes its source row (the row steps
; Am2cpu_9_0E51C): the first and the last longword under the edge masks,
; the longwords between them moved (opaque) or and/or'ed under the mask
; (see-through).
;
; **Ours, see-through and three or more longwords a row** (the picture
; stays Thalion's, D3CHECK):
; - No mask pass of its own: the first destination row that takes a source
;   row makes that row's mask on the way (zcp_n3), the rows taking it again
;   read it (zcp_s3).  Enlarged, rows repeat (row step 0) or go on by one.
; - The longwords between the edges by their mask: all eight points set,
;   moved; none set, the buffer stays; else and/or as Thalion's.  STE
;   counts (T115 A): 78 % set, 19 % empty, 3 % mixed; cellar 57/15/27.
; Opaque objects, and see-through ones of one or two longwords a row, go
; Thalion's way (with his mask pass).
;
; IN: Thalion's variables of the object; zoom_screen holds its rows.
; OUT: nothing; registers as Thalion leaves them do not matter.
; ***************************************************************************
; ZCP_FOLD -- the mask byte of the longword at (a4)+: its four plane bytes
;   or'ed, in d0.b (Z: no point set).
ZCP_FOLD	MACRO
	move.b	(a4)+,d0
	or.b	(a4)+,d0
	or.b	(a4)+,d0
	or.b	(a4)+,d0
	ENDM

; ZCP_SPREAD -- d0.b into all four bytes of the mask longword at (a6)+, and
;   into d1.
ZCP_SPREAD	MACRO
	move.b	d0,(a6)+
	move.b	d0,(a6)+
	move.b	d0,(a6)+
	move.b	d0,(a6)+
	move.l	-4(a6),d1
	ENDM

Zoom_copy:
	tst.w	Am2cpu_9_0E294
	beq.s	zcp_1
	move.w	ZC_X,d0
	and.w	#7,d0
	move.w	ZC_W,d4
	addq.w	#7,d4
	add.w	d0,d4
	lsr.w	#3,d4			; longwords a row
	cmp.w	#2,d4
	bhi.s	zcp_0			; wider: the mask on the way (zcp_n3)
	move.w	ZC_SH,d5
	sub.w	ZC_TOP,d5
	sub.w	ZC_BOTTOM,d5		; source rows
	bsr	zcp_mask
zcp_0:	movea.l	zoom_screen2,a3
zcp_1:	movea.l	zoom_screen,a0
	lea	Am2cpu_9_0E51C,a2	; row steps
	movea.l	MOVEP_ptr,a1
	move.w	Am2cpu_9_0E27A,d0
	mulu.w	#72,d0
	adda.l	d0,a1
	move.w	ZC_X,d0
	moveq	#7,d5
	and.w	d0,d5
	sub.w	d5,d0
	lsr.w	#1,d0
	adda.w	d0,a1			; the buffer at the first longword
	move.w	ZC_W,d0
	addq.w	#7,d0
	add.w	d5,d0
	lsr.w	#3,d0
	move.w	d0,d6			; longwords a row
	lea	zcp_edges(pc),a4
	move.w	d5,d0
	lsl.w	#2,d5
	move.l	0(a4,d5.w),d4		; left edge
	add.w	ZC_W,d0
	subq.w	#1,d0
	and.w	#7,d0
	lsl.w	#2,d0
	move.l	32(a4,d0.w),d5		; right edge
	move.w	Am2cpu_9_0E284,d7
	subq.w	#1,d7			; destination rows - 1
	tst.w	Am2cpu_9_0E294
	bne	zcp_see
	; ---- opaque ----
	subq.w	#2,d6
	bmi.s	zcp_o1
	subq.w	#1,d6
	bmi.s	zcp_o2
	move.l	d4,d2
	move.l	d5,d3
	not.l	d2
	not.l	d3
zcp_o3:	movea.l	a0,a3
	movea.l	a1,a4
	move.l	(a3)+,d0
	and.l	d4,d0
	and.l	d2,(a4)
	or.l	d0,(a4)+
	move.w	d6,d0
zcp_o4:	move.l	(a3)+,(a4)+
	dbf	d0,zcp_o4
	move.l	(a3)+,d0
	and.l	d5,d0
	and.l	d3,(a4)
	or.l	d0,(a4)+
	adda.w	(a2)+,a0
	lea	72(a1),a1
	dbf	d7,zcp_o3
	rts
zcp_o2:	move.l	d4,d2			; two longwords
	move.l	d5,d3
	not.l	d2
	not.l	d3
zcp_o5:	move.l	(a0),d0
	and.l	d4,d0
	and.l	d2,(a1)
	or.l	d0,(a1)
	move.l	4(a0),d0
	and.l	d5,d0
	and.l	d3,4(a1)
	or.l	d0,4(a1)
	adda.w	(a2)+,a0
	lea	72(a1),a1
	dbf	d7,zcp_o5
	rts
zcp_o1:	and.l	d5,d4			; one longword
	move.l	d4,d5
	not.l	d5
zcp_o6:	move.l	(a0),d0
	and.l	d4,d0
	and.l	d5,(a1)
	or.l	d0,(a1)
	adda.w	(a2)+,a0
	lea	72(a1),a1
	dbf	d7,zcp_o6
	rts
	; ---- see-through: under the mask in zoom_screen2 ----
zcp_see:
	subq.w	#2,d6
	bmi	zcp_s1
	subq.w	#1,d6
	bmi	zcp_s2
	moveq	#-1,d3			; d3.b: a full mask byte; d3: not of an empty mask
	; a row the copy takes first: its mask is made on the way (ZCP_FOLD)
zcp_n3:	movea.l	a0,a4
	movea.l	a1,a5
	movea.l	a3,a6
	ZCP_FOLD
	ZCP_SPREAD
	and.l	d4,d1
	not.l	d1
	and.l	d1,(a5)
	move.l	-4(a4),d0
	and.l	d4,d0
	or.l	d0,(a5)+
	move.w	d6,d2
zcp_n4:	ZCP_FOLD
	beq.s	zcp_n6			; no point set: the buffer stays
	cmp.b	d3,d0
	beq.s	zcp_n7			; all eight set: moved
	ZCP_SPREAD
	not.l	d1
	and.l	d1,(a5)
	move.l	-4(a4),d0
	or.l	d0,(a5)+
	dbf	d2,zcp_n4
	bra.s	zcp_n8
zcp_n6:	clr.l	(a6)+
	addq.l	#4,a5
	dbf	d2,zcp_n4
	bra.s	zcp_n8
zcp_n7:	move.l	d3,(a6)+
	move.l	-4(a4),(a5)+
	dbf	d2,zcp_n4
zcp_n8:	ZCP_FOLD
	ZCP_SPREAD
	and.l	d5,d1
	not.l	d1
	and.l	d1,(a5)
	move.l	-4(a4),d0
	and.l	d5,d0
	or.l	d0,(a5)+
	bra.s	zcp_next
	; a row taken again: its mask is in zoom_screen2
zcp_s3:	movea.l	a0,a4
	movea.l	a1,a5
	movea.l	a3,a6
	move.l	(a4)+,d0
	move.l	(a6)+,d1
	and.l	d4,d0
	and.l	d4,d1
	not.l	d1
	and.l	d1,(a5)
	or.l	d0,(a5)+
	move.w	d6,d2
zcp_s4:	move.l	(a6)+,d1
	not.l	d1
	beq.s	zcp_s6			; all eight points set: moved
	cmp.l	d3,d1
	beq.s	zcp_s7			; none set: the buffer stays
	move.l	(a4)+,d0
	and.l	d1,(a5)
	or.l	d0,(a5)+
	dbf	d2,zcp_s4
	bra.s	zcp_s8
zcp_s6:	move.l	(a4)+,(a5)+
	dbf	d2,zcp_s4
	bra.s	zcp_s8
zcp_s7:	addq.l	#4,a4
	addq.l	#4,a5
	dbf	d2,zcp_s4
zcp_s8:	move.l	(a4)+,d0
	move.l	(a6)+,d1
	and.l	d5,d0
	and.l	d5,d1
	not.l	d1
	and.l	d1,(a5)
	or.l	d0,(a5)+
zcp_next:
	move.w	(a2)+,d0		; the next row: a new source row or this one
	adda.w	d0,a0
	adda.w	d0,a3
	lea	72(a1),a1
	subq.w	#1,d7
	bmi.s	zcp_s9
	tst.w	d0
	bne	zcp_n3
	bra	zcp_s3
zcp_s9:	rts
zcp_s1:	and.l	d4,d5			; one longword
zcp_s5:	move.l	(a0),d0
	move.l	(a3),d1
	and.l	d5,d0
	and.l	d5,d1
	not.l	d1
	and.l	d1,(a1)
	or.l	d0,(a1)
	move.w	(a2)+,d0
	adda.w	d0,a0
	adda.w	d0,a3
	lea	72(a1),a1
	dbf	d7,zcp_s5
	rts
zcp_s2:	move.l	(a0),d0			; two longwords
	move.l	(a3),d1
	and.l	d4,d0
	and.l	d4,d1
	not.l	d1
	and.l	d1,(a1)
	or.l	d0,(a1)
	move.l	4(a0),d0
	move.l	4(a3),d1
	and.l	d5,d0
	and.l	d5,d1
	not.l	d1
	and.l	d1,4(a1)
	or.l	d0,4(a1)
	move.w	(a2)+,d0
	adda.w	d0,a0
	adda.w	d0,a3
	lea	72(a1),a1
	dbf	d7,zcp_s2
	rts

; zcp_mask -- each longword's mask into zoom_screen2: its four plane bytes
;   or'ed, in all four bytes.  d4 longwords, d5 rows (both not 0).
zcp_mask:
	movea.l	zoom_screen,a0
	movea.l	zoom_screen2,a1
	subq.w	#1,d4
	subq.w	#1,d5
	bmi.s	zcp_m3			; no row (Thalion's dbf would run 65536)
zcp_m1:	move.w	d4,d7
	movea.l	a0,a4
	movea.l	a1,a5
zcp_m2:	move.b	(a4)+,d0
	or.b	(a4)+,d0
	or.b	(a4)+,d0
	or.b	(a4)+,d0
	move.b	d0,(a5)+
	move.b	d0,(a5)+
	move.b	d0,(a5)+
	move.b	d0,(a5)+
	dbf	d7,zcp_m2
	lea	72(a0),a0
	lea	72(a1),a1
	dbf	d5,zcp_m1
zcp_m3:	rts

; zcp_edges -- Thalion's edge masks (AM2_CPU 0:$2A6CA): the left edge by
;   the first column's place, the right edge (at +32) by the last one's.
zcp_edges:
	dc.l	$FFFFFFFF,$7F7F7F7F,$3F3F3F3F,$1F1F1F1F
	dc.l	$0F0F0F0F,$07070707,$03030303,$01010101
	dc.l	$80808080,$C0C0C0C0,$E0E0E0E0,$F0F0F0F0
	dc.l	$F8F8F8F8,$FCFCFCFC,$FEFEFEFE,$FFFFFFFF
