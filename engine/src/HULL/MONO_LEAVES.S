; HULL/MONO_LEAVES.S -- the SM124's leaves of LIBRARY.S: the layout part of sixteen library routines in layout M.
; Part of MONO_LIB.S, only in ENGINEMO.TOS (ZIEL_MONO, E48, docs/12a 10.4);
; ST's file.  LIBRARY.S jumps here through LAYOUT_LEAF (vorspann.i) where a
; routine's layout part starts, with the registers its comment there names
; (main 11b77fb); each leaf leaves through the label named there.  The
; pointer's leaves replace their routines whole (same contract, rts).
;
; Layout M (ST_LIB.S): a group of sixteen points is the upper row's long at
; line + 4g and the lower row's at line + ST_HALB + 4g; point i's pattern
; bits 0 and 1 are bits 31-2i and 30-2i of the upper long, bits 2 and 3 the
; same in the lower.  Saved screen parts (Get_block in screen format, the
; pointer's backgrounds) keep a group as its upper long, then its lower:
; eight bytes, TROW, as on the colour ST.
; ***************************************************************************

; ***************************************************************************
; mono_text_gruppe -- one group of a row in one colour: the points of d7.w
; are cleared (pattern 0, colour 0), those of d5.w set to the fill a3/a4
; (MONO_FUELL, MONO_DRAW.S).  d5 within d7.
;   IN : a2 = the group on the screen.  All registers stay.
; ***************************************************************************
mono_text_gruppe:
	movem.l	d0-d2,-(sp)
	move.w	d7,d0
	bsr	mono_maske
	move.l	d0,d2
	not.l	d2			; kept
	move.w	d5,d0
	bsr	mono_maske
	move.l	d0,d1			; set
	move.l	a3,d0
	and.l	d1,d0
	and.l	d2,(a2)
	or.l	d0,(a2)
	move.l	a4,d0
	and.l	d1,d0
	and.l	d2,ST_HALB(a2)
	or.l	d0,ST_HALB(a2)
	movem.l	(sp)+,d0-d2
	rts

; ***************************************************************************
; Mono_put_unmasked -- Put_unmasked_block, a source in screen format (what
; Mono_get_block saved): per line d6 blocks of eight bytes.
; ***************************************************************************
Mono_put_unmasked:
	moveq	#0,d0
	move.w	d6,d0
	lsl.w	#3,d0			; a source line
mpu_z:	move.l	a1,a2
	move.l	a0,a3
	move.w	bl_anzahl,d2
	subq.w	#1,d2
	bmi.b	mpu_n
mpu_b:	move.l	(a3)+,(a2)
	move.l	(a3)+,ST_HALB(a2)
	addq.l	#SCREEN_GROUP,a2
	dbf	d2,mpu_b
mpu_n:	add.l	d0,a0
	lea	SCRROW(a1),a1
	dbf	d7,mpu_z
	jmp	pub_out

; ***************************************************************************
; Mono_get_block -- Get_block in screen format: per line d6 groups of eight
; bytes (the upper long, the lower).
; ***************************************************************************
Mono_get_block:
mgb_z:	move.l	a1,a2
	move.w	d6,d4
	subq.w	#1,d4
	bmi.b	mgb_n
mgb_b:	move.l	(a2),(a0)+
	move.l	ST_HALB(a2),(a0)+
	addq.l	#SCREEN_GROUP,a2
	dbf	d4,mgb_b
mgb_n:	lea	SCRROW(a1),a1
	dbf	d7,mgb_z
	jmp	gb_out

; ***************************************************************************
; Mono_duplicate -- Duplicate_block's copy from the shown screen into
; Off_screen: per line d6 groups, both rows.
; ***************************************************************************
Mono_duplicate:
mdu_z:	move.l	a0,a2
	move.l	a1,a3
	move.w	d6,d2
	subq.w	#1,d2
mdu_b:	move.l	ST_HALB(a2),ST_HALB(a3)
	move.l	(a2)+,(a3)+
	dbf	d2,mdu_b
	lea	SCRROW(a0),a0
	lea	SCRROW(a1),a1
	dbf	d3,mdu_z
	jmp	db_zeiger

; ***************************************************************************
; Mono_get_pixel -- Get_pixel: the pattern of point x & 15 of the group a0;
; Platz_rueck (gp_ende) turns it into Thalion's colour through ST_REP,
; which the mono sets keep per pattern (MONO_SETS.S).
; ***************************************************************************
Mono_get_pixel:
	move.w	d0,d3
	and.w	#15,d3
	add.w	d3,d3
	moveq	#31,d1
	sub.w	d3,d1			; bit 31-2i: top left
	moveq	#0,d4
	move.l	(a0),d2
	btst	d1,d2
	beq.b	mgp_0
	addq.w	#1,d4
mgp_0:	subq.w	#1,d1			; top right
	btst	d1,d2
	beq.b	mgp_1
	addq.w	#2,d4
mgp_1:	move.l	ST_HALB(a0),d2
	btst	d1,d2			; bottom right
	beq.b	mgp_2
	addq.w	#8,d4
mgp_2:	addq.w	#1,d1			; bottom left
	btst	d1,d2
	beq.b	mgp_3
	addq.w	#4,d4
mgp_3:	move.w	2(sp),d1		; the line again
	jsr	mono_fl_farbe		; the 3D view's floor or sky (MONO_FLOOR.S)
	bne.b	mgp_r
	movem.l	(sp)+,d1-d3/a0-a1	; as Get_pixel's end
	rts
mgp_r:	jmp	gp_ende

; ***************************************************************************
; Mono_char_at -- Put_char_at's rows: the character's points in the colour's
; pattern (Zeilenfarbe gives the pattern in mono).
; ***************************************************************************
Mono_char_at:
	move.w	txt_y(a5),d0
	move.w	v_colour(a5),d1
	jsr	Zeilenfarbe
	MONO_FUELL
mca_row:
	moveq	#0,d6
	move.b	(a1)+,d6
	beq.b	mca_next		; an empty row
	lsl.l	d3,d6
	btst	#8,d3
	beq.b	mca_snd			; outside the CA
	move.l	d6,d5
	swap	d5
	tst.w	d5
	beq.b	mca_snd
	move.w	d5,d7
	move.l	a0,a2
	bsr	mono_text_gruppe
mca_snd:
	btst	#9,d3
	beq.b	mca_next		; outside the CA
	move.w	d6,d5
	beq.b	mca_next
	move.w	d5,d7
	lea	SCREEN_GROUP(a0),a2
	bsr	mono_text_gruppe
mca_next:
	lea	SCRROW(a0),a0
	dbf	d4,mca_row
	jmp	pg_aus

; ***************************************************************************
; Mono_char_pair -- Put_char_pair's rows: the character in its colour, the
; shadow (the row above, one point to the right) in colour 0.
; ***************************************************************************
Mono_char_pair:
	move.l	d6,-(sp)
	move.w	txt_y(a5),d0
	move.w	v_colour(a5),d1
	jsr	Zeilenfarbe
	MONO_FUELL
	move.l	(sp)+,d1		; the row above, shifted
mcp_row:
	moveq	#0,d6			; the character's row, shifted
	subq.w	#1,d2
	bmi.b	mcp_leer		; below the character: shadow only
	move.b	(a1)+,d6
	beq.b	mcp_leer
	lsl.l	d3,d6
mcp_leer:
	move.l	d1,d0
	lsr.l	#1,d0			; the shadow
	move.l	d6,d1			; the next row's row above
	or.l	d6,d0			; every point of this row
	beq.b	mcp_next
	btst	#8,d3
	beq.b	mcp_snd			; outside the CA
	move.l	d0,d7
	swap	d7
	tst.w	d7
	beq.b	mcp_snd
	move.l	d6,d5
	swap	d5
	move.l	a0,a2
	bsr	mono_text_gruppe
mcp_snd:
	btst	#9,d3
	beq.b	mcp_next		; outside the CA
	move.w	d0,d7
	beq.b	mcp_next
	move.w	d6,d5
	lea	SCREEN_GROUP(a0),a2
	bsr	mono_text_gruppe
mcp_next:
	lea	SCRROW(a0),a0
	dbf	d4,mcp_row
	jmp	pp_aus

; ***************************************************************************
; Mono_line_flush -- Line_flush's rows: the line buffer's points in the ink,
; their shadow in colour 0 (unless Shadow_colour says none).
; ***************************************************************************
Mono_line_flush:
	move.w	lb_y,d0
	move.w	v_colour(a5),d1
	jsr	Zeilenfarbe
	MONO_FUELL
	moveq	#-1,d6			; shadow mask: all, or none at -1
	tst.w	Shadow_colour
	beq.b	mlf_row
	moveq	#0,d6
mlf_row:
	move.l	a0,a2
	move.l	a1,a6
	move.w	d3,d2
mlf_blk:
	move.l	-LB_STRIDE-2(a6),d7	; the row above: the word before, this one
	lsr.l	#1,d7			; the shadow, in the low word
	and.w	d6,d7
	move.w	(a6)+,d5		; the points
	or.w	d5,d7			; every point written
	beq.b	mlf_leer
	bsr	mono_text_gruppe
mlf_leer:
	addq.l	#SCREEN_GROUP,a2
	dbf	d2,mlf_blk
	lea	SCRROW(a0),a0
	lea	LB_STRIDE(a1),a1
	dbf	d4,mlf_row
	jmp	lf_nach

; ***************************************************************************
; Mono_silhouette -- Put_masked_silhouette: the OR of the source's planes as
; the shape, in the colour's pattern of each line (colour 0 clears).
;
; Tempo (automap, 2026-12-18): the target groups are clamped to
; bl_links..bl_rechts once per call, and each visible group is written once
; (the right part of column t-1 and the left part of column t together),
; with no Bl_sichtbar per column.  One plane on the group boundary (the
; automap's floor) takes msi_eins: one source word a group, its mask from
; mono_doppel inline.  Before, every column called Bl_sichtbar twice and
; mono_text_gruppe (two mono_maske) for each part.
; ***************************************************************************
; MSI_SETZEN -- the points d0.w into the group a2, in the fill a3/a4; a5 =
; mono_doppel.  Changes d0, d1, d5.
MSI_SETZEN	MACRO
	moveq	#0,d1
	move.b	d0,d1
	add.w	d1,d1
	move.w	0(a5,d1.w),d5		; points 8..15
	lsr.w	#8,d0
	add.w	d0,d0
	move.w	0(a5,d0.w),d0		; points 0..7
	swap	d0
	move.w	d5,d0			; the points, two bits each
	move.l	d0,d1
	not.l	d1			; kept
	move.l	a3,d5
	and.l	d0,d5
	and.l	d1,(a2)
	or.l	d5,(a2)
	move.l	a4,d5
	and.l	d0,d5
	and.l	d1,ST_HALB(a2)
	or.l	d5,ST_HALB(a2)
	ENDM

Mono_silhouette:
	move.l	a5,-(sp)		; a leaf: LIBRARY.S saved d0-d7/a0-a4,
	move.l	a6,-(sp)		;  a5 and a6 are ours to keep
	move.w	d5,msi_eb		; planes of the source
	move.w	d4,msi_farbe
	move.w	d1,d2			; the line, for the colour
	move.w	d0,d5
	and.w	#15,d5
	move.w	d5,msi_s		; the shift
	asr.w	#4,d0
	ext.l	d0
	lsl.l	#2,d0			; * SCREEN_GROUP, X may lie left of the screen
	move.l	Work_screen,a1
	mulu.w	#SCRROW,d1
	add.l	d1,a1
	add.l	d0,a1			; group 0 of the first line
	; ---- the target groups: bl_links..bl_rechts within 0..d6-1, or
	; 0..d6 off the group boundary (the last column's right part) ----
	move.w	bl_links,d0
	bpl.b	msi_l_ok
	moveq	#0,d0
msi_l_ok:
	move.w	d6,d1
	tst.w	d5
	bne.b	msi_r_max
	subq.w	#1,d1
msi_r_max:
	cmp.w	bl_rechts,d1
	ble.b	msi_r_ok
	move.w	bl_rechts,d1
msi_r_ok:
	sub.w	d0,d1			; groups - 1
	bmi	msi_aus
	move.w	d1,msi_tn
	move.w	d0,msi_t0
	move.w	msi_eb,d1		; a source line: planes * d6 words
	mulu.w	d6,d1
	add.l	d1,d1
	move.l	d1,msi_zs
	lea	mono_doppel,a5
	subq.w	#1,d7
	move.w	d7,msi_n
msi_row:
	move.w	d2,d0
	move.w	msi_farbe,d1
	jsr	Zeilenfarbe
	MONO_FUELL
	addq.w	#1,d2
	move.w	msi_t0,d3		; the first target group t
	move.w	d3,d0
	lsl.w	#2,d0
	lea	0(a1,d0.w),a2
	move.w	msi_tn,d7
	tst.w	msi_s
	bne	msi_allg
	cmp.w	#1,msi_eb
	bne	msi_allg
	; ---- one plane on the group boundary: source word t is group t ----
	move.w	d3,d0
	add.w	d0,d0
	lea	0(a0,d0.w),a6
msi_eins:
	move.w	(a6)+,d0
	beq.b	msi_e_leer
	MSI_SETZEN
msi_e_leer:
	addq.l	#SCREEN_GROUP,a2
	dbf	d7,msi_eins
	bra	msi_zeile
	; ---- any planes, any shift: group t = (w(t-1) << 16 | w(t)) >> s ----
msi_allg:
	move.w	d3,d0
	subq.w	#1,d0
	bsr	msi_wort		; d4 = w(t-1)
msi_a_g:
	move.w	d4,d5
	swap	d5			; high word: w(t-1)
	move.w	d3,d0
	bsr	msi_wort
	move.w	d4,d5			; low word: w(t), kept in d4 for t+1
	move.w	msi_s,d0
	lsr.l	d0,d5
	move.w	d5,d0
	beq.b	msi_a_leer
	MSI_SETZEN
msi_a_leer:
	addq.l	#SCREEN_GROUP,a2
	addq.w	#1,d3
	dbf	d7,msi_a_g
msi_zeile:
	add.l	msi_zs,a0
	lea	SCRROW(a1),a1
	subq.w	#1,msi_n
	bpl	msi_row
msi_aus:
	move.l	(sp)+,a6
	move.l	(sp)+,a5
	jmp	pms_out

; msi_wort -- d4.w = the OR of the source's planes in column d0.w of the
; line a0, 0 outside 0..d6-1.  Changes d0, d1, a6.
msi_wort:
	moveq	#0,d4
	tst.w	d0
	bmi.b	msw_aus
	cmp.w	d6,d0
	bge.b	msw_aus
	add.w	d0,d0
	lea	0(a0,d0.w),a6
	move.w	msi_eb,d1
	subq.w	#1,d1
	bmi.b	msw_aus
msw_p:	or.w	(a6),d4
	add.w	d6,a6
	add.w	d6,a6
	dbf	d1,msw_p
msw_aus:
	rts

; ***************************************************************************
; Mono_maskiert_setzen -- Maskiert_setzen: a source of d6 groups a line in
; screen format (upper long, lower long), at any X, through the mask.  The
; mask: for pmo_puffer (Quelle_aufweiten) the source's own, which
; Quelle_aufweiten keeps in pmo_maske (a dark colour shows pattern 0 and is
; still opaque); for any other source the points whose pattern is not 0.
; ***************************************************************************
Mono_maskiert_setzen:
	cmpa.l	#pmo_puffer,a0
	seq	mms_eigen		; set: the masks are in pmo_maske
	lea	pmo_maske,a4
	move.w	d0,d5
	and.w	#15,d5
	add.w	d5,d5			; twice the shift: two bits a point
	asr.w	#4,d0
	ext.l	d0
	lsl.l	#2,d0			; * SCREEN_GROUP, X may lie left of the screen
	move.l	Work_screen,a1
	mulu.w	#SCRROW,d1
	add.l	d1,a1
	add.l	d0,a1			; group 0 of the first line
	subq.w	#1,d7
	bpl.b	mms_row
	jmp	pm2_ende
mms_row:
	move.l	a1,a2
	moveq	#0,d4			; column c
mms_col:
	tst.b	mms_eigen
	beq.b	mms_aus_bild
	move.w	(a4)+,d0		; 1 = opaque
	bsr	mono_maske
	bra.b	mms_maske
mms_aus_bild:
	move.l	(a0),d0			; a point is opaque where its pattern
	or.l	4(a0),d0		; is not 0
	move.l	d0,d1
	add.l	d1,d1
	or.l	d1,d0
	and.l	#$AAAAAAAA,d0
	move.l	d0,d1
	lsr.l	#1,d1
	or.l	d1,d0
mms_maske:
	move.l	(a0)+,d2		; upper
	move.l	(a0)+,d3		; lower
	move.w	d4,d1
	jsr	Bl_sichtbar
	bcs.b	mms_rechts
	move.l	d0,-(sp)		; kept for the right part
	move.l	d2,-(sp)
	move.l	d3,-(sp)
	lsr.l	d5,d0
	lsr.l	d5,d2
	lsr.l	d5,d3
	move.l	a2,a3
	bsr.b	mms_setzen
	move.l	(sp)+,d3
	move.l	(sp)+,d2
	move.l	(sp)+,d0
mms_rechts:
	tst.w	d5
	beq.b	mms_weiter		; on the group boundary: no right part
	move.w	d4,d1
	addq.w	#1,d1
	jsr	Bl_sichtbar
	bcs.b	mms_weiter
	moveq	#32,d1
	sub.w	d5,d1
	lsl.l	d1,d0
	lsl.l	d1,d2
	lsl.l	d1,d3
	lea	SCREEN_GROUP(a2),a3
	bsr.b	mms_setzen
mms_weiter:
	addq.l	#SCREEN_GROUP,a2
	addq.w	#1,d4
	cmp.w	d6,d4
	blt.b	mms_col
	lea	SCRROW(a1),a1
	dbf	d7,mms_row
	jmp	pm2_ende

; mms_setzen -- the group a3: where d0 has its bits, d2 (upper) and d3
; (lower).  Destroys d1.
mms_setzen:
	move.l	d0,d1
	not.l	d1
	and.l	(a3),d1
	or.l	d2,d1
	move.l	d1,(a3)
	move.l	d0,d1
	not.l	d1
	and.l	ST_HALB(a3),d1
	or.l	d3,d1
	move.l	d1,ST_HALB(a3)
	rts

; ***************************************************************************
; The pointer (LIBRARY.S, findings 280, 281): the same ways as there.  A
; spot is two groups of MPTR_H lines; its saved background keeps per line
; the left group's upper and lower long, then the right group's (16 bytes,
; 2*TROW as on the colour ST).  The images come from the ST's pointer parts
; (ST_POINTER.S): St_block gives a line in layout M as the upper and the
; lower long (8 bytes, PLANES*2), Zeiger_vbild shifts them (szv_lage).
; zg_vmaske keeps per position and line the left and the right group's
; mask as longs, two bits a point (1 = background).
; ***************************************************************************
	IFEQ	POINTER_PER_LINE
	FAIL	"the mono pointer takes Zeiger_vbild (POINTER_PER_LINE)"
	ENDC
	IFNE	(MPTR_H*2*TROW-16*MPTR_H)|(PLANES*2-8)
	FAIL	"the mono pointer: 16 bytes a background line, 8 an image line"
	ENDC

Mono_zeiger_in_puffer:
	movem.l	d0-d7/a0-a4,-(sp)
	jsr	Fleck_adresse		; a1 = the spot on the screen
	move.l	zg_bg,a0		; ---- save the background ----
	move.l	a1,a2
	move.w	#MPTR_H-1,d6
mzi_s:	move.l	(a2),(a0)+
	move.l	ST_HALB(a2),(a0)+
	move.l	SCREEN_GROUP(a2),(a0)+
	move.l	ST_HALB+SCREEN_GROUP(a2),(a0)+
	lea	SCRROW(a2),a2
	dbf	d6,mzi_s
	bra.b	mzz_zeichnen

Mono_zeiger_zeichnen:
	movem.l	d0-d7/a0-a4,-(sp)
	jsr	Fleck_adresse
mzz_zeichnen:
	; as zp_zeichnen: the spot's clamp, the shift, the rows
	move.l	zg_bg,a4
	move.l	p_mptr(a5),a0
	move.l	p_mmsk(a5),a2
	move.w	d0,d7			; the spot's block
	bpl.b	mzz_b0
	moveq	#0,d7
mzz_b0:	cmp.w	#SCRW-2*MPTR_W,d7
	bls.b	mzz_b1
	move.w	#SCRW-2*MPTR_W,d7
mzz_b1:	and.w	#$FFF0,d7
	moveq	#16,d4
	add.w	d7,d4
	sub.w	d0,d4			; shift = 16 - (x - block)
	moveq	#0,d0			; d0 = 0: shift left
	tst.w	d4
	bpl.b	mzz_b2
	neg.w	d4			; corner in the right block
	moveq	#1,d0			; shift right
mzz_b2:	move.w	d1,d6			; the spot's line
	bpl.b	mzz_y0
	moveq	#0,d6
mzz_y0:	cmp.w	#SCRH-MPTR_H,d6
	bls.b	mzz_y1
	move.w	#SCRH-MPTR_H,d6
mzz_y1:	sub.w	d1,d6			; > 0: cut at the top, < 0: at the bottom
	bmi.b	mzz_unten
	move.w	d6,d2			; image rows skipped
	move.w	d6,d7
	mulu.w	#PLANES*2,d7
	add.l	d7,a0
	add.l	d7,a2
	neg.w	d6
	add.w	#MPTR_H-1,d6		; rows - 1
	bra.b	mzz_rows
mzz_unten:
	moveq	#0,d2
	move.w	d6,d7
	neg.w	d7
	move.w	d7,d3
	mulu.w	#2*TROW,d3
	add.l	d3,a4
	mulu.w	#SCRROW,d7
	add.l	d7,a1			; start lower in the spot
	add.w	#MPTR_H-1,d6
mzz_rows:
	tst.w	d6
	bmi	mzz_out
	tst.w	d1
	bpl.b	mzz_los
	moveq	#0,d1
mzz_los:
	tst.w	d0
	bne.b	mzz_langsam
	move.w	d4,d7
	subq.w	#1,d7
	cmp.w	#15,d7
	bls	mzz_schnell
mzz_langsam:
	; ---- any shift: the image of this place unshifted (Zeiger_bild),
	; each long shifted per line (mzz_fenster).  k = points left of the
	; right group: d4 for a left shift, -d4 for a right one. ----
	move.w	d1,-(sp)
	sub.w	d2,d1			; the screen line of image line 0
	jsr	Zeiger_bild
	move.w	(sp)+,d1
	tst.w	d0
	beq.b	mzz_k
	neg.w	d4
mzz_k:
mzz_row:
	move.w	(a2),d0			; the mask line: 1 = transparent
	not.w	d0
	bsr	mono_maske
	move.l	d0,d2
	bsr	mzz_fenster
	move.l	d2,d0			; the pointer's points, left group
	move.l	d3,d5			; right group
	move.l	(a0),d2			; upper row
	bsr	mzz_fenster
	move.l	d0,d7
	not.l	d7
	and.l	(a4),d7
	or.l	d2,d7
	move.l	d7,(a1)
	move.l	d5,d7
	not.l	d7
	and.l	8(a4),d7
	or.l	d3,d7
	move.l	d7,SCREEN_GROUP(a1)
	move.l	4(a0),d2		; lower row
	bsr	mzz_fenster
	move.l	d0,d7
	not.l	d7
	and.l	4(a4),d7
	or.l	d2,d7
	move.l	d7,ST_HALB(a1)
	move.l	d5,d7
	not.l	d7
	and.l	12(a4),d7
	or.l	d3,d7
	move.l	d7,ST_HALB+SCREEN_GROUP(a1)
	addq.l	#PLANES*2,a0
	addq.l	#PLANES*2,a2
	lea	2*TROW(a4),a4
	lea	SCRROW(a1),a1
	dbf	d6,mzz_row
	bra.b	mzz_out

; ---- the preshifted way (zp_schnell): the corner in the left group ----
mzz_schnell:
	moveq	#16,d0
	sub.w	d4,d0			; o
	move.w	zg_vfertig,d7		; o not yet made for this pointer: now
	btst	d0,d7
	bne.b	mzz_fertig
	jsr	Zeiger_position
mzz_fertig:
	lea	zg_vmaske,a2		; the mask lines for o
	move.w	d0,d7
	mulu.w	#MPTR_H*8,d7
	add.l	d7,a2
	move.w	d2,d7
	lsl.w	#3,d7
	add.w	d7,a2			; skipped rows
	move.w	d4,d7
	move.w	d1,-(sp)
	sub.w	d2,d1			; the screen line of image line 0
	jsr	Zeiger_vbild		; a0 = the lines, from their places
	move.w	(sp)+,d1
	mulu.w	#2*TROW,d2
	add.l	d2,a0			; skipped rows
mzz_f_row:
	move.l	(a2)+,d3		; the left group's mask
	move.l	(a4)+,d7
	and.l	d3,d7
	or.l	(a0)+,d7
	move.l	d7,(a1)
	move.l	(a4)+,d7
	and.l	d3,d7
	or.l	(a0)+,d7
	move.l	d7,ST_HALB(a1)
	move.l	(a2)+,d3		; the right group's
	move.l	(a4)+,d7
	and.l	d3,d7
	or.l	(a0)+,d7
	move.l	d7,SCREEN_GROUP(a1)
	move.l	(a4)+,d7
	and.l	d3,d7
	or.l	(a0)+,d7
	move.l	d7,ST_HALB+SCREEN_GROUP(a1)
	lea	SCRROW(a1),a1
	dbf	d6,mzz_f_row
mzz_out:
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; mzz_fenster -- a line's long of sixteen points (d2) in the spot's two
; groups, shifted k = d4.w points left of the right group (-15..31).
;   OUT: d2 = the left group's long, d3 = the right's.  Destroys d7.
mzz_fenster:
	cmp.w	#16,d4
	blt.b	mzf_teil
	move.w	d4,d7			; k >= 16: in the left group only
	add.w	d7,d7
	sub.w	#32,d7
	lsl.l	d7,d2
	moveq	#0,d3
	rts
mzf_teil:
	tst.w	d4
	bmi.b	mzf_rechts
	move.l	d2,d3			; 0 <= k < 16: across both
	move.w	d4,d7
	add.w	d7,d7
	lsl.l	d7,d3
	moveq	#32,d7
	sub.w	d4,d7
	sub.w	d4,d7
	lsr.l	d7,d2			; (by 32: 0, the 68000 counts to 63)
	rts
mzf_rechts:
	move.w	d4,d7			; k < 0: in the right group only
	neg.w	d7
	add.w	d7,d7
	lsr.l	d7,d2
	move.l	d2,d3
	moveq	#0,d2
	rts

; Mono_zeiger_position -- zg_vmaske for position o = d0.w (Zeiger_position's
; contract): per line the two groups' masks as longs, 1 = background.  The
; image is Zeiger_vbild's (POINTER_PER_LINE).  All registers stay.
Mono_zeiger_position:
	movem.l	d0-d1/d6-d7/a0-a1,-(sp)
	move.w	d0,d1
	mulu.w	#MPTR_H*8,d1
	lea	zg_vmaske,a1
	add.l	d1,a1
	moveq	#16,d6
	sub.w	d0,d6			; shift left by 16 - o
	lea	zg_maske,a0
	moveq	#MPTR_H-1,d7
mzv_m:	moveq	#0,d0
	move.w	(a0),d0
	not.w	d0			; the pointer's points
	lsl.l	d6,d0
	move.w	d0,d1			; the right group
	swap	d0			; the left
	bsr	mono_maske
	not.l	d0			; 1 = background
	move.l	d0,(a1)+
	move.w	d1,d0
	bsr	mono_maske
	not.l	d0
	move.l	d0,(a1)+
	addq.l	#PLANES*2,a0		; the next line
	dbf	d7,mzv_m
	move.w	2(sp),d0		; o
	move.w	zg_vfertig,d1
	bset	d0,d1
	move.w	d1,zg_vfertig
	movem.l	(sp)+,d0-d1/d6-d7/a0-a1
	rts

; Mono_zeiger_aus_puffer -- the saved background back into the spot.
Mono_zeiger_aus_puffer:
	movem.l	d0-d6/a0-a3,-(sp)
	jsr	Fleck_adresse
	move.l	zg_bg,a0
	move.w	#MPTR_H-1,d6
mza_row:
	move.l	(a0)+,(a1)
	move.l	(a0)+,ST_HALB(a1)
	move.l	(a0)+,SCREEN_GROUP(a1)
	move.l	(a0)+,ST_HALB+SCREEN_GROUP(a1)
	lea	SCRROW(a1),a1
	dbf	d6,mza_row
	movem.l	(sp)+,d0-d6/a0-a3
	rts

; Mono_zeiger_aus_rechteck -- the saved background back, only within blocks
; d2..d3 and lines d4..d5 (Zeiger_aus_rechteck's contract).
Mono_zeiger_aus_rechteck:
	movem.l	d0-d7/a0-a3,-(sp)
	move.w	d2,d6			; the blocks to d6/d7
	move.w	d3,d7
	jsr	Fleck_lage		; d2 = first block, d3 = first line
	jsr	Fleck_adresse		; a1 = the spot on the screen
	move.l	zg_bg,a0
	moveq	#MPTR_H-1,d1
mzr_zeile:
	cmp.w	d4,d3			; the line in the rectangle?
	blt.b	mzr_weiter
	cmp.w	d5,d3
	bgt.b	mzr_weiter
	move.w	d2,d0			; the spot's left block
	cmp.w	d6,d0
	blt.b	mzr_rechts
	cmp.w	d7,d0
	bgt.b	mzr_rechts
	move.l	(a0),(a1)
	move.l	4(a0),ST_HALB(a1)
mzr_rechts:
	addq.w	#1,d0			; the right block
	cmp.w	d6,d0
	blt.b	mzr_weiter
	cmp.w	d7,d0
	bgt.b	mzr_weiter
	move.l	8(a0),SCREEN_GROUP(a1)
	move.l	12(a0),ST_HALB+SCREEN_GROUP(a1)
mzr_weiter:
	lea	2*TROW(a0),a0
	lea	SCRROW(a1),a1
	addq.w	#1,d3
	dbf	d1,mzr_zeile
	movem.l	(sp)+,d0-d7/a0-a3
	rts

; Mono_fleck_mischen -- spot B's background composed (Fleck_mischen's
; contract): where B lies over A from A's background, elsewhere from the
; screen.  fm_vorab counts the screen's groups TROW apart; mfm_vorab puts
; a3 at SCREEN_GROUP.  Backgrounds: 8 bytes a group, as fm_vorab counts.
Mono_fleck_mischen:
	movem.l	d0-d7/a0-a4,-(sp)
	bsr	mfm_vorab
mfm_zeile:
	move.w	d6,d2			; A's line at this line of B
	add.w	d1,d2
	cmp.w	#MPTR_H,d2
	bcc.b	mfm_frei		; (unsigned: negative too)
	lsl.w	#4,d2			; 2*TROW a line
	lea	(a0,d2.w),a2		; A's background, this line
	tst.w	d0
	bmi.b	mfm_ls
	lea	(a2,d0.w),a4		; left group from A's background
	move.l	(a4)+,(a1)+
	move.l	(a4)+,(a1)+
	bra.b	mfm_r
mfm_ls:	move.l	(a3),(a1)+		; left group from the screen
	move.l	ST_HALB(a3),(a1)+
mfm_r:	tst.w	d4
	bmi.b	mfm_rs
	lea	(a2,d4.w),a4
	move.l	(a4)+,(a1)+
	move.l	(a4)+,(a1)+
	bra.b	mfm_weiter
mfm_frei:
	move.l	(a3),(a1)+		; A not in this line: the screen
	move.l	ST_HALB(a3),(a1)+
mfm_rs:	move.l	SCREEN_GROUP(a3),(a1)+
	move.l	ST_HALB+SCREEN_GROUP(a3),(a1)+
mfm_weiter:
	lea	SCRROW(a3),a3
	addq.w	#1,d6
	cmp.w	#MPTR_H,d6
	bcs.b	mfm_zeile
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; Mono_fleck_ausser -- spot B's saved background (a0) back, except where
; spot A (d0/d1) lies (Fleck_ausser's contract).
Mono_fleck_ausser:
	movem.l	d0-d7/a0-a4,-(sp)
	bsr	mfm_vorab
	move.l	a0,a1			; B's background, group by group
mfa_zeile:
	move.w	d6,d2
	add.w	d1,d2
	cmp.w	#MPTR_H,d2
	bcc.b	mfa_frei
	tst.w	d0			; left group: A lies there, leave it
	bmi.b	mfa_l
	addq.l	#8,a1
	bra.b	mfa_r0
mfa_l:	move.l	(a1)+,(a3)
	move.l	(a1)+,ST_HALB(a3)
mfa_r0:	tst.w	d4			; right group
	bmi.b	mfa_r
	addq.l	#8,a1
	bra.b	mfa_weiter
mfa_frei:
	move.l	(a1)+,(a3)
	move.l	(a1)+,ST_HALB(a3)
mfa_r:	move.l	(a1)+,SCREEN_GROUP(a3)
	move.l	(a1)+,ST_HALB+SCREEN_GROUP(a3)
mfa_weiter:
	lea	SCRROW(a3),a3
	addq.w	#1,d6
	cmp.w	#MPTR_H,d6
	bcs.b	mfa_zeile
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; mfm_vorab -- fm_vorab (LIBRARY.S), a3 then at B's group on the mono
; screen: fm_vorab adds B's block times TROW, layout M has SCREEN_GROUP.
;   Destroys d7 besides fm_vorab's outputs.
mfm_vorab:
	jsr	fm_vorab
	move.w	d2,d7
	mulu.w	#TROW-SCREEN_GROUP,d7
	suba.w	d7,a3
	rts

	SECTION	Fast_BSS,bss
	even
msi_eb:		ds.w	1		; Mono_silhouette: planes of the source
msi_farbe:	ds.w	1		; its colour, as Thalion means it
msi_s:		ds.w	1		; the shift
msi_n:		ds.w	1		; lines left - 1
msi_t0:		ds.w	1		; Mono_silhouette: the first target group
msi_tn:		ds.w	1		; target groups - 1
msi_zs:		ds.l	1		; a source line in bytes
mms_eigen:	ds.b	1		; Mono_maskiert_setzen: masks in pmo_maske
	even
pmo_maske:	ds.w	PMO_MAX/TROW	; Quelle_aufweiten: per line and block the
					; source's mask, 1 = opaque (mono only)
	SECTION	Program,code
