; HULL/MONO_FLOOR.S -- the SM124's floor, ceiling and sky of the 3D view: a gradient instead of a flat pattern.
; Part of MONO_LIB.S, only in ENGINEMO.TOS (ZIEL_MONO); ST's file.
; The user, 2026-12-21.  DEVIATION (goals 1 and 2) D1
;
; Thalion's M3_DisUpd fills the 3D buffer above the horizon with
; Sky_colour and below it with Floor_colour, one longword over and over.
; In mono both are one of five levels: a cellar's floor and ceiling came out
; black, and by day a town's sky and floor showed the same columns.  Here the
; rows are filled once more, each with a longword of its own: eight points
; are sixteen dots, two rows of them, enough for an ordered 8x8 matrix
; (65 levels).  The walls keep their 2x2 patterns: they carry the drawing.
;
; **When.**  Behind Thalion's fill and ahead of the first thing drawn over
; it: Draw_horizon claims Horizon_preshift_handle first of all (towns), and
; Get_faces, ahead of every wall, Mapdata_handle.  Both claims pass
; St_abschrift_zeiger (ST_COPIES.S), so neither Thalion's code nor the 3D
; renderer is touched.  Neither is claimed between the frame's start and
; the fill.  Only in a frame with copies (sab_aktiv): there the buffer holds
; patterns.  A textured floor or ceiling (68020+) stays Thalion's.
;
; **How bright** (0..64 of 64 dots; the palette as it stands, stretched as
; the walls' patterns are, mono_gain):
;   floor    its colour, at least 10 in full light; 0.4 of it at the
;            horizon, 1.2 at the viewer's feet
;   ceiling  its colour, at least 4; 0.3 of it at the horizon, 1.5 above
;   sky      Thalion's own colour of each row (Current_sky), unstretched
; The least light falls with the brightest of colours 1..15, which are the
; ones Thalion dims: in the dark the floor goes black too.
;
; **Reading back** (Get_pixel: Thalion's stars, the pixel effects): a point
; that shows just what its row was filled with is sky, ceiling or floor
; (mono_fl_farbe); its pattern alone would say nothing.
; ***************************************************************************
MFL_ROWS	equ	144		; the 3D view, rows and points
MFL_ROW_BYTES	equ	72
MFL_LEVELS	equ	65

; Mono_fl_claim -- a claim in a frame with copies while the fill is due
; (mono_fl_faellig).  IN: d0.b = handle.  All registers stay.
Mono_fl_claim:
	cmp.b	Mapdata_handle,d0
	beq.b	mfl_jetzt
	tst.b	Horizon_flag
	beq.b	mfl_nicht
	cmp.b	Horizon_preshift_handle,d0
	beq.b	mfl_jetzt
mfl_nicht:
	rts
mfl_jetzt:
	sf	mono_fl_faellig
	movem.l	d0-d7/a0-a5,-(sp)
	bsr	mfl_pruefen		; mono_fl_zeilen for this light
	move.b	Floor_ceiling_status,d6
	moveq	#0,d0			; sky or ceiling: rows 0 .. scry-1
	move.w	scry,d1
	btst	#1,d6
	bne.b	mfl_boden
	bsr	mfl_fuellen
mfl_boden:
	btst	#0,d6
	bne.b	mfl_aus
	move.w	scry,d0			; floor: rows scry .. 143
	move.w	#MFL_ROWS,d1
	bsr	mfl_fuellen
mfl_aus:
	movem.l	(sp)+,d0-d7/a0-a5
	rts

; mfl_fuellen -- rows d0 .. d1-1 of the buffer from mono_fl_zeilen.
; Changes d0-d5/d7/a0-a4.
mfl_fuellen:
	sub.w	d0,d1
	ble.b	mff_aus
	move.l	MOVEP_ptr,a0
	move.w	d0,d2
	mulu.w	#MFL_ROW_BYTES,d2
	add.l	d2,a0
	lea	mono_fl_zeilen,a3
	add.w	d0,d0
	add.w	d0,d0
	add.w	d0,a3
	move.w	d1,d7
	subq.w	#1,d7
mff_z:	move.l	(a3)+,d0
	move.l	d0,d1
	move.l	d0,d2
	move.l	d0,d3
	move.l	d0,d4
	move.l	d0,d5
	move.l	d0,a1
	move.l	d0,a2
	move.l	d0,a4
	movem.l	d0-d5/a1-a2/a4,(a0)
	movem.l	d0-d5/a1-a2/a4,MFL_ROW_BYTES/2(a0)
	lea	MFL_ROW_BYTES(a0),a0
	dbf	d7,mff_z
mff_aus:
	rts

; mfl_pruefen -- mono_fl_zeilen as the palette, the sky and the map want it;
; built anew only when one of them changed (a light level, another map).
; Changes d0-d7/a0-a5.
mfl_pruefen:
	tst.b	mono_fl_init
	bne.b	mfp_da
	bsr	mfl_tabelle
	st	mono_fl_init
mfp_da:
	moveq	#0,d6			; stays 0 while nothing changed
	lea	mono_fl_key,a1
	move.l	sab_satz,a2
	move.w	ST_GEN(a2),mono_fl_gen
	move.l	a2,mono_fl_satz
	lea	-SE_S(a2),a0		; the palette as it stands
	moveq	#32/2-1,d7
	bsr.b	mfp_block
	move.w	scry,d0
	swap	d0
	tst.l	sky_pal
	sne	d0			; a sky with Thalion's rows
	move.l	d0,-(sp)
	move.l	sab_boden,-(sp)
	move.l	sab_himmel,-(sp)
	move.l	sp,a0
	moveq	#3-1,d7
	bsr.b	mfp_block
	lea	12(sp),sp
	lea	Current_sky,a0
	moveq	#MFL_ROWS/4-1,d7
	bsr.b	mfp_block
	tst.w	d6
	bne.b	mfl_bauen
	rts

; d7+1 longs from a0 into the key a1; d6 <> 0 if one differed.
mfp_block:
	move.l	(a0)+,d0
	cmp.l	(a1)+,d0
	beq.b	mfp_n
	move.l	d0,-4(a1)
	moveq	#1,d6
mfp_n:	dbf	d7,mfp_block
	rts

; mfl_bauen -- the longword of each row.  Changes d0-d7/a0-a5.
mfl_bauen:
	move.l	sab_satz,a5
	lea	-SE_S(a5),a5		; the entry
	bsr	mono_strecken		; mono_gain (MONO_SETS.S)
	; ---- the light: the brightest of colours 1..15, 0..150 ----
	moveq	#0,d5
	moveq	#15,d7
mfb_h:	move.w	d7,d0
	bsr	mfb_hell
	cmp.w	d5,d1
	bls.b	mfb_hn
	move.w	d1,d5
mfb_hn:	subq.w	#1,d7
	bne.b	mfb_h
	; ---- the floor ----
	move.l	sab_boden,d0
	bsr	mfl_nummer
	move.w	d0,mono_fl_bf
	bsr	mfb_hell
	mulu.w	#109,d1			; 150 -> 64 * 256
	move.w	d5,d0
	lsl.w	#4,d0			; at least 10 of 64 in full light
	cmp.w	d0,d1
	bcc.b	mfb_b1
	move.w	d0,d1
mfb_b1:	move.w	scry,d6			; downwards from the horizon
	move.w	#MFL_ROWS,d7
	sub.w	d6,d7
	move.w	#102,d3			; 0.4 * 256
	move.w	#205,d4			; + 0.8
	moveq	#1,d2
	bsr	mfb_verlauf
	; ---- the sky, or the ceiling ----
	move.l	sab_himmel,d0
	bsr	mfl_nummer
	move.w	d0,mono_fl_hf
	tst.l	sky_pal
	bne.b	mfb_himmel
	bsr	mfb_hell
	mulu.w	#109,d1
	move.w	d5,d0
	lsl.w	#3,d0			; at least 4 to 5 of 64
	cmp.w	d0,d1
	bcc.b	mfb_d1
	move.w	d0,d1
mfb_d1:	move.w	scry,d6			; upwards from the horizon
	move.w	d6,d7
	subq.w	#1,d6
	move.w	#77,d3			; 0.3
	move.w	#307,d4			; + 1.2
	moveq	#-1,d2
	bsr	mfb_verlauf
	bra.b	mfb_aus
mfb_himmel:
	lea	Current_sky,a4
	moveq	#0,d6
	move.w	scry,d7
	cmp.w	#MFL_ROWS/2,d7
	bls.b	mfb_s1
	moveq	#MFL_ROWS/2,d7		; Current_sky has no more
mfb_s1:	subq.w	#1,d7
mfb_s:	move.w	(a4)+,d1
	and.w	#$0FFF,d1
	bsr	mono_luma		; changes d1-d3
	mulu.w	#109,d1
	bsr	mfb_zeile
	addq.w	#1,d6
	dbf	d7,mfb_s
mfb_aus:
	rts

; The stretched brightness (0..150) of colour d0 of the entry a5: d1.w.
; Changes d2/d3.
mfb_hell:
	move.w	d0,d1
	add.w	d1,d1
	move.w	SE_KEY(a5,d1.w),d1
	and.w	#$0FFF,d1
	bsr	mono_luma
	mulu.w	mono_gain,d1
	lsr.l	#8,d1
	cmp.w	#150,d1
	bls.b	mfh_x
	move.w	#150,d1
mfh_x:	rts

; d7 rows from row d6 on in steps of d2, brightness d1 (64*256) times d3/256
; at the first and (d3+d4)/256 at the last.  Changes d0/d1/d6/d7/a0-a2.
mfb_verlauf:
	move.w	d7,a1
	subq.w	#1,a1			; the steps
	subq.w	#1,d7
	bmi.b	mfv_aus
	move.w	d1,a2
	moveq	#0,d0			; the row's number
mfv_z:	movem.l	d0/d2,-(sp)
	mulu.w	d4,d0
	move.w	a1,d1
	beq.b	mfv_1
	divu.w	d1,d0
mfv_1:	add.w	d3,d0			; the factor * 256
	move.w	a2,d1
	mulu.w	d0,d1
	lsr.l	#8,d1
	bsr	mfb_zeile
	movem.l	(sp)+,d0/d2
	addq.w	#1,d0
	add.w	d2,d6
	dbf	d7,mfv_z
mfv_aus:
	rts

; Row d6 gets the brightness d1.l (64*256 = white).  Changes d0-d2/a0.
mfb_zeile:
	add.l	#128,d1
	lsr.l	#8,d1
	cmp.w	#MFL_LEVELS-1,d1
	bls.b	mfz_1
	moveq	#MFL_LEVELS-1,d1
mfz_1:	lsl.w	#4,d1			; four longs a level, one per row & 3
	move.w	d6,d0
	and.w	#3,d0
	add.w	d0,d0
	add.w	d0,d0
	add.w	d0,d1
	lea	mono_fl_tab,a0
	move.l	0(a0,d1.w),d2
	move.w	d6,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	mono_fl_zeilen,a0
	move.l	d2,0(a0,d0.w)
	rts

; mfl_nummer -- Thalion's fill long d0 (byte p = plane p, all points) ->
; d0.w = the colour.  Changes d1/d2.
mfl_nummer:
	moveq	#0,d1
	moveq	#4-1,d2
mfn_p:	add.w	d1,d1			; plane 3 first: the lowest byte
	btst	#0,d0
	beq.b	mfn_0
	addq.w	#1,d1
mfn_0:	lsr.l	#8,d0
	dbf	d2,mfn_p
	move.w	d1,d0
	rts

; mfl_tabelle -- once: mono_fl_tab, per level 0..64 and row & 3 the long of
; eight points (byte p = plane p = dot p of the 2x2, bit 7 the left point).
; A dot is white if its place in the matrix is below the level.
; Changes d0-d5/a0-a2.
mfl_tabelle:
	lea	mono_fl_tab,a0
	moveq	#0,d0			; the level
mft_l:	moveq	#0,d1			; row & 3
mft_z:	moveq	#0,d2			; the plane
mft_p:	lea	mfl_matrix,a1
	move.w	d1,d3			; the matrix row: 2 * row + (plane >> 1)
	add.w	d3,d3
	btst	#1,d2
	beq.b	mft_o
	addq.w	#1,d3
mft_o:	lsl.w	#3,d3
	add.w	d3,a1
	btst	#0,d2			; the column: 2 * point + (plane & 1)
	beq.b	mft_e
	addq.l	#1,a1
mft_e:	moveq	#0,d4
	moveq	#0,d3
mft_x:	move.w	d3,d5
	and.w	#3,d5			; eight points are two matrix widths
	add.w	d5,d5
	add.b	d4,d4
	cmp.b	0(a1,d5.w),d0
	bls.b	mft_s
	addq.b	#1,d4
mft_s:	addq.w	#1,d3
	cmp.w	#8,d3
	bcs.b	mft_x
	move.b	d4,(a0)+
	addq.w	#1,d2
	cmp.w	#4,d2
	bcs.b	mft_p
	addq.w	#1,d1
	cmp.w	#4,d1
	bcs.b	mft_z
	addq.w	#1,d0
	cmp.w	#MFL_LEVELS,d0
	bcs.b	mft_l
	rts

; mono_fl_farbe -- Mono_get_pixel's question: does point d0 of line d1 show
; what the 3D view's row was filled with?  IN: d4.w = its pattern.  OUT: Z
; set and d4.w = the colour of floor, ceiling or sky, if so.  All other
; registers stay.
mono_fl_farbe:
	movem.l	d0-d3/a0-a1,-(sp)
	move.l	mono_fl_satz,d2
	beq	mfa_nein		; no 3D view yet
	move.l	Work_screen,d3
	cmp.l	Off_screen,d3
	bne	mfa_nein
	move.w	d0,d3			; the point
	move.w	d1,d0
	bsr	St_zeilensatz		; the line's set: still the 3D view's?
	cmp.l	a0,d2
	bne.b	mfa_nein
	move.w	ST_GEN(a0),d2
	cmp.w	mono_fl_gen,d2
	bne.b	mfa_nein
	sub.w	#Map3D_X,d3
	cmp.w	#MFL_ROWS,d3
	bcc.b	mfa_nein
	sub.w	#Map3D_Y,d0
	cmp.w	#MFL_ROWS,d0
	bcc.b	mfa_nein
	move.w	d0,d2			; the row
	add.w	d0,d0
	add.w	d0,d0
	lea	mono_fl_zeilen,a1
	add.w	d0,a1
	not.w	d3
	and.w	#7,d3			; the point's bit in each plane byte
	moveq	#0,d1
	btst	d3,(a1)+
	beq.b	mfa_p1
	addq.w	#1,d1
mfa_p1:	btst	d3,(a1)+
	beq.b	mfa_p2
	addq.w	#2,d1
mfa_p2:	btst	d3,(a1)+
	beq.b	mfa_p3
	addq.w	#4,d1
mfa_p3:	btst	d3,(a1)+
	beq.b	mfa_p4
	addq.w	#8,d1
mfa_p4:	cmp.w	d4,d1
	bne.b	mfa_nein
	move.w	mono_fl_hf,d4
	cmp.w	scry,d2
	bcs.b	mfa_ja
	move.w	mono_fl_bf,d4
mfa_ja:	movem.l	(sp)+,d0-d3/a0-a1
	cmp.w	d4,d4			; Z set
	rts
mfa_nein:
	movem.l	(sp)+,d0-d3/a0-a1
	move.w	#0,ccr			; Z clear
	rts

	SECTION	Fast_DATA,data
mfl_matrix:				; the ordered 8x8 matrix (Bayer), 0..63
	dc.b	0,32,8,40,2,34,10,42
	dc.b	48,16,56,24,50,18,58,26
	dc.b	12,44,4,36,14,46,6,38
	dc.b	60,28,52,20,62,30,54,22
	dc.b	3,35,11,43,1,33,9,41
	dc.b	51,19,59,27,49,17,57,25
	dc.b	15,47,7,39,13,45,5,37
	dc.b	63,31,55,23,61,29,53,21

	SECTION	Fast_BSS,bss
	even
mono_fl_satz:	ds.l	1		; the set of the last frame filled
mono_fl_key:	ds.l	32/2+3+MFL_ROWS/4	; what mono_fl_zeilen was built from
mono_fl_zeilen:	ds.l	MFL_ROWS	; per row its eight points, plane bytes
mono_fl_tab:	ds.l	MFL_LEVELS*4
mono_fl_gen:	ds.w	1		; and its ST_GEN
mono_fl_hf:	ds.w	1		; the colour of sky or ceiling
mono_fl_bf:	ds.w	1		; the floor's
mono_fl_faellig:	ds.b	1	; set: this frame's fill is still due
mono_fl_init:	ds.b	1		; mono_fl_tab is built
	even
	SECTION	Program,code
