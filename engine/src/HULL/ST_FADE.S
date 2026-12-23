; HULL/ST_FADE.S -- the Falcon-only entries (empty here), the sky steps in Set_fade, Drugged_FX on the colours.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

; ***************************************************************************
; What only the Falcon has, empty on the ST (library split phases 2 and
; 3): the R_range afterwork (FALCON_LIB.S, RASTER.S; the ST keeps the
; gradients flat, except the sky steps of st_regs_bauen) and Drogen_setzen
; (the ST's Drugged_FX colours take effect through str_aktiv, Drogen_farben
; below).  LIBRARY.S and FADE_SUP.S call them on both machines.
; All registers are preserved.
; ***************************************************************************
Bloecke_nacharbeiten:
Zeichen_nacharbeiten:
Bereich_nacharbeiten:
Bereich_rueck:
Drogen_setzen:
	rts

; ***************************************************************************
; Bereiche_schritt -- one step of Set_fade: the sky steps for the next one.
;   IN : d6.w = the step (as Dim_colours).  All registers are kept.
;
; In each step Set_fade first sets the places (Platz_setzen builds the
; list with sky_stufe), then calls this; so the step set here holds for
; the next step's places, and step 0 is Bereiche_sammeln's.
; ***************************************************************************
Bereiche_schritt:
	tst.b	sky_art
	beq.b	bst_raus
	move.w	d6,sky_stufe
	addq.w	#1,sky_stufe
bst_raus:
	rts

; ***************************************************************************
; Drogen_farben -- Thalion's Drugged_FX on the colours, ST, every VBL
; (Bibliothek_vbl, after the pointer).
;
; As in AM2_CPU 1.20 (0:$233BC) and the Falcon's (FALCON_LIB.S): while
; Drugged_FX is set and no fade runs, every colour 1-31 has its own offset
; in red or in blue (Dr_tab), clipped to 0..15; each frame one offset is
; drawn anew, in turn (Dr_lauf steps by 4 in 0..124, 0 draws none): which
; component (Random & 1, 1 = red) and how much ((Random & 15) - 9).  Colour
; 0 stays.  The same steps as FALCON_LIB.S, which the ST build does not
; assemble.
;
; The ST shows 16 registers per area, each standing for a group of colours.
; Each register takes the offset of its group's representative (ST_REP of
; the area's set, str_rep), on the clean values st_regs_bauen built last
; (str_sauber): the list is copied into the free one of the two buffers
; with the one channel shifted, and str_aktiv set; St_raster_vbl sets it at
; the next VBL, in the top border, so no Drogen_setzen is needed.  About
; 6.8 k cycles a VBL in 2D (Hatari STE, save "T26 STONED", 2026-11-19);
; grouping the shifted colours anew (st_regs_bauen on a shifted copy) cost
; 61 k, a third of the VBL.
;
; The end: Thalion's Check_active_member calls Reset_current_RL, and
; Platz_setzen builds a clean list.  Should none come, the first VBL without
; the effect sets the clean list again (sdf_drog).  While the main program
; is inside Platz_setzen, St_stand or st_regs_bauen (st_farb_belegt), the
; frame is left out: they write the lists and str_rep.
;   All registers are preserved.
; ***************************************************************************
Drogen_farben:
	tst.b	st_farb_belegt
	bne.b	sdf_aus
	tst.l	ras_vblslot		; without St_raster_vbl nothing sets a list
	beq.b	sdf_aus
	tst.b	Drugged_FX
	beq.b	sdf_sauber
	tst.b	Blende_laeuft
	bne.b	sdf_sauber
	tst.l	Letzte_RL
	beq.b	sdf_sauber
	tst.l	str_sauber
	bne.b	sdf_an
sdf_sauber:
	tst.b	sdf_drog		; the effect has ended: the clean list again
	beq.b	sdf_aus
	sf	sdf_drog
	move.l	str_sauber,str_aktiv
sdf_aus:
	rts
sdf_an:
	movem.l	d0-d7/a0-a6,-(sp)
	; ---- one offset anew, in turn (0:$233C6) ----
	move.w	Dr_lauf,d0
	addq.w	#4,d0
	and.w	#124,d0
	move.w	d0,Dr_lauf
	beq.b	sdf_liste
	lea	Dr_tab,a0
	add.w	d0,a0
	jsr	Random
	and.w	#1,d0
	move.w	d0,(a0)+		; 0 = blue, 1 = red
	move.w	d0,d1
	jsr	Random
	and.w	#15,d0
	sub.w	#9,d0
	tst.w	d1
	beq.b	sdf_blau
	asl.w	#8,d0			; red: the offset in the red nibble
sdf_blau:
	move.w	d0,(a0)
sdf_liste:
	; ---- the clean list into the free buffer, shifted ----
	move.l	str_sauber,a0
	lea	str_puffer,a1
	cmpa.l	a0,a1
	bne.b	sdf_frei
	lea	str_puffer+STR_GR,a1
sdf_frei:
	move.l	a1,a4			; the new list
	lea	Dr_tab,a5
	lea	sdf_tab+9,a6
	lea	str_rep,a3
	move.w	(a0)+,d6		; boundaries
	move.w	d6,(a1)+
	move.l	(a3)+,a2
	bsr.b	sdf_bereich		; the first area
	bra.b	sdf_naechste
sdf_grenze:
	move.w	(a0)+,(a1)+		; Timer B count
	move.l	(a3)+,a2
	bsr.b	sdf_bereich
sdf_naechste:
	dbf	d6,sdf_grenze
	move.l	a4,str_aktiv
	st	sdf_drog
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; sdf_bereich -- 16 register words a0 -> a1, registers 1-15 with the offset
; of their representative.  a2 = ST_REP of the area's set, a5 = Dr_tab,
; a6 = sdf_tab+9.  The words are the STE's (st_ste_wort: per channel the
; lowest bit on top); sdf_tab turns a nibble into 0..15 and back, clipped.
; Changes d0-d3/d7.
sdf_bereich:
	move.w	(a0)+,(a1)+		; register 0 stays
	moveq	#1,d7
sdb_r:	move.w	(a0)+,d0
	moveq	#0,d1
	move.b	0(a2,d7.w),d1		; the representative colour
	beq.b	sdb_w			; colour 0 has no offset
	lsl.w	#2,d1
	move.w	2(a5,d1.w),d3		; the offset
	tst.w	0(a5,d1.w)
	bne.b	sdb_rot
	moveq	#$f,d1			; blue
	and.w	d0,d1
	sub.w	d1,d0
	move.b	23(a6,d1.w),d1		; 0..15
	add.w	d3,d1			; may be below 0: the nibble into d2
	moveq	#0,d2
	move.b	0(a6,d1.w),d2		; clipped, as a nibble
	or.w	d2,d0
	bra.b	sdb_w
sdb_rot:
	move.w	#$f00,d1		; red
	and.w	d0,d1
	sub.w	d1,d0
	lsr.w	#8,d1
	move.b	23(a6,d1.w),d1
	asr.w	#8,d3
	add.w	d3,d1
	moveq	#0,d2
	move.b	0(a6,d1.w),d2
	lsl.w	#8,d2
	or.w	d2,d0
sdb_w:	move.w	d0,(a1)+
	addq.w	#1,d7
	cmp.w	#16,d7
	bcs.b	sdb_r
	rts

; ***************************************************************************
; Bereiche_sammeln -- the sky steps in Set_fade (st_regs_bauen).
;   IN : a0 = raster list (or 0), d1/d2 = lines, d5 = kind (Set_fade).
;   OUT: d0.w = 0: nothing that Set_fade would fade without the places.
;   All other registers are kept.
;
; Thalion's rules for gradients (RASTER.S): Set_new sets them all from the
; table; a fade in fades those in the range in from black and sets the
; others; Fade_out fades those in the range out to black and leaves the
; others.  On the ST the sky fades with its area's palette, because only
; Platz_setzen builds the steps: it counts as in the range only if the
; line of its area's R_palette (the first: line 0) is in the range too.
; sky_art and sky_stufe say how sky_mittel dims.
; ***************************************************************************
Bereiche_sammeln:
	movem.l	d1/d3/a0,-(sp)
	cmp.w	#Set_new,d5
	beq.b	bsm_tabelle
	move.l	a0,d0
	beq.b	bsm_tabelle
	moveq	#-1,d3			; line of the area's R_palette: none yet
bsm_lauf:
	move.b	(a0),d0
	cmp.b	#RL_END,d0
	beq.b	bsm_tabelle		; no sky in the list
	cmp.b	#RL_PAL,d0
	bne.b	bsm_range
	moveq	#0,d0
	tst.w	d3
	bmi.b	bsm_pal			; the first place holds from line 0
	move.b	1(a0),d0
bsm_pal:
	move.w	d0,d3
	addq.l	#6,a0
	bra.b	bsm_lauf
bsm_range:
	cmpi.l	#Current_sky,4(a0)
	beq.b	bsm_da
	addq.l	#8,a0
	bra.b	bsm_lauf
bsm_da:
	moveq	#0,d0
	move.b	1(a0),d0
	cmp.w	d1,d0			; with sign: d1 = -1 means all
	blt.b	bsm_aussen
	cmp.w	d2,d0
	bgt.b	bsm_aussen
	cmp.w	d1,d3
	blt.b	bsm_aussen		; its area is not faded
	cmp.w	d2,d3
	bgt.b	bsm_aussen
	clr.w	sky_stufe
	move.b	#1,sky_art		; in from black
	cmp.w	#Fade_out,d5
	bne.b	bsm_raus
	move.b	#2,sky_art		; out to black
	bra.b	bsm_raus
bsm_aussen:
	cmp.w	#Fade_out,d5
	beq.b	bsm_raus		; fading out leaves it
bsm_tabelle:
	sf	sky_art
bsm_raus:
	moveq	#0,d0
	movem.l	(sp)+,d1/d3/a0
	rts

	SECTION	Program,code
