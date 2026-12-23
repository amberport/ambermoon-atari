; HULL/ST_LIB.S -- die Farben des ST: 32 Farben Thalions auf 16 Register
;
; Only in the ST build (-DZIEL_ST=1, tools/build_st.sh).  Plan and
; measurements: docs/12-ST-Port.md.
;
; **Die Bilddaten bleiben, reduziert wird die Palette.**  Thalions Grafik
; traegt Farbnummern 0..31 in fuenf Ebenen.  Der Falcon legt sie mit einer
; Farbbank in 256 Register; der ST hat 16.  Je Palette rechnet diese Datei
; eine Tabelle Nummer -> Register und legt beim Zeichnen das Register in die
; vier Ebenen des Schirms.  Wo der Falcon die Bankebenen setzt, steht beim
; ST die Tabelle.
;
; **Stufe S2: 16 Register je Bildbereich, Timer B an den Grenzen.**  Auf
; dem Amiga stehen mehrere Paletten uebereinander (Main_pal oben, die Karte
; darunter); die Rasterliste sagt, ab welcher Zeile welche gilt.  Hier
; bekommt jeder Platz der Rasterliste (Erkenntnis 264) seinen eigenen Satz:
; seine 31 Farben in 15 Gruppen (k-means; Thalions UI-Rampe 26..31 fuer
; sich, St_bauen), Register 0 bleibt Thalions Farbe 0.  Welcher Satz eine Bildzeile nimmt, sagt der Platz, in dessen
; Bereich sie liegt.  Timer B laedt an jeder Grenze die 16 Register des
; naechsten Bereichs, einmal je Grenze und Bild (St_raster_int).  Die
; Verlaeufe (R_range, Portraits) bleiben flach (Nutzer, 2026-10-02); the
; sky of 3D cities gets Sky_steps steps of its own (user, 2026-11-19,
; st_regs_bauen).  S1 teilte die 16 Register zwischen beiden Paletten.
;
; **Register 0 gehoert der Farbe 0 allein.**  So bleibt 0 durchsichtig, auch
; im Schirmformat: Maskiert_setzen und Put_masked_icon bilden die Maske aus
; dem ODER der Ebenen.  Eine andere schwarze Farbe bekommt ein eigenes
; Register.
;
; **Zurueck geht es ueber einen Stellvertreter.**  Get_block sichert mit
; d5 = 5 Thalions Format; aus Register r wird die Farbe Rep[r], deren
; Tabelleneintrag wieder r ist.  So gibt ein gesicherter Hintergrund beim
; Zuruecklegen dieselben Register zurueck (Erkenntnis 191, beim ST).
;
; **Tempo** (Nutzer, 2026-10-01: Pflicht, in unserer Hardwareschicht, nur
; zur Laufzeit): P1 Satz je Zeile in einer Tabelle, P2 Merkliste fuer
; Blockzeilen, P3 Kachelspeicher fuer ganze Symbole.  Messung in docs/12.
;
; **The machine part of LIBRARY.S** (library split phase 2, 2026-10-23;
; FALCON_LIB.S has the same names): Pub_zeilen, Box_fuellen,
; Quelle_aufweiten, Zeilenfarbe, Get_block_orig, Masked_icon,
; Unmasked_icon, Pm2_schnell, Zeiger_bild.  What only the Falcon has
; (R_range afterwork, Drogen_setzen) is empty here, in ST_FADE.S;
; Drugged_FX on the colours is Drogen_farben, beside it.
;
; **The files** (2026-12-17): this file keeps the header, the records and
; the constants; the code is in ST_*.S, included below in a fixed order,
; the same order as before the split, so the program stayed byte for byte
; the same.  The order matters: sections switch inside the files, and
; ST_VARS.S holds most variables between ST_COPIES.S and ST_FADE.S.

	IFNE	PLANES-4
	FAIL	"ST_LIB.S rechnet mit vier Ebenen"
	ENDC

; Ein Satz je Palette:
ST_TAB	= 0			; 32 Byte   Farbe n -> Register
ST_REP	= 32			; 16 Byte   Register r -> eine Farbe n mit Tab[n] = r
ST_TAB2	= 48			; 32 Langworte n -> Ebenenbits, Byte k Bit 0 = Ebene k
ST_GEN	= 48+32*4		; .w Nummer des Baus (st_gen): Schluessel von P2/P3
	IFD	ZIEL_MONO
ST_MUSTER = ST_GEN+2		; 16 bytes value -> 2x2 pattern (MONO_SETS.S)
ST_SUB	= ST_MUSTER+16		; 194
	ELSE
ST_SUB	= ST_GEN+2		; 178
	ENDC

; Ein Eintrag im Zwischenspeicher, gefunden ueber den Inhalt der Palette:
SE_KEY	= 0			; 32 Worte, die Palette
SE_S	= 64			; ihr Satz
SE_MITTE = SE_S+ST_SUB		; 16 Worte $0RGB, die Gruppenmitten (0: Farbe 0)
SE_NC	= SE_MITTE+32		; .w Zahl der Gruppen
SE_RMASKE = SE_NC+2		; .w Bit r: Register r rechnet nur aus der Rampe
SE_QUELLE = SE_RMASKE+2		; .l Palette, fuer die er zuletzt galt (st_blende)
SE_KARTE = SE_QUELLE+4		; .w Map_nr dabei
SE_HAND	= SE_KARTE+2		; .w set: from STPAL.DAT (St_from_file)
SE_HWERT = SE_HAND+2		; 16 words $0RGB: register values for this machine
SE_HSUMME = SE_HWERT+32		; 16 x R, G, B, count: the file palette per register
SE_SIZE	= SE_HSUMME+16*8
ST_EINTRAEGE = 8		; drei Plaetze und was beim Blenden dazukommt

; Ein Platz der geltenden Rasterliste (st_pl, St_stand):
PL_ZEILE   = 0			; .w ab dieser Bildzeile
PL_BANK    = 2			; .w Platz in Bank_ist (0..PLAETZE-1)
PL_EINTRAG = 4			; .l Eintrag seiner Palette
PL_GEN     = 8			; .w dessen Bau (ST_GEN)
PL_SZ      = 12

; Die Liste fuer Timer B (st_regs_bauen, St_raster_vbl, St_raster_int):
;   .w Zahl der Grenzen, 16 Worte fuer den ersten Bereich, dann je Grenze
;   a record of STR_SATZ bytes:
;   .b kind: 0 = a boundary of the raster list (all 16 registers, fired
;      STR_FRUEH lines early, waits for the border); 2*r = a sky step
;      (only register r, written first thing, St_himmel_int)
;   .b counter: lines from the line before the last record's boundary to
;      the event (a boundary: STR_FRUEH lines early)
;   16 words, the registers; in a sky step, word 0 holds what the counter
;   reloads at its event: since 2026-12-17 one line (St_zfaktor), as the
;   step fires a line early and waits (St_himmel_int); with NO_SKYWAIT the
;   next record's counter, 1 for the last.
STR_SATZ = 2+32
SKY_MAX	= 72			; sky steps at most (C3_horizon lines), and one back
STR_GR	= 2+32+(PLAETZE-1+SKY_MAX+1)*STR_SATZ
STR_FRUEH = 2			; Timer B fires this many lines early (T118)

ST_PALETTE = $FFFF8240		; die 16 Farbregister

ST_ZEILEN = 200			; Bildzeilen mit eigenem Eintrag in st_zsatz

; **The screen layout** (E48, docs/12a 10.2).  A group of sixteen points
; is two longs in both layouts.  ST low: planes 0 and 1, then planes 2 and
; 3, side by side (8 bytes a group).  M, the SM124 (ZIEL_MONO): the upper
; mono row's long at line + 4g, the lower row's at line + 80 + 4g; point
; i's pattern bit 0 is bit 31-2i of the upper long, bit 1 bit 30-2i, bit 2
; and 3 the same in the lower.  A game line keeps its 160 bytes.  The
; caches keep a group as the two longs in a row, in both layouts.
;   ST_HALB   the second long's offset from the first on the screen
;   ST_SCHRITT the step from a group to the next on the screen
;   ST_GRUPPE Dn: x (points, rounded down to 16) -> the group's offset
	IFD	ZIEL_MONO
ST_HALB		= 80
ST_SCHRITT	= 4
ST_GRUPPE	MACRO
	and.w	#$FFF0,\1
	lsr.w	#2,\1
	ENDM
	ELSE
ST_HALB		= 4
ST_SCHRITT	= 8
ST_GRUPPE	MACRO
	and.w	#$FFF0,\1
	lsr.w	#1,\1
	ENDM
	ENDC

	INCLUDE	"src/HULL/ST_LINES.S"	; the places of the raster list, a set per line
	INCLUDE	"src/HULL/ST_DRAW.S"	; Zeilenfarbe, Box_fuellen, block rows, St_movep_schirm
	INCLUDE	"src/HULL/ST_CACHE.S"	; the central block cache, St_cache_take
	INCLUDE	"src/HULL/ST_BLOCKS.S"	; late palettes, St_kachel, Get_block_orig, icons
	INCLUDE	"src/HULL/ST_POINTER.S"	; the mouse pointer
	INCLUDE	"src/HULL/ST_SETS.S"	; palettes to sets, STPAL.DAT (D1)
	INCLUDE	"src/HULL/ST_TIMING.S"	; Timer B, sky steps, CPU, swap, video base
	INCLUDE	"src/HULL/ST_COPIES.S"	; E12: the 3D blocks' copies and parks
	INCLUDE	"src/HULL/ST_VARS.S"	; the variables of the ST part
	INCLUDE	"src/HULL/ST_FADE.S"	; Falcon-only entries, fade sky steps, drugs
	INCLUDE	"src/HULL/ST_MASKED.S"	; Put_masked_block2: Pm2_schnell, Pm2_direct
	INCLUDE	"src/HULL/ST_BLITTER.S"	; the STE's blitter, St_blit_box
	IFD	STAGE_ON
	INCLUDE	"src/HULL/ST_STAGE.S"	; the combat window's standing picture (E49)
	IFD	STEP_ON
	INCLUDE	"src/HULL/ST_STEPS.S"	; a late combat step leaves out the next one
	ENDC
	ENDC

	IFD	MONO_POC
	INCLUDE	"src/HULL/MONO_POC.S"	; the SM124 picture (docs/12a, way A)
	ENDC
