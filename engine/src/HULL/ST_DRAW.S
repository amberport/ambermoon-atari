; HULL/ST_DRAW.S -- drawing: Zeilenfarbe, Box_fuellen, the block rows, Show_MOVEP_screen's output (St_movep_schirm), Pub_zeilen.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

; ***************************************************************************
; Zeilenfarbe -- Zeilenfarbe des ST (LIBRARY.S springt hierher).
;   IN : d0.w = Bildzeile, d1.w = Farbe
;   OUT: d1.w = Register.  Alle uebrigen Register bleiben.
; 0 bleibt 0.  Farben ab 32 setzt nur unsere Bibliothek; beim ST gilt davon
; das Register in den unteren vier Bits.
; ***************************************************************************
Zeilenfarbe:
	tst.w	d1
	beq.b	szf_out
	cmp.w	#1<<Data_depth,d1
	bcs.b	szf_tab
	and.w	#15,d1
	IFD	ZIEL_MONO
	move.l	a0,-(sp)		; mono: a raw value's pattern too
	bsr	St_zeilensatz
	lea	ST_MUSTER(a0),a0
	move.b	0(a0,d1.w),d1
	move.l	(sp)+,a0
	ENDC
	rts
szf_tab:
	move.l	a0,-(sp)
	bsr	St_zeilensatz
	move.b	ST_TAB(a0,d1.w),d1	; d1 < 32: das obere Byte ist schon 0
	IFD	ZIEL_MONO
	lea	ST_MUSTER(a0),a0	; mono: the value's pattern
	move.b	0(a0,d1.w),d1
	ENDC
	move.l	(sp)+,a0
szf_out:
	rts

; ***************************************************************************
; Box_fuellen -- der Rumpf von Draw_box beim ST (LIBRARY.S springt nach
; dem Beschneiden hierher).
;   IN : a0 = erster Block der ersten Zeile, d0.w = Versatz im Block,
;        d2.w = Breite in Punkten, d3.w = Zeilen - 1, a2.w = erste
;        Bildzeile, a3.w = Farbe, wie Thalion sie meint
;   Alle Register bleiben.
;
; **Tempo (P5):** Draw_box setzte jeden Block Ebene fuer Ebene mit btst,
; 7,5 % der Zeit auf der Karte.  Hier werden die Masken des linken und des
; rechten Randblocks einmal je Aufruf gebildet, die vier Ebenenworte der
; Farbe nur, wenn sich das Register aendert, und die vollen Bloecke mit
; zwei Langworten geschrieben.  Die Farbe je Zeile wie Zeilenfarbe
; (0 bleibt 0, ab 32 fertig).
;
; Tempo (2D plan, 2026-10-21): the row set is read straight from st_zsatz
; and the register only worked out again when the set differs from the row
; above; before, every row called St_zeilensatz_schnell.
;
; With a blitter (St_blitter) and all rows on the screen the rows go to
; St_blit_box instead (2026-11-27, T165): one run per row set, four blits.
; Without one (plain ST, PLAIN_ST, NO_BLITFILL) and all rows on the screen
; they go to St_cpu_box (2026-12-13): the full blocks by movem, about a
; third faster than the loop below; NO_MOVEMFILL is the way back.  The loop
; below stays for boxes with rows off the screen.
; ***************************************************************************
Box_fuellen:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	St_zeilen_pruefen
	cmp.w	#1,st_nr_zustand
	bne.b	sbf_kein_nr
	bsr	St_nr_box		; mitschreiben (Erkenntnis 241)
sbf_kein_nr:
	move.l	a0,a1			; a1 = Zeile
	; ---- Masken: d6 links (1 = setzen), d2 rechts, d7 volle Bloecke ----
	move.w	d0,d1
	add.w	d2,d1			; Ende im ersten Block gezaehlt
	move.w	#$FFFF,d6
	lsr.w	d0,d6
	cmp.w	#16,d1
	bhi.b	sbf_mehr
	move.w	#$FFFF,d7		; ein Block: links und rechts zugleich
	lsr.w	d1,d7
	not.w	d7
	and.w	d7,d6
	moveq	#0,d7
	moveq	#0,d2
	bra.b	sbf_lang
sbf_mehr:
	sub.w	#16,d1
	move.w	d1,d7
	lsr.w	#4,d7			; volle Bloecke
	and.w	#15,d1
	moveq	#0,d2
	tst.w	d1
	beq.b	sbf_lang
	move.w	#$FFFF,d2
	lsr.w	d1,d2
	not.w	d2
sbf_lang:
	IFD	ZIEL_MONO
	move.w	d6,d0			; mono: two bits a point (MONO_DRAW.S)
	jsr	mono_maske
	move.l	d0,d6
	move.w	d2,d0
	jsr	mono_maske
	move.l	d0,d2
	ELSE
	move.w	d6,d0			; Masken in beide Worte
	swap	d6
	move.w	d0,d6
	move.w	d2,d0
	swap	d2
	move.w	d0,d2
	ENDC
	IFND	NO_BLITFILL
	; ---- the blitter (05c a6, T165): St_blit_box, when there is one
	; and all rows are on the screen; NO_BLITFILL is the way back ----
	tst.b	St_blitter
	beq.b	sbf_cpu
	move.w	a2,d0
	bmi.b	sbf_cpu
	add.w	d3,d0
	cmp.w	#ST_ZEILEN,d0
	bcc.b	sbf_cpu
	IFND	NO_SKYGATE
	jsr	st_himmel_frei		; C set: it would reach the sky steps
	bcs.b	sbf_cpu
	ENDC
	jsr	St_blit_box		; at the end of the file
	movem.l	(sp)+,d0-d7/a0-a6
	rts
sbf_cpu:
	ENDC
	IFND	NO_MOVEMFILL
	; ---- without the blitter: St_cpu_box, when all rows are on the
	; screen (at most 19 full blocks, always so after the clipping) ----
	move.w	a2,d0
	bmi.b	sbf_alt
	add.w	d3,d0
	cmp.w	#ST_ZEILEN,d0
	bcc.b	sbf_alt
	cmp.w	#19,d7
	bhi.b	sbf_alt
	bsr	St_cpu_box
	movem.l	(sp)+,d0-d7/a0-a6
	rts
sbf_alt:
	ENDC
	move.w	#-1,a4			; Register der letzten Zeile: keins
	sub.l	a6,a6			; Satz der letzten Zeile: keiner
	move.w	a2,d0			; a5 = st_zsatz der ersten Zeile, geklemmt
	bpl.b	sbf_z_nneg
	moveq	#0,d0
sbf_z_nneg:
	cmp.w	#ST_ZEILEN,d0
	bcs.b	sbf_z_drin
	move.w	#ST_ZEILEN-1,d0
sbf_z_drin:
	add.w	d0,d0
	add.w	d0,d0
	lea	st_zsatz,a5
	add.w	d0,a5
sbf_zeile:
	; ---- Register dieser Zeile: nur bei einem anderen Satz ----
	move.l	(a5),d0
	cmp.l	a6,d0
	beq	sbf_gleich
	move.l	d0,a6
	move.l	d0,a0
	move.w	a3,d1
	beq.b	sbf_reg
	cmp.w	#1<<Data_depth,d1
	bcs.b	sbf_tab
	and.w	#15,d1
	IFD	ZIEL_MONO
	bra.b	sbf_muster		; mono: a value too, its pattern
	ELSE
	bra.b	sbf_reg
	ENDC
sbf_tab:
	move.b	ST_TAB(a0,d1.w),d1	; d1 < 32: das obere Byte ist 0
	IFD	ZIEL_MONO
sbf_muster:
	lea	ST_MUSTER(a0),a0	; mono: the value's pattern (a0 is
	move.b	0(a0,d1.w),d1		; the row pointer from sbf_gleich on)
	ENDC
sbf_reg:
	cmp.w	a4,d1
	beq.b	sbf_gleich
	move.w	d1,a4
	IFD	ZIEL_MONO
	jsr	Mono_fuellung		; d4, d5: the upper and lower row
	bra.b	sbf_gleich
	ENDC
	moveq	#0,d4			; Ebene 0 oben, 1 unten
	btst	#0,d1
	beq.b	sbf_e0
	moveq	#-1,d4
sbf_e0:	btst	#1,d1
	bne.b	sbf_e1
	clr.w	d4
	bra.b	sbf_e1x
sbf_e1:	move.w	#-1,d4
sbf_e1x:
	moveq	#0,d5			; Ebene 2 oben, 3 unten
	btst	#2,d1
	beq.b	sbf_e2
	moveq	#-1,d5
sbf_e2:	btst	#3,d1
	bne.b	sbf_e3
	clr.w	d5
	bra.b	sbf_gleich
sbf_e3:	move.w	#-1,d5
sbf_gleich:
	; ---- links (mit Maske), Mitte (ganz), rechts (mit Maske) ----
	move.l	a1,a0
	IFD	ZIEL_MONO
	; ---- mono: a group's upper long at (a0), its lower at ST_HALB(a0) ----
	move.l	(a0),d0
	eor.l	d4,d0
	and.l	d6,d0
	eor.l	d0,(a0)
	move.l	ST_HALB(a0),d0
	eor.l	d5,d0
	and.l	d6,d0
	eor.l	d0,ST_HALB(a0)
	addq.l	#ST_SCHRITT,a0
	move.w	d7,d0
	bra.b	mbf_vt
mbf_vl:	move.l	d5,ST_HALB(a0)
	move.l	d4,(a0)+
mbf_vt:	dbf	d0,mbf_vl
	tst.l	d2
	beq.b	sbf_weiter
	move.l	(a0),d0
	eor.l	d4,d0
	and.l	d2,d0
	eor.l	d0,(a0)
	move.l	ST_HALB(a0),d0
	eor.l	d5,d0
	and.l	d2,d0
	eor.l	d0,ST_HALB(a0)
	bra.b	sbf_weiter
	ENDC
	move.l	(a0),d0
	eor.l	d4,d0
	and.l	d6,d0
	eor.l	d0,(a0)+
	move.l	(a0),d0
	eor.l	d5,d0
	and.l	d6,d0
	eor.l	d0,(a0)+
	move.w	d7,d0
	bra.b	sbf_vt
sbf_vl:	move.l	d4,(a0)+
	move.l	d5,(a0)+
sbf_vt:	dbf	d0,sbf_vl
	tst.l	d2
	beq.b	sbf_weiter
	move.l	(a0),d0
	eor.l	d4,d0
	and.l	d2,d0
	eor.l	d0,(a0)+
	move.l	(a0),d0
	eor.l	d5,d0
	and.l	d2,d0
	eor.l	d0,(a0)
sbf_weiter:
	lea	SCRROW(a1),a1
	addq.w	#1,a2
	move.w	a2,d0			; a5 weiter nur fuer die Zeilen 1..199
	subq.w	#1,d0
	cmp.w	#ST_ZEILEN-2,d0
	bhi.b	sbf_z_fest
	addq.l	#4,a5
sbf_z_fest:
	dbf	d3,sbf_zeile
	movem.l	(sp)+,d0-d7/a0-a6
	rts

	IFND	NO_MOVEMFILL
; St_cpu_box -- Box_fuellen's rows by the CPU, the full blocks
; by movem (six registers, three blocks, about 5 cycles a word, at most
; 60 cycles without an interrupt).  Same entry as St_blit_box:
;   IN : a1 = first row's block, d6.l = left mask, d2.l = right mask
;        (0 = none), d7.w = full blocks between (0..19), d3.w = rows - 1,
;        a2.w = first row (all rows on the screen), a3.w = colour
; All registers are preserved.  Rows of one set are one run, as in
; St_blit_box.  The middle [8, E) of a row, E = 8 + 8 * full blocks, is
; written in chunks of three blocks from the left; the last chunk ends at
; E and may overlap the one before (same words again); fewer than three
; full blocks take one movem of their own (csb_m1, csb_m2) or none.
CB_SATZ		equ	0		; long: st_zsatz of the next row
CB_REST		equ	4		; word: rows not taken - 1
CB_FARBE	equ	6		; word: the colour as Thalion means it
St_cpu_box:
	movem.l	d0-d7/a0-a6,-(sp)
	subq.l	#8,sp
	move.w	a2,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	st_zsatz,a5
	add.w	d0,a5
	move.l	a5,CB_SATZ(sp)
	move.w	d3,CB_REST(sp)
	move.w	a3,CB_FARBE(sp)
	move.w	d7,d1
	addq.w	#1,d1
	IFD	ZIEL_MONO
	lsl.w	#2,d1			; d1 = E (layout M: 4 bytes a group)
	ELSE
	lsl.w	#3,d1			; d1 = E
	ENDC
	cmp.w	#3,d7
	bcc.b	csb_gross
	lea	csb_rand(pc),a6		; no full block
	tst.w	d7
	beq.b	csb_lauf
	lea	csb_m1(pc),a6
	subq.w	#1,d7
	beq.b	csb_lauf
	lea	csb_m2(pc),a6
	bra.b	csb_lauf
csb_gross:
	moveq	#0,d0
	move.w	d7,d0
	addq.w	#2,d0
	divu.w	#3,d0			; chunks
	subq.w	#1,d0
	IFD	ZIEL_MONO
	mulu.w	#12,d0			; chunks before the last, 12 bytes each
	ELSE
	mulu.w	#6,d0			; chunks before the last, 6 bytes each
	ENDC
	lea	csb_letzt(pc),a6
	sub.w	d0,a6			; a6 = entry into the chunks
csb_lauf:
	move.l	CB_SATZ(sp),a5
	move.w	CB_REST(sp),d3
	move.l	(a5)+,a0		; the run's set, its first row taken
	move.w	d3,d7
	subq.w	#1,d3
	bmi.b	csb_ziehen
csb_mehr:
	cmpa.l	(a5)+,a0
	dbne	d3,csb_mehr
	beq.b	csb_ziehen		; all rows taken
	subq.l	#4,a5			; that row starts the next run
csb_ziehen:
	move.l	a5,CB_SATZ(sp)
	move.w	d3,CB_REST(sp)
	sub.w	d3,d7			; the run's rows
	move.w	CB_FARBE(sp),d0		; the register, as in Box_fuellen
	beq.b	csb_reg
	cmp.w	#1<<Data_depth,d0
	bcs.b	csb_tab
	and.w	#15,d0
	IFD	ZIEL_MONO
	bra.b	csb_muster
	ELSE
	bra.b	csb_reg
	ENDC
csb_tab:
	move.b	ST_TAB(a0,d0.w),d0	; d0 < 32: the upper byte is 0
	IFD	ZIEL_MONO
csb_muster:
	lea	ST_MUSTER(a0),a0	; the value's pattern
	move.b	0(a0,d0.w),d0
csb_reg:
	moveq	#0,d4			; the upper mono row
	btst	#0,d0
	beq.b	csb_m0
	move.l	#$AAAAAAAA,d4
csb_m0:	btst	#1,d0
	beq.b	csb_m1x
	or.l	#$55555555,d4
csb_m1x:
	moveq	#0,d5			; the lower mono row
	btst	#2,d0
	beq.b	csb_m2x
	move.l	#$AAAAAAAA,d5
csb_m2x:
	btst	#3,d0
	beq.b	csb_m3x
	or.l	#$55555555,d5
csb_m3x:
	move.l	d4,a2			; upper d4 a2 a3, lower d5 a4 a5
	move.l	d4,a3
	move.l	d5,a4
	move.l	d5,a5
	ELSE
csb_reg:
	moveq	#0,d4			; plane 0 high, 1 low
	btst	#0,d0
	beq.b	csb_e0
	moveq	#-1,d4
csb_e0:	btst	#1,d0
	bne.b	csb_e1
	clr.w	d4
	bra.b	csb_e1x
csb_e1:	move.w	#-1,d4
csb_e1x:
	moveq	#0,d5			; plane 2 high, 3 low
	btst	#2,d0
	beq.b	csb_e2
	moveq	#-1,d5
csb_e2:	btst	#3,d0
	bne.b	csb_e3
	clr.w	d5
	bra.b	csb_e3x
csb_e3:	move.w	#-1,d5
csb_e3x:
	move.l	d4,a2			; the pattern d4 d5 a2 a3 a4 a5
	move.l	d5,a3
	move.l	d4,a4
	move.l	d5,a5
	ENDC
	move.w	d7,d3
	subq.w	#1,d3			; the run's rows - 1
csb_zeile:
	move.l	(a1),d0			; left, with the mask
	eor.l	d4,d0
	and.l	d6,d0
	eor.l	d0,(a1)
	move.l	ST_HALB(a1),d0
	eor.l	d5,d0
	and.l	d6,d0
	eor.l	d0,ST_HALB(a1)
	lea	0(a1,d1.w),a0		; a0 = E
	jmp	(a6)
	IFD	ZIEL_MONO
	; ---- layout M: three groups a chunk, the upper row, then the lower ----
csb_tab0:
CK	SET	5
	REPT	6
	movem.l	d4/a2-a3,4+12*CK(a1)
	movem.l	d5/a4-a5,4+12*CK+ST_HALB(a1)
CK	SET	CK-1
	ENDR
csb_letzt:
	movem.l	d4/a2-a3,-12(a0)
	movem.l	d5/a4-a5,-12+ST_HALB(a0)
	IFNE	csb_letzt-csb_tab0-6*12
	FAIL	St_cpu_box: a mono chunk is not 12 bytes
	ENDC
	ELSE
csb_tab0:
	movem.l	d4-d5/a2-a5,8+24*5(a1)
	movem.l	d4-d5/a2-a5,8+24*4(a1)
	movem.l	d4-d5/a2-a5,8+24*3(a1)
	movem.l	d4-d5/a2-a5,8+24*2(a1)
	movem.l	d4-d5/a2-a5,8+24*1(a1)
	movem.l	d4-d5/a2-a5,8(a1)
csb_letzt:
	movem.l	d4-d5/a2-a5,-24(a0)
	IFNE	csb_letzt-csb_tab0-6*6
	FAIL	St_cpu_box: a chunk is not 6 bytes
	ENDC
	ENDC
csb_rand:
	tst.l	d2
	beq.b	csb_weiter
	move.l	(a0),d0			; right, with the mask
	eor.l	d4,d0
	and.l	d2,d0
	IFD	ZIEL_MONO
	eor.l	d0,(a0)
	move.l	ST_HALB(a0),d0
	eor.l	d5,d0
	and.l	d2,d0
	eor.l	d0,ST_HALB(a0)
	ELSE
	eor.l	d0,(a0)+
	move.l	(a0),d0
	eor.l	d5,d0
	and.l	d2,d0
	eor.l	d0,(a0)
	ENDC
csb_weiter:
	lea	SCRROW(a1),a1
	dbf	d3,csb_zeile
	tst.w	CB_REST(sp)
	bpl	csb_lauf
	addq.l	#8,sp
	movem.l	(sp)+,d0-d7/a0-a6
	rts
	IFD	ZIEL_MONO
csb_m1:	move.l	d4,-4(a0)		; one full block
	move.l	d5,-4+ST_HALB(a0)
	bra.b	csb_rand
csb_m2:	movem.l	d4/a2,-8(a0)		; two full blocks
	movem.l	d5/a4,-8+ST_HALB(a0)
	bra.b	csb_rand
	ELSE
csb_m1:	movem.l	d4-d5,-8(a0)		; one full block
	bra.b	csb_rand
csb_m2:	movem.l	d4-d5/a2-a3,-16(a0)	; two full blocks
	bra.b	csb_rand
	ENDC
	ENDC				; NO_MOVEMFILL

; ***************************************************************************
; Platz_rueck -- Register -> Farbe Thalions (fuer Get_pixel).  The
; Falcon's of the same name is in RASTER.S (EFFECTS_SUP.S calls it).
;   IN : d1.w = Bildzeile, d4.w = Register
;   OUT: d4.w = Farbe.  Alle uebrigen Register bleiben.
; ***************************************************************************
Platz_rueck:
	movem.l	d0/a0,-(sp)
	move.w	d1,d0
	bsr	St_zeilensatz
	and.w	#15,d4
	move.b	ST_REP(a0,d4.w),d4
	movem.l	(sp)+,d0/a0
	rts

; ***************************************************************************
; St_block -- sechzehn Punkte aus Thalions Ebenen in vier Schirmworte.
;   IN : d0..d4 = Ebene 0..4 (Farbe n je Punkt), a2 = ST_TAB2 eines Satzes,
;        a1 = Ziel
;   OUT: vier Worte nach (a1)+.  Alle uebrigen Register bleiben.
;
; **Tempo (P2): eine Merkliste zur Laufzeit.**  Kacheln, Fenster und
; Leiste zeichnen immer wieder dieselben Blockzeilen.  Ein Platz in st_merk
; haelt fuenf Quellworte, die Tabelle (a2), ihren Bau (ST_GEN) und die vier
; Worte des Ergebnisses; gefunden wird er ueber einen Streuwert.  Ein
; Treffer kostet rund 350 Takte statt rund 1500.  Baut St_bauen einen Satz
; neu, bekommt er eine neue Nummer, und die alten Plaetze treffen nicht mehr.  Nur
; unsere Hardwareschicht, Thalions Daten bleiben, wie sie sind (Nutzer,
; 2026-10-01).
;
; Je Punkt: n aus den fuenf Ebenen, dann das Langwort Tab2[n], das je Byte
; ein Bit einer Zielebene traegt.  Nach acht Punkten stehen in den vier
; Bytes die linken acht Punkte der vier Ebenen.
; ***************************************************************************
St_block:
	movem.l	d5-d6/a3,-(sp)
	; ---- Streuwert der fuenf Ebenenworte ----
	move.w	d0,d5
	add.w	d1,d5
	rol.w	#5,d5
	add.w	d2,d5
	rol.w	#5,d5
	add.w	d3,d5
	rol.w	#5,d5
	add.w	d4,d5
	moveq	#0,d6
	move.w	d5,d6
	and.w	#ST_MERK_N-1,d6
	lsl.l	#5,d6			; 32 Byte je Platz
	lea	st_merk,a3
	add.l	d6,a3
	move.l	a3,d6			; Platz merken
	cmp.w	(a3)+,d0
	bne.b	stb_neu
	cmp.w	(a3)+,d1
	bne.b	stb_neu
	cmp.w	(a3)+,d2
	bne.b	stb_neu
	cmp.w	(a3)+,d3
	bne.b	stb_neu
	cmp.w	(a3)+,d4
	bne.b	stb_neu
	cmpa.l	(a3)+,a2
	bne.b	stb_neu
	move.w	ST_GEN-ST_TAB2(a2),d5	; Bau des Satzes
	cmp.w	(a3)+,d5
	bne.b	stb_neu
	move.l	(a3)+,(a1)+		; Treffer: vier Worte
	move.l	(a3)+,(a1)+
	movem.l	(sp)+,d5-d6/a3
	rts
stb_neu:
	move.l	d6,a3			; Platz neu belegen
	move.w	d0,(a3)+
	move.w	d1,(a3)+
	move.w	d2,(a3)+
	move.w	d3,(a3)+
	move.w	d4,(a3)+
	move.l	a2,(a3)+
	move.w	ST_GEN-ST_TAB2(a2),(a3)+
	bsr.b	St_block_direkt
	move.l	-8(a1),(a3)+		; das Ergebnis dazu
	move.l	-4(a1),(a3)+
	movem.l	(sp)+,d5-d6/a3
	rts

; ***************************************************************************
; St_block_direkt -- St_block ohne Merkliste, derselbe Vertrag.  Fuer
; Bilder, die sich jedes Mal aendern (3D): dort traefe die Merkliste nie
; und kostete nur.
; ***************************************************************************
St_block_direkt:
	IFD	ZIEL_MONO
	movem.l	d0-d7,-(sp)
	bsr.b	st_acht_m
	move.l	d6,-(sp)		; left eight points: upper : lower
	bsr.b	st_acht_m
	move.l	(sp)+,d5		; d5 = UL : LL, d6 = UR : LR
	swap	d6			; LR : UR
	move.l	d5,d7
	move.w	d6,d7			; UL : UR, the upper row
	swap	d5
	swap	d6
	move.w	d6,d5			; LL : LR, the lower row
	move.l	d7,(a1)+
	move.l	d5,(a1)+
	movem.l	(sp)+,d0-d7
	rts

; st_acht_m -- eight points, the top bits of d0..d4 -> d6: the upper mono
; row in the high word, the lower in the low (ST_TAB2 from mono_tab2, MONO_SETS.S).
st_acht_m:
	moveq	#0,d6
	moveq	#7,d7
stm_punkt:
	moveq	#0,d5
	add.w	d4,d4
	addx.w	d5,d5
	add.w	d3,d3
	addx.w	d5,d5
	add.w	d2,d2
	addx.w	d5,d5
	add.w	d1,d1
	addx.w	d5,d5
	add.w	d0,d0
	addx.w	d5,d5			; d5 = n
	add.w	d5,d5
	add.w	d5,d5			; long index
	lsl.l	#2,d6
	or.l	0(a2,d5.w),d6
	dbf	d7,stm_punkt
	rts
	ENDC
	movem.l	d0-d7,-(sp)
	bsr.b	st_acht
	move.l	d6,-(sp)		; linke acht Punkte
	bsr.b	st_acht
	move.l	(sp)+,d5
	move.b	d5,(a1)+		; Ebene 0: links, rechts
	move.b	d6,(a1)+
	lsr.l	#8,d5
	lsr.l	#8,d6
	move.b	d5,(a1)+		; Ebene 1
	move.b	d6,(a1)+
	lsr.l	#8,d5
	lsr.l	#8,d6
	move.b	d5,(a1)+		; Ebene 2
	move.b	d6,(a1)+
	lsr.l	#8,d5
	lsr.l	#8,d6
	move.b	d5,(a1)+		; Ebene 3
	move.b	d6,(a1)+
	movem.l	(sp)+,d0-d7
	rts

; acht Punkte, die obersten Bits von d0..d4 -> d6 (je Byte eine Ebene)
st_acht:
	moveq	#0,d6
	moveq	#7,d7
sta_punkt:
	moveq	#0,d5
	add.w	d4,d4
	addx.w	d5,d5
	add.w	d3,d3
	addx.w	d5,d5
	add.w	d2,d2
	addx.w	d5,d5
	add.w	d1,d1
	addx.w	d5,d5
	add.w	d0,d0
	addx.w	d5,d5			; d5 = n
	add.w	d5,d5
	add.w	d5,d5			; Langwort-Index
	add.l	d6,d6
	or.l	0(a2,d5.w),d6
	dbf	d7,sta_punkt
	rts

; ***************************************************************************
; St_movep_schirm -- Thalions 3D-Puffer auf den ST-Schirm (Show_MOVEP_screen,
; D3_SUP.S).
;   IN : a0 = Puffer: je 16 Punkte acht Byte, Byte p = Ebene p der linken
;             acht Punkte, Byte 4+p die der rechten (nur Ebenen 0..3)
;        a1 = Ziel, linke obere Ecke; d1.w = deren Bildzeile
;        d6.w = Gruppen je Zeile - 1, d7.w = Zeilen - 1
;   Alle Register bleiben.  Ruft St_zeilen_pruefen selbst.
;
; **Tempo (3D, 2026-10-04):** Bis dahin ging jeder Punkt einzeln durch die
; Tabelle (st_acht, rund 135 Takte je Punkt, 60 % eines 3D-Bilds).  Jetzt
; je acht Punkte zwei Schritte ueber Tabellen:
;   1. st_mv_s verteilt ein Byte der Ebene p auf die Nibbles eines
;      Langworts (Bit k -> Bit 4k+p).  Die vier Ebenen zusammen ergeben acht
;      Farben n als Nibbles: Nibble k = Punkt 7-k.  Die Tabellen stehen fest.
;   2. st_mv_t setzt je ein Byte davon (zwei Punkte) auf die Ebenen des
;      Schirms um, schon in der Lage fuer movep.l: Ebene 0 im obersten
;      Byte.  Vier Tabellen zu 256 Langworten, eine je Byte; sie haengen am
;      Satz der Zeile (ST_TAB) und werden nur neu gebaut, wenn Satz oder
;      sein Bau (ST_GEN) wechseln (st_mv_bauen).
; movep.l schreibt die vier Byte auf die Ebenenworte: links nach 0(a1),
; rechts nach 1(a1).  Die Farben sind dieselben wie ueber ST_TAB2.
; On a 68060 (st_ohne_movep) the two halves become plane words in registers
; instead (St_movep_zeile_060, behind St_cpu_lesen), as in
; St_abschrift_zeigen.
; ***************************************************************************
; SMV_HAELFTE -- acht Punkte: vier Ebenenbytes aus (a0)+ -> d7 (movep-Lage).
;   a2 = st_mv_s, a3..a6 = st_mv_t (Byte 0..3); zerstoert d5, d6.
;   Der Index fuer st_mv_s ist (Ebene p * 256 + Byte) * 4: Tabelle p ist
;   die Grundtabelle um p nach links verschoben.
SMV_HAELFTE	MACRO
	; ---- 1. vier Ebenenbytes -> acht Nibbles in d6 ----
	moveq	#0,d5
	move.b	(a0)+,d5
	add.w	d5,d5
	add.w	d5,d5
	move.l	0(a2,d5.w),d6
	move.w	#$100,d5
	move.b	(a0)+,d5
	add.w	d5,d5
	add.w	d5,d5
	or.l	0(a2,d5.w),d6
	move.w	#$200,d5
	move.b	(a0)+,d5
	add.w	d5,d5
	add.w	d5,d5
	or.l	0(a2,d5.w),d6
	move.w	#$300,d5
	move.b	(a0)+,d5
	add.w	d5,d5
	add.w	d5,d5
	or.l	0(a2,d5.w),d6
	; ---- 2. je Byte (zwei Punkte) die Schirmebenen ----
	moveq	#0,d5
	move.b	d6,d5			; Byte 0: Punkte 7, 6
	add.w	d5,d5
	add.w	d5,d5
	move.l	0(a3,d5.w),d7
	move.w	d6,d5
	lsr.w	#8,d5			; Byte 1: Punkte 5, 4
	add.w	d5,d5
	add.w	d5,d5
	or.l	0(a4,d5.w),d7
	swap	d6
	moveq	#0,d5
	move.b	d6,d5			; Byte 2: Punkte 3, 2
	add.w	d5,d5
	add.w	d5,d5
	or.l	0(a5,d5.w),d7
	move.w	d6,d5
	lsr.w	#8,d5			; Byte 3: Punkte 1, 0
	add.w	d5,d5
	add.w	d5,d5
	or.l	0(a6,d5.w),d7
	ENDM

St_movep_schirm:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	St_zeilen_pruefen
	IFD	ZIEL_MONO
	; ---- mono: the buffer holds Thalion's colours; each point's pattern
	; into layout M (st_mv_bauen's M tables: the upper row in the high
	; word, the lower in the low word of eight points) ----
	sf	mono_mv_ebenen
	tst.b	mono_mv_modus
	beq.b	smv_m_gleich
	clr.l	st_mv_satz		; built in the copies' form: anew
smv_m_gleich:
	ENDC
	tst.b	st_mv_s_fertig
	bne.b	smv_s_da
	bsr	st_mv_s_bauen
smv_s_da:
	lea	st_mv_s,a2
	move.w	d7,d3			; Zeilen - 1
	move.w	d1,d2			; Bildzeile
	move.w	d6,d4			; Gruppen - 1
smv_zeile:
	move.l	a0,-(sp)
	move.w	d2,d0
	bsr	St_zeilensatz_schnell	; a0 = Satz
	cmp.l	st_mv_satz,a0
	bne.b	smv_neu
	move.w	ST_GEN(a0),d0
	cmp.w	st_mv_gen,d0
	beq.b	smv_alt
smv_neu:
	bsr	st_mv_bauen
smv_alt:
	move.l	(sp)+,a0
	lea	st_mv_t,a3
	lea	256*4(a3),a4
	lea	256*4(a4),a5
	lea	256*4(a5),a6
	move.l	a1,-(sp)
	movem.w	d2-d4,-(sp)
	IFD	ZIEL_MONO
smv_m_gruppe:
	SMV_HAELFTE			; d7 = upper : lower of the left eight
	move.l	d7,d1
	SMV_HAELFTE			; and of the right eight
	move.l	d1,d0
	swap	d7
	move.w	d7,d0			; the upper row of sixteen
	swap	d1
	swap	d7
	move.w	d7,d1			; the lower row
	move.l	d0,(a1)
	move.l	d1,ST_HALB(a1)
	addq.l	#ST_SCHRITT,a1
	dbf	d4,smv_m_gruppe
	bra	smv_zeile_aus
	ELSE
	tst.b	st_ohne_movep
	beq.b	smv_gruppe
	bsr	St_movep_zeile_060	; 68060: one row without movep
	bra	smv_zeile_aus
	ENDC
smv_gruppe:
	SMV_HAELFTE
	movep.l	d7,0(a1)		; die linken acht Punkte, Ebenen 0..3
	SMV_HAELFTE
	movep.l	d7,1(a1)		; die rechten acht Punkte
	addq.l	#8,a1
	dbf	d4,smv_gruppe
smv_zeile_aus:
	movem.w	(sp)+,d2-d4
	move.l	(sp)+,a1
	lea	SCRROW(a1),a1
	addq.w	#1,d2
	dbf	d3,smv_zeile
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; st_mv_s_bauen -- st_mv_s: je Ebene p Bit k eines Bytes -> Bit 4k+p.  Einmal.
st_mv_s_bauen:
	movem.l	d0-d3/a0,-(sp)
	lea	st_mv_s,a0
	moveq	#0,d3			; Ebene p
smsb_p:	moveq	#0,d0			; das Byte
smsb_b:	moveq	#0,d1
	moveq	#7,d2
smsb_k:	lsl.l	#4,d1
	btst	d2,d0
	beq.b	smsb_n
	addq.l	#1,d1
smsb_n:	dbf	d2,smsb_k
	lsl.l	d3,d1
	move.l	d1,(a0)+
	addq.w	#1,d0
	cmp.w	#256,d0
	bcs.b	smsb_b
	addq.w	#1,d3
	cmp.w	#4,d3
	bcs.b	smsb_p
	st	st_mv_s_fertig
	movem.l	(sp)+,d0-d3/a0
	rts

; st_mv_bauen -- st_mv_t fuer den Satz a0.
;   Erst je Farbe n = 0..15 ein Langwort mit den Ebenenbits ihres Registers
;   in movep-Lage (Ebene q -> Bit 8*(3-q)).  Dann fuer jedes Byte v:
;   T0[v] = P[v & 15] | P[v >> 4] << 1 (das untere Nibble ist der rechte
;   Punkt des Paars), T1..T3 = T0 um 2, 4, 6 nach links.
st_mv_bauen:
	movem.l	d0-d3/a3-a4,-(sp)
	move.l	a0,st_mv_satz
	move.w	ST_GEN(a0),st_mv_gen
	IFD	ZIEL_MONO
	move.b	mono_mv_ebenen,mono_mv_modus
	bne	smb_ebenen_m		; for the copies (ST_COPIES.S)
	; ---- mono, St_movep_schirm: P[n] = the pattern bits of colour n (as
	; ST_TAB2); T0[v] = P[v & 15] | P[v >> 4] << 2, T1..T3 = T0 shifted
	; by 4, 8, 12: the upper row's bits in the high word, the lower row's
	; in the low word ----
	lea	st_mv_p,a4
	moveq	#0,d0
smb_mp:	moveq	#0,d2
	move.b	ST_TAB(a0,d0.w),d2
	and.w	#15,d2
	lea	ST_MUSTER(a0),a3
	move.b	0(a3,d2.w),d2
	moveq	#0,d1
	btst	#0,d2
	beq.b	smb_m0
	bset	#17,d1
smb_m0:	btst	#1,d2
	beq.b	smb_m1
	bset	#16,d1
smb_m1:	btst	#2,d2
	beq.b	smb_m2
	bset	#1,d1
smb_m2:	btst	#3,d2
	beq.b	smb_m3
	bset	#0,d1
smb_m3:	move.l	d1,(a4)+
	addq.w	#1,d0
	cmp.w	#16,d0
	bcs.b	smb_mp
	lea	st_mv_p,a4
	lea	st_mv_t,a3
	moveq	#0,d0			; v
smb_mt:	move.w	d0,d1
	and.w	#15,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	0(a4,d1.w),d2
	move.w	d0,d1
	lsr.w	#4,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	0(a4,d1.w),d3
	lsl.l	#2,d3
	or.l	d3,d2
	move.l	d2,(a3)
	lsl.l	#4,d2
	move.l	d2,256*4(a3)
	lsl.l	#4,d2
	move.l	d2,2*256*4(a3)
	lsl.l	#4,d2
	move.l	d2,3*256*4(a3)
	addq.l	#4,a3
	addq.w	#1,d0
	cmp.w	#256,d0
	bcs.b	smb_mt
	movem.l	(sp)+,d0-d3/a3-a4
	rts
	; ---- mono, the copies: the colour ST's tables, with the pattern of
	; colour n (mono_d3tab, ST_COPIES.S) as its four plane bits, so the
	; 3D buffer holds patterns as planes ----
smb_ebenen_m:
	lea	st_mv_p,a4
	lea	mono_d3tab,a3
	moveq	#0,d0
smb_ep:	moveq	#0,d1
	move.b	0(a3,d0.w),d2
	btst	#0,d2
	beq.b	smb_e0
	bset	#24,d1
smb_e0:	btst	#1,d2
	beq.b	smb_e1
	bset	#16,d1
smb_e1:	btst	#2,d2
	beq.b	smb_e2
	bset	#8,d1
smb_e2:	btst	#3,d2
	beq.b	smb_e3
	bset	#0,d1
smb_e3:	move.l	d1,(a4)+
	addq.w	#1,d0
	cmp.w	#16,d0
	bcs.b	smb_ep
	bra	smb_tabellen
	ENDC
	lea	st_mv_p,a4
	moveq	#0,d0
smb_p:	moveq	#0,d1
	move.b	ST_TAB(a0,d0.w),d2
	btst	#0,d2
	beq.b	smb_p0
	bset	#24,d1
smb_p0:	btst	#1,d2
	beq.b	smb_p1
	bset	#16,d1
smb_p1:	btst	#2,d2
	beq.b	smb_p2
	bset	#8,d1
smb_p2:	btst	#3,d2
	beq.b	smb_p3
	bset	#0,d1
smb_p3:	move.l	d1,(a4)+
	addq.w	#1,d0
	cmp.w	#16,d0
	bcs.b	smb_p
smb_tabellen:
	lea	st_mv_p,a4
	lea	st_mv_t,a3
	moveq	#0,d0			; v
smb_t:	move.w	d0,d1
	and.w	#15,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	0(a4,d1.w),d2
	move.w	d0,d1
	lsr.w	#4,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	0(a4,d1.w),d3
	add.l	d3,d3
	or.l	d3,d2
	move.l	d2,(a3)
	lsl.l	#2,d2
	move.l	d2,256*4(a3)
	lsl.l	#2,d2
	move.l	d2,2*256*4(a3)
	lsl.l	#2,d2
	move.l	d2,3*256*4(a3)
	addq.l	#4,a3
	addq.w	#1,d0
	cmp.w	#256,d0
	bcs.b	smb_t
	movem.l	(sp)+,d0-d3/a3-a4
	rts

; ***************************************************************************
; St_zeile_amiga -- eine Bildzeile Thalions (Amiga-Format) ins Schirmformat.
;   IN : a3 = Quelle, erster Block, Ebene 0
;        d6.w = Breite der Quelle in Bloecken (Abstand zweier Ebenenzeilen
;               = d6*2 Byte), d5.w = Ebenen der Quelle (1..5)
;        d4.w = Versatzbits (nur die Ebenen ab d5 bis 4)
;        d3.w = Zahl der Bloecke, a1 = Ziel (je Block vier Worte, lueckenlos)
;        a2 = ST_TAB2 des Satzes dieser Zeile
;   Alle Register bleiben.
;
; Die Ebenen ab d5 tragen die Maske "Quellwert ungleich null", wo die
; Versatzbits ihr Bit haben -- dieselbe Regel wie Put_unmasked_block beim
; Falcon, **0 bleibt 0**.
; ***************************************************************************
St_zeile_amiga:
	movem.l	d0-d7/a1/a3-a4,-(sp)
	move.w	d5,sza_tiefe
	move.w	d6,d0
	add.w	d0,d0
	move.w	d0,sza_schritt
	move.w	d4,sza_vers
	move.w	d3,sza_n
	bra	sza_weiter
sza_block:
	move.l	a3,a4
	move.w	sza_schritt,d7
	move.w	sza_tiefe,d6
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d3
	moveq	#0,d4
	move.w	(a4),d0
	subq.w	#1,d6
	ble.b	sza_geladen
	add.w	d7,a4
	move.w	(a4),d1
	subq.w	#1,d6
	beq.b	sza_geladen
	add.w	d7,a4
	move.w	(a4),d2
	subq.w	#1,d6
	beq.b	sza_geladen
	add.w	d7,a4
	move.w	(a4),d3
	subq.w	#1,d6
	beq.b	sza_geladen
	add.w	d7,a4
	move.w	(a4),d4
sza_geladen:
	move.w	sza_vers,d6
	beq.b	sza_setzen
	move.w	d0,d5
	or.w	d1,d5
	or.w	d2,d5
	or.w	d3,d5
	or.w	d4,d5			; Quellwert ungleich null
	btst	#0,d6
	beq.b	sza_v1
	or.w	d5,d0
sza_v1:	btst	#1,d6
	beq.b	sza_v2
	or.w	d5,d1
sza_v2:	btst	#2,d6
	beq.b	sza_v3
	or.w	d5,d2
sza_v3:	btst	#3,d6
	beq.b	sza_v4
	or.w	d5,d3
sza_v4:	btst	#4,d6
	beq.b	sza_setzen
	or.w	d5,d4
sza_setzen:
	bsr	St_block
	addq.l	#2,a3
sza_weiter:
	subq.w	#1,sza_n
	bpl	sza_block
	movem.l	(sp)+,d0-d7/a1/a3-a4
	rts

; ***************************************************************************
; Pub_zeilen -- der Amiga-Zweig von Put_unmasked_block beim ST.
; Aufgerufen mit dem Stand von Put_unmasked_block vor pub_row:
;   a0 = Quelle am ersten sichtbaren Block, a1 = Ziel, a2.w = Bildzeile,
;   d5 = Ebenen, d6 = Breite der Quelle, d7 = Versatzbits<<16 + Zeilen-1,
;   bl_anzahl = sichtbare Bloecke.  Alle Register bleiben.
; ***************************************************************************
Pub_zeilen:
	movem.l	d0-d7/a0-a4,-(sp)
	bsr	St_zeilen_pruefen
	cmp.w	#1,st_nr_zustand
	bne.b	spz_kein_nr
	bsr	St_nr_pub		; mitschreiben (Erkenntnis 241)
spz_kein_nr:
	; ---- P3: ein Symbol (ein Block, sechzehn Zeilen, alle mit demselben
	; Satz) kommt fertig aus st_kachel ----
	cmp.w	#1,d6
	bne	spz_live
	cmp.w	#1,bl_anzahl
	bne	spz_live
	cmp.w	#16-1,d7
	bne	spz_live
	move.w	a2,d0
	cmp.w	#ST_ZEILEN-16,d0
	bhi	spz_live		; auch negativ
	add.w	d0,d0
	add.w	d0,d0
	lea	st_zsatz,a3
	add.w	d0,a3
	; Erste gegen letzte Zeile genuegt (P5): die Plaetze folgen nach Zeilen
	; aufeinander und liegen weit mehr als sechzehn Zeilen auseinander;
	; tragen zwei Plaetze denselben Satz (Inv_RL: zweimal Main_pal), ist er
	; auch fuer die Zeilen dazwischen richtig.
	move.l	(a3),d0
	cmp.l	15*4(a3),d0
	bne	spz_live		; Satzgrenze im Symbol
	move.l	d0,a2
	lea	ST_TAB2(a2),a2
	move.l	d7,d4
	swap	d4			; Versatzbits
	bsr	St_kachel		; a3 = sechzehn Zeilen zu vier Worten
	; ---- ausgerollt (P5): ohne lea und dbf je Zeile ----
spz_kopie:
ZN	SET	0
	REPT	16
	move.l	(a3)+,ZN*SCRROW(a1)
	move.l	(a3)+,ZN*SCRROW+ST_HALB(a1)
ZN	SET	ZN+1
	ENDR
	bra	spz_out
spz_live:
	move.l	d7,d4
	swap	d4			; Versatzbits
	move.w	bl_anzahl,d3
	IFND	NO_BLOCKCACHE
	bsr	St_block_cache		; Z: drawn from the block cache
	beq	spz_out
	ENDC
	move.w	a2,d2			; Bildzeile
	move.l	a0,a3
spz_zeile:
	move.w	d2,d0
	bsr	St_zeilensatz_schnell
	lea	ST_TAB2(a0),a2
	IFD	ZIEL_MONO
	jsr	Mono_zeile_amiga	; St_zeile_amiga onto the screen (MONO_DRAW.S)
	ELSE
	bsr	St_zeile_amiga
	ENDC
	move.w	d5,d0			; naechste Quellzeile: d5 Ebenenzeilen
	mulu.w	d6,d0
	add.l	d0,a3
	add.l	d0,a3
	lea	SCRROW(a1),a1
	addq.w	#1,d2
	dbf	d7,spz_zeile
spz_out:
	movem.l	(sp)+,d0-d7/a0-a4
	rts

