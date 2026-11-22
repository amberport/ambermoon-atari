; ***************************************************************************
; D3_GEOM.S -- the geometry of a 3D frame: the point grid and the sort of
; the faces (D13).  Falcon Tempo's file (E31, 2026-11-18, cut out of
; D3_WALLS.S).  Unit "bibliothek" (engine.s), included by D3_WALLS.S.
; ***************************************************************************

; ***************************************************************************
; The geometry of a 3D frame: the point grid and the sort of the faces (D13).
;
; DEVIATION (goal 1), docs/17-deviations.md D13: our routines instead of
; Thalion's rotate_y and Quicksort (3D_MAP.S).  The results stay the same,
; bit for bit (D3CHECK, D3_FRAME.S, compares the frames they give).
;
; **What stays Thalion's:** all of Draw_dungeon but these two: the view
; rectangle, the grid itself (Rotate_points fills it, then projects it),
; NPCs, faces, drawing.  Thalion's file stays unchanged.  D3_bind
; (D3_FRAME.S, the table d3_binds) turns the first six bytes of rotate_y and
; of Quicksort into "jmp" to ours, once at the start, and only if the bytes
; are what Thalion's source says there; otherwise Thalion's routines stay
; (d3_hooked tells: bit 0 rotate_y, bit 1 Quicksort).  Each of ours does the
; six bytes it covers itself where it hands back to Thalion's (D3_thalion).
;
; **Why:** per 3D frame on the ST the sort costs about 75 k cycles, the
; rotation about 30 k (docs/05c, "Speed in 3D, step 0").
;
; **Rotation.**  Thalion's rotate_y turns each point with four muls.  The
; points from Rotate_points are a grid, patt_size apart in x and in y, so the
; products grow by the same amount from point to point.  Rotate_grid takes
; the products of the first point as Thalion does, then adds.  The sums are
; exact integers, so after Thalion's "asl.l #2" and "swap" every word is the
; same as Thalion's (also the offsets, which go into the high word).
;
; **Sort.**  Thalion's Quicksort always sorts by insertion (the limit is the
; whole list, "immer bubblesort"), ascending by the signed long in front of
; each entry, stable: an entry goes behind the equal ones before it.  The
; faces come mostly in falling order, so that is the slow case.  Sort_faces
; is a merge sort, stable as well, so the order is the same, equal keys
; included.
; ***************************************************************************

GEO_MAX		equ	Max_visible_walls+Max_visible_objects	; entries of wall_list0

	SECTION	Fast_BSS,bss
geo_save:	ds.l	3		; a4-a6 around the sort
geo_buffer:	ds.l	GEO_MAX*2	; the other half of the merge sort

	SECTION	Program,code

; ---------------------------------------------------------------------------
; Rotate_grid -- in place of rotate_y (from Rotate_points).
;   IN: a0 points (x, y words), a1 where to, d7.w number of points; Y_angle,
;   xoffset, zoffset.  OUT: as Thalion's; Thalion keeps no registers.
;   The grid path needs a0 = a1 and d7 = (drawsizex+1)*(drawsizey+1), as
;   Rotate_points calls it; anything else goes to Thalion's.
; ---------------------------------------------------------------------------
Rotate_grid:
	D3_ENTRY			; the frame start (D3_FRAME.S)
	IFD	D3_WAYS			; Thalion's way (D3_FRAME.S)
	tst.b	D3_thalion
	beq.s	rg_d3
	IFD	D3CHECK
	addq.l	#1,d3c_ways+12
	ENDC
	bra	rg_thalion
rg_d3:
	ENDC
rg_ours:
	cmp.l	a0,a1
	bne	rg_thalion
	tst.w	d7
	ble	rg_thalion
	move.w	drawsizex,d0
	addq.w	#1,d0
	move.w	drawsizey,d1
	addq.w	#1,d1
	mulu.w	d1,d0
	cmp.l	#16*16,d0
	bhi	rg_thalion
	cmp.w	d7,d0
	bne	rg_thalion
	; sin and cos, as Thalion takes them
	lea	Sinus_table,a2
	and.w	#slang-1,Y_angle
	move.w	Y_angle,d6
	neg.w	d6
	add.w	#slang,d6
	and.w	#slang-1,d6
	add.w	d6,d6
	move.w	0(a2,d6.w),d0		; sin
	add.w	#slang/2,d6
	and.w	#slang*2-1,d6
	move.w	0(a2,d6.w),d1		; cos
	; the first point, as Thalion turns it, shifted, the offsets on top
	move.w	(a0),d2
	move.w	2(a0),d3
	move.w	d2,d4
	move.w	d3,d5
	muls	d0,d2			; x*sin
	muls	d0,d3			; y*sin
	muls	d1,d4			; x*cos
	muls	d1,d5			; y*cos
	sub.l	d3,d4
	add.l	d2,d5
	asl.l	#2,d4			; d4 = x' of the row's first point, shifted
	asl.l	#2,d5			; d5 = z' of it
	move.w	xoffset,d2
	swap	d2
	clr.w	d2
	add.l	d2,d4
	move.w	zoffset,d2
	swap	d2
	clr.w	d2
	add.l	d2,d5
	; the steps: one square to the right, (cos, sin); one down, (-sin, cos)
	IFNE	patt_size-512
	FAIL	"D3_WALLS.S: Rotate_grid reckons with patt_size 512"
	ENDC
	move.w	d1,d2
	ext.l	d2
	asl.l	#8,d2
	asl.l	#3,d2			; d2 = cos * patt_size, shifted
	move.w	d0,d3
	ext.l	d3
	asl.l	#8,d3
	asl.l	#3,d3			; d3 = sin * patt_size, shifted
	move.w	drawsizex,a2
	move.w	drawsizey,d1		; low word: rows - 1, then columns - 1
rg_row:	swap	d1
	move.w	a2,d1
	move.l	d4,d6
	move.l	d5,d7
rg_col:	move.l	d6,d0
	swap	d0
	move.w	d0,(a1)+
	move.l	d7,d0
	swap	d0
	move.w	d0,(a1)+
	add.l	d2,d6
	add.l	d3,d7
	dbf	d1,rg_col
	sub.l	d3,d4
	add.l	d2,d5
	swap	d1
	dbf	d1,rg_row
	rts

; Thalion's rotate_y: the six bytes it lost, then on behind them.
rg_thalion:
	subq.w	#1,d7
	bmi.s	rg_out
	lea	Sinus_table,a2
	lea	rotate_y,a3		; a3: Thalion's loads it later
	jmp	10(a3)
rg_out:	rts

; ---------------------------------------------------------------------------
; Sort_faces -- in place of Quicksort (from Draw_dungeon).
;   IN: a0 list, d6.l bytes per entry, d7.w entries.  OUT: the list sorted
;   as Thalion's sorts it; Thalion keeps no registers (d0-d7, a0-a3 go).
;   Entries of eight bytes, at most GEO_MAX; anything else goes to Thalion's.
; ---------------------------------------------------------------------------
Sort_faces:
	D3_ENTRY			; the frame start (D3_FRAME.S)
	IFD	D3_WAYS			; Thalion's way (D3_FRAME.S)
	tst.b	D3_thalion
	beq.s	sf_d3
	IFD	D3CHECK
	addq.l	#1,d3c_ways+16
	ENDC
	bra	sf_thalion
sf_d3:
	ENDC
sf_ours:
	cmp.l	#8,d6
	bne	sf_thalion
	cmp.w	#GEO_MAX,d7
	bhi	sf_thalion
	cmp.w	#2,d7
	blt	sf_out
	movem.l	a4-a6,geo_save
	move.w	d7,d5
	lsl.w	#3,d5			; d5 = bytes of the list
	; pairs, in place: the second before the first only if it is smaller
	move.l	a0,a2
	move.w	d7,d0
	lsr.w	#1,d0
	subq.w	#1,d0
sf_pair:
	move.l	8(a2),d1
	cmp.l	(a2),d1
	bge.s	sf_pair_ok
	move.l	(a2),8(a2)
	move.l	d1,(a2)
	move.l	4(a2),d1
	move.l	12(a2),4(a2)
	move.l	d1,12(a2)
sf_pair_ok:
	lea	16(a2),a2
	dbf	d0,sf_pair
	; merge runs of 2, 4, 8 ... entries, back and forth
	move.l	a0,a4			; a4 = from
	lea	geo_buffer,a5		; a5 = to
	moveq	#16,d4			; d4 = bytes of a run
sf_pass:
	cmp.w	d5,d4
	bhs.s	sf_passes_done
	moveq	#0,d6			; d6 = offset of the pair of runs
	move.l	a0,-(sp)
sf_pairs:
	lea	0(a4,d6.w),a2		; left
	lea	0(a5,d6.w),a1		; out
	move.w	d6,d0
	add.w	d4,d0
	cmp.w	d5,d0
	bls.s	sf_1
	move.w	d5,d0
sf_1:	lea	0(a4,d0.w),a3		; end of the left, start of the right
	add.w	d4,d0
	cmp.w	d5,d0
	bls.s	sf_2
	move.w	d5,d0
sf_2:	lea	0(a4,d0.w),a6		; end of the right
	move.l	a3,a0			; right
	cmpa.l	a6,a0
	beq.s	sf_rest_left		; no right run: the left as it is
sf_merge:
	move.l	(a0),d1
	cmp.l	(a2),d1
	blt.s	sf_right		; right smaller: it first; equal: the left
	move.l	(a2)+,(a1)+
	move.l	(a2)+,(a1)+
	cmpa.l	a3,a2
	bne.s	sf_merge
	bra.s	sf_rest_right
sf_right:
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	cmpa.l	a6,a0
	bne.s	sf_merge
sf_rest_left:
	cmpa.l	a3,a2
	beq.s	sf_next
	move.l	(a2)+,(a1)+
	move.l	(a2)+,(a1)+
	bra.s	sf_rest_left
sf_rest_right:
	cmpa.l	a6,a0
	beq.s	sf_next
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	bra.s	sf_rest_right
sf_next:
	add.w	d4,d6
	add.w	d4,d6
	cmp.w	d5,d6
	blo.s	sf_pairs
	move.l	(sp)+,a0
	exg	a4,a5
	add.w	d4,d4
	bra.s	sf_pass
sf_passes_done:
	cmpa.l	a0,a4
	beq.s	sf_done
	; the result lies in geo_buffer: back into the list
	move.w	d7,d0
	subq.w	#1,d0
sf_back:
	move.l	(a4)+,(a0)+
	move.l	(a4)+,(a0)+
	dbf	d0,sf_back
sf_done:
	movem.l	geo_save,a4-a6
sf_out:	rts

; Thalion's Quicksort: the six bytes it lost, then on behind them.
sf_thalion:
	move.l	a0,a1
	move.w	d7,d0
	subq.w	#1,d0
	lea	Quicksort,a2		; a2: Thalion's loads it before use
	jmp	6(a2)
