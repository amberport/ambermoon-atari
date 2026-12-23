; ***************************************************************************
; AMIGA_TT.S -- the TT's picture under our intro programs (-DZIEL_TT=1:
; FANTSYTT.TOS, INTROTT.TOS, EXTROTT.TOS).  Included by AMIGA_RAHMEN.S and
; fantasy/FEE_SUP.S; no SECTION.  The variables in amiga_tt_bss.i, the
; constants in amiga_tt.i.  The includer provides Alter_modus,
; Alter_schirm, Ab_modus, Anzeige_zeilen and Text_cursor_aus.
;
; **What stays as on the Falcon.**  TT low is 320 pixels wide, 256 colours,
; eight interleaved planes: the Falcon's screen format.  So the programs
; keep drawing into their Falcon screens as before, colour bank in plane 5,
; one palette per frame, no raster interrupt.  The 68030 takes the same
; code.
;
; **The picture: 480 lines.**  TT low has no line doubling.  The programs'
; pictures stay 240 lines high (as on the Falcon at VGA); this file keeps
; two pictures of 480 lines (Tt_vorn shown, Tt_hinten hidden) and copies
; the shown source into them, each line twice.  The program's VBL calls
; Tt_vbl with the source it shows (the Falcon's picture base):
;   * a new source: the whole of it into the hidden picture, then the two
;     change places, shown from the next frame on;
;   * writing into the shown source: the writers mark the memory they
;     wrote (Tt_merken), and Tt_vbl copies the marked lines into the shown
;     picture.  A mark can come before its writing (Zeilen_ungueltig), so a
;     mark is copied in two VBLs;
;   * every VBL TT_ROLL lines more, round the picture: whatever a writer did
;     not mark shows within a quarter second.
; The pictures are copies, so a program may write a source at any time.
; The shifter reads only ST-RAM: the programs and their BSS are loaded
; there (no TT-RAM flags).
;
; **The palette.**  256 words from $FFFF8400, $0RGB like the Amiga:
; Thalion's values go in unchanged.
;
; **Sound.**  No DSP, no 16-bit sound: the mixer (musik/MISCHER.S) mixes
; with the processor into the STE/TT DMA sound, 8 bit stereo at 12 517 Hz
; (since 2026-12-17; silent before).  The ring is in the BSS, ST-RAM.
; ***************************************************************************

; ***************************************************************************
; Tt_einrichten -- the desktop's mode, colours and screen saved, our two
; pictures black, TT low.  Z set: ready; Z clear: TT high (a monochrome
; monitor), nothing changed.  The caller sets Anzeige_zeilen.
;   Changes d0-d2/d7/a0-a2.
; ***************************************************************************
Tt_einrichten:
	move.w	#EgetShift,-(sp)
	trap	#14
	addq.l	#2,sp
	move.w	d0,Alter_modus
	and.w	#TT_MODUS,d0
	cmp.w	#TT_HIGH,d0
	beq	.nein
	pea	Alte_tt_farben
	move.w	#256,-(sp)
	clr.w	-(sp)
	move.w	#EgetPalette,-(sp)
	trap	#14
	lea	10(sp),sp
	move.w	#Physbase,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	d0,Alter_schirm
	pea	Text_cursor_aus
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp

	move.l	#Tt_speicher+255,d0	; 256-byte boundary, black (BSS)
	and.l	#-256,d0
	move.l	d0,Tt_vorn
	add.l	#TT_BILD,d0
	move.l	d0,Tt_hinten
	clr.l	Tt_quelle		; the first VBL copies whole
	bsr	Tt_leeren
	clr.w	Tt_roll

	st	Ab_modus		; from here the clean-up restores
	move.w	#-1,-(sp)		; our picture first, then the mode
	move.l	Tt_vorn,-(sp)
	move.l	#-1,-(sp)
	move.w	#Setscreen,-(sp)
	trap	#14
	lea	12(sp),sp
	move.w	#XB_Vsync,-(sp)
	trap	#14
	addq.l	#2,sp
	move.w	#TT_LOW,-(sp)
	move.w	#EsetShift,-(sp)
	trap	#14
	addq.l	#4,sp
	lea	TT_PAL,a0		; black, until Thalion fades in
	move.w	#256/2-1,d7
.sw:	clr.l	(a0)+
	dbf	d7,.sw
	moveq	#0,d0			; Z: ready
	rts
.nein:	moveq	#1,d0
	rts

; ***************************************************************************
; Tt_abraeumen -- in the program's clean-up (Ab_modus): mode, screen and
; colours of the desktop back.  Black first, so the mode change shows nothing.
;   Changes d0-d2/d7/a0-a2.
; ***************************************************************************
Tt_abraeumen:
	lea	TT_PAL,a0
	move.w	#256/2-1,d7
.sw:	clr.l	(a0)+
	dbf	d7,.sw
	move.w	Alter_modus,-(sp)
	move.w	#EsetShift,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	#-1,-(sp)
	move.l	Alter_schirm,-(sp)
	move.l	Alter_schirm,-(sp)
	move.w	#Setscreen,-(sp)
	trap	#14
	lea	12(sp),sp
	move.w	#XB_Vsync,-(sp)
	trap	#14
	addq.l	#2,sp
	pea	Alte_tt_farben
	move.w	#256,-(sp)
	clr.w	-(sp)
	move.w	#EsetPalette,-(sp)
	trap	#14
	lea	10(sp),sp
	rts

; ***************************************************************************
; Tt_vbl -- from the program's VBL, after everything that draws there:
; d0.l = the source the Falcon would show now (0: none yet).  A new source
; whole into the hidden picture, which is then shown from the next frame
; on, as a new base is on the Falcon.  Otherwise the marked lines and
; TT_ROLL lines more into the shown picture.
;   Changes d0-d7/a0-a6.
; ***************************************************************************
Tt_vbl:
	tst.l	d0
	beq	.aus
	cmp.l	Tt_quelle,d0
	beq.b	.band
	move.l	d0,Tt_quelle
	move.l	d0,a0
	move.l	Tt_hinten,a1
	move.w	Anzeige_zeilen,d7
	subq.w	#1,d7
	bsr	Tt_zeilen
	move.l	Tt_hinten,d0
	move.l	Tt_vorn,Tt_hinten
	move.l	d0,Tt_vorn
	swap	d0			; the base: high and middle byte (the
	move.b	d0,V_BASIS_H		; pictures lie on 256-byte boundaries)
	rol.l	#8,d0
	move.b	d0,V_BASIS_M
	bsr	Tt_leeren
	clr.w	Tt_roll
	IFD	TT_ZAEHLEN
	addq.l	#1,Tt_ganz_zahl
	ENDC
	rts
	; the marks of this VBL and of the last one
.band:	move.w	Tt_oben,d0
	move.w	Tt_unten,d1
	move.w	Tt_oben_vorher,d2
	move.w	Tt_unten_vorher,d3
	move.w	d0,Tt_oben_vorher
	move.w	d1,Tt_unten_vorher
	move.w	#$7FFF,Tt_oben		; a main-flow mark between these lines
	clr.w	Tt_unten		; lands in the next VBL: a wider band
	cmp.w	d2,d0
	bls.b	.o
	move.w	d2,d0
.o:	cmp.w	d3,d1
	bhs.b	.u
	move.w	d3,d1
.u:	sub.w	d0,d1			; lines
	ble.b	.roll
	bsr.b	Tt_band
.roll:	move.w	Tt_roll,d0
	moveq	#TT_ROLL,d1
	move.w	Anzeige_zeilen,d2
	sub.w	d0,d2			; left before the end
	cmp.w	d2,d1
	bls.b	.r
	move.w	d2,d1
.r:	move.w	d0,d2
	add.w	d1,d2
	cmp.w	Anzeige_zeilen,d2
	blo.b	.r2
	moveq	#0,d2
.r2:	move.w	d2,Tt_roll
	tst.w	d1
	ble.b	.aus
	bsr.b	Tt_band
.aus:	rts

; Tt_band -- source lines d0 .. d0+d1-1 (d1 > 0) into the shown picture.
;   Changes d0-d7/a0-a6.
Tt_band:
	IFD	TT_ZAEHLEN
	ext.l	d1
	add.l	d1,Tt_band_zeilen
	ENDC
	move.w	d1,d7
	subq.w	#1,d7
	move.w	d0,d1
	mulu.w	#FALCON_ZEILE,d1
	move.l	Tt_quelle,a0
	add.l	d1,a0
	move.l	Tt_vorn,a1
	add.l	d1,a1
	add.l	d1,a1			; two lines of the picture per line
	; falls through

; ***************************************************************************
; Tt_zeilen -- d7.w + 1 lines from a0 into a1, each line twice.  a0 and a1
; advance.  Changes d0-d7/a2-a6.
; ***************************************************************************
Tt_zeilen:
.zeile:	moveq	#FALCON_ZEILE/44-1,d6	; 7 pieces of 44 bytes, then 12
.stueck:
	movem.l	(a0)+,d0-d5/a2-a6	; 44 bytes
	movem.l	d0-d5/a2-a6,(a1)
	movem.l	d0-d5/a2-a6,FALCON_ZEILE(a1)
	lea	44(a1),a1
	dbf	d6,.stueck
	movem.l	(a0)+,d0-d2		; the last 12 bytes
	movem.l	d0-d2,(a1)
	movem.l	d0-d2,FALCON_ZEILE(a1)
	lea	12+FALCON_ZEILE(a1),a1	; over the second line of the pair
	dbf	d7,.zeile
	rts
	IFNE	FALCON_ZEILE-7*44-12
	fail	"Tt_zeilen copies 7*44+12 bytes a line"
	ENDC

; ***************************************************************************
; Tt_wort -- a0 = a word just written into a source: if it lies in the shown
; source, the word goes into the shown picture too (both its lines).  For a
; writer in the VBL whose words are spread over every line, where marking
; the lines would copy the whole picture each VBL (Logo_stars: 150 stars).
; From the VBL only, before Tt_vbl: a new source there is copied whole.
;   All registers are preserved.
; ***************************************************************************
Tt_wort:
	movem.l	d0-d1/a1,-(sp)
	move.l	Tt_quelle,d1
	beq.b	.aus
	move.l	a0,d0
	sub.l	d1,d0
	bcs.b	.aus			; before the source
	move.w	Anzeige_zeilen,d1
	mulu.w	#FALCON_ZEILE,d1
	cmp.l	d1,d0
	bhs.b	.aus			; behind it
	divu.w	#FALCON_ZEILE,d0	; line : byte in the line
	moveq	#0,d1
	move.w	d0,d1
	mulu.w	#2*FALCON_ZEILE,d1	; the line's pair in the picture
	clr.w	d0
	swap	d0
	add.l	d0,d1
	move.l	Tt_vorn,a1
	add.l	d1,a1
	move.w	(a0),(a1)
	move.w	(a0),FALCON_ZEILE(a1)
.aus:	movem.l	(sp)+,d0-d1/a1
	rts

; Tt_leeren -- no marks.  Changes nothing else.
Tt_leeren:
	move.w	#$7FFF,Tt_oben
	clr.w	Tt_unten
	move.w	#$7FFF,Tt_oben_vorher
	clr.w	Tt_unten_vorher
	rts

; ***************************************************************************
; Tt_merken -- the memory d0.l .. d1.l-1 was written (or is about to be):
; if it lies in the shown source, its lines are copied at the next VBL and
; the one after.  From the main flow or the VBL; the VBL takes the marks
; between two words of this routine at worst one VBL later.
;   All registers are preserved.
; ***************************************************************************
Tt_merken:
	movem.l	d0-d2,-(sp)
	move.l	Tt_quelle,d2
	beq.b	.aus
	sub.l	d2,d0
	sub.l	d2,d1
	ble.b	.aus			; ends before the source
	move.w	Anzeige_zeilen,d2
	mulu.w	#FALCON_ZEILE,d2
	cmp.l	d2,d0
	bge.b	.aus			; starts behind it
	tst.l	d0
	bpl.b	.o
	moveq	#0,d0
.o:	cmp.l	d2,d1
	ble.b	.u
	move.l	d2,d1
.u:	divu.w	#FALCON_ZEILE,d0	; first line
	add.l	#FALCON_ZEILE-1,d1
	divu.w	#FALCON_ZEILE,d1	; behind the last
	cmp.w	Tt_oben,d0
	bhs.b	.o2
	move.w	d0,Tt_oben
.o2:	cmp.w	Tt_unten,d1
	bls.b	.aus
	move.w	d1,Tt_unten
.aus:	movem.l	(sp)+,d0-d2
	rts
