; ***************************************************************************
; D3_WALLS.S -- the column loop of opaque walls, for Falcon and ST alike.
; Unit "bibliothek" (engine.s).  At its end it includes the other files of
; the 3D renderer (E31): D3_ZOOM.S (objects, D12), D3_GEOM.S (the point
; grid and the sort, D13), D3_TEX.S (the renderer's own forms of Thalion's
; graphics, E33), FRAME_CLOCK.S (measuring build).  D3_FRAME.S
; (the frame as a whole, switches and macros) comes first, from D3_SUP.S.
;
; DEVIATION (goal 1), docs/17-deviations.md D8: our loop instead of Thalion's
; inner loop in put_dpoly.  The picture stays the same, point for point
; (D3CHECK, D3_FRAME.S, proves it frame by frame).
;
; **What stays Thalion's:** our put_dpoly replaces Thalion's whole (it takes
; Thalion's name, am2cpu_3d.py UMBENENNEN); up to the column loops it does
; what Thalion's does, instruction for instruction, with Thalion's three
; subroutines: near plane, projection, edge list, clipping in x.
; A see-through wall goes on in Thalion's loop (put_dpoly_seethru), unless
; the renderer has its form (D3_TEX.S, E33: then Wall_codes_seethru, below).
; Thalion's put_dpoly stays in the program unchanged (put_dpoly_thalion: D3_thalion,
; D3CHECK).
;
; **Why:** Thalion writes every point with two read-modify-writes of a
; longword in the buffer ("and.l d2,(a4)", "or.l d0,(a4)"), and the wall loop
; is the largest item of a 3D frame on the ST (docs/05c).  Eight columns of a
; wall share four bytes per row, so we gather them first, in a column of our
; own, and write each row once.
;
; **How.**  A group is the columns of a wall that share one longword of the
; buffer.  Its edges are straight, so the rows all its columns cover (the
; "block") follow from its first and last column.  In the block every column
; only ORs into wall_column, and the group writes it out at the end.  Above
; and below the block a column writes point by point, as Thalion does.  A
; group with fewer than WC_MIN_COLUMNS columns or fewer than WC_MIN_ROWS
; rows in its block is not worth it and goes point by point altogether.
;
; **Pairs (docs/05c (A), 2026-11-08).**  In the block two neighbouring
; columns go through one loop (wc_pair): each row reads both texels, joins
; them in a register and writes wall_column once, so half the writes there.
; Each column keeps its own texel, steps and shift.  Four loops for the four
; ways the two shifts can point, each once moving (the group's first pair)
; and once ORing; a column left over at the end goes alone, as before.
;
; **Coarse walls (D10, switch Coarse_walls, off unless built with
; -DCOARSE_WALLS=1):** while the view moves, wall_coarse draws pairs of
; columns from one texel; see "Coarse walls while the view moves" below.
;
; The loops are unrolled eight times only: the 68030 has a 256 byte
; instruction cache, and one loop has to fit into it.  Machine independent,
; 68000 code; no machine switch in this file.
;
; IN (Wall_columns, from the head of put_dpoly): d5.l = u (16.16), d6.l =
;   step of u, d7.w = columns - 1;
;   Am2cpu_9_0E928 = first column (clipped), Am2cpu_9_0E930 = texture,
;   Am2cpu_9_0E6E8 = edge list (top, bottom per column).
; OUT: nothing.  Thalion's rasterers save no registers (docs/02 A4).
;
; Registers in the loops: d0 free, d1 shift, d2 ~mask (point by point), d3
; counter, d4 mask of this column in all four bytes, d5/d6 u, d7 low columns
; left - 1 behind this group, d7 high bit number of this column; a0 texture,
; a1 buffer at the group's longword in row 0, a2 steps, a3 edge list, a4
; buffer (a6 in wc_points_*), a5 texel, a6 wall_column.  In the pair loops
; the left column has a4 texel, a3 steps, d5 shift, d6 mask; the right one
; a5, a2, d1, d4; d2 is free.
; ***************************************************************************

WC_MIN_COLUMNS	equ	3
WC_MIN_ROWS	equ	5
WC_ROW_BYTES	equ	72		; of the 3D buffer (docs/02 A2)
WC_BUFFER_ROWS	equ	144

	SECTION	Fast_DATA,data
; Coarse_walls -- D10 on ($FF) or off (0).  VASM_EXTRA="-DCOARSE_WALLS=1"
; builds it on.
Coarse_walls:
	IFD	COARSE_WALLS
	dc.b	$FF
	ELSE
	dc.b	0
	ENDC
	even

	SECTION	Fast_BSS,bss
	cnop	0,4
wall_column:	ds.l	WC_BUFFER_ROWS
wc_mask:	ds.l	1		; the group's columns in all four bytes
wc_top:		ds.w	1		; first row of the block
wc_bottom:	ds.w	1		; last row of the block
wc_rows:	ds.w	1		; rows of the block
wc_loops:	ds.w	1		; dbf count of the gather loop
wc_entry:	ds.w	1		; way into the gather loop
wc_columns:	ds.w	1		; columns of the group still to come
wc_loopset:	ds.l	1		; pairs: wc_move_loops or wc_or_loops
wc_keep:	ds.l	4		; pairs: d5, d6, a0, a3 around the loop
wc_a_steps:	ds.l	1		; pairs: the left column's steps
wc_a_shift:	ds.w	1		; ... its shift (negative: to the left)
wc_a_below:	ds.w	1		; ... its rows below the block
wc_b_below:	ds.w	1		; the right column's rows below the block
wc_signs:	ds.w	1		; 8: left shifts left, 4: right shifts left
wc_pairs:	ds.l	1		; D10: left columns of the group's pairs
wc_skip:	ds.l	1		; D10: their right columns
wc_is_pair:	ds.b	1		; D10: this column is the left of a pair
	even

	SECTION	Program,code

; ---------------------------------------------------------------------------
; WC_SETUP, wc_setup -- the next column: texel, steps, rows, clipped in y.
;   WC_SETUP inline (the pairs), wc_setup the same as a routine.
;   OUT: a5, a2; d1.w = shift (negative: to the left); d2.w = first row, d3.w
;   = last row; N set: the column has no rows.
;   The same reckoning as Thalion's, also where it looks odd: the height is
;   capped at 319 only to pick the step table, and the steps skipped at the
;   top add up in a word.
; ---------------------------------------------------------------------------
WC_SETUP	MACRO
	move.l	d5,d0
	add.l	d6,d5
	clr.w	d0
	swap	d0
	moveq	#7,d1
	and.w	d0,d1
	sub.w	d1,d0
	lsr.w	#1,d0
	lea	0(a0,d0.w),a5
	eor.w	#7,d1
	swap	d7
	sub.w	d7,d1
	subq.w	#1,d7
	swap	d7
	move.w	(a3)+,d2
	move.w	(a3)+,d3
	move.w	d3,d0
	sub.w	d2,d0
	bmi.s	wcs_none\@
	cmp.w	#319,d0
	ble.s	wcs_1\@
	move.w	#319,d0
wcs_1\@:	lea	zoom_ptrbuff,a2
	lsl.w	#2,d0
	move.l	0(a2,d0.w),a2
	cmp.w	cy2,d2
	bgt.s	wcs_none\@
	move.w	d2,d0
	sub.w	cy1,d0
	bge.s	wcs_2\@
	moveq	#0,d2
	neg.w	d0
	subq.w	#1,d0
wcs_s\@:	add.w	(a2)+,d2
	dbf	d0,wcs_s\@
	add.l	d2,a5
	move.w	cy1,d2
wcs_2\@:	cmp.w	cy1,d3
	blt.s	wcs_none\@
	cmp.w	cy2,d3
	ble.s	wcs_3\@
	move.w	cy2,d3
wcs_3\@:
	moveq	#0,d0
	bra.s	wcs_x\@
wcs_none\@:
	moveq	#-1,d0
wcs_x\@:
	ENDM

; ---------------------------------------------------------------------------
; WC_COLUMN -- one column of a group with a block.
;   \1 shift (lsr or lsl), \2 first column move, later ones or, \3 its
;   point-by-point routine.  IN: as wc_setup leaves it, d1 >= 0.
;   \4, coarse walls only (D10): the routine for the left column of a pair,
;   taken when wc_is_pair is set.
; ---------------------------------------------------------------------------
WC_POINTS	MACRO
	IFNB	\2
	tst.b	wc_is_pair
	bne.s	wcq\@
	bsr	\1
	bra.s	wcr\@
wcq\@:	bsr	\2
wcr\@:
	ELSE
	bsr	\1
	ENDC
	ENDM

WC_COLUMN	MACRO
	sub.w	wc_bottom,d3		; d3 = rows below the block
	move.w	d3,-(sp)
	move.w	wc_top,d0
	sub.w	d2,d0			; rows above the block
	ble.s	wca\@
	WC_POINTS	\3,\4
wca\@:	move.w	wc_loops,d3
	move.w	wc_entry,d0
	lea	wall_column,a6
	jmp	wct\@(pc,d0.w)
wct\@:
	REPT	8
	move.l	(a5),d0
	\1.l	d1,d0
	and.l	d4,d0
	\2.l	d0,(a6)+
	adda.w	(a2)+,a5
	ENDR
wcz\@:
	IFNE	wcz\@-wct\@-80
	FAIL	"D3_WALLS.S: the entry into the gather loop reckons with 10 bytes"
	ENDC
	dbf	d3,wct\@
	move.w	(sp)+,d0
	ble.s	wce\@
	move.w	wc_bottom,d2
	addq.w	#1,d2
	WC_POINTS	\3,\4
wce\@:
	ENDM

; ---------------------------------------------------------------------------
; WC_HEAD -- the head of a group: its columns, the mask of the first column,
;   the block and the way into the gather loop.  \1 = where a group without a
;   block goes.  IN: d3.w = bit number of the first column, d7.w = columns - 1.
; ---------------------------------------------------------------------------
WC_HEAD	MACRO
	move.w	d3,d2
	cmp.w	d7,d2
	ble.s	wch1\@
	move.w	d7,d2			; d2 = columns of this group - 1
wch1\@:	sub.w	d2,d7
	subq.w	#1,d7
	swap	d7
	move.w	d3,d7
	swap	d7
	move.w	d2,wc_columns
	moveq	#1,d4			; mask of the first column
	lsl.w	d3,d4
	mulu.w	#$0101,d4
	move.w	d4,d0
	swap	d4
	move.w	d0,d4
	cmp.w	#WC_MIN_COLUMNS-1,d2
	blt	\1
; ---- the block: rows that the first and the last column both cover ----
	lsl.w	#2,d2
	move.w	(a3),d0			; top
	cmp.w	0(a3,d2.w),d0
	bge.s	wch2\@
	move.w	0(a3,d2.w),d0
wch2\@:	cmp.w	cy1,d0
	bge.s	wch3\@
	move.w	cy1,d0
wch3\@:	move.w	2(a3),d1		; bottom
	cmp.w	2(a3,d2.w),d1
	ble.s	wch4\@
	move.w	2(a3,d2.w),d1
wch4\@:	cmp.w	cy2,d1
	ble.s	wch5\@
	move.w	cy2,d1
wch5\@:	move.w	d0,wc_top
	move.w	d1,wc_bottom
	sub.w	d0,d1
	addq.w	#1,d1			; d1 = rows of the block
	cmp.w	#WC_MIN_ROWS,d1
	blt	\1
	move.w	d1,wc_rows
	; the way into the gather loop, once for the group
	moveq	#7,d0
	and.w	d1,d0
	lsr.w	#3,d1
	tst.w	d0
	bne.s	wch6\@
	subq.w	#1,d1
	clr.w	tc_skip
	bra.s	wch7\@
wch6\@:	neg.w	d0
	addq.w	#8,d0
	move.w	d0,tc_skip		; rows skipped at the way in (the form's loops)
	mulu.w	#10,d0
wch7\@:	move.w	d1,wc_loops
	move.w	d0,wc_entry
	; the group's columns in all four bytes
	swap	d7
	move.w	d7,d0			; d0 = bit number of the first column
	swap	d7
	moveq	#2,d1
	lsl.w	d0,d1			; 2 << first
	sub.w	wc_columns,d0
	moveq	#1,d2
	lsl.w	d0,d2			; 1 << last
	sub.w	d2,d1
	mulu.w	#$0101,d1
	move.w	d1,d0
	swap	d1
	move.w	d0,d1
	move.l	d1,wc_mask
	ENDM

; ---------------------------------------------------------------------------
; WC_WRITE -- write the block of a group from wall_column into the buffer.
;   \1 = the next group.
; ---------------------------------------------------------------------------
WC_WRITE	MACRO
	move.w	wc_top,d2
	mulu.w	#WC_ROW_BYTES,d2
	add.l	a1,d2
	move.l	d2,a4
	lea	wall_column,a6
	move.w	wc_rows,d3
	move.l	wc_mask,d2
	not.l	d2
	beq.s	wcw_full\@
	subq.w	#1,d3
wcw_f1\@:	move.l	(a4),d0
	and.l	d2,d0
	or.l	(a6)+,d0
	move.l	d0,(a4)
	lea	WC_ROW_BYTES(a4),a4
	dbf	d3,wcw_f1\@
	bra.s	\1
wcw_full\@:
	moveq	#7,d0
	and.w	d3,d0
	lsr.w	#3,d3
	subq.w	#1,d0
	bmi.s	wcw_f3\@
wcw_f2\@:	move.l	(a6)+,(a4)
	lea	WC_ROW_BYTES(a4),a4
	dbf	d0,wcw_f2\@
wcw_f3\@:	subq.w	#1,d3
	bmi.s	\1
wcw_f4\@:	move.l	(a6)+,(a4)
	move.l	(a6)+,WC_ROW_BYTES(a4)
	move.l	(a6)+,WC_ROW_BYTES*2(a4)
	move.l	(a6)+,WC_ROW_BYTES*3(a4)
	move.l	(a6)+,WC_ROW_BYTES*4(a4)
	move.l	(a6)+,WC_ROW_BYTES*5(a4)
	move.l	(a6)+,WC_ROW_BYTES*6(a4)
	move.l	(a6)+,WC_ROW_BYTES*7(a4)
	lea	WC_ROW_BYTES*8(a4),a4
	dbf	d3,wcw_f4\@
	ENDM

; ---------------------------------------------------------------------------
; WC_START -- the start of a wall: texture, buffer at the first group, edge
;   list; d3.w = bit number of the first column.
; ---------------------------------------------------------------------------
WC_START	MACRO
	move.l	Am2cpu_9_0E930,a0
	move.l	MOVEP_ptr,a1
	move.w	Am2cpu_9_0E928,d0
	moveq	#7,d3
	and.w	d0,d3
	sub.w	d3,d0
	lsr.w	#1,d0
	adda.w	d0,a1
	eor.w	#7,d3			; d3 = bit number of the first column
	lea	Am2cpu_9_0E6E8,a3
	ENDM

pd_out:	rts				; put_dpoly: nothing to draw

; ***************************************************************************
; put_dpoly -- one wall into the 3D buffer, in place of Thalion's put_dpoly
;   (AM2_CPU; Thalion's piece is put_dpoly_thalion, am2cpu_3d.py UMBENENNEN).
;   Called from Thalion's Draw_faces (3D_MAP.S, "jsr put_dpoly").
;
; Thalion's head, instruction for instruction (AM2_CPU 0:$29A6E of 1.20):
; near plane, projection and edge list through Thalion's three subroutines
; (put_dpoly_nearclip, put_dpoly_project, put_dpoly_edges), then u and its
; step and the clipping in x.  Then Wall_columns: a wall with a form of the
; renderer (E33) in the form's loops, else see-through walls in Thalion's
; loop (put_dpoly_seethru) and opaque ones in ours.  D9: while a
; floor or ceiling waits for the walls (fl_pending), Floor_wall gives it this
; wall's cover first (D3_FLOOR.S).
;
; IN: a0 = texture; dpoly_koos3d, cx1, cx2 (Thalion's contract).  OUT:
;   nothing; Thalion's rasterers save no registers (docs/02 A4).
; ***************************************************************************
put_dpoly:
	D3_ENTRY			; the frame start (D3_FRAME.S)
	IFD	SEETHRU_ALL		; test build: every wall see-through, both ways
	st	seethru_flag		; (D3CHECK then compares the see-through loops)
	ENDC
	move.l	sp,fl_caller		; D9: Draw_faces' frame (Floor_wall)
	IFD	FRAME_CLOCK		; measuring build: section 8 (FRAME_CLOCK.S)
	FC_DIRECT	8,pd_timed
pd_timed:
	ENDC
	IFD	D3_WAYS			; Thalion's way (D3_FRAME.S)
	tst.b	D3_thalion
	beq.s	pd_ours
	IFD	D3CHECK
	addq.l	#1,d3c_ways
	ENDC
	jmp	put_dpoly_thalion
pd_ours:
	ENDC
	move.w	#128,Am2cpu_9_0E92C
	tst.b	fl_pending		; D9: a surface waits for the walls
	beq.s	pd_floor
	jsr	Floor_wall		; (D3_FLOOR.S) all registers stay
pd_floor:
	move.l	a0,Am2cpu_9_0E930	; the texture
	lea	dpoly_koos3d,a0
	jsr	put_dpoly_nearclip
	tst.w	d0
	bmi	pd_out			; both ends behind the viewer
	jsr	put_dpoly_project
	jsr	put_dpoly_edges
	tst.w	d0
	bmi	pd_out
	moveq	#0,d0
	move.w	Am2cpu_9_0E92C,d0
	asl.l	#7,d0
	moveq	#0,d6
	movem.w	Am2cpu_9_0E6E4,d4-d5
	tst.w	d4
	bpl.s	pd_1
	neg.w	d4
	move.w	d5,d3
	add.w	d4,d3
	move.w	Am2cpu_9_0E92C,d6
	muls.w	d4,d6
	asl.l	#7,d6
	divs.w	d3,d6
	ext.l	d6
	sub.w	d6,d0
	moveq	#9,d7
	asl.l	d7,d6
	add.l	#32768,d6
	move.l	d6,d5
	bra.s	pd_3
pd_1:	tst.w	d5
	bpl.s	pd_2
	neg.w	d5
	move.w	d5,d3
	add.w	d4,d3
	move.w	Am2cpu_9_0E92C,d6
	muls.w	d5,d6
	asl.l	#7,d6
	divs.w	d3,d6
	ext.l	d6
	sub.w	d6,d0
pd_2:	move.l	#32768,d5
pd_3:	move.w	Am2cpu_9_0E92A,d7
	sub.w	Am2cpu_9_0E928,d7
	addq.w	#1,d7
	divu.w	d7,d0
	subq.w	#1,d7
	move.w	d0,d6
	moveq	#9,d2
	move.w	cx2,d0
	sub.w	Am2cpu_9_0E92A,d0
	bge.s	pd_4
	add.w	d0,d7
	bmi	pd_out
pd_4:	move.w	Am2cpu_9_0E928,d0
	sub.w	cx1,d0
	bge.s	pd_5
	add.w	d0,d7
	bmi	pd_out
	move.w	cx1,Am2cpu_9_0E928
	neg.w	d0
	muls.w	d6,d0
	asl.l	d2,d0
	add.l	d0,d5
pd_5:	ext.l	d6
	asl.l	d2,d6
	; on into the column loops

; ---------------------------------------------------------------------------
; Wall_columns -- the column loops of put_dpoly (see the head of this file).
; ---------------------------------------------------------------------------
Wall_columns:
	IFD	FRAME_CLOCK		; measuring build: section 18 (FRAME_CLOCK.S)
	FC_DIRECT	18,wc_timed
wc_timed:
	ENDC
	tst.w	seethru_flag
	beq.s	wc_b0
	jsr	Tex_wall_form		; a0 = the wall's form (D3_TEX.S), Z: none
	bne	Wall_codes_seethru
	jmp	put_dpoly_seethru	; jmp: on the ST, ST_LIB.S lies between
wc_b0:
	tst.b	Coarse_walls		; D10: a moving frame coarse
	beq.s	wall_sharp
	IFND	COARSE_ALWAYS
	tst.b	d3_moving
	beq.s	wall_sharp
	ENDC
wall_coarse_any:			; coarse: from the form, else D10's
	jsr	Tex_wall_form
	bne	Wall_codes_coarse
	bra	wall_coarse
wall_sharp:				; sharp: from the form, else D8's
	jsr	Tex_wall_form
	bne	Wall_codes
wall_ours:
	WC_START

; ---- One group.  d3.w = bit number of its first column, d7.w = columns - 1
wc_group:
	WC_HEAD	wc_plain_group

; ---- gather in pairs: the first pair moves, the others or ----
	move.l	#wc_move_loops,wc_loopset
wc_next_pair:
	bsr	wc_pair
	move.l	#wc_or_loops,wc_loopset
	subq.w	#2,wc_columns
	bmi	wc_flush		; no column left
	bne	wc_next_pair		; two or more
; ---- one column left: alone ----
	WC_SETUP
	tst.w	d1
	bmi	wc_last_left
	WC_COLUMN	lsr,or,wc_points_right
	bra	wc_flush
wc_last_left:
	neg.w	d1
	WC_COLUMN	lsl,or,wc_points_left

; ---- write the block into the buffer ----
wc_flush:
	WC_WRITE	wc_next_group

wc_next_group:
	moveq	#7,d3
	addq.l	#4,a1
	tst.w	d7
	bpl	wc_group
	rts

; ---- a group without a block: point by point, as Thalion does ----
wc_plain_group:
wc_plain:
	bsr	wc_setup
	bmi.s	wc_p3
	sub.w	d2,d3
	move.w	d3,d0
	addq.w	#1,d0
	tst.w	d1
	bmi.s	wc_p1
	bsr.s	wc_points_right
	bra.s	wc_p3
wc_p1:	neg.w	d1
	bsr.s	wc_points_left
wc_p3:	ror.l	#1,d4
	subq.w	#1,wc_columns
	bpl.s	wc_plain
	bra.s	wc_next_group

; ---------------------------------------------------------------------------
; wc_points_right, wc_points_left -- d0.w rows from row d2.w, point by point.
;   Keeps d1, d4-d7, a0, a1, a3, a4; a2 and a5 walk on.  Takes d0, d2, d3,
;   a6.  wc_points: the same with d1 signed (negative: to the left).
; ---------------------------------------------------------------------------
wc_points:
	tst.w	d1
	bpl.s	wc_points_right
	neg.w	d1
	bsr.s	wc_points_left
	neg.w	d1
	rts

wc_points_right:
	mulu.w	#WC_ROW_BYTES,d2
	add.l	a1,d2
	move.l	d2,a6
	move.l	d4,d2
	not.l	d2
	move.w	d0,d3
	subq.w	#1,d3
wc_pr1:	move.l	(a5),d0
	lsr.l	d1,d0
	and.l	d4,d0
	and.l	d2,(a6)
	or.l	d0,(a6)
	adda.w	(a2)+,a5
	lea	WC_ROW_BYTES(a6),a6
	dbf	d3,wc_pr1
	rts

wc_points_left:
	mulu.w	#WC_ROW_BYTES,d2
	add.l	a1,d2
	move.l	d2,a6
	move.l	d4,d2
	not.l	d2
	move.w	d0,d3
	subq.w	#1,d3
wc_pl1:	move.l	(a5),d0
	lsl.l	d1,d0
	and.l	d4,d0
	and.l	d2,(a6)
	or.l	d0,(a6)
	adda.w	(a2)+,a5
	lea	WC_ROW_BYTES(a6),a6
	dbf	d3,wc_pl1
	rts

; ---------------------------------------------------------------------------
; wc_pair -- two columns of a group with a block, in one pass (see the head
;   of this file).  IN: d4 = mask of the left column; wc_loopset.  OUT: both
;   columns drawn into wall_column (block) and the buffer (above, below);
;   d4 = mask of the column after them; d5, d6, d7, a3 walked on as by two
;   wc_setup.  Takes d0-d3, a2, a4-a6.
; ---------------------------------------------------------------------------
wc_pair:
	WC_SETUP			; the left column
	sub.w	wc_bottom,d3
	move.w	d3,wc_a_below
	move.w	wc_top,d0
	sub.w	d2,d0			; its rows above the block
	ble.s	wcpr_1
	bsr	wc_points
wcpr_1:	move.w	d1,wc_a_shift
	move.l	a2,wc_a_steps
	move.l	a5,a4
	ror.l	#1,d4
	WC_SETUP			; the right column
	sub.w	wc_bottom,d3
	move.w	d3,wc_b_below
	move.w	wc_top,d0
	sub.w	d2,d0
	ble.s	wcpr_2
	bsr	wc_points
wcpr_2:	movem.l	d5/d6/a0/a3,wc_keep
	move.l	wc_a_steps,a3
	move.w	wc_a_shift,d5
	move.l	d4,d6
	rol.l	#1,d6			; the left column's mask
	moveq	#0,d0			; which loop: by the two shifts
	tst.w	d5
	bpl.s	wcpr_3
	neg.w	d5
	addq.w	#8,d0
wcpr_3:	tst.w	d1
	bpl.s	wcpr_4
	neg.w	d1
	addq.w	#4,d0
wcpr_4:
	move.w	d0,wc_signs
	move.l	wc_loopset,a0
	move.l	0(a0,d0.w),a0
	move.w	wc_entry,d0		; the way in: 20 bytes a row here
	add.w	d0,d0
	adda.w	d0,a0
	move.w	wc_loops,d3
	lea	wall_column,a6
	jmp	(a0)
; ---- back from the loop: the points below the block, right then left ----
wc_pair_below:
	move.w	wc_signs,d0
	btst	#2,d0
	beq.s	wcpr_5
	neg.w	d1
wcpr_5:	btst	#3,d0
	beq.s	wcpr_6
	neg.w	d5
wcpr_6:	move.w	wc_b_below,d0
	ble.s	wcpr_7
	move.w	wc_bottom,d2
	addq.w	#1,d2
	bsr	wc_points
wcpr_7:	move.l	a4,a5			; the left column into the usual registers
	move.l	a3,a2
	move.w	d5,d1
	move.l	d6,d4
	move.w	wc_a_below,d0
	ble.s	wcpr_8
	move.w	wc_bottom,d2
	addq.w	#1,d2
	bsr	wc_points
wcpr_8:	movem.l	wc_keep,d5/d6/a0/a3
	ror.l	#2,d4			; the column after the pair
	rts

; ---------------------------------------------------------------------------
; WC_PAIR_LOOP -- the gather loop of a pair.  \1 shift of the left column,
;   \2 of the right one, \3 move or or.  20 bytes a row: wc_pair reckons
;   with it.
; ---------------------------------------------------------------------------
WC_PAIR_LOOP	MACRO
wpl\@:
	REPT	8
	move.l	(a4),d0
	IFNC	'\1','none'
	\1.l	d5,d0
	ENDC
	and.l	d6,d0
	move.l	(a5),d2
	IFNC	'\2','none'
	\2.l	d1,d2
	ENDC
	and.l	d4,d2
	or.l	d2,d0
	\3.l	d0,(a6)+
	adda.w	(a3)+,a4
	adda.w	(a2)+,a5
	ENDR
wplz\@:
	IFNE	wplz\@-wpl\@-8*(\4)
	FAIL	"D3_WALLS.S: the entry into the pair loop reckons with other bytes a row"
	ENDC
	dbf	d3,wpl\@
	bra	wc_pair_below
	ENDM

wc_move_loops:
	dc.l	wpm_rr,wpm_rl,wpm_lr,wpm_ll
wc_or_loops:
	dc.l	wpo_rr,wpo_rl,wpo_lr,wpo_ll
wpm_rr:	WC_PAIR_LOOP	lsr,lsr,move,20
wpm_rl:	WC_PAIR_LOOP	lsr,lsl,move,20
wpm_lr:	WC_PAIR_LOOP	lsl,lsr,move,20
wpm_ll:	WC_PAIR_LOOP	lsl,lsl,move,20
wpo_rr:	WC_PAIR_LOOP	lsr,lsr,or,20
wpo_rl:	WC_PAIR_LOOP	lsr,lsl,or,20
wpo_lr:	WC_PAIR_LOOP	lsl,lsr,or,20
wpo_ll:	WC_PAIR_LOOP	lsl,lsl,or,20

; ***************************************************************************
; Coarse walls while the view moves (D10).
;
; DEVIATION (goal 1), docs/17-deviations.md D10: while the player turns,
; walks or the camera height changes, opaque walls are drawn in pairs of
; columns, both from the texel of the left one.  Standing still, the picture
; is Thalion's again from the next frame on.  Switch: Coarse_walls (0 = off,
; Thalion's picture always).
;
; **Pairs.**  Columns 2k and 2k+1 of the buffer (bits 7/6, 5/4, 3/2, 1/0 of a
; byte), both in the same wall.  The left one is gathered and drawn as
; always, and in both bits: in the block the write doubles it
; ((v & wc_pairs) >> 1), above and below the block wc_pairs_right/left draw
; two points.  The right one is skipped (wc_skip_column): no texel, no
; steps.  Its rows are those of the left one, so an edge steps in two
; points.  A column at the end of a wall without its partner stays single,
; exactly as in wall_ours; nothing leaves the wall's columns, its rows stay
; clipped to cy1/cy2.
;
; **When.**  A frame whose view moved (d3_moving, from the frame start in
; D3_FRAME.S: Player_X, Player_Y, Y_angle, head_height against the frame
; before) has coarse walls, if Coarse_walls is on.  The measuring build
; COARSE_ALWAYS makes every frame coarse.
; ***************************************************************************

; WCC_PAIRS -- the pairs of a group (wc_pairs, wc_skip): d3 = bit number of
;   its first column, d7.w = columns left - 1.  Takes d0-d2.
WCC_PAIRS	MACRO
	move.w	d3,d0
	cmp.w	d7,d0
	ble.s	wcc1\@
	move.w	d7,d0			; d0 = columns of the group - 1
wcc1\@:	move.w	d3,d1
	sub.w	d0,d1			; d1 = bit number of its last column
	moveq	#2,d2
	lsl.w	d3,d2
	moveq	#1,d0
	lsl.w	d1,d0
	sub.w	d0,d2			; d2 = the group's columns
	move.w	d2,d0
	add.w	d0,d0
	and.w	d2,d0			; ... whose right neighbour is in it too
	and.w	#$AA,d0			; ... on an odd bit: the left of a pair
	mulu.w	#$0101,d0
	move.w	d0,d1
	swap	d0
	move.w	d1,d0
	move.l	d0,wc_pairs
	lsr.l	#1,d0
	move.l	d0,wc_skip
	ENDM

; ---- a wall, coarse: as wall_ours, with pairs ----
wall_coarse:
	WC_START
wcc_group:
	WCC_PAIRS
	WC_HEAD	wcc_plain_group

; ---- gather; the first column is never the right one of a pair ----
	bsr	wc_setup
	move.l	d4,d0
	and.l	wc_pairs,d0
	sne	wc_is_pair
	tst.w	d1
	bmi	wcc_first_left
	WC_COLUMN	lsr,move,wc_points_right,wc_pairs_right
	bra	wcc_rest
wcc_first_left:
	neg.w	d1
	WC_COLUMN	lsl,move,wc_points_left,wc_pairs_left
wcc_rest:
	ror.l	#1,d4
	subq.w	#1,wc_columns
	bmi	wcc_flush
	move.l	d4,d0
	and.l	wc_skip,d0
	bne	wcc_skip
	bsr	wc_setup
	move.l	d4,d0
	and.l	wc_pairs,d0
	sne	wc_is_pair
	tst.w	d1
	bmi	wcc_rest_left
	WC_COLUMN	lsr,or,wc_points_right,wc_pairs_right
	bra	wcc_rest
wcc_rest_left:
	neg.w	d1
	WC_COLUMN	lsl,or,wc_points_left,wc_pairs_left
	bra	wcc_rest
wcc_skip:
	bsr	wc_skip_column
	bra	wcc_rest

wcc_flush:
	bsr	wcc_write
	bra	wcc_next_group

; wcc_write -- write the block of a coarse group, the left column of each
;   pair twice.  Takes d0-d4, a4, a6.
wcc_write:
	move.l	wc_pairs,d4
	beq	wcc_write_plain
	move.w	wc_top,d2
	mulu.w	#WC_ROW_BYTES,d2
	add.l	a1,d2
	move.l	d2,a4
	lea	wall_column,a6
	move.w	wc_rows,d3
	subq.w	#1,d3
	move.l	wc_mask,d2
	not.l	d2
	beq.s	wcc_w2
wcc_w1:	move.l	(a6)+,d0
	move.l	d0,d1
	and.l	d4,d1
	lsr.l	#1,d1
	or.l	d1,d0
	move.l	(a4),d1
	and.l	d2,d1
	or.l	d0,d1
	move.l	d1,(a4)
	lea	WC_ROW_BYTES(a4),a4
	dbf	d3,wcc_w1
	rts
wcc_w2:	move.l	(a6)+,d0
	move.l	d0,d1
	and.l	d4,d1
	lsr.l	#1,d1
	or.l	d1,d0
	move.l	d0,(a4)
	lea	WC_ROW_BYTES(a4),a4
	dbf	d3,wcc_w2
	rts
wcc_write_plain:
	WC_WRITE	wcc_write_out
wcc_write_out:
	rts
wcc_next_group:
	moveq	#7,d3
	addq.l	#4,a1
	tst.w	d7
	bpl	wcc_group
	rts

; ---- a group without a block, coarse ----
wcc_plain_group:
wcc_plain:
	move.l	d4,d0
	and.l	wc_skip,d0
	bne.s	wcc_p_skip
	move.l	d4,d0
	and.l	wc_pairs,d0
	sne	wc_is_pair
	bsr	wc_setup
	bmi.s	wcc_p3
	sub.w	d2,d3
	move.w	d3,d0
	addq.w	#1,d0
	tst.b	wc_is_pair
	bne.s	wcc_p4
	tst.w	d1
	bmi.s	wcc_p1
	bsr	wc_points_right
	bra.s	wcc_p3
wcc_p1:	neg.w	d1
	bsr	wc_points_left
	bra.s	wcc_p3
wcc_p4:	tst.w	d1
	bmi.s	wcc_p5
	bsr	wc_pairs_right
	bra.s	wcc_p3
wcc_p5:	neg.w	d1
	bsr	wc_pairs_left
	bra.s	wcc_p3
wcc_p_skip:
	bsr	wc_skip_column
wcc_p3:	ror.l	#1,d4
	subq.w	#1,wc_columns
	bpl.s	wcc_plain
	bra.s	wcc_next_group

; wc_skip_column -- the right column of a pair: only walk on (as wc_setup).
wc_skip_column:
	add.l	d6,d5
	addq.l	#4,a3
	swap	d7
	subq.w	#1,d7
	swap	d7
	rts

; ---------------------------------------------------------------------------
; wc_pairs_right, wc_pairs_left -- as wc_points_right/left, for the left
;   column of a pair: each point also into the column right of it.
;   Keeps d1, d4, d5, a0, a1, a3; a2 and a5 walk on.  Takes d0, d2, d3, a4.
; ---------------------------------------------------------------------------
WC_PAIRS	MACRO
	mulu.w	#WC_ROW_BYTES,d2
	add.l	a1,d2
	move.l	d2,a4
	move.l	d4,d2
	lsr.l	#1,d2
	or.l	d4,d2
	not.l	d2			; d2 = neither of the two columns
	move.w	d0,d3
	subq.w	#1,d3
	move.l	d5,-(sp)
wcpp\@:	move.l	(a5),d0
	\1.l	d1,d0
	and.l	d4,d0
	move.l	d0,d5
	lsr.l	#1,d5
	or.l	d5,d0
	and.l	d2,(a4)
	or.l	d0,(a4)
	adda.w	(a2)+,a5
	lea	WC_ROW_BYTES(a4),a4
	dbf	d3,wcpp\@
	move.l	(sp)+,d5
	rts
	ENDM

wc_pairs_right:
	WC_PAIRS	lsr
wc_pairs_left:
	WC_PAIRS	lsl

wc_setup:
	WC_SETUP
	rts

; ***************************************************************************
; Walls from the renderer's form (E33 stage 2; the form and its tables are
; in D3_TEX.S).  A wall with a form is drawn from it alone, in every way:
; the pairs of a group with a block read the codes of both columns (W of
; the left one, B of the right one) and one table gives both points in all
; four plane bytes, so no shift and no mask in the loop (E32, measured
; 2026-11-17, docs/05b); every other point reads W through tex_points.
; The structure is D8's (groups, blocks, pairs, a column left over, the
; points above and below the block), and D10's for coarse walls; see-through
; walls go column by column and skip code 0, as Thalion's loop skips a point
; whose four planes are 0.  The tables carry the frame's colours, so on the
; ST the buffer gets ST registers, as from E12's copies.
;
; Registers as in D8's loops, but a0 = W of the form, and no shift: d1.w is
; the column's bit k * 4, the offset into tex_points.
; ***************************************************************************

	IFD	D3CHECK
TC_COUNTING	equ	1		; the check builds count the walls drawn from forms
	ENDC
	SECTION	Fast_BSS,bss
tc_skip:	ds.w	1		; rows skipped at the way into a gather loop (WC_HEAD)
tc_ak:		ds.w	1		; pairs: the left column's bit * 4
tc_aw:		ds.l	1		; pairs: the left column's W
tc_keep:	ds.l	6		; pairs: d1, d4, d5, d6, a0, a3 around the loop
tc_first:	ds.b	1		; $FF: the group's first pair moves
	even
	IFD	TC_COUNTING
tc_count:	ds.l	3		; walls drawn from forms: sharp, see-through, coarse
	ENDC
	SECTION	Program,code

; TC_START -- as WC_START: a0 = the form on entry, W of it on exit.
TC_START	MACRO
	lea	TF_W(a0),a0
	move.l	MOVEP_ptr,a1
	move.w	Am2cpu_9_0E928,d0
	moveq	#7,d3
	and.w	d0,d3
	sub.w	d3,d0
	lsr.w	#1,d0
	adda.w	d0,a1
	eor.w	#7,d3			; d3 = bit number of the first column
	lea	Am2cpu_9_0E6E8,a3
	ENDM

; TC_COLUMN -- one column of a group with a block, as WC_COLUMN: \1 move
;   (the first column) or or, \2 its point-by-point routine, \3 bytes a
;   row of the gather loop.  IN: as Tc_setup leaves it.
TC_COLUMN	MACRO
	sub.w	wc_bottom,d3		; d3 = rows below the block
	move.w	d3,-(sp)
	move.w	wc_top,d0
	sub.w	d2,d0			; rows above the block
	ble.s	tca\@
	bsr	\2
tca\@:	lea	tex_points,a4
	adda.w	d1,a4
	move.w	tc_skip,d0
	mulu.w	#\3,d0
	move.w	wc_loops,d3
	lea	wall_column,a6
	jmp	tct\@(pc,d0.w)
tct\@:
	REPT	8
	move.w	(a5),d0
	IFC	'\1','or'
	move.l	0(a4,d0.w),d0
	or.l	d0,(a6)+
	ELSE
	move.l	0(a4,d0.w),(a6)+
	ENDC
	adda.w	(a2)+,a5
	ENDR
tcz\@:
	IFNE	tcz\@-tct\@-8*(\3)
	FAIL	"D3_WALLS.S: the entry into the form's column loop reckons with other bytes a row"
	ENDC
	dbf	d3,tct\@
	move.w	(sp)+,d0
	ble.s	tce\@
	move.w	wc_bottom,d2
	addq.w	#1,d2
	bsr	\2
tce\@:
	ENDM

; ---- an opaque wall from its form, sharp ----
Wall_codes:
	IFD	TC_COUNTING
	addq.l	#1,tc_count+0
	ENDC
	TC_START
tc_group:
	WC_HEAD	tc_plain_group
	cmp.w	#7,wc_columns		; a whole group (bits 7..0) ...
	bne.s	tc_pairs
	move.l	(a3),d0			; ... whose columns share top and bottom: the
	cmp.l	28(a3),d0		;  edges are straight (the block reckons so
	bne.s	tc_pairs		;  too), so the first and the last decide
	bsr	Tc_uniform		; straight into the buffer
	bra	tc_next_group
tc_pairs:
	st	tc_first
tc_next_pair:
	bsr	Tc_pair
	sf	tc_first
	subq.w	#2,wc_columns
	bmi	tc_flush		; no column left
	bne.s	tc_next_pair		; two or more
	bsr	Tc_setup		; one column left: alone
	TC_COLUMN	or,tc_points,10
tc_flush:
	WC_WRITE	tc_next_group
tc_next_group:
	moveq	#7,d3
	addq.l	#4,a1
	tst.w	d7
	bpl	tc_group
	rts
tc_plain_group:
tc_plain:
	bsr	Tc_setup
	bmi.s	tc_p3
	sub.w	d2,d3
	move.w	d3,d0
	addq.w	#1,d0
	bsr	tc_points
tc_p3:	ror.l	#1,d4
	subq.w	#1,wc_columns
	bpl.s	tc_plain
	bra.s	tc_next_group

; ---- a see-through wall from its form: point by point, code 0 skipped ----
Wall_codes_seethru:
	IFD	TC_COUNTING
	addq.l	#1,tc_count+4
	ENDC
	TC_START
tcs_group:
	move.w	d3,d2
	cmp.w	d7,d2
	ble.s	tcs_g1
	move.w	d7,d2			; d2 = columns of this group - 1
tcs_g1:	sub.w	d2,d7
	subq.w	#1,d7
	swap	d7
	move.w	d3,d7
	swap	d7
	move.w	d2,wc_columns
	moveq	#1,d4			; mask of the first column
	lsl.w	d3,d4
	mulu.w	#$0101,d4
	move.w	d4,d0
	swap	d4
	move.w	d0,d4
tcs_col:
	bsr	Tc_setup
	bmi.s	tcs_next
	sub.w	d2,d3
	move.w	d3,d0
	addq.w	#1,d0
	bsr	Tc_seethru_points
tcs_next:
	ror.l	#1,d4
	subq.w	#1,wc_columns
	bpl.s	tcs_col
	moveq	#7,d3
	addq.l	#4,a1
	tst.w	d7
	bpl.s	tcs_group
	rts

; ---- an opaque wall from its form, coarse (D10; as wall_coarse) ----
Wall_codes_coarse:
	IFD	TC_COUNTING
	addq.l	#1,tc_count+8
	ENDC
	TC_START
tcc_group:
	WCC_PAIRS
	WC_HEAD	tcc_plain_group
	bsr	Tc_setup		; the first column is never a right one
	move.l	d4,d0
	and.l	wc_pairs,d0
	sne	wc_is_pair
	TC_COLUMN	move,Tc_pick,8
tcc_rest:
	ror.l	#1,d4
	subq.w	#1,wc_columns
	bmi	tcc_flush
	move.l	d4,d0
	and.l	wc_skip,d0
	bne	tcc_skip
	bsr	Tc_setup
	move.l	d4,d0
	and.l	wc_pairs,d0
	sne	wc_is_pair
	TC_COLUMN	or,Tc_pick,10
	bra	tcc_rest
tcc_skip:
	bsr	wc_skip_column
	bra	tcc_rest
tcc_flush:
	bsr	wcc_write
tcc_next_group:
	moveq	#7,d3
	addq.l	#4,a1
	tst.w	d7
	bpl	tcc_group
	rts
tcc_plain_group:
tcc_plain:
	move.l	d4,d0
	and.l	wc_skip,d0
	bne.s	tcc_p_skip
	move.l	d4,d0
	and.l	wc_pairs,d0
	sne	wc_is_pair
	bsr	Tc_setup
	bmi.s	tcc_p3
	sub.w	d2,d3
	move.w	d3,d0
	addq.w	#1,d0
	bsr	Tc_pick
	bra.s	tcc_p3
tcc_p_skip:
	bsr	wc_skip_column
tcc_p3:	ror.l	#1,d4
	subq.w	#1,wc_columns
	bpl.s	tcc_plain
	bra.s	tcc_next_group

; ---------------------------------------------------------------------------
; Tc_uniform -- a whole group of an opaque wall from its form, all eight
;   columns with the same top and bottom (E34 step 5, 2026-11-20).  Such
;   columns share the step list and the rows skipped above the window, so
;   one texel pointer walks for all eight: each row reads the four pairs
;   at fixed distances from it, joins them in a register and writes the
;   group's longword into the buffer, which it fills (no wall_column, no
;   WC_WRITE).  A row whose step is 0 (a wall taller than its 80 rows,
;   close by) is the row before again: written, not read.  The picture
;   is the pairs' to the point: the same texels, steps and tables.
;   IN: as after WC_HEAD (d5/d6 u, d7, a0 W of the form, a1 buffer at the
;   group, a3 edges).  OUT: d5, d7's high word and a3 walked on as by
;   eight Tc_setup; a0, a1 kept.  Takes d0-d4, d6 kept, a2, a4-a6.
;   Loop registers: a4 texel of column 0 (bit 7, its W); the others at
;   d1 (B), d4 (W), d5 (B), d6 (W), a1 (B), a3 (W), a5 (B) from it; a0
;   tex_pairs, the table of a pair by or.w (k - 1) * 1024; a2 steps; a6
;   the buffer; d2 the row; d3 rows left - 1; d7 the step.
; ---------------------------------------------------------------------------
	SECTION	Fast_BSS,bss
tc_uoff:	ds.w	8		; Tc_uniform: W or B of each column in the form
	SECTION	Program,code
Tc_uniform:
	move.l	d5,d2			; u of the eight columns, as Tc_setup reckons it
	moveq	#7,d3			; bit k of the column
	lea	tc_uoff,a6
	lea	tex_woff,a2
	lea	tex_bdel,a5
tcuf_1:	move.l	d2,d0
	add.l	d6,d2
	clr.w	d0
	swap	d0
	move.w	d0,d1
	and.w	#$FF80,d1		; u >= 128: the next row
	lsr.w	#1,d1
	and.w	#127,d0
	add.w	d0,d0
	add.w	0(a2,d0.w),d1		; W of the column
	btst	#0,d3
	bne.s	tcuf_2			; odd bit: the left of a pair, W
	add.w	0(a5,d0.w),d1		; even bit: the right, B
tcuf_2:	move.w	d1,(a6)+
	dbf	d3,tcuf_1
	move.l	d2,-(sp)		; u behind the group
	bsr	Tc_setup		; column 0: a5, a2, d2, d3, its rows skipped
	move.l	(sp)+,d5
	swap	d7			; seven columns more
	subq.w	#7,d7
	swap	d7
	lea	28(a3),a3
	lea	tc_uoff,a6		; the distances from column 0
	move.w	(a6)+,d0
	moveq	#6,d1
tcuf_3:	sub.w	d0,(a6)+
	dbf	d1,tcuf_3
	move.w	d2,d0			; the buffer at the first row
	mulu.w	#WC_ROW_BYTES,d0
	add.l	a1,d0
	sub.w	d2,d3			; rows - 1
	movem.l	d5-d7/a0/a1/a3,tc_keep
	move.l	d0,a6
	move.l	a5,a4
	movem.w	tc_uoff+2,d1/d4-d6/a1/a3/a5
	lea	tex_pairs,a0
tcun_row:				; a new texel row
	move.w	(a4),d0			; bits 7, 6
	or.b	0(a4,d1.w),d0
	or.w	#6*1024,d0
	move.l	0(a0,d0.w),d2
	move.w	0(a4,d4.w),d0		; bits 5, 4
	or.b	0(a4,d5.w),d0
	or.w	#4*1024,d0
	or.l	0(a0,d0.w),d2
	move.w	0(a4,d6.w),d0		; bits 3, 2
	or.b	0(a4,a1.w),d0
	or.w	#2*1024,d0
	or.l	0(a0,d0.w),d2
	move.w	0(a4,a3.w),d0		; bits 1, 0
	or.b	0(a4,a5.w),d0
	or.l	0(a0,d0.w),d2
tcun_put:
	move.l	d2,(a6)
	lea	WC_ROW_BYTES(a6),a6
	move.w	(a2)+,d7		; (after the last row one step more is read,
	dbne	d3,tcun_put		;  as Thalion's loop does) step 0: row again
	subq.w	#1,d3			; a step, so dbne did not count this row; or
	bmi.s	tcun_out		;  rows done (d3 -1, now -2)
	adda.w	d7,a4
	bra.s	tcun_row
tcun_out:
	movem.l	tc_keep,d5-d7/a0/a1/a3
	rts

; ---------------------------------------------------------------------------
; Tc_setup -- the next column, as wc_setup: a5 = its W at its first row, a2
;   its steps from there, d1.w = its bit * 4, d2.w = first row, d3.w = last
;   row, tc_bdelta = its B less its W; N set: no rows.  d5, a3 and the bit
;   in d7's high word walk on.  Takes d0.
; ---------------------------------------------------------------------------
Tc_setup:
	move.l	d5,d0
	add.l	d6,d5
	clr.w	d0
	swap	d0			; u (the high word is 0)
	move.w	d0,d1			; u >= 128 reads the next row, as
	and.w	#$FF80,d1		;  Thalion's (u >> 3) * 4 does: 64 bytes
	lsr.w	#1,d1			;  for each 128
	and.w	#127,d0
	add.w	d0,d0
	lea	tex_bdel,a5
	move.w	0(a5,d0.w),tc_bdelta
	lea	tex_woff,a5
	move.w	0(a5,d0.w),d0
	add.w	d1,d0			; (d0's high word stays 0)
	lea	0(a0,d0.l),a5		; W of this column, row 0
	swap	d7
	move.w	d7,d1
	subq.w	#1,d7
	swap	d7
	add.w	d1,d1
	add.w	d1,d1			; its bit * 4
	move.w	(a3)+,d2
	move.w	(a3)+,d3
	move.w	d3,d0
	sub.w	d2,d0
	bmi.s	tcu_none
	cmp.w	#319,d0
	ble.s	tcu_1
	move.w	#319,d0
tcu_1:	lea	zoom_ptrbuff,a2
	lsl.w	#2,d0
	move.l	0(a2,d0.w),a2
	cmp.w	cy2,d2
	bgt.s	tcu_none
	move.w	d2,d0
	sub.w	cy1,d0
	bge.s	tcu_2
	; the rows above the window: Thalion's steps added up in a word, as
	; wc_setup does, eight a round (a wall close by skips some 40 rows a
	; column: 0.7 VBL a frame on the STE at the crypt's door, E34 5)
	neg.w	d0			; rows to skip, n >= 1
	move.w	d1,-(sp)
	moveq	#7,d1
	and.w	d0,d1			; n mod 8 first
	lsr.w	#3,d0			; then n div 8 rounds
	moveq	#0,d2
	add.w	d1,d1
	neg.w	d1
	jmp	tcu_e(pc,d1.w)
	REPT	8
	add.w	(a2)+,d2
	ENDR
tcu_e:	dbf	d0,tcu_e-16
	move.w	(sp)+,d1
	add.l	d2,a5
	move.w	cy1,d2
tcu_2:	cmp.w	cy1,d3
	blt.s	tcu_none
	cmp.w	cy2,d3
	ble.s	tcu_3
	move.w	cy2,d3
tcu_3:	moveq	#0,d0
	rts
tcu_none:
	moveq	#-1,d0
	rts

; ---------------------------------------------------------------------------
; tc_points -- d0.w rows from row d2.w, point by point, from W through
;   tex_points.  tc_points2: both columns of a pair (D10, tex_points2).
;   Tc_seethru_points: as tc_points, a point of code 0 left as it is.
;   Tc_pick: tc_points2 for the left column of a pair (wc_is_pair), else
;   tc_points.  Keep d1, d4-d7, a0, a1, a3; a2 and a5 walk on.  Take d0, d2,
;   d3, a4, a6.
; ---------------------------------------------------------------------------
Tc_pick:
	tst.b	wc_is_pair
	bne.s	tc_points2
tc_points:
	lea	tex_points,a4
	mulu.w	#WC_ROW_BYTES,d2
	add.l	a1,d2
	move.l	d2,a6
	move.l	d4,d2
	bra.s	tcp_go
tc_points2:
	lea	tex_points2,a4
	mulu.w	#WC_ROW_BYTES,d2
	add.l	a1,d2
	move.l	d2,a6
	move.l	d4,d2
	lsr.l	#1,d2
	or.l	d4,d2
tcp_go:	not.l	d2
	adda.w	d1,a4
	move.w	d0,d3
	subq.w	#1,d3
tcp_1:	move.w	(a5),d0
	move.l	0(a4,d0.w),d0
	and.l	d2,(a6)
	or.l	d0,(a6)
	adda.w	(a2)+,a5
	lea	WC_ROW_BYTES(a6),a6
	dbf	d3,tcp_1
	rts

Tc_seethru_points:
	lea	tex_points,a4
	mulu.w	#WC_ROW_BYTES,d2
	add.l	a1,d2
	move.l	d2,a6
	move.l	d4,d2
	not.l	d2
	adda.w	d1,a4
	move.w	d0,d3
	subq.w	#1,d3
tsp_1:	move.w	(a5),d0
	beq.s	tsp_2			; see-through
	move.l	0(a4,d0.w),d0
	and.l	d2,(a6)
	or.l	d0,(a6)
tsp_2:	adda.w	(a2)+,a5
	lea	WC_ROW_BYTES(a6),a6
	dbf	d3,tsp_1
	rts

; ---------------------------------------------------------------------------
; Tc_pair -- two columns of a group with a block, as wc_pair: IN d4 = mask
;   of the left column, tc_first.  OUT: both drawn into wall_column (block)
;   and the buffer (above, below); d4 = mask of the column after them; d5,
;   d6, d7, a3 walked on as by two Tc_setup.  Takes d0-d3, a2, a4-a6.
; ---------------------------------------------------------------------------
Tc_pair:
	bsr	Tc_setup		; the left column
	sub.w	wc_bottom,d3
	move.w	d3,wc_a_below
	move.w	wc_top,d0
	sub.w	d2,d0			; its rows above the block
	ble.s	tcpa_1
	bsr	tc_points
tcpa_1:	move.w	d1,tc_ak
	move.l	a2,wc_a_steps
	move.l	a5,tc_aw
	ror.l	#1,d4
	bsr	Tc_setup		; the right column
	sub.w	wc_bottom,d3
	move.w	d3,wc_b_below
	move.w	wc_top,d0
	sub.w	d2,d0
	ble.s	tcpa_2
	bsr	tc_points
tcpa_2:	movem.l	d1/d4-d6/a0/a3,tc_keep
	move.l	tc_aw,a4		; the left column reads W
	move.l	wc_a_steps,a3
	adda.w	tc_bdelta,a5		; the right one B
	move.w	tc_ak,d0		; the table of the left column's bit k
	subq.w	#4,d0
	lsl.w	#8,d0			; (k - 1) * 1024
	lea	tex_pairs,a0
	adda.w	d0,a0
	move.w	tc_skip,d0
	tst.b	tc_first
	beq.s	tcpa_or
	mulu.w	#12,d0
	move.l	#tpl_move,-(sp)
	bra.s	tcpa_go
tcpa_or:
	mulu.w	#14,d0
	move.l	#tpl_or,-(sp)
tcpa_go:
	add.l	d0,(sp)
	move.w	wc_loops,d3
	lea	wall_column,a6
	rts				; into the loop

; ---- back from the loop: the points below the block, right then left ----
tc_pair_below:
	suba.w	tc_bdelta,a5		; the right column back on W
	move.l	a4,tc_aw
	move.l	a3,wc_a_steps
	movem.l	tc_keep,d1/d4		; the right column's bit and mask
	move.w	wc_b_below,d0
	ble.s	tcpb_1
	move.w	wc_bottom,d2
	addq.w	#1,d2
	bsr	tc_points
tcpb_1:	move.l	tc_aw,a5		; the left column
	move.l	wc_a_steps,a2
	move.w	tc_ak,d1
	rol.l	#1,d4
	move.w	wc_a_below,d0
	ble.s	tcpb_2
	move.w	wc_bottom,d2
	addq.w	#1,d2
	bsr	tc_points
tcpb_2:	movem.l	tc_keep+8,d5-d6/a0/a3
	ror.l	#2,d4			; the column after the pair
	rts

; TC_PAIR_LOOP -- \1 move or or; \2 bytes a row (Tc_pair reckons with it)
TC_PAIR_LOOP	MACRO
tpl\@:
	REPT	8
	move.w	(a4),d0
	or.b	(a5),d0
	IFC	'\1','or'
	move.l	0(a0,d0.w),d2
	or.l	d2,(a6)+
	ELSE
	move.l	0(a0,d0.w),(a6)+
	ENDC
	adda.w	(a3)+,a4
	adda.w	(a2)+,a5
	ENDR
tplz\@:
	IFNE	tplz\@-tpl\@-8*(\2)
	FAIL	"D3_WALLS.S: the entry into the form's pair loop reckons with other bytes a row"
	ENDC
	dbf	d3,tpl\@
	bra	tc_pair_below
	ENDM
tpl_or:		TC_PAIR_LOOP	or,14
tpl_move:	TC_PAIR_LOOP	move,12

	INCLUDE	"src/HULL/D3_ZOOM.S"	; objects (D12)
	INCLUDE	"src/HULL/D3_GEOM.S"	; the point grid and the sort (D13)
	INCLUDE	"src/HULL/D3_TEX.S"	; the renderer's forms (E33)

	IFD	FRAME_CLOCK
	INCLUDE	"src/HULL/FRAME_CLOCK.S"	; measuring build (handover-st-2026-11-12)
	ENDC
