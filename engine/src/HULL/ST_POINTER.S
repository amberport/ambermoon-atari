; HULL/ST_POINTER.S -- the mouse pointer: Pointer_convert, Zeiger_bild, Zeiger_vbild.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

; ***************************************************************************
; Pointer_convert -- Set_mouse_ptr des ST (AREAS.S ruft es; the Falcon's
; of the same name is in FALCON_LIB.S).
;   IN : a0 = Bildzeilen Thalions (je Zeile drei Ebenenworte, 16 Zeilen),
;        a1 = zg_bild, a2 = zg_maske
;   Alle Register bleiben.
; Hier entstehen die Maske und das Bild je Platz (St_zeiger_bilder); das
; Bild an der Stelle setzt Zeiger_bild daraus zusammen (S2).
; ***************************************************************************
Pointer_convert:
	movem.l	d0-d3/d7/a0/a2,-(sp)
	move.l	a0,st_zg_quelle
	moveq	#MPTR_H-1,d7
szw_zeile:
	move.w	(a0)+,d0
	move.w	(a0)+,d1
	move.w	(a0)+,d2
	or.w	d1,d0
	or.w	d2,d0			; Punkte des Zeigers
	not.w	d0			; Maske: 1 = durchsichtig
	move.w	d0,(a2)+
	move.w	d0,(a2)+
	move.w	d0,(a2)+
	move.w	d0,(a2)+
	dbf	d7,szw_zeile
	bsr	St_zeilen_pruefen	; Plaetze auf den Stand, dann die Bilder
	bsr	St_zeiger_bilder
	movem.l	(sp)+,d0-d3/d7/a0/a2
	rts

; ***************************************************************************
; Zeiger_bild -- das Zeigerbild fuer eine Stelle (Zeiger_in_puffer,
; LIBRARY.S, ruft es zuerst).
;   IN : d1.w = Bildzeile der Zeigerecke (darf ausserhalb liegen)
;   Alle Register bleiben.
;
; Auf dem Amiga ist der Zeiger ein Sprite: er traegt die Farben 24 + Wert
; der Palette, ueber der er steht (Erkenntnis 266).  Mit 16 Registern je
; Bereich heisst das: jede Zeile des Zeigers durch den Satz ihrer Bildzeile.
;
; **Auch im VBL** (Zeiger_vbl, 269): darum rechnet es nichts und ruft
; nichts.  Die Bilder je Platz stehen fertig in st_zg_bilder
; (St_zeiger_bilder), welcher Platz zu welcher Zeile gehoert, in st_zplatz;
; hier werden nur sechzehn Zeilen zu acht Byte umkopiert.
; ***************************************************************************
Zeiger_bild:
	movem.l	d0-d3/a0-a2,-(sp)
	tst.l	st_zg_quelle
	beq.b	szbi_raus
	lea	zg_bild,a1
	lea	st_zplatz,a2
	moveq	#0,d3			; Zeile im Zeigerbild, mal acht
szbi_zeile:
	move.w	d1,d0			; Bildzeile ins Bild klemmen
	bpl.b	szbi_nneg
	moveq	#0,d0
szbi_nneg:
	cmp.w	#ST_ZEILEN,d0
	bcs.b	szbi_drin
	move.w	#ST_ZEILEN-1,d0
szbi_drin:
	moveq	#0,d2
	move.b	0(a2,d0.w),d2		; Platz dieser Bildzeile
	mulu.w	#MPTR_H*8,d2
	add.w	d3,d2
	lea	st_zg_bilder,a0
	add.w	d2,a0
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)+
	addq.w	#1,d1
	addq.w	#8,d3
	cmp.w	#MPTR_H*8,d3
	bcs.b	szbi_zeile
szbi_raus:
	movem.l	(sp)+,d0-d3/a0-a2
	rts

	IFD	POINTER_PER_LINE	; zg_vbild: LIBRARY.S since finding 280
; ***************************************************************************
; Zeiger_vbild -- the pointer image already shifted, for zp_schnell
; (LIBRARY.S, finding 280; main's wish of 2026-11-17).
;   IN : d1.w = screen line of image line 0 (may lie outside; clamped per
;               line as in Zeiger_bild)
;        d7.w = shift left, 1..16 (16 = position 0)
;   OUT: a0 = MPTR_H lines of two blocks of PLANES words, as zvs_schieben
;        writes them, each line from the place of its screen line (main's
;        wish of 2026-11-18).  All lines from one place (the normal case):
;        a0 points into st_zg_vbilder, nothing is copied; across two places
;        the lines are copied into zg_vbild and a0 = zg_vbild.  The lines
;        stay as they are until the next St_zeiger_bilder (under
;        zeiger_sperre, so never during a draw).  All other registers are
;        preserved.
;
; **Also in the VBL**: it calls nothing outside this routine.  The shifted
; lines are kept per place and shift in st_zg_vbilder (3 x 16 x 256 bytes).
; A shift of a place is made on its first use (st_zg_vda), not in advance:
; St_zeiger_bilder runs at every change of the pointer and of the places,
; and all 48 in advance would cost about a VBL each time.  A first use
; costs what Zeiger_bild and Zeiger_schieben cost, every further use about
; nothing (one place) or a copy of 256 bytes (two places).
; ***************************************************************************
	IFNE	MPTR_H*2*TROW-256
	FAIL	"Zeiger_vbild: a shift of a place is 256 bytes"
	ENDC
	IFNE	MPTR_H*8-128
	FAIL	"Zeiger_vbild: an image of a place is 128 bytes"
	ENDC

; SZV_PLATZ -- Dn (a screen line) clamped into the picture and turned into
; the number of its place.  a2 = st_zplatz.
SZV_PLATZ MACRO
	tst.w	\1
	bpl.b	szvp_a\@
	moveq	#0,\1
szvp_a\@:
	cmp.w	#ST_ZEILEN,\1
	bcs.b	szvp_b\@
	move.w	#ST_ZEILEN-1,\1
szvp_b\@:
	move.b	0(a2,\1.w),\1		; the high byte is 0: the line is < 256
	ENDM

Zeiger_vbild:
	movem.l	d0-d6/a1-a3,-(sp)
	lea	zg_vbild,a0		; no pointer yet: zg_vbild as it is
	tst.l	st_zg_quelle
	beq	szv_raus
	lea	zg_vbild,a1
	lea	st_zplatz,a2
	move.w	d1,d0			; the first and the last line: the places
	SZV_PLATZ d0			; are ranges of lines, so the same place
	move.w	d1,d2			; at both ends means all lines in it
	add.w	#MPTR_H-1,d2
	SZV_PLATZ d2
	cmp.w	d0,d2
	bne	szv_zeilen
	bsr	szv_lage		; a0 = the place's lines: the answer
	bra	szv_fertig

szv_zeilen:				; the pointer spans two places: per line
	moveq	#-1,d2			; the place of the line before
	moveq	#0,d3			; the line in the image, times 2*TROW
szv_zeile:
	move.w	d1,d0
	SZV_PLATZ d0
	cmp.w	d2,d0
	beq.b	szv_gleich
	move.w	d0,d2
	bsr	szv_lage
	add.w	d3,a0			; this line among the place's lines
szv_gleich:
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	addq.w	#1,d1
	add.w	#2*TROW,d3
	cmp.w	#MPTR_H*2*TROW,d3
	bcs.b	szv_zeile
	lea	zg_vbild,a0

szv_fertig:
szv_raus:
	movem.l	(sp)+,d0-d6/a1-a3
	rts

; szv_lage -- the lines of place d0.w shifted by d7.w, made on first use.
;   OUT: a0 = its MPTR_H lines.  Destroys d4-d6/a3.
szv_lage:
	move.w	d0,d6
	lsl.w	#4,d6
	add.w	d7,d6
	subq.w	#1,d6			; place * 16 + shift - 1
	move.w	d6,d4
	lsl.w	#8,d4			; * MPTR_H*2*TROW
	lea	st_zg_vbilder,a0
	add.w	d4,a0
	lea	st_zg_vda,a3
	tst.b	0(a3,d6.w)
	bne.b	szl_raus
	move.l	a0,-(sp)		; shifted as zvs_schieben does
	move.w	d0,d4
	lsl.w	#7,d4			; * MPTR_H*8
	lea	st_zg_bilder,a3
	add.w	d4,a3
	moveq	#MPTR_H-1,d5
	IFD	ZIEL_MONO
	; layout M: a line is the upper and the lower long of sixteen points
	; (St_block); shifted left by d7 points, the left group gets the long
	; >> (32 - 2*d7), the right one << 2*d7 (a shift by 32 gives 0)
	movem.l	d0-d3,-(sp)
	move.w	d7,d2
	add.w	d2,d2
	moveq	#32,d3
	sub.w	d2,d3
szl_m:	move.l	(a3)+,d0		; upper
	move.l	d0,d1
	lsr.l	d3,d0
	lsl.l	d2,d1
	move.l	d0,(a0)+
	move.l	d1,TROW-4(a0)
	move.l	(a3)+,d0		; lower
	move.l	d0,d1
	lsr.l	d3,d0
	lsl.l	d2,d1
	move.l	d0,(a0)+
	move.l	d1,TROW-4(a0)
	lea	TROW(a0),a0		; behind the right group
	dbf	d5,szl_m
	movem.l	(sp)+,d0-d3
	ELSE
szl_z:	REPT	PLANES
	moveq	#0,d4
	move.w	(a3)+,d4
	lsl.l	d7,d4
	move.w	d4,TROW(a0)		; right block
	swap	d4
	move.w	d4,(a0)+		; left block
	ENDR
	lea	TROW(a0),a0		; behind the right block
	dbf	d5,szl_z
	ENDC
	move.l	(sp)+,a0
	lea	st_zg_vda,a3
	st	0(a3,d6.w)		; only now: the VBL may come in between
szl_raus:
	rts
	ENDC

