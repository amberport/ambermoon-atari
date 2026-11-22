; ***************************************************************************
; COMBAT_SUP.S -- die Hardwareschicht unter Thalions Kampfbild (COMBAT/).
; Einheit "bibliothek" (engine.s), hinter am2cpu_code.i.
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
; **ST** (PLANES = 4, ZIEL_ST): Dort geht die Farbe ueber eine Tabelle je
; Zeile auf 16 Register (ST_TAB im Satz der Zeile, ST_LIB.S), die Ebenen
; lassen sich also nicht direkt sammeln.  Der Weg dort: je Punkt die
; Farbnummer aus den fuenf Ebenen, nachschlagen, ihre vier Bits in vier
; Ebenenwoerter verteilen (d3..d6, die Maske in d7); Gruppe und Schreiben
; bleiben wie hier (zst_schreiben).  Die Silhouette nimmt zs_schreiben wie
; der Falcon, mit dem Register ihrer Farbe.  Den Satz holt jede Zeile neu,
; nach einem St_zeilen_pruefen am Anfang.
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
zm_zbreite	equ	Am2cpu_9_0E946	; .w Breite im Ziel, unbeschnitten
zm_hoehe	equ	Am2cpu_9_0E948	; .w Zeilen im Ziel, beschnitten
zm_breite	equ	Am2cpu_9_0E94A	; .w Spalten im Ziel, beschnitten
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

	; The shape cache (ZK_ON, see "ST: zoomed shapes kept whole" below)
	IFD	ZIEL_ST
	IFND	COMBAT_ZOOM_OLD
	IFND	COMBAT_SHAPES_OFF
ZK_ON	= 1
	ENDC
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
	move.w	zm_breite,d7
	subq.w	#1,d7
	bmi	Zoom_aus
	move.w	zm_hoehe,d0
	subq.w	#1,d0
	bmi	Zoom_aus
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
	mulu.w	#TROW,d1
	add.l	d1,a1
	move.l	a1,zm_ziel
	not.w	d0
	and.w	#15,d0
	moveq	#0,d2
	bset	d0,d2
	move.w	d2,zm_bit
	clr.w	zm_grenze		; die erste Zeile fragt
	IFD	ZIEL_ST
	jsr	St_zeilen_pruefen	; einmal, dann je Zeile schnell
	IFD	ZK_ON
	bsr	Zoom_shape_try		; Z: drawn whole from the cache
	beq	Zoom_aus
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
	tst.b	zm_silh
	bne.b	zs_punkt
	IFD	ZIEL_ST
	IFND	COMBAT_ZOOM_OLD
	tst.b	zr_on
	bne	zr_row			; ST: converted source rows
	ENDC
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
	bsr.b	zm_schreiben
	moveq	#1,d2
	lea	-TROW(a1),a1
	bra.b	zm_punkt
zm_zeilenende:
	bsr.b	zm_schreiben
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
	lea	-TROW(a1),a1
	bra.b	zs_punkt
zs_zeilenende:
	bsr	zs_schreiben

zm_naechste:
	; naechste Quellzeile: Schritt mit Vorzeichen
	move.w	(a4)+,d0
	muls.w	zm_zeilenlaenge,d0
	add.l	d0,a0
	add.l	#SCRROW,zm_ziel
	addq.w	#1,zm_zeilennr
	subq.w	#1,zm_rest
	bpl	zm_zeile
Zoom_aus:
	IFD	ZK_ON
	bra	Zoom_shape_end		; the shape cache's end of a call
	ELSE
	rts
	ENDC

; zm_schreiben -- die Gruppe aus d3..d7 nach a1: wo einer der Punkte
; gesetzt ist (Maske), die Ebenen 0..4 aus d3..d7, 5..7 aus der Bank; sonst
; bleibt der Schirm.  Danach d3..d7 = 0.  Nimmt d0-d2/a2.
zm_schreiben:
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

; zs_schreiben -- die Silhouette aus der Maske d3 nach a1, Farbe zm_sfarbe
; in alle Ebenen.  Danach d3 = 0.  Nimmt d0-d2/d4/a2.
zs_schreiben:
	tst.w	d3
	beq.b	zss_aus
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
	moveq	#0,d3
zss_aus:
	rts

	IFD	ZIEL_ST
	; ---- ST: Farbnummer aus den fuenf Ebenen, ueber ST_TAB auf ein
	; Register, dessen vier Bits nach d3..d6; d7 die Maske ----
zst_punkt:
	move.w	(a3)+,d0
	bmi.b	zst_zeilenende
	move.w	(a3)+,d1
	lea	0(a0,d0.w),a2
	moveq	#0,d0
	btst	d1,(a2)
	beq.b	zst_p1
	addq.w	#1,d0
zst_p1:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zst_p2
	addq.w	#2,d0
zst_p2:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zst_p3
	addq.w	#4,d0
zst_p3:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zst_p4
	addq.w	#8,d0
zst_p4:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zst_p5
	or.w	#16,d0
zst_p5:
	tst.w	d0
	beq.b	zst_weiter		; Farbe 0: durchsichtig
	or.w	d2,d7
	move.b	ST_TAB(a6,d0.w),d0
	lsr.b	#1,d0
	bcc.b	zst_e1
	or.w	d2,d3
zst_e1:	lsr.b	#1,d0
	bcc.b	zst_e2
	or.w	d2,d4
zst_e2:	lsr.b	#1,d0
	bcc.b	zst_e3
	or.w	d2,d5
zst_e3:	lsr.b	#1,d0
	bcc.b	zst_weiter
	or.w	d2,d6
zst_weiter:
	add.w	d2,d2			; eine Spalte nach links
	bcc.b	zst_punkt
	bsr	zst_schreiben
	moveq	#1,d2
	lea	-TROW(a1),a1
	bra.b	zst_punkt
zst_zeilenende:
	bsr	zst_schreiben
	IFD	COMBAT_ZOOM_CHECK
	tst.b	zck_old
	beq.b	zst_ze_aus
	bsr	Zoom_check_compare
zst_ze_aus:
	ENDC
	bra	zm_naechste

; zst_schreiben -- ST: die Gruppe nach a1: wo die Maske d7 gesetzt ist, die
; Ebenen 0..3 aus d3..d6; sonst bleibt der Schirm.  Danach d3..d7 = 0.
; Nimmt d0/d1.
zst_schreiben:
	IFD	ZK_ON
	tst.b	zk_capturing
	beq.b	zsts_go
	move.w	d7,d0			; the mask: every point not transparent
	bsr	zk_cap
zsts_go:
	ENDC
	tst.w	d7
	beq.b	zsts_aus		; ganz durchsichtig
	move.w	d7,d1
	not.w	d1			; d1 = was bleibt
	move.w	(a1),d0
	and.w	d1,d0
	or.w	d3,d0
	move.w	d0,(a1)
	move.w	2(a1),d0
	and.w	d1,d0
	or.w	d4,d0
	move.w	d0,2(a1)
	move.w	4(a1),d0
	and.w	d1,d0
	or.w	d5,d0
	move.w	d0,4(a1)
	move.w	6(a1),d0
	and.w	d1,d0
	or.w	d6,d0
	move.w	d0,6(a1)
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
zsts_aus:
	rts

; ***************************************************************************
; ST: the zoom through converted source rows (Falcon Tempo, 2026-11-13, with
; the ST session's profile: zst_punkt 17-21 % of a combat frame on the STE).
;
; zst_punkt pays per target point five btst on the five source planes, the
; look-up in ST_TAB and four bit tests, about 200-300 cycles.  Here a source
; row is converted once into one word per point, its colour times 32 (eight
; points at a time: a table gives per plane byte the eight points, the five
; planes are added with doubling).  That word is the offset of the colour's
; slot in zr_slots, 32 bytes of code written for the row's set (a6, ST_GEN)
; when it changes: the slot ORs the target bit d2 into the planes its ST
; register has (register 0: into the mask d7), steps d2, and fetches and
; jumps to the next point itself.  Per target point then: two words and a
; jump, the ORs, about 48 + 4 a plane cycles (T79's pieces through a table
; of longs: 66 + 4 a plane).  The mask of a group is d7 or the four planes,
; formed when it is written (zr_write, which writes a group without
; transparent points without masking).  The slots are copied from the
; templates zr_t*, which are position independent but for their absolute
; jmp to zr_full (vasm makes a plain jmp pc-relative, hence the .l; once
; in 16 points).  A Python
; model of the bits agreed with zst_punkt on 20000 random rows (2026-11-14).
;
; A converted row holds for the source row it came from, within one call
; only (Zoom_rows_prepare forgets it): Thalion's source data cannot change during
; a draw, between calls they can (finding 271).  An enlarged object takes
; each source row for several target rows and converts it once.  Where the
; converted points are more than four times the target columns (a strongly
; shrunk object), or wider than the buffer, the call keeps zst_punkt.
;
; The row cache (T118, ST's wish of 2026-11-13): the whole shape is converted
; once into ST's central cache (St_cache_take, ST_LIB.S), every row in full
; width, and found again in the next frames while the source is the same;
; zr_row then takes its row from there.  Where the cache refuses (too big,
; NO_BLOCKCACHE), the call converts row by row as above.  Until 2026-11-15
; this was the switch ZOOM_CACHE; since St_cache_take is on main, the only
; way.
;
; Switches: COMBAT_ZOOM_OLD builds without this (zst_punkt only).
; COMBAT_ZOOM_CHECK draws every row both ways and counts in zck_rows the
; rows compared, in zck_diff those that differ (read in the debugger); the
; screen keeps zst_punkt's result.
; ***************************************************************************
	IFND	COMBAT_ZOOM_OLD

ZR_MAXBYTES	= 41			; source bytes a row converts at most
ZR_SLOT		= 32			; bytes of code a colour's slot
ZR_END		= 32*ZR_SLOT		; the row end's slot, behind colour 31

	SECTION	Fast_BSS,bss
zr_table:	ds.l	4*256		; plane byte -> its 8 points, 32 where set
zr_buf:		ds.w	ZR_MAXBYTES*8+1	; colour*32 per point, ZR_END behind the last
zr_cols:	ds.w	320+1		; per target column from the right: offset in zr_buf
zr_slots:	ds.b	ZR_END+ZR_SLOT	; code, Zoom_rows_slots: colour n at n*ZR_SLOT,
					; the row end at ZR_END
zr_src:		ds.l	1		; source row in zr_buf, -1: none
zr_set:		ds.l	1		; set zr_slots was written for, -1: none
zr_gen:		ds.w	1		; and that set's ST_GEN
zr_first:	ds.w	1		; first source byte converted
zr_count:	ds.w	1		; source bytes converted per plane - 1
zr_stride:	ds.w	1		; bytes per source plane
zr_on:		ds.b	1		; <> 0: this call takes zr_row
zr_cached:	ds.b	1		; <> 0: the rows come from zr_res
	even
zr_res:		ds.l	1		; the cache's result: all rows of the shape
zr_rowbytes:	ds.w	1		; bytes a row there: the points, ZR_END
zr_ready:	ds.b	1		; <> 0: zr_table is built
	IFD	COMBAT_ZOOM_CHECK
	even
zck_before:	ds.b	SCRROW		; the screen row before the new path
zck_new:	ds.b	SCRROW		; and after it
zck_row:	ds.l	1		; that screen row
zck_rows:	ds.l	1		; rows compared
zck_diff:	ds.l	1		; rows that differ
zck_old:	ds.b	1		; <> 0: zst_punkt draws the row again
	ENDC
	even

	SECTION	Program,code

; zr_row -- one target row, instead of zst_punkt.  In: a0 source row,
; a1 = zm_ziel, d2 = zm_bit, d3..d7 = 0, a6 the row's set; a4 (zm_ytab) and
; a5 (bytes per plane) are zm_naechste's and come back unchanged.
; In the point loop: d0 offset in zr_buf, d1 colour*32, d2 target bit,
; d3..d6 the planes, d7 the mask of register-0 points, a1 target group,
; a2 the converted row, a3 zr_cols, a4 zr_slots.
zr_row:
	move.l	a4,-(sp)		; zm_naechste's (no movem: the register
	move.l	a5,-(sp)		; check reads this part as Thalion's entry)
	IFD	COMBAT_ZOOM_CHECK
	bsr	Zoom_check_save
	ENDC
	tst.b	zr_cached
	beq.b	zrr_own
	move.l	a0,d0			; the source row's number
	sub.l	zm_quelle,d0
	divu.w	zm_zeilenlaenge,d0
	mulu.w	zr_rowbytes,d0
	move.l	zr_res,a2
	adda.l	d0,a2			; its converted row
	bra.b	zrr_src_ok
zrr_own:
	lea	zr_buf,a2
	cmp.l	zr_src,a0
	beq.b	zrr_src_ok
	bsr	Zoom_rows_convert
zrr_src_ok:
	cmp.l	zr_set,a6
	bne.b	zrr_new_set
	move.w	ST_GEN(a6),d0
	cmp.w	zr_gen,d0
	beq.b	zrr_set_ok
zrr_new_set:
	bsr	Zoom_rows_slots
zrr_set_ok:
	lea	zr_cols,a3
	lea	zr_slots,a4
zr_point:
	move.w	(a3)+,d0		; offset in the row
	move.w	0(a2,d0.w),d1		; its colour*32, ZR_END at the end
	jmp	0(a4,d1.w)		; its slot

zr_full:				; a group is complete
	bsr	zr_write
	moveq	#1,d2
	lea	-TROW(a1),a1
	bra.b	zr_point
zr_end:
	bsr	zr_write
	move.l	(sp)+,a5
	move.l	(sp)+,a4
	IFD	COMBAT_ZOOM_CHECK
	bra	zck_old_run
	ENDC
	bra	zm_naechste

; zr_write -- the group d3..d6 to a1; its mask d7 or the planes.  A group
; without transparent points is written without masking.  Then d3..d7 = 0.
; Takes d0/d1.
zr_write:
	IFD	ZK_ON
	tst.b	zk_capturing
	beq.b	zrw_go
	move.w	d7,d0			; the mask as below: d7 or the planes
	or.w	d3,d0
	or.w	d4,d0
	or.w	d5,d0
	or.w	d6,d0
	bsr	zk_cap
zrw_go:
	ENDC
	or.w	d3,d7
	or.w	d4,d7
	or.w	d5,d7
	or.w	d6,d7
	beq.b	zrw_out			; all transparent: d3..d6 are 0 too
	cmp.w	#-1,d7
	beq.b	zrw_opaque
	move.w	d7,d1
	not.w	d1			; d1 = what stays
	move.w	(a1),d0
	and.w	d1,d0
	or.w	d3,d0
	move.w	d0,(a1)
	move.w	2(a1),d0
	and.w	d1,d0
	or.w	d4,d0
	move.w	d0,2(a1)
	move.w	4(a1),d0
	and.w	d1,d0
	or.w	d5,d0
	move.w	d0,4(a1)
	move.w	6(a1),d0
	and.w	d1,d0
	or.w	d6,d0
	move.w	d0,6(a1)
	bra.b	zrw_clear
zrw_opaque:
	move.w	d3,(a1)
	move.w	d4,2(a1)
	move.w	d5,4(a1)
	move.w	d6,6(a1)
zrw_clear:
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
zrw_out:
	rts

; The templates of the slots.  ZR_TMPL name,register: register -1 for
; colour 0 (transparent), else its four planes in bits 0..3; register 0 sets
; only the mask.  Each ends in an absolute jmp to zr_full; everything before
; it is position independent (checked in the disassembly).
ZR_TMPL	macro
zr_t\1:
	IFEQ	\2
	or.w	d2,d7
	ENDC
	IFGT	\2
	IFNE	(\2)&1
	or.w	d2,d3
	ENDC
	IFNE	(\2)&2
	or.w	d2,d4
	ENDC
	IFNE	(\2)&4
	or.w	d2,d5
	ENDC
	IFNE	(\2)&8
	or.w	d2,d6
	ENDC
	ENDC
	add.w	d2,d2			; one column to the left
	bcs.b	zr_tf\1
	move.w	(a3)+,d0		; the next point, as zr_point
	move.w	0(a2,d0.w),d1
	jmp	0(a4,d1.w)
zr_tf\1:
	jmp	(zr_full).l
zr_te\1:
	IFGT	zr_te\1-zr_t\1-ZR_SLOT
	fail	"zr_t\1 longer than a slot"
	ENDC
	endm

	ZR_TMPL	c,-1
	ZR_TMPL	0,0
	ZR_TMPL	1,1
	ZR_TMPL	2,2
	ZR_TMPL	3,3
	ZR_TMPL	4,4
	ZR_TMPL	5,5
	ZR_TMPL	6,6
	ZR_TMPL	7,7
	ZR_TMPL	8,8
	ZR_TMPL	9,9
	ZR_TMPL	10,10
	ZR_TMPL	11,11
	ZR_TMPL	12,12
	ZR_TMPL	13,13
	ZR_TMPL	14,14
	ZR_TMPL	15,15
zr_tend:
	jmp	(zr_end).l		; the row end's slot
zr_tend_e:

zr_tmpls:				; per register: its template, its words - 1
ZR_TENTRY	macro
	dc.l	zr_t\1
	dc.w	(zr_te\1-zr_t\1)/2-1
	dc.w	0
	endm
	ZR_TENTRY	0
	ZR_TENTRY	1
	ZR_TENTRY	2
	ZR_TENTRY	3
	ZR_TENTRY	4
	ZR_TENTRY	5
	ZR_TENTRY	6
	ZR_TENTRY	7
	ZR_TENTRY	8
	ZR_TENTRY	9
	ZR_TENTRY	10
	ZR_TENTRY	11
	ZR_TENTRY	12
	ZR_TENTRY	13
	ZR_TENTRY	14
	ZR_TENTRY	15

	IFD	COMBAT_ZOOM_CHECK
; zck_old_run -- after zr_row: its row into zck_new, the row as before, and
; zst_punkt draws it again (zst_zeilenende compares).
zck_old_run:
	move.l	zck_row,a2
	lea	zck_new,a3
	lea	zck_before,a1
	move.w	#SCRROW/4-1,d0
zcko_copy:
	move.l	(a2),(a3)+
	move.l	(a1)+,(a2)+
	dbf	d0,zcko_copy
	move.l	zm_ziel,a1
	move.w	zm_bit,d2
	lea	zm_spalten,a3
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
	st	zck_old
	bra	zst_punkt

	ENDC

; Zoom_rows_prepare -- once per call, after the column table zm_spalten: decides
; zr_on, builds zr_cols and the source range.  a5 = bytes per source plane.
; Keeps all registers.
Zoom_rows_prepare:
	movem.l	d0-d7/a0-a3,-(sp)
	sf	zr_on
	sf	zr_cached
	tst.b	zm_silh
	bne	zrp_out			; the silhouette stays zst's
	tst.b	zr_ready
	bne.b	zrp_table_ok
	bsr	zr_build_table
zrp_table_ok:
	; the range of source points the columns take
	lea	zm_spalten,a0
	move.w	#$7FFF,d6		; lowest point
	moveq	#-1,d7			; highest point
zrp_range:
	move.w	(a0)+,d0
	bmi.b	zrp_range_end
	move.w	(a0)+,d1
	lsl.w	#3,d0
	addq.w	#7,d0
	sub.w	d1,d0			; point = byte*8 + 7 - bit
	cmp.w	d6,d0
	bge.b	zrp_r1
	move.w	d0,d6
zrp_r1:	cmp.w	d7,d0
	ble.b	zrp_range
	move.w	d0,d7
	bra.b	zrp_range
zrp_range_end:
	tst.w	d7
	bmi	zrp_out			; no column
	lsr.w	#3,d6			; first byte
	lsr.w	#3,d7
	sub.w	d6,d7			; bytes - 1
	cmp.w	#ZR_MAXBYTES-1,d7
	bhi	zrp_out			; wider than zr_buf
	move.w	d7,d0
	addq.w	#1,d0
	lsl.w	#3,d0			; points converted per row
	move.w	zm_breite,d1
	lsl.w	#2,d1
	cmp.w	d1,d0
	bhi	zrp_out			; strongly shrunk: zst_punkt is cheaper
	move.w	d6,zr_first
	move.w	d7,zr_count
	move.w	a5,zr_stride
	; the whole shape in full width into the cache (ST_LIB.S)
	move.l	zm_quelle,d0
	btst	#0,d0
	bne.b	zrp_own			; odd: the cache wants it even
	move.w	zm_qhoehe,d4
	beq.b	zrp_own
	move.w	d4,d0
	mulu.w	zm_zeilenlaenge,d0	; source bytes
	cmp.l	#$7FFE,d0
	bhi.b	zrp_own
	move.w	a5,d1
	lsl.w	#4,d1
	addq.w	#2,d1			; a row: a word a point, ZR_END
	move.w	d1,zr_rowbytes
	mulu.w	d4,d1			; result bytes
	cmp.l	#$7FFE,d1
	bhi.b	zrp_own
	clr.w	zr_first		; the converter takes the full width
	move.w	a5,d2
	subq.w	#1,d2
	move.w	d2,zr_count
	swap	d2
	move.w	d4,d2			; key: bytes a plane - 1, rows
	move.l	zm_quelle,a0
	move.w	#CC_TAG_ZOOM,d3
	lea	Zoom_rows_fill,a1
	jsr	St_cache_take
	tst.l	d0
	bne.b	zrp_refused
	move.l	a3,zr_res
	st	zr_cached
	moveq	#0,d6			; first point converted: 0
	move.w	a5,d7
	subq.w	#1,d7			; bytes a plane - 1
	bra.b	zrp_own
zrp_refused:				; not cached: the range as above
	move.w	d6,zr_first		; (d6/d7 untouched)
	move.w	d7,zr_count
zrp_own:
	; per target column the offset of its point in the converted row
	lsl.w	#3,d6			; first point converted
	lea	zm_spalten,a0
	lea	zr_cols,a1
zrp_cols:
	move.w	(a0)+,d0
	bmi.b	zrp_cols_end
	move.w	(a0)+,d1
	lsl.w	#3,d0
	addq.w	#7,d0
	sub.w	d1,d0
	sub.w	d6,d0
	add.w	d0,d0			; a word a point
	move.w	d0,(a1)+
	bra.b	zrp_cols
zrp_cols_end:
	addq.w	#1,d7
	lsl.w	#4,d7			; behind the last point: ZR_END
	move.w	d7,(a1)
	moveq	#-1,d0
	move.l	d0,zr_src
	move.l	d0,zr_set
	st	zr_on
zrp_out:
	movem.l	(sp)+,d0-d7/a0-a3
	rts

; zr_build_table -- once: zr_table[b] = 8 words, the leftmost point first,
; 32 where its bit in b is set.  Takes d0-d2/a0.
zr_build_table:
	lea	zr_table,a0
	moveq	#0,d0
zrb_byte:
	moveq	#7,d1
zrb_bit:
	moveq	#0,d2
	btst	d1,d0
	beq.b	zrb_clear
	moveq	#32,d2
zrb_clear:
	move.w	d2,(a0)+
	dbf	d1,zrb_bit
	addq.w	#1,d0
	cmp.w	#256,d0
	bne.b	zrb_byte
	st	zr_ready
	rts

; Zoom_rows_slots -- zr_slots for the set a6: colour 0 transparent, colour n
; the template of register ST_TAB[n], the row end at ZR_END.  Keeps all
; registers.
Zoom_rows_slots:
	move.l	a6,zr_set
	move.w	ST_GEN(a6),zr_gen
	movem.l	d0-d2/a0-a3,-(sp)
	lea	zr_slots,a2
	lea	zr_tc(pc),a0
	moveq	#(zr_tec-zr_tc)/2-1,d1
	bsr.b	zrs_copy
	lea	zr_tmpls(pc),a3
	moveq	#1,d2
zrs_colour:
	moveq	#15,d0
	and.b	ST_TAB(a6,d2.w),d0	; the four planes, as zst_punkt takes them
	lsl.w	#3,d0
	move.l	0(a3,d0.w),a0
	move.w	4(a3,d0.w),d1
	bsr.b	zrs_copy
	addq.w	#1,d2
	cmp.w	#32,d2
	bne.b	zrs_colour
	lea	zr_tend(pc),a0		; a2 is at ZR_END now
	moveq	#(zr_tend_e-zr_tend)/2-1,d1
	bsr.b	zrs_copy
	movem.l	(sp)+,d0-d2/a0-a3
	rts

; zrs_copy -- the template a0, d1+1 words, into the slot a2; a2 to the
; next slot.  Takes d1/a0/a1.
zrs_copy:
	move.l	a2,a1
zrsc_word:
	move.w	(a0)+,(a1)+
	dbf	d1,zrsc_word
	lea	ZR_SLOT(a2),a2
	rts

; Zoom_rows_convert -- the source row a0 into zr_buf, from source byte zr_first
; on, zr_count+1 bytes per plane; ZR_END behind.  Keeps all registers.
Zoom_rows_convert:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,zr_src
	lea	zr_buf,a1
	bsr	zr_convert
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; zr_convert -- the source row a0 into a1 (as above).  Takes d0-d3/d7,
; a0-a6; keeps d4-d6.
zr_convert:
ZR_PLANE	macro			; one plane more: double, add its points
	moveq	#0,d0
	move.b	(\1)+,d0
	lsl.w	#4,d0
	add.l	d1,d1
	add.l	d2,d2
	add.l	d3,d3
	add.l	d4,d4
	add.l	0(a6,d0.w),d1
	add.l	4(a6,d0.w),d2
	add.l	8(a6,d0.w),d3
	add.l	12(a6,d0.w),d4
	endm
	move.l	d4,-(sp)
	adda.w	zr_first,a0
	move.w	zr_stride,d7
	lea	0(a0,d7.w),a2
	lea	0(a2,d7.w),a3
	lea	0(a3,d7.w),a4
	lea	0(a4,d7.w),a5
	lea	zr_table,a6
	move.w	zr_count,d7
zrv_byte:
	moveq	#0,d0			; plane 4, weight 16
	move.b	(a5)+,d0
	lsl.w	#4,d0
	move.l	0(a6,d0.w),d1
	move.l	4(a6,d0.w),d2
	move.l	8(a6,d0.w),d3
	move.l	12(a6,d0.w),d4
	ZR_PLANE	a4
	ZR_PLANE	a3
	ZR_PLANE	a2
	ZR_PLANE	a0
	movem.l	d1-d4,(a1)
	lea	16(a1),a1
	dbf	d7,zrv_byte
	move.w	#ZR_END,(a1)
	move.l	(sp)+,d4
	rts

; Zoom_rows_fill -- St_cache_take's converter: all zm_qhoehe rows of the
; shape at zm_quelle into a3, zr_rowbytes a row, in the range zr_first,
; zr_count (Zoom_rows_prepare sets the full width).  Keeps all registers.
Zoom_rows_fill:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	zm_quelle,d5
	move.l	a3,d4
	move.w	zm_qhoehe,d6
	subq.w	#1,d6
zrf_row:
	move.l	d5,a0
	move.l	d4,a1
	bsr	zr_convert
	moveq	#0,d0
	move.w	zm_zeilenlaenge,d0
	add.l	d0,d5
	move.w	zr_rowbytes,d0
	add.l	d0,d4
	dbf	d6,zrf_row
	movem.l	(sp)+,d0-d7/a0-a6
	rts

	IFD	COMBAT_ZOOM_CHECK
; Zoom_check_save -- the screen row of this target row into zck_before.  Keeps all.
Zoom_check_save:
	movem.l	d0/a0-a1,-(sp)
	move.l	Work_screen,a0
	move.w	zm_zeilennr,d0
	mulu.w	#SCRROW,d0
	add.l	d0,a0
	move.l	a0,zck_row
	lea	zck_before,a1
	move.w	#SCRROW/4-1,d0
zcks_copy:
	move.l	(a0)+,(a1)+
	dbf	d0,zcks_copy
	movem.l	(sp)+,d0/a0-a1
	rts

; Zoom_check_compare -- zst_punkt's row against zck_new.  Keeps all registers.
Zoom_check_compare:
	movem.l	d0/a2-a3,-(sp)
	sf	zck_old
	addq.l	#1,zck_rows
	move.l	zck_row,a2
	lea	zck_new,a3
	move.w	#SCRROW/4-1,d0
zckc_loop:
	cmpm.l	(a2)+,(a3)+
	dbne	d0,zckc_loop
	beq.b	zckc_same
	addq.l	#1,zck_diff
zckc_same:
	movem.l	(sp)+,d0/a2-a3
	rts
	ENDC

	IFD	ZK_ON
; ***************************************************************************
; ST: zoomed shapes kept whole (Falcon Tempo, 2026-11-17, ST's wish (2) of
; the same day, E31 time).  In combat's idle animation Thalion redraws the
; whole monster row every animation step, each monster zoomed again point by
; point (Hatari, 449, eight imps: the zoom 35 % of the time).  Most of those
; calls draw a picture they drew before.
;
; **What is kept:** the groups the point loop writes, as it writes them: per
; group of 16 screen points its mask and its four plane words (zr_write and
; zst_schreiben hand them to zk_cap while a call is captured).  Drawn again
; (zk_replay) each group goes to the screen with the same rule as there: a
; mask of 0 writes nothing, $FFFF writes the planes, any other mask merges
; them.  So a picture from the cache is the point loop's picture by
; construction; COMBAT_SHAPES_CHECK compares the two all the same.
;
; **The key** (ZK_KEY, kept in front of the picture): everything the groups
; depend on besides the source's bytes, as it is at the time of the call:
; the bit of the rightmost target column (where the groups fall), rows,
; columns, the source row length, the groups a row; the source point of
; each target column (zm_spalten); the source row of each target row (from
; zm_ytab, as zm_naechste steps); per target row its set and the set's
; ST_GEN (ST_TAB decides the registers).  Position, Work_screen and what is
; on the screen are not part of the picture: the replay starts at zm_ziel.
; The source itself is compared by St_cache_take in full on every call
; (finding 271), under its own tag ZK_TAG.  A shape at another bit phase
; (x & 15) is another entry: drawing stays a copy without shifting.
;
; **When:** only from a shape's second appearance on (zk_seen, a ring of the
; last ZK_SEEN signatures): a monster stepping forward has a new size every
; frame and must not push the idle animations out of the cache.  The second
; time the call is drawn as always and captured; St_cache_take stores it
; afterwards (Zoom_shape_store), never during the draw, which calls the
; cache itself for its rows.  From the third time it is replayed.  Not the
; silhouette, not a picture bigger than ZK_MAX bytes.
;
; Switches: COMBAT_SHAPES_OFF builds without this.  COMBAT_SHAPES_CHECK: on
; every hit the cache's picture is drawn, set aside, the screen put back,
; and the call drawn as always; at its end the screen rows are compared
; (zkc_hits, zkc_diff, read in the debugger).
; Counters in every build: zk_firsts, zk_stores, zk_hits.
; ***************************************************************************

ZK_TAG		= CC_TAG_ZOOM+1		; St_cache_take's tag of the shapes (>= $100)
ZK_MAX		= 16000			; bytes of a cached picture with its key at most
ZK_SEEN		= 64			; signatures remembered
ZK_HEAD		= 10			; key: bit, rows, columns, row length, groups a row

	SECTION	Fast_BSS,bss
zk_buf:		ds.b	ZK_MAX		; valid word, key, groups: built for the cache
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
zk_wpr:		ds.w	1		; groups a row (zr_write calls)
zk_seen_next:	ds.w	1		; the ring's next place (byte offset)
zk_capturing:	ds.b	1		; <> 0: zk_cap keeps the groups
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

; Zoom_shape_try -- from zm_los, after St_zeilen_pruefen and the tables.
;   OUT: Z set: the call is drawn (from the cache).  Z clear: draw it as
;   always (and zk_capturing may be set).  All registers stay.
Zoom_shape_try:
	movem.l	d0-d7/a0-a6,-(sp)
	sf	zk_capturing
	tst.b	zm_silh
	bne	zkt_no
	move.l	zm_quelle,d0
	btst	#0,d0
	bne	zkt_no			; the cache wants it even
	; ---- groups a row: as zr_write is called (an empty one at the end
	; when the leftmost column is the first of its group) ----
	move.w	zm_x,d0
	move.w	d0,d1
	add.w	zm_breite,d1
	subq.w	#1,d1
	lsr.w	#4,d1
	move.w	d0,d2
	lsr.w	#4,d2
	sub.w	d2,d1
	addq.w	#1,d1
	and.w	#15,d0
	bne.b	zkt_w1
	addq.w	#1,d1
zkt_w1:	move.w	d1,zk_wpr
	; ---- sizes: key ZK_HEAD + 2 a column + 8 a row, groups 10 bytes ----
	moveq	#0,d3
	move.w	zm_hoehe,d3
	mulu.w	d3,d1
	mulu.w	#10,d1			; picture bytes
	move.l	d3,d0
	lsl.l	#3,d0
	moveq	#0,d2
	move.w	zm_breite,d2
	add.l	d2,d0
	add.l	d2,d0
	add.l	#ZK_HEAD,d0		; key bytes
	move.w	d0,zk_klen
	add.l	d0,d1
	addq.l	#2,d1			; the valid word
	cmp.l	#ZK_MAX,d1
	bhi	zkt_no
	move.w	d1,zk_size
	moveq	#0,d0
	move.w	zm_qhoehe,d0
	mulu.w	zm_zeilenlaenge,d0
	cmp.l	#$7FFE,d0
	bhi	zkt_no
	move.w	d0,zk_srcbytes
	; ---- St_cache_take's key: size, phase, place in the column ----
	move.w	zm_hoehe,d2
	swap	d2
	move.w	zm_breite,d2
	move.l	d2,d0
	move.w	zm_x,d0
	and.w	#15,d0
	ror.l	#4,d0			; the phase in the top bits
	clr.w	d0
	eor.l	d0,d2
	move.w	zm_y,d0
	and.w	#$FF,d0
	lsl.w	#8,d0
	eor.w	d0,d2
	move.l	d2,zk_d2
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
	; ---- the key of this call into zk_buf+2 ----
	lea	zk_buf+2,a2
	move.w	zm_bit,(a2)+
	move.w	zm_hoehe,(a2)+
	move.w	zm_breite,(a2)+
	move.w	zm_zeilenlaenge,(a2)+
	move.w	zk_wpr,(a2)+
	lea	zm_spalten,a3		; each target column's source point
zkt_col:
	move.w	(a3)+,d0
	bmi.b	zkt_col_end
	move.w	(a3)+,d1
	lsl.w	#3,d0
	addq.w	#7,d0
	sub.w	d1,d0
	move.w	d0,(a2)+
	bra.b	zkt_col
zkt_col_end:
	move.l	a0,d0			; each target row's source row
	sub.l	zm_quelle,d0
	lea	zm_ytab,a3
	move.w	zm_hoehe,d3
	subq.w	#1,d3
zkt_row:
	move.w	d0,(a2)+
	move.w	(a3)+,d1
	muls.w	zm_zeilenlaenge,d1
	add.l	d1,d0
	dbf	d3,zkt_row
	move.w	zm_y,d0			; each target row's set
	move.w	zm_hoehe,d3
	subq.w	#1,d3
zkt_set:
	jsr	St_zeilensatz_schnell
	move.l	a0,(a2)+
	move.w	ST_GEN(a0),(a2)+
	addq.w	#1,d0
	dbf	d3,zkt_set
	move.l	a2,d0			; the key's length as reckoned?
	sub.l	#zk_buf+2,d0
	cmp.w	zk_klen,d0
	bne	zkt_no			; (never: the column table is zm_breite long)
	; ---- in the cache? ----
	move.l	zm_quelle,a0
	move.w	zk_srcbytes,d0
	move.w	zk_size,d1
	move.l	zk_d2,d2
	move.w	#ZK_TAG,d3
	lea	zk_invalid(pc),a1
	jsr	St_cache_take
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
	; ---- a hit: a3 is the picture ----
	addq.l	#1,zk_hits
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
	lea	zk_buf+2,a2
	adda.w	zk_klen,a2
	move.l	a2,zk_capp
	lea	zk_buf,a2
	adda.w	zk_size,a2
	move.l	a2,zk_capend
	st	zk_capturing
zkt_no:
	movem.l	(sp)+,d0-d7/a0-a6
	clr.w	-(sp)			; Z clear: draw as always
	rtr

; zk_invalid -- St_cache_take's converter: a room not yet filled.
zk_invalid:
	clr.w	(a3)
	rts

; zk_cap -- keep one group: d0 its mask, d3..d6 its planes.  All registers
; stay but the flags.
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
	move.l	a0,zk_capp
	move.l	(sp)+,a0
	rts
zkc_over:				; more groups than reckoned: never stored
	move.l	zk_capend,a0
	addq.l	#2,a0
	move.l	a0,zk_capp
	move.l	(sp)+,a0
	rts

; Zoom_shape_end -- Zoom_aus: a captured call into the cache; the check.
;   Takes all registers (Thalion's entry restores them).
Zoom_shape_end:
	tst.b	zk_capturing		; the groups of this call were kept
	beq.b	zke_1
	bsr	Zoom_shape_store
zke_1:
	IFD	COMBAT_SHAPES_CHECK
	tst.b	zkc_pending		; the cache's picture against this one
	beq.b	zke_2
	bsr	Zoom_shape_compare
zke_2:
	ENDC
	rts

; Zoom_shape_store -- at Zoom_aus, after a captured call: into the cache.
;   Takes all registers (Thalion's entry restores them).
Zoom_shape_store:
	sf	zk_capturing
	move.l	zk_capp,d0
	cmp.l	zk_capend,d0
	bne.b	zks_out			; not the groups the key promised
	move.w	#1,zk_buf
	move.l	zm_quelle,a0
	move.w	zk_srcbytes,d0
	move.w	zk_size,d1
	move.l	zk_d2,d2
	move.w	#ZK_TAG,d3
	lea	zk_invalid(pc),a1
	jsr	St_cache_take
	bne.b	zks_out
	lea	zk_buf,a2		; found or made: the picture into its room
	move.w	zk_size,d0
	lsr.w	#1,d0
	subq.w	#1,d0
zks_copy:
	move.w	(a2)+,(a3)+
	dbf	d0,zks_copy
	addq.l	#1,zk_stores
zks_out:
	rts

; zk_replay -- the picture behind the key at a3 onto the screen from
;   zm_ziel, group by group as zr_write wrote it.  Takes d0/d1/d5/d6/a1-a3.
zk_replay:
	move.l	a3,a2
	move.l	zm_ziel,a1
	move.w	zm_hoehe,d6
	subq.w	#1,d6
zkr_row:
	move.l	a1,a3
	move.w	zk_wpr,d5
	subq.w	#1,d5
zkr_group:
	move.w	(a2)+,d0
	beq.b	zkr_empty
	cmp.w	#-1,d0
	beq.b	zkr_opaque
	move.w	d0,d1
	not.w	d1			; d1 = what stays
	move.w	(a3),d0
	and.w	d1,d0
	or.w	(a2)+,d0
	move.w	d0,(a3)
	move.w	2(a3),d0
	and.w	d1,d0
	or.w	(a2)+,d0
	move.w	d0,2(a3)
	move.w	4(a3),d0
	and.w	d1,d0
	or.w	(a2)+,d0
	move.w	d0,4(a3)
	move.w	6(a3),d0
	and.w	d1,d0
	or.w	(a2)+,d0
	move.w	d0,6(a3)
	lea	-TROW(a3),a3
	dbf	d5,zkr_group
	bra.b	zkr_next
zkr_opaque:
	move.l	(a2)+,(a3)
	move.l	(a2)+,4(a3)
	lea	-TROW(a3),a3
	dbf	d5,zkr_group
	bra.b	zkr_next
zkr_empty:
	addq.l	#8,a2
	lea	-TROW(a3),a3
	dbf	d5,zkr_group
zkr_next:
	lea	SCRROW(a1),a1
	dbf	d6,zkr_row
	rts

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

	ENDC	; COMBAT_ZOOM_OLD
	ENDC	; ZIEL_ST
