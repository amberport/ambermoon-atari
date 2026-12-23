; ***************************************************************************
; COMBAT_SUP.S -- die Hardwareschicht unter Thalions Kampfbild (COMBAT/).
; Einheit "bibliothek" (engine.s), hinter am2cpu_code.i.
;
; The ST's own pieces (its point loop, the converted rows, the shape
; cache's ST parts) are in COMBAT_ST.S, ST's file since 2026-12-17,
; included once below (ST build only).
;
; **Draw_zoom_shape und Draw_zoom_silhouette** (COMOBS.S) zeichnen ein
; Kampfobjekt verkleinert, vergroessert oder gespiegelt.  Im Original sind
; es drei Teile, und nur der letzte haengt an der Hardware:
;
;   Einsprung und Vorspann   Merker, Lage, Beschneiden gegen die CA.
;                            Thalions Code aus AM2_CPU (am2cpu_code.py).
;   Zoom_tabellen            je Zielzeile und Zielspalte der Schritt in der
;                            Quelle.  Ebenso aus AM2_CPU.
;   Blitterteil              ab 0:$2BE42 bzw. 0:$2C74E.  Eine CPU-Fassung
;                            gibt es nicht.  Das sind die beiden Routinen
;                            hier; der Vorspann springt am Ende hinein
;                            (FORTSETZUNGEN in am2cpu_code.py).
;
; **Der Vertrag des Blitterteils**, gelesen in AM2_CPU 0:$2BE42..$2C534
; (beide Wege, Verkleinern und Vergroessern, bilden dasselbe ab):
;
;   Zielfeld     ab (zm_x, zm_y), zm_breite Spalten, zm_hoehe Zeilen: schon
;                beschnitten.
;   Zeilen       Zielzeile i nimmt Quellzeile s(i).  s(0) = zm_szeile, bei
;                Spiegelung in Y zm_qhoehe-1-zm_szeile; danach
;                s(i+1) = s(i) + zm_ytab[i] (Worte mit Vorzeichen).
;   Spalten      **von rechts nach links**: Zielspalte zm_x+zm_breite-1-k
;                nimmt Quellspalte q(k), q(k+1) = q(k) - zm_xtab[k].
;                q(0) = zm_qbreite-1-zm_sspalte, bei Spiegelung in X
;                ((zm_rechts*zm_qbreite/zm_zbreite) & -16) + (zm_sspalte & 15)
;                -- so rechnet es Thalion, auch wenn es von zm_sspalte
;                abweichen kann.
;   Quelle       Thalions Format: je Zeile fuenf Ebenen hintereinander,
;                je Ebene (zm_qbreite & -16)/8 Byte.
;   Maske        ein Punkt zaehlt, wo eine der fuenf Ebenen gesetzt ist;
;                Farbe 0 bleibt durchsichtig.
;   Silhouette   dort statt der Quellfarbe zm_farbe (d2 beim Aufruf).
;
; Die Farbe kommt ueber die Farbbank der Zielzeile, **0 bleibt 0** (dieselbe
; Regel wie Zeilenfarbe).  Keine Bank ist hier fest: faellt das Bankmodell
; spaeter zugunsten eines Copper-Ersatzes mit 32 Farben, liefert Farbbank 0,
; und diese Datei bleibt, wie sie ist.
;
; **Tempo** (Erkenntnis 202): Ein Punkt wird nicht mehr einzeln in die acht
; Ebenen geschrieben.  Die Bits von sechzehn Zielpunkten sammeln sich in
; Registern (je Ebene ein Wort, Maske = wo einer gesetzt ist), dann geht
; die Gruppe mit einem Lesen und einem Schreiben je Ebene auf den Schirm.
; Die Ebenen 0..4 kommen ohne Umweg ueber eine Farbnummer direkt aus den
; Quellebenen, die Ebenen 5..7 aus der Bank.  Die Bank fragt Farbbank_spanne
; nur an der Grenze.  Die Silhouette sammelt nur die Maske, ihre Farbe ist
; je Zeile fest.
;
; **ST** (PLANES = 4, ZIEL_ST): there the colour goes through a table per
; row onto 16 registers (ST_TAB in the row's set, ST_LIB.S), so the planes
; cannot be gathered directly.  The point loop there (zst_punkt): per point
; the colour number from the five planes, looked up, its four bits spread
; into four plane words (d3..d6, the mask in d7); group and writing as here
; (zst_schreiben).  Faster, and taken where it pays: the converted source
; rows (zr_row, "ST: the zoom through converted source rows"), the
; silhouette too (every colour the register of its one colour; a strongly
; shrunk one keeps zs_punkt with zs_schreiben, as the Falcon).  Each row
; takes its set anew, after one St_zeilen_pruefen at the start.
;
; **Every machine** keeps the whole shape in the cache from its second
; appearance on and draws later calls out of it ("Zoomed shapes kept
; whole" below); the point loops draw only what is not kept.
;
; Register: Thalions Einsprung sichert d0-a6 selbst und stellt sie nach
; unserem rts wieder her.
; ***************************************************************************

; Thalions Variablen der Bibliothek, AM2_CPU 9:$E938.. (BSS-Block aus
; am2cpu_code.py).  Namen von uns, die Lage ist Thalions.
zm_spiegel_x	equ	Am2cpu_9_0E938	; .b <> 0: in X spiegeln
zm_spiegel_y	equ	Am2cpu_9_0E939	; .b <> 0: in Y spiegeln
zm_farbe	equ	Am2cpu_9_0E93A	; .w Silhouettenfarbe
zm_x		equ	Am2cpu_9_0E93C	; .w linke Zielspalte, beschnitten
zm_y		equ	Am2cpu_9_0E93E	; .w obere Zielzeile, beschnitten
zm_qbreite	equ	Am2cpu_9_0E940	; .w Breite der Quelle
zm_qhoehe	equ	Am2cpu_9_0E942	; .w Hoehe der Quelle
zm_zhoehe	equ	Am2cpu_9_0E944	; .w height in the target, uncut
zm_zbreite	equ	Am2cpu_9_0E946	; .w Breite im Ziel, unbeschnitten
zm_hoehe	equ	Am2cpu_9_0E948	; .w Zeilen im Ziel, beschnitten
zm_breite	equ	Am2cpu_9_0E94A	; .w Spalten im Ziel, beschnitten
zm_oben		equ	Am2cpu_9_0E94C	; .w target rows cut off at the top
zm_szeile	equ	Am2cpu_9_0E94E	; .w erste Quellzeile (Zoom_tabellen)
zm_rechts	equ	Am2cpu_9_0E950	; .w rechts abgeschnittene Zielspalten
zm_sspalte	equ	Am2cpu_9_0E952	; .w erste Quellspalte (Zoom_tabellen)
zm_quelle	equ	Am2cpu_9_0E958	; .l Quelle (a0 beim Aufruf)
zm_xtab		equ	Am2cpu_9_0E95C	; .w je Zielspalte der Quellschritt
zm_ytab		equ	Am2cpu_9_0EBDC	; .w je Zielzeile der Quellschritt

	IFNE	Screen_depth-5
	FAIL	"COMBAT_SUP.S: die Quelle hat fuenf Ebenen"
	ENDC
	IFD	ZIEL_ST
	IFNE	PLANES-4
	FAIL	"COMBAT_SUP.S: ST mit vier Ebenen"
	ENDC
	ELSE
	IFNE	PLANES-8
	FAIL	"COMBAT_SUP.S: Falcon mit acht Ebenen"
	ENDC
	ENDC

	; The shape cache (ZK_ON, see "Zoomed shapes kept whole" below), on
	; every machine; the ST's needs its converted rows (not COMBAT_ZOOM_OLD)
	IFND	COMBAT_SHAPES_OFF
	IFD	ZIEL_ST
	IFND	COMBAT_ZOOM_OLD
ZK_ON	= 1
	ENDC
	ELSE
ZK_ON	= 1
	ENDC
	ENDC

	SECTION	Fast_BSS,bss
zm_ziel:	ds.l	1		; rechte Zielgruppe der aktuellen Zeile
zm_spalten:	ds.w	2*320+1		; je Zielspalte Byte und Bitnummer, -1 am Ende
zm_zeilenlaenge: ds.w	1		; Byte je Quellzeile (fuenf Ebenen)
zm_bit:		ds.w	1		; Bitmaske der rechten Zielspalte
zm_zeilennr:	ds.w	1		; Bildzeile
zm_rest:	ds.w	1		; Zeilen danach
zm_grenze:	ds.w	1		; ab hier neu nach der Bank fragen
zm_bm:		ds.w	3		; Ebenen 5..7: $FFFF, wo die Bank das Bit hat
zm_sfarbe:	ds.w	1		; Silhouette: Farbe samt Bank, 0 bleibt 0
zm_silh:	ds.b	1		; <> 0: Silhouette
	even

	SECTION	Program,code

; ***************************************************************************
; Zoom_zeichnen / Zoom_silhouette_zeichnen -- der Blitterteil als CPU-Code.
;   Nur aus Thalions Vorspann (jmp am Ende der Stuecke in am2cpu_code.i).
;   Zurueck mit rts in Thalions Einsprung, der die Register herstellt.
;
; In den Punktschleifen: d0/d1 Quellbyte und Bitnummer, d2 Zielbit, d3..d7
; die Ebenen 0..4 der Gruppe (Silhouette: d3 die Maske), a0 Quellzeile,
; a1 Zielgruppe, a2 frei, a3 Spaltentabelle, a4 Zeilenschritte, a5 Byte je
; Quellebene.
; ***************************************************************************
Zoom_silhouette_zeichnen:
	jsr	Zoom_tabellen		; im Original erst im Blitterteil
	st	zm_silh
	bra.b	zm_los
Zoom_zeichnen:
	sf	zm_silh
zm_los:
	IFD	ZK_ON
	IFD	ZIEL_ST
	jsr	St_zeilen_pruefen	; once, then per row the fast way
	ENDC
	bsr	Zoom_shape_try		; Z: drawn from the cache
	beq	Zoom_aus
	bsr.b	zm_body
	bra	Zoom_aus
; zm_body -- the call drawn as always (ZK_ON: also the whole shape while it
; is captured, Zoom_shape_try).  Takes all registers.
zm_body:
	ENDC
	move.w	zm_breite,d7
	subq.w	#1,d7
	bmi	zm_fertig
	move.w	zm_hoehe,d0
	subq.w	#1,d0
	bmi	zm_fertig
	move.w	d0,zm_rest

	; Ebenenabstand und Zeilenlaenge der Quelle
	move.w	zm_qbreite,d5
	and.w	#-16,d5
	lsr.w	#3,d5			; d5 = Byte je Ebene
	move.w	d5,a5
	move.w	d5,d0
	mulu.w	#Screen_depth,d0
	move.w	d0,zm_zeilenlaenge

	; erste Quellspalte
	tst.b	zm_spiegel_x
	beq.b	zm_sp_gerade
	move.w	zm_rechts,d0
	mulu.w	zm_qbreite,d0
	divu.w	zm_zbreite,d0
	and.w	#-16,d0
	moveq	#15,d6
	and.w	zm_sspalte,d6
	add.w	d0,d6
	bra.b	zm_sp_tab
zm_sp_gerade:
	move.w	zm_qbreite,d6
	subq.w	#1,d6
	sub.w	zm_sspalte,d6

	; Spaltentabelle: je Zielspalte von rechts Byte und Bitnummer der Quelle
zm_sp_tab:
	lea	zm_xtab,a2
	lea	zm_spalten,a3
zm_sp_lauf:
	move.w	d6,d0
	lsr.w	#3,d0
	move.w	d0,(a3)+
	move.w	d6,d0
	not.w	d0
	and.w	#7,d0
	move.w	d0,(a3)+
	sub.w	(a2)+,d6
	dbf	d7,zm_sp_lauf
	move.w	#-1,(a3)		; Ende der Zeile

	; erste Quellzeile
	move.w	zm_szeile,d1
	tst.b	zm_spiegel_y
	beq.b	zm_zl_gerade
	move.w	zm_qhoehe,d0
	subq.w	#1,d0
	sub.w	d1,d0
	move.w	d0,d1
zm_zl_gerade:
	mulu.w	zm_zeilenlaenge,d1
	move.l	zm_quelle,a0
	add.l	d1,a0			; a0 = Quellzeile
	lea	zm_ytab,a4

	; rechte Zielgruppe der ersten Zeile und ihre Bitmaske
	move.l	Work_screen,a1
	move.w	zm_y,d0
	move.w	d0,zm_zeilennr
	mulu.w	#SCRROW,d0
	add.l	d0,a1
	move.w	zm_x,d0
	add.w	zm_breite,d0
	subq.w	#1,d0
	move.w	d0,d1
	lsr.w	#4,d1
	mulu.w	#SCREEN_GROUP,d1
	add.l	d1,a1
	move.l	a1,zm_ziel
	not.w	d0
	and.w	#15,d0
	moveq	#0,d2
	bset	d0,d2
	move.w	d2,zm_bit
	clr.w	zm_grenze		; die erste Zeile fragt
	IFD	ZIEL_ST
	IFND	ZK_ON
	jsr	St_zeilen_pruefen	; einmal, dann je Zeile schnell
	ENDC
	IFND	COMBAT_ZOOM_OLD
	bsr	Zoom_rows_prepare		; the row conversion for this call
	ENDC
	ENDC

zm_zeile:
	IFD	ZIEL_ST
	; ---- ST: a6 = Satz dieser Zeile, zm_sfarbe = Register der Silhouette
	move.l	a0,-(sp)
	move.w	zm_zeilennr,d0
	jsr	St_zeilensatz_schnell
	move.l	a0,a6
	move.l	(sp)+,a0
	move.w	zm_farbe,d1
	beq.b	zm_st_sf		; 0 bleibt 0
	move.b	ST_TAB(a6,d1.w),d1	; d1 < 32: das obere Byte ist 0
zm_st_sf:
	move.w	d1,zm_sfarbe
	ELSE
	; ---- Bank dieser Zeile, neu erst an der Grenze ----
	move.w	zm_zeilennr,d0
	cmp.w	zm_grenze,d0
	bcs.b	zm_bank_gilt
	jsr	Farbbank_spanne
	move.w	d1,zm_grenze
	lea	zm_bm,a2
	moveq	#5,d2
zm_bm_lauf:
	moveq	#0,d1
	btst	d2,d0
	beq.b	zm_bm_null
	moveq	#-1,d1
zm_bm_null:
	move.w	d1,(a2)+
	addq.w	#1,d2
	cmp.w	#8,d2
	bne.b	zm_bm_lauf
	move.w	zm_farbe,d1
	beq.b	zm_sf_null		; 0 bleibt 0
	or.w	d0,d1
zm_sf_null:
	move.w	d1,zm_sfarbe
zm_bank_gilt:
	ENDC

	move.l	zm_ziel,a1
	move.w	zm_bit,d2
	lea	zm_spalten,a3
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
	IFD	ZIEL_ST
	IFND	COMBAT_ZOOM_OLD
	tst.b	zr_on
	bne	zr_row			; ST: converted source rows (the silhouette too)
	ENDC
	ENDC
	tst.b	zm_silh
	bne.b	zs_punkt
	IFD	ZIEL_ST
	bra	zst_punkt
	ENDC

	; ---- Farbe aus Thalions fuenf Ebenen, direkt in d3..d7 ----
zm_punkt:
	move.w	(a3)+,d0		; Byte in der Quellebene, -1: Zeilenende
	bmi.b	zm_zeilenende
	move.w	(a3)+,d1		; Bitnummer
	lea	0(a0,d0.w),a2
	btst	d1,(a2)
	beq.b	zm_p1
	or.w	d2,d3
zm_p1:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zm_p2
	or.w	d2,d4
zm_p2:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zm_p3
	or.w	d2,d5
zm_p3:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zm_p4
	or.w	d2,d6
zm_p4:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zm_p5
	or.w	d2,d7
zm_p5:
	add.w	d2,d2			; eine Spalte nach links
	bcc.b	zm_punkt
	bsr	zm_schreiben
	moveq	#1,d2
	lea	-TROW(a1),a1
	bra.b	zm_punkt
zm_zeilenende:
	bsr	zm_schreiben
	bra.b	zm_naechste

	; ---- Silhouette: nur die Maske, in d3 ----
zs_punkt:
	move.w	(a3)+,d0
	bmi.b	zs_zeilenende
	move.w	(a3)+,d1
	lea	0(a0,d0.w),a2
	btst	d1,(a2)
	bne.b	zs_treffer
	adda.w	a5,a2
	btst	d1,(a2)
	bne.b	zs_treffer
	adda.w	a5,a2
	btst	d1,(a2)
	bne.b	zs_treffer
	adda.w	a5,a2
	btst	d1,(a2)
	bne.b	zs_treffer
	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zs_weiter
zs_treffer:
	or.w	d2,d3
zs_weiter:
	add.w	d2,d2
	bcc.b	zs_punkt
	bsr	zs_schreiben
	moveq	#1,d2
	lea	-SCREEN_GROUP(a1),a1
	bra.b	zs_punkt
zs_zeilenende:
	bsr	zs_schreiben
	IFD	ZIEL_ST
	IFD	COMBAT_ZOOM_CHECK
	tst.b	zck_old
	beq.b	zs_ze_aus
	bsr	Zoom_check_compare
zs_ze_aus:
	ENDC
	ENDC

zm_naechste:
	; naechste Quellzeile: Schritt mit Vorzeichen
	move.w	(a4)+,d0
	muls.w	zm_zeilenlaenge,d0
	add.l	d0,a0
	add.l	#SCRROW,zm_ziel
	addq.w	#1,zm_zeilennr
	subq.w	#1,zm_rest
	bpl	zm_zeile
zm_fertig:
	IFD	ZK_ON
	rts
Zoom_aus:				; also Thalion's way out (fully cut)
	IFD	COMBAT_SHAPES_CHECK
	tst.b	zkc_pending		; the cache's picture against this one
	beq.b	zka_rts
	bsr	Zoom_shape_compare
zka_rts:
	ENDC
	rts
	ELSE
Zoom_aus:
	rts
	ENDC

; zm_schreiben -- die Gruppe aus d3..d7 nach a1: wo einer der Punkte
; gesetzt ist (Maske), die Ebenen 0..4 aus d3..d7, 5..7 aus der Bank; sonst
; bleibt der Schirm.  Danach d3..d7 = 0.  Nimmt d0-d2/a2.
zm_schreiben:
	IFD	ZK_ON
	IFND	ZIEL_ST			; (the ST's loops are zst_punkt and zr_row)
	tst.b	zk_capturing
	bne	zm_capture		; kept only, nothing to the screen
	ENDC
	ENDC
	move.w	d3,d0
	or.w	d4,d0
	or.w	d5,d0
	or.w	d6,d0
	or.w	d7,d0
	beq.b	zms_aus			; ganz durchsichtig
	move.w	d0,d1
	not.w	d1			; d1 = was bleibt
	move.w	(a1),d2
	and.w	d1,d2
	or.w	d3,d2
	move.w	d2,(a1)
	move.w	2(a1),d2
	and.w	d1,d2
	or.w	d4,d2
	move.w	d2,2(a1)
	move.w	4(a1),d2
	and.w	d1,d2
	or.w	d5,d2
	move.w	d2,4(a1)
	move.w	6(a1),d2
	and.w	d1,d2
	or.w	d6,d2
	move.w	d2,6(a1)
	move.w	8(a1),d2
	and.w	d1,d2
	or.w	d7,d2
	move.w	d2,8(a1)
	lea	zm_bm,a2
	move.w	10(a1),d2
	and.w	d1,d2
	move.w	(a2)+,d3
	and.w	d0,d3
	or.w	d3,d2
	move.w	d2,10(a1)
	move.w	12(a1),d2
	and.w	d1,d2
	move.w	(a2)+,d3
	and.w	d0,d3
	or.w	d3,d2
	move.w	d2,12(a1)
	move.w	14(a1),d2
	and.w	d1,d2
	move.w	(a2),d3
	and.w	d0,d3
	or.w	d3,d2
	move.w	d2,14(a1)
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
zms_aus:
	rts

; ZS_GROUP_WRITE -- the leaf of zs_schreiben: one group of 16 points of the
; silhouette onto the screen.  Each screen layout gives its own; zs_punkt and
; zs_schreiben stay one code (ST's E48, the mono target: ST's mono file
; defines this macro, included before this point, ZIEL_MONO).
;   In:  d3.w = the mask (not 0), a1 = the group on the screen (zm_body's
;        arithmetic: Work_screen + row*SCRROW + group*SCREEN_GROUP),
;        zm_sfarbe.w = the colour with its bank (Falcon) or register (ST);
;        ST builds also a6 = the row's set (zm_zeile; the mono form reads
;        its pattern there, so nothing between zm_zeile and here may change
;        a6).
;   May change d0-d2/d4/a2; keeps d3, a1 and a6.  Expanded once only.
; Planar (Falcon, TT, ST): PLANES plane words, each with the colour's bit.
	IFND	ZIEL_MONO
ZS_GROUP_WRITE	MACRO
	move.w	d3,d1
	not.w	d1
	move.w	zm_sfarbe,d0
	move.l	a1,a2
	moveq	#PLANES-1,d4
zss_ebene:
	move.w	(a2),d2
	and.w	d1,d2
	lsr.w	#1,d0
	bcc.b	zss_null
	or.w	d3,d2
zss_null:
	move.w	d2,(a2)+
	dbf	d4,zss_ebene
	ENDM
	ENDC

; zs_schreiben -- die Silhouette aus der Maske d3 nach a1, Farbe zm_sfarbe
; in alle Ebenen (ZS_GROUP_WRITE).  Danach d3 = 0.  Nimmt d0-d2/d4/a2.
zs_schreiben:
	IFD	ZK_ON
	tst.b	zk_capturing
	bne	zs_capture		; kept only, nothing to the screen
	ENDC
	tst.w	d3
	beq.b	zss_aus
	ZS_GROUP_WRITE
	moveq	#0,d3
zss_aus:
	rts

	IFD	ZIEL_ST
	INCLUDE	"src/HULL/COMBAT_ST.S"	; the ST's zoom rows and shape cache pieces (ST's file)
	ENDC

	IFD	ZK_ON
; ***************************************************************************
; Zoomed shapes kept whole (Falcon Tempo: the ST's on 2026-11-17, ST's wish
; (2) of the same day, since 2026-12-06 the whole shape, ST's wishes (3) and
; (4); the Falcon's and the TT's since 2026-12-10, user, after the Hatari
; profile of the imps' spells: the zoom 37 % of the work).
; In combat Thalion redraws the monsters again and again: every step of the
; idle animation, and every frame of a spell's effect, where the CA it
; pushes moves with the effect.  Most of those calls draw a picture they
; drew before.
;
; **What is kept: the whole shape**, not the call.  Thalion's prologue cuts
; the shape against the top CA (zm_x, zm_y, zm_hoehe, zm_breite, the cuts
; zm_oben and zm_rechts) and Zoom_tabellen steps from the first point that
; is left.  Its steps are Bresenham's: a cut call's tables are a stretch of
; the whole shape's (same error term after k steps), so its points are a
; window of the whole shape's.  Kept is therefore the shape cut against the
; screen only, and any call draws its window out of it.  One exception, not
; kept: mirrored in X and cut on the right, where Thalion computes the first
; source column otherwise (file head, "Spalten").
;
; The picture: per group of 16 screen points its mask and its plane words,
; as the drawing loops hand them over (zr_write, zst_schreiben,
; zm_schreiben, zs_schreiben call zk_cap while zk_capturing is set and then
; write nothing).  ST: the four planes of its registers (ZK_GROUP 10 bytes).
; Falcon and TT: Thalion's five planes (12 bytes); planes 5..7 come from
; the colour bank of each row at the replay, so one picture serves every
; bank.  The groups fall on the screen's groups (the bit phase is part
; of the key), so the window is whole groups but the two at its edges,
; which zk_replay masks.  A mask of 0 writes nothing, $FFFF writes the
; planes, any other mask merges them, as the loops do.  The silhouette
; keeps only its masks: its colour comes per row at the replay (zkr_silh),
; so one picture serves every colour Thalion fades it through (Fear: eight
; colours, three frames each).
;
; **The key** (in front of the picture): everything the picture depends on
; besides the source's bytes: source and target sizes, the mirror flags,
; whether it is the silhouette (not its colour), the cuts against the
; screen, rows, columns, the bit of the rightmost column, groups a row; on
; the ST per row its set and the set's ST_GEN (ST_TAB decides the
; registers).  The source is compared in full on every call (finding 271):
; on the ST by St_cache_take under the tag ZK_TAG, on Falcon and TT by
; Zk_take, the pool of this file (ST_LIB.S's pool is the ST's only).
;
; **When:** only from a shape's second appearance on (zk_seen, a ring of the
; last ZK_SEEN signatures): a monster stepping forward has a new size every
; frame and must not push the idle animations out.  The second time the
; whole shape is drawn into zk_buf (Zoom_tabellen for the screen's cut,
; zm_body, Zoom_tabellen for the call's cut again) and stored, then the
; call's window is drawn from it.  From the third time only the window.  Not
; a picture bigger than ZK_MAX bytes.
;
; Switches: COMBAT_SHAPES_OFF builds without this.  COMBAT_SHAPES_CHECK: the
; window from the cache is drawn, set aside, the screen put back, and the
; call drawn as always; at its end the screen rows are compared (zkc_hits,
; zkc_diff, read in the debugger).
; Counters in every build: zk_firsts, zk_stores, zk_hits; Falcon and TT
; also zkp_out (rooms pushed out of the pool) and zkp_rounds.
; ***************************************************************************

ZK_MAX		= 16000			; bytes of a cached picture with its key at most
ZK_SEEN		= 64			; signatures remembered
ZK_HEAD		= 24			; key words before the rows' sets (Zoom_shape_try)
	IFD	ZIEL_ST
ZK_TAG		= CC_TAG_ZOOM+1		; St_cache_take's tag of the shapes (>= $100)
ZK_GROUP	= 2+2*PLANES		; bytes of a group: mask, four planes
ZK_ROWKEY	= 6			; key bytes a row: its set, the set's ST_GEN
ZK_MEMO		= 6			; behind the valid word: st_zs_ver and zk_y when
					; the rows' sets were last found equal (not key)
ZK_LINES	= ST_ZEILEN		; screen rows
	ELSE
ZK_GROUP	= 2+2*Screen_depth	; bytes of a group: mask, Thalion's five planes
ZK_ROWKEY	= 0			; the bank comes at the replay
ZK_MEMO		= 0
ZK_LINES	= SCRH
ZKP_BYTES	= 256*1024		; Zk_take's pool
ZKP_N		= 128			; ... rooms in its directory
ZKD_SRC		= 0			; .l a room's source, 0: a free entry
ZKD_KEY		= 4			; .l its key (d2)
ZKD_SB		= 8			; .w source bytes
ZKD_RB		= 10			; .w result bytes
ZKD_ROOM	= 12			; .l the room: the copy of the source, the result
ZKD_END		= 16			; .l behind it
ZKD_SIZE	= 20
	ENDC

	SECTION	Fast_BSS,bss
zk_buf:		ds.b	ZK_MAX		; valid word, memo, key, groups: built for the cache
zk_seen:	ds.l	3*ZK_SEEN	; source, d2, result bytes
zk_capp:	ds.l	1		; capture: the next group
zk_capend:	ds.l	1		; ... behind the last one
zk_d2:		ds.l	1		; St_cache_take's key of this call
zk_firsts:	ds.l	1		; shapes seen for the first time
zk_stores:	ds.l	1		; pictures stored
zk_hits:	ds.l	1		; pictures drawn from the cache
zk_srcbytes:	ds.w	1		; St_cache_take's d0
zk_size:	ds.w	1		; ... d1: valid word, key, groups
zk_klen:	ds.w	1		; bytes of the key
zk_wpr:		ds.w	1		; groups a row of the picture
zk_seen_next:	ds.w	1		; the ring's next place (byte offset)
zk_x:		ds.w	1		; the whole shape on the screen: left column,
zk_xr:		ds.w	1		; rightmost column,
zk_y:		ds.w	1		; top row,
zk_rows:	ds.w	1		; rows,
zk_cols:	ds.w	1		; columns,
zk_cutt:	ds.w	1		; target rows cut at the top,
zk_cutr:	ds.w	1		; target columns cut on the right
zk_call:	ds.w	6		; the call's zm_x, zm_y, zm_hoehe, zm_breite,
					; zm_oben, zm_rechts while the whole is drawn
zk_rowno:	ds.w	1		; zkr_silh: the screen row
	IFD	ZIEL_ST
zk_pl:		ds.w	PLANES		; zkr_silh: per plane $FFFF where the register has it
zk_rstride:	ds.w	1		; ... picture bytes a row
	ELSE
zk_pl:		ds.b	PLANES		; (Falcon and TT: not used)
	ENDC
zk_capturing:	ds.b	1		; <> 0: the loops keep groups, write nothing
	IFND	ZIEL_ST
	even
zkp_res:	ds.l	1		; Zk_take: the result
zkp_next:	ds.l	1		; ... the next room's place in the pool
zkp_out:	ds.l	1		; ... rooms pushed out
zkp_rounds:	ds.l	1		; ... rounds of the pool
zkp_hand:	ds.w	1		; ... directory full: the entry to take next
zk_limit:	ds.w	1		; zk_replay: from this row ask for the bank again
zk_bm:		ds.w	PLANES-Screen_depth ; ... planes 5..7: $FFFF where the bank has the bit
zk_sw:		ds.w	PLANES		; ... silhouette: $FFFF where its colour has the bit
zkp_dir:	ds.b	ZKD_SIZE*ZKP_N	; Zk_take's directory
zkp_pool:	ds.b	ZKP_BYTES	; ... and its rooms
	ENDC
	IFD	COMBAT_SHAPES_CHECK
zkc_pending:	ds.b	1		; <> 0: Zoom_aus compares
	even
zkc_hits:	ds.l	1		; hits compared
zkc_diff:	ds.l	1		; ... whose screen rows differed
zkc_before:	ds.b	200*SCRROW	; the rows before the cache's picture
zkc_after:	ds.b	200*SCRROW	; and with it
	ENDC
	even

	SECTION	Program,code

; Zoom_shape_try -- from zm_los, after St_zeilen_pruefen, before zm_body.
;   OUT: Z set: the call is drawn (from the cache).  Z clear: draw it as
;   always.  All registers stay.
Zoom_shape_try:
	movem.l	d0-d7/a0-a6,-(sp)
	sf	zk_capturing
	move.l	zm_quelle,d0
	btst	#0,d0
	bne	zkt_no			; the cache wants it even
	tst.b	zm_spiegel_x
	beq.b	zkt_place
	tst.w	zm_rechts
	bne	zkt_no			; Thalion's own first column (header)
zkt_place:
	; ---- the whole shape, cut against the screen as Thalion cuts ----
	move.w	zm_x,d0
	add.w	zm_breite,d0
	subq.w	#1,d0
	add.w	zm_rechts,d0		; rightmost column, uncut
	moveq	#0,d1			; cut on the right
	cmp.w	#SCRW-1,d0
	ble.b	zkt_p1
	move.w	d0,d1
	sub.w	#SCRW-1,d1
	move.w	#SCRW-1,d0
zkt_p1:	move.w	d0,zk_xr
	move.w	d1,zk_cutr
	add.w	d1,d0
	sub.w	zm_zbreite,d0
	addq.w	#1,d0			; leftmost column, uncut
	bpl.b	zkt_p2
	moveq	#0,d0
zkt_p2:	move.w	d0,zk_x
	move.w	zk_xr,d1
	sub.w	d0,d1
	addq.w	#1,d1
	move.w	d1,zk_cols
	move.w	zm_y,d0
	sub.w	zm_oben,d0		; top row, uncut
	move.w	d0,d2
	add.w	zm_zhoehe,d2
	subq.w	#1,d2			; bottom row, uncut
	moveq	#0,d1			; cut at the top
	tst.w	d0
	bpl.b	zkt_p3
	move.w	d0,d1
	neg.w	d1
	moveq	#0,d0
zkt_p3:	move.w	d0,zk_y
	move.w	d1,zk_cutt
	cmp.w	#ZK_LINES-1,d2
	ble.b	zkt_p4
	move.w	#ZK_LINES-1,d2
zkt_p4:	sub.w	d0,d2
	addq.w	#1,d2
	move.w	d2,zk_rows
	; ---- the call lies inside it (unless a CA leaves the screen) ----
	move.w	zm_x,d0
	cmp.w	zk_x,d0
	blt	zkt_no
	add.w	zm_breite,d0
	subq.w	#1,d0
	cmp.w	zk_xr,d0
	bgt	zkt_no
	move.w	zm_y,d0
	cmp.w	zk_y,d0
	blt	zkt_no
	add.w	zm_hoehe,d0
	sub.w	zk_y,d0
	cmp.w	zk_rows,d0
	bgt	zkt_no
	; ---- groups a row: as the loops call zr_write (an empty one at the
	; end when the leftmost column is the first of its group) ----
	move.w	zk_x,d0
	move.w	zk_xr,d1
	lsr.w	#4,d1
	move.w	d0,d2
	lsr.w	#4,d2
	sub.w	d2,d1
	addq.w	#1,d1
	and.w	#15,d0
	bne.b	zkt_w1
	addq.w	#1,d1
zkt_w1:	move.w	d1,zk_wpr
	; ---- sizes: key ZK_HEAD + ZK_ROWKEY a row, groups ZK_GROUP bytes ----
	moveq	#0,d3
	move.w	zk_rows,d3
	mulu.w	d3,d1
	mulu.w	#ZK_GROUP,d1		; picture bytes
	move.l	d3,d0
	mulu.w	#ZK_ROWKEY,d0
	add.l	#ZK_HEAD,d0		; key bytes
	move.w	d0,zk_klen
	add.l	d0,d1
	addq.l	#2+ZK_MEMO,d1		; the valid word, the memo
	cmp.l	#ZK_MAX,d1
	bhi	zkt_no
	move.w	d1,zk_size
	move.w	zm_qbreite,d0		; source bytes: rows of five planes
	and.w	#-16,d0
	lsr.w	#3,d0
	mulu.w	#Screen_depth,d0
	mulu.w	zm_qhoehe,d0
	cmp.l	#$7FFE,d0
	bhi	zkt_no
	move.w	d0,zk_srcbytes
	; ---- the cache's key: sizes, phase, height on the screen ----
	move.w	zm_zhoehe,d2
	swap	d2
	move.w	zm_zbreite,d2
	move.w	zk_xr,d0
	and.l	#15,d0
	ror.l	#4,d0			; the phase in the top bits
	eor.l	d0,d2
	move.w	zk_y,d0
	lsl.w	#8,d0
	eor.w	d0,d2
	tst.b	zm_silh
	beq.b	zkt_k1
	eor.w	#$80,d2			; the silhouette: one room for all colours
zkt_k1:	move.l	d2,zk_d2
	; ---- seen before?  The ring of signatures ----
	move.l	zm_quelle,d0
	move.w	zk_size,d1
	lea	zk_seen,a2
	moveq	#ZK_SEEN-1,d3
zkt_seek:
	cmp.l	(a2),d0
	bne.b	zkt_snext
	cmp.l	4(a2),d2
	bne.b	zkt_snext
	cmp.w	10(a2),d1
	beq.b	zkt_seen
zkt_snext:
	lea	12(a2),a2
	dbf	d3,zkt_seek
	addq.l	#1,zk_firsts		; the first time: only remember it
	lea	zk_seen,a2
	move.w	zk_seen_next,d3
	adda.w	d3,a2
	move.l	d0,(a2)+
	move.l	d2,(a2)+
	clr.w	(a2)+
	move.w	d1,(a2)
	add.w	#12,d3
	cmp.w	#12*ZK_SEEN,d3
	bcs.b	zkt_s1
	moveq	#0,d3
zkt_s1:	move.w	d3,zk_seen_next
	bra	zkt_no
zkt_seen:
	; ---- the key into zk_buf, behind the valid word and the memo ----
	lea	zk_buf+2+ZK_MEMO,a2
	move.w	zm_qbreite,(a2)+
	move.w	zm_qhoehe,(a2)+
	move.w	zm_zbreite,(a2)+
	move.w	zm_zhoehe,(a2)+
	move.w	zm_spiegel_x,(a2)+	; both mirror flags
	moveq	#0,d0
	tst.b	zm_silh
	beq.b	zkt_k2
	move.w	#$8000,d0		; the silhouette (its colour comes at zk_replay)
zkt_k2:	move.w	d0,(a2)+
	move.w	zk_cutt,(a2)+
	move.w	zk_cutr,(a2)+
	move.w	zk_rows,(a2)+
	move.w	zk_cols,(a2)+
	move.w	zk_xr,d1		; the bit of the rightmost column
	not.w	d1
	and.w	#15,d1
	moveq	#0,d0
	bset	d1,d0
	move.w	d0,(a2)+
	move.w	zk_wpr,(a2)+
	IFNE	ZK_HEAD-12*2
	fail	"ZK_HEAD is the twelve words above"
	ENDC
	IFD	ZIEL_ST
	; ---- in the cache?  St_cache_take compares the source ----
	move.l	zm_quelle,a0
	move.w	zk_srcbytes,d0
	move.w	zk_size,d1
	move.l	zk_d2,d2
	move.w	#ZK_TAG,d3
	lea	zk_invalid(pc),a1
	jsr	St_cache_take
	bne	zkt_no			; not cacheable
	cmp.w	#1,(a3)+
	bne.b	zkt_new			; new room, or a rebuilt one
	lea	zk_buf+2+ZK_MEMO,a2	; a3: the room's memo
	lea	ZK_MEMO(a3),a4
	moveq	#ZK_HEAD/2-1,d0
zkt_hcmp:
	cmpm.w	(a2)+,(a4)+
	dbne	d0,zkt_hcmp
	bne.b	zkt_new			; another shape under the same signature
	move.l	st_zs_ver,d0		; the sets unchanged since the rows were
	cmp.l	(a3),d0			; found equal at this first line: they are
	bne.b	zkt_rows		; equal now (ST_LIB.S, st_zs_ver)
	move.w	zk_y,d0
	cmp.w	4(a3),d0
	beq.b	zkt_hit
zkt_rows:
	bsr	zk_rowkeys
	lea	zk_buf+2+ZK_MEMO+ZK_HEAD,a2
	lea	ZK_MEMO+ZK_HEAD(a3),a4
	move.w	zk_klen,d0
	sub.w	#ZK_HEAD,d0
	lsr.w	#1,d0
	subq.w	#1,d0
zkt_cmp:
	cmpm.w	(a2)+,(a4)+
	dbne	d0,zkt_cmp
	bne	zkt_capture		; the sets have changed
	move.l	zk_buf+2,(a3)		; the memo: equal under this st_zs_ver
	move.w	zk_buf+6,4(a3)
zkt_hit:
	lea	ZK_MEMO(a3),a3
	adda.w	zk_klen,a3		; the picture
	addq.l	#1,zk_hits
	bra.b	zkt_draw
zkt_new:
	bsr	zk_rowkeys
	bra	zkt_capture
	ELSE
	; ---- in the cache? ----
	move.l	zm_quelle,a0
	move.w	zk_srcbytes,d0
	move.w	zk_size,d1
	move.l	zk_d2,d2
	bsr	Zk_take			; Z: found or made
	move.l	zkp_res,a3		; (movea: the flags stay)
	bne	zkt_no			; not cacheable
	cmp.w	#1,(a3)+
	bne.b	zkt_capture		; new room, or a rebuilt one
	lea	zk_buf+2,a2
	move.w	zk_klen,d0
	lsr.w	#1,d0
	subq.w	#1,d0
zkt_cmp:
	cmpm.w	(a2)+,(a3)+
	dbne	d0,zkt_cmp
	bne.b	zkt_capture		; another key under the same signature
	addq.l	#1,zk_hits		; a hit: a3 is the picture
	ENDC
zkt_draw:
	IFD	COMBAT_SHAPES_CHECK
	bsr	zkc_save
	bsr	zk_replay
	bsr	zkc_swap
	st	zkc_pending
	bra	zkt_no			; drawn as always, compared at Zoom_aus
	ELSE
	bsr	zk_replay
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#4,-(sp)		; Z set: drawn
	rtr
	ENDC
zkt_capture:
	; ---- the whole shape into zk_buf: the call's cut aside ----
	lea	zk_call,a2
	move.w	zm_x,(a2)+
	move.w	zm_y,(a2)+
	move.w	zm_hoehe,(a2)+
	move.w	zm_breite,(a2)+
	move.w	zm_oben,(a2)+
	move.w	zm_rechts,(a2)
	move.w	zk_x,zm_x
	move.w	zk_y,zm_y
	move.w	zk_rows,zm_hoehe
	move.w	zk_cols,zm_breite
	move.w	zk_cutt,zm_oben
	move.w	zk_cutr,zm_rechts
	jsr	Zoom_tabellen		; Thalion's steps for the screen's cut
	lea	zk_buf+2+ZK_MEMO,a2
	adda.w	zk_klen,a2
	move.l	a2,zk_capp
	lea	zk_buf,a2
	adda.w	zk_size,a2
	move.l	a2,zk_capend
	st	zk_capturing
	bsr	zm_body			; groups into zk_buf, nothing on the screen
	sf	zk_capturing
	lea	zk_call,a2		; the call's cut back, and its steps
	move.w	(a2)+,zm_x
	move.w	(a2)+,zm_y
	move.w	(a2)+,zm_hoehe
	move.w	(a2)+,zm_breite
	move.w	(a2)+,zm_oben
	move.w	(a2),zm_rechts
	jsr	Zoom_tabellen
	bsr	Zoom_shape_store
	beq	zkt_draw		; stored: the call's window from it
zkt_no:
	movem.l	(sp)+,d0-d7/a0-a6
	clr.w	-(sp)			; Z clear: draw as always
	rtr

	IFND	ZIEL_ST
; zm_capture -- zm_schreiben while capturing: the group of d3..d7 kept,
; nothing on the screen.  Then d3..d7 = 0.  Takes d0.
zm_capture:
	move.w	d3,d0
	or.w	d4,d0
	or.w	d5,d0
	or.w	d6,d0
	or.w	d7,d0			; the mask
	bsr.b	zk_cap
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
	rts

; zk_cap -- keep one group: d0 its mask, d3..d7 Thalion's five planes.  All
; registers stay but the flags.
zk_cap:
	move.l	a0,-(sp)
	move.l	zk_capp,a0
	cmpa.l	zk_capend,a0
	bcc.b	zkc_over
	move.w	d0,(a0)+
	move.w	d3,(a0)+
	move.w	d4,(a0)+
	move.w	d5,(a0)+
	move.w	d6,(a0)+
	move.w	d7,(a0)+
	move.l	a0,zk_capp
	move.l	(sp)+,a0
	rts
zkc_over:				; more groups than reckoned: never stored
	move.l	zk_capend,a0
	addq.l	#2,a0
	move.l	a0,zk_capp
	move.l	(sp)+,a0
	rts

; zs_capture -- zs_schreiben while capturing: the mask d3 kept (the replay
; takes the colour per row, zkr_silh), nothing on the screen.  Then d3 = 0.
; Takes d0.
zs_capture:
	move.w	d3,d0
	bsr.b	zk_cap
	moveq	#0,d3
	rts

	ENDC

; Zoom_shape_store -- after a capture: zk_buf into the cache.
;   OUT: Z set: a3 = the stored picture's groups.  Z clear: not stored.
;   Takes d0-d3/a0-a4.
Zoom_shape_store:
	move.l	zk_capp,d0
	cmp.l	zk_capend,d0
	bne.b	zks_no			; not the groups the key promised
	move.w	#1,zk_buf
	move.l	zm_quelle,a0
	move.w	zk_srcbytes,d0
	move.w	zk_size,d1
	move.l	zk_d2,d2
	IFD	ZIEL_ST
	move.w	#ZK_TAG,d3
	lea	zk_invalid(pc),a1
	jsr	St_cache_take
	ELSE
	bsr	Zk_take			; Z: found or made
	move.l	zkp_res,a3		; (movea: the flags stay)
	ENDC
	bne.b	zks_no
	move.l	a3,a4			; found or made: the picture into its room
	lea	zk_buf,a2
	move.w	zk_size,d0
	lsr.w	#1,d0
	subq.w	#1,d0
zks_copy:
	move.w	(a2)+,(a3)+
	dbf	d0,zks_copy
	addq.l	#1,zk_stores
	lea	2+ZK_MEMO(a4),a3
	adda.w	zk_klen,a3
	moveq	#0,d0			; Z set
	rts
zks_no:
	moveq	#-1,d0			; Z clear
	rts

	IFND	ZIEL_ST
; Zk_take -- the pool of the Falcon's and the TT's shapes: St_cache_take's
;   contract (ST_LIB.S) for this one caller, without tag and converter.
;   IN : a0 = source (even), d0.w = its bytes (even, >= 2), d1.w = result
;        bytes (even, >= 2), d2.l = the key (all that decides the result
;        besides the source).
;   OUT: Z: zkp_res = the result, d1 bytes; a new room has 0 in its first
;        word.  Z clear: not cached (larger than the pool).  All registers
;        stay (St_cache_take gives d0 and a3; here the flags only, so the
;        caller's movea from zkp_res keeps them).
;   A room holds the copy of the source, then the result; the source is
;   compared in full on every call (finding 271).  The rooms follow each
;   other round the pool (ZKP_BYTES); a new one pushes out every room it
;   overlaps, and with the directory full the entry at zkp_hand.
Zk_take:
	movem.l	d0-d7/a0-a6,-(sp)
	moveq	#0,d4
	move.w	d0,d4			; source bytes
	moveq	#0,d3
	move.w	d1,d3
	add.l	d4,d3
	addq.l	#3,d3
	and.w	#-4,d3			; the room's bytes, whole longs
	cmp.l	#ZKP_BYTES,d3
	bhi	zkp_no
	; ---- find it by its key ----
	lea	zkp_dir,a4
	moveq	#ZKP_N-1,d6
zkp_find:
	cmpa.l	ZKD_SRC(a4),a0
	beq.b	zkp_key
zkp_fnext:
	lea	ZKD_SIZE(a4),a4
	dbf	d6,zkp_find
	bra.b	zkp_alloc
zkp_key:
	cmp.l	ZKD_KEY(a4),d2
	bne.b	zkp_fnext
	cmp.w	ZKD_SB(a4),d0
	bne.b	zkp_fnext
	cmp.w	ZKD_RB(a4),d1
	bne.b	zkp_fnext
	; ---- the same source, in full ----
	; (a hit pays this on every call: four longs a turn of the loop)
	move.l	a0,a5
	move.l	ZKD_ROOM(a4),a3
	move.w	d0,d6
	lsr.w	#4,d6
	subq.w	#1,d6
	bmi.b	zkp_cmpr
zkp_cmpl:
	cmpm.l	(a5)+,(a3)+
	bne	zkp_fill		; same key, other content: the room anew
	cmpm.l	(a5)+,(a3)+
	bne	zkp_fill
	cmpm.l	(a5)+,(a3)+
	bne	zkp_fill
	cmpm.l	(a5)+,(a3)+
	bne	zkp_fill
	dbf	d6,zkp_cmpl
zkp_cmpr:
	moveq	#15,d6			; the rest: words
	and.w	d0,d6
	lsr.w	#1,d6
	subq.w	#1,d6
	bmi.b	zkp_hit
zkp_cmpw:
	cmpm.w	(a5)+,(a3)+
	dbne	d6,zkp_cmpw
	bne	zkp_fill
zkp_hit:
	move.l	ZKD_ROOM(a4),a3
	adda.l	d4,a3
	bra	zkp_yes
	; ---- a new room behind the last one ----
zkp_alloc:
	move.l	zkp_next,d6
	move.l	d6,d7
	add.l	d3,d7
	cmp.l	#ZKP_BYTES,d7
	bls.b	zkp_fits
	moveq	#0,d6			; a round: from the start again
	move.l	d3,d7
	addq.l	#1,zkp_rounds
zkp_fits:
	move.l	d7,zkp_next
	lea	zkp_pool,a5
	add.l	a5,d6			; the room d6..d7
	add.l	a5,d7
	sub.l	a4,a4			; a free entry: none yet
	lea	zkp_dir,a1
	moveq	#ZKP_N-1,d3
zkp_ol:	tst.l	ZKD_SRC(a1)
	beq.b	zkp_free
	cmp.l	ZKD_END(a1),d6
	bcc.b	zkp_onext		; it ends before the room
	cmp.l	ZKD_ROOM(a1),d7
	bls.b	zkp_onext		; it starts behind it
	clr.l	ZKD_SRC(a1)		; overlapped: pushed out
	addq.l	#1,zkp_out
zkp_free:
	move.l	a1,a4
zkp_onext:
	lea	ZKD_SIZE(a1),a1
	dbf	d3,zkp_ol
	move.l	a4,d3
	bne.b	zkp_entry
	lea	zkp_dir,a4		; none free: the hand's entry
	move.w	zkp_hand,d3
	adda.w	d3,a4
	add.w	#ZKD_SIZE,d3
	cmp.w	#ZKD_SIZE*ZKP_N,d3
	bcs.b	zkp_h1
	moveq	#0,d3
zkp_h1:	move.w	d3,zkp_hand
	addq.l	#1,zkp_out
zkp_entry:
	move.l	a0,ZKD_SRC(a4)
	move.l	d2,ZKD_KEY(a4)
	move.w	d0,ZKD_SB(a4)
	move.w	d1,ZKD_RB(a4)
	move.l	d6,ZKD_ROOM(a4)
	move.l	d7,ZKD_END(a4)
zkp_fill:				; the source into the room, no result yet
	move.l	a0,a5
	move.l	ZKD_ROOM(a4),a3
	move.w	d0,d6
	lsr.w	#1,d6
	subq.w	#1,d6
zkp_copy:
	move.w	(a5)+,(a3)+
	dbf	d6,zkp_copy
	clr.w	(a3)			; a3: the result
zkp_yes:
	move.l	a3,zkp_res
	moveq	#0,d0			; Z (movem leaves the flags)
	movem.l	(sp)+,d0-d7/a0-a6
	rts
zkp_no:
	moveq	#-1,d0			; Z clear
	movem.l	(sp)+,d0-d7/a0-a6
	rts
	ENDC

; zk_replay -- the call's window (zm_x, zm_y, zm_breite, zm_hoehe) out of
;   the picture whose groups are at a3, onto Work_screen.  The edge groups
;   are masked to the window.  The silhouette takes only the masks, its
;   colour from each row's set (zkr_silh).  Takes d0-d7/a0-a6.
zk_replay:
	move.w	zk_wpr,d7
	mulu.w	#ZK_GROUP,d7		; picture bytes a row
	move.w	zm_y,d0			; the window's first row in the picture
	sub.w	zk_y,d0
	mulu.w	d7,d0
	adda.l	d0,a3
	move.w	zm_x,d2
	move.w	d2,d1
	add.w	zm_breite,d1
	subq.w	#1,d1			; the window's rightmost column
	move.w	d1,d4
	lsr.w	#4,d4			; its group
	move.w	zk_xr,d0
	lsr.w	#4,d0
	sub.w	d4,d0			; the picture's groups right of it
	mulu.w	#ZK_GROUP,d0
	adda.w	d0,a3
	move.l	a3,a2			; a2: the picture's row
	move.l	Work_screen,a1
	move.w	zm_y,d0
	mulu.w	#SCRROW,d0
	adda.l	d0,a1
	move.w	d4,d0
	mulu.w	#TROW,d0
	adda.w	d0,a1			; a1: the screen's row, right group
	move.w	d2,d5
	lsr.w	#4,d5
	sub.w	d4,d5
	neg.w	d5
	move.w	d5,a5			; groups - 1
	not.w	d1
	and.w	#15,d1
	moveq	#-1,d3
	lsl.w	d1,d3			; d3: the right edge, up to its column
	and.w	#15,d2
	move.w	#$FFFF,d0
	lsr.w	d2,d0
	move.w	d0,d2			; d2: the left edge, from its column
	move.w	zm_hoehe,d6
	subq.w	#1,d6
	tst.b	zm_silh
	bne	zkr_silh
	IFD	ZIEL_ST
	bra	zkr_st			; the ST's rows: COMBAT_ST.S
	ELSE
; Falcon and TT: per row the colour bank as zm_zeile takes it (asked again
; from zk_limit on, Farbbank_spanne), as plane words in zk_bm (planes 5..7)
; and zk_sw (the silhouette's colour, 0 stays 0; zk_bank).  Registers as
; above; d7 is a plane's word here, a0 the picture's bytes a row.
zkr_row:
	move.l	d7,a0
	move.w	zm_y,zk_rowno
	clr.w	zk_limit		; the first row asks
	lea	zk_bm,a6
zkf_row:
	move.w	zk_rowno,d0
	addq.w	#1,zk_rowno
	cmp.w	zk_limit,d0
	bcs.b	zkf_bank
	bsr	zk_bank
zkf_bank:
	move.l	a1,a3
	move.l	a2,a4
	move.w	a5,d5
	move.w	d3,d4			; the right edge
zkf_group:
	tst.w	d5
	bne.b	zkf_mask
	and.w	d2,d4			; the left edge
zkf_mask:
	move.w	(a4)+,d0
	and.w	d4,d0
	beq.b	zkf_empty
	cmp.w	#-1,d0
	beq.b	zkf_opaque
	move.w	d0,d1
	not.w	d1			; d1 = what stays
	REPT	Screen_depth
	move.w	(a4)+,d7
	and.w	d4,d7
	and.w	d1,(a3)
	or.w	d7,(a3)+
	ENDR
	move.w	(a6),d7			; planes 5..7 from the bank
	and.w	d0,d7
	and.w	d1,(a3)
	or.w	d7,(a3)+
	move.w	2(a6),d7
	and.w	d0,d7
	and.w	d1,(a3)
	or.w	d7,(a3)+
	move.w	4(a6),d7
	and.w	d0,d7
	and.w	d1,(a3)
	or.w	d7,(a3)+
	lea	-TROW-2*PLANES(a3),a3
	bra.b	zkf_next
zkf_opaque:
	move.l	(a4)+,(a3)
	move.l	(a4)+,4(a3)
	move.w	(a4)+,8(a3)
	move.l	(a6),10(a3)
	move.w	4(a6),14(a3)
	lea	-TROW(a3),a3
	bra.b	zkf_next
zkf_empty:
	lea	2*Screen_depth(a4),a4
	lea	-TROW(a3),a3
zkf_next:
	moveq	#-1,d4
	dbf	d5,zkf_group
	lea	SCRROW(a1),a1
	adda.l	a0,a2
	dbf	d6,zkf_row
	rts

; zkr_silh -- zk_replay's rows for the silhouette: per group only the mask,
; every plane from zk_sw.  Registers as zkr_row.
zkr_silh:
	move.l	d7,a0
	move.w	zm_y,zk_rowno
	clr.w	zk_limit		; the first row asks
zkg_row:
	move.w	zk_rowno,d0
	addq.w	#1,zk_rowno
	cmp.w	zk_limit,d0
	bcs.b	zkg_bank
	bsr.b	zk_bank
zkg_bank:
	move.l	a1,a3
	move.l	a2,a4
	move.w	a5,d5
	move.w	d3,d4			; the right edge
zkg_group:
	tst.w	d5
	bne.b	zkg_mask
	and.w	d2,d4			; the left edge
zkg_mask:
	move.w	(a4),d0
	lea	ZK_GROUP(a4),a4
	and.w	d4,d0
	beq.b	zkg_empty
	move.w	d0,d1
	not.w	d1			; d1 = what stays
	lea	zk_sw,a6
	REPT	PLANES
	move.w	(a6)+,d7
	and.w	d0,d7
	and.w	d1,(a3)
	or.w	d7,(a3)+
	ENDR
	lea	-TROW-2*PLANES(a3),a3
	bra.b	zkg_next
zkg_empty:
	lea	-TROW(a3),a3
zkg_next:
	moveq	#-1,d4
	dbf	d5,zkg_group
	lea	SCRROW(a1),a1
	adda.l	a0,a2
	dbf	d6,zkg_row
	rts

; zk_bank -- d0 = a screen row: its bank into zk_bm and the silhouette's
; colour in it into zk_sw (as zm_zeile), zk_limit the row from which to ask
; again.  Takes d0/d1/d4/d7/a3.
zk_bank:
	jsr	Farbbank_spanne		; d0 = the bank, d1 = how far it holds
	move.w	d1,zk_limit
	lea	zk_bm,a3
	moveq	#Screen_depth,d4
zkb_bm:	moveq	#0,d7
	btst	d4,d0
	beq.b	zkb_bm0
	moveq	#-1,d7
zkb_bm0:
	move.w	d7,(a3)+
	addq.w	#1,d4
	cmp.w	#PLANES,d4
	bne.b	zkb_bm
	move.w	zm_farbe,d1
	beq.b	zkb_sc			; 0 stays 0
	or.w	d0,d1
zkb_sc:	lea	zk_sw,a3
	moveq	#PLANES-1,d4
zkb_sw:	moveq	#0,d7
	lsr.w	#1,d1
	bcc.b	zkb_sw0
	moveq	#-1,d7
zkb_sw0:
	move.w	d7,(a3)+
	dbf	d4,zkb_sw
	rts
	IFNE	PLANES-8
	fail	"zkr_row writes eight planes"
	ENDC
	ENDC

	IFD	COMBAT_SHAPES_CHECK
; zkc_save -- the call's screen rows into zkc_before.  Keeps a3.
zkc_save:
	bsr.b	zkc_rows
	lea	zkc_before,a1
zkcs_l:	move.l	(a0)+,(a1)+
	dbf	d0,zkcs_l
	rts
; zkc_swap -- the rows with the cache's picture into zkc_after, the rows
; before back onto the screen.
zkc_swap:
	bsr.b	zkc_rows
	lea	zkc_after,a1
	lea	zkc_before,a2
zkcw_l:	move.l	(a0),(a1)+
	move.l	(a2)+,(a0)+
	dbf	d0,zkcw_l
	rts
; zkc_rows -- a0 = the first screen row of the call, d0 = its longs - 1.
zkc_rows:
	move.l	Work_screen,a0
	move.w	zm_y,d0
	mulu.w	#SCRROW,d0
	adda.l	d0,a0
	move.w	zm_hoehe,d0
	mulu.w	#SCRROW/4,d0
	subq.w	#1,d0
	rts
; Zoom_shape_compare -- at Zoom_aus: the rows drawn as always against the
; cache's.  Takes all registers.
Zoom_shape_compare:
	sf	zkc_pending
	addq.l	#1,zkc_hits
	bsr.b	zkc_rows
	lea	zkc_after,a1
zkcc_l:	cmpm.l	(a0)+,(a1)+
	dbne	d0,zkcc_l
	beq.b	zkcc_same
	addq.l	#1,zkc_diff
zkcc_same:
	rts
	ENDC

	ENDC	; ZK_ON
