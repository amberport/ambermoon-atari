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
; (R_range afterwork, Drogen_setzen) is empty here, at the end of this
; file; Drugged_FX on the colours is Drogen_farben, beside it.

	IFNE	PLANES-4
	FAIL	"ST_LIB.S rechnet mit vier Ebenen"
	ENDC

; Ein Satz je Palette:
ST_TAB	= 0			; 32 Byte   Farbe n -> Register
ST_REP	= 32			; 16 Byte   Register r -> eine Farbe n mit Tab[n] = r
ST_TAB2	= 48			; 32 Langworte n -> Ebenenbits, Byte k Bit 0 = Ebene k
ST_GEN	= 48+32*4		; .w Nummer des Baus (st_gen): Schluessel von P2/P3
ST_SUB	= ST_GEN+2		; 178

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
;   reloads at its event (the next record's counter, 1 for the last).
STR_SATZ = 2+32
SKY_MAX	= 72			; sky steps at most (C3_horizon lines), and one back
STR_GR	= 2+32+(PLAETZE-1+SKY_MAX+1)*STR_SATZ
STR_FRUEH = 2			; Timer B fires this many lines early (T118)

ST_PALETTE = $FFFF8240		; die 16 Farbregister

ST_ZEILEN = 200			; Bildzeilen mit eigenem Eintrag in st_zsatz

; ***************************************************************************
; St_zeilensatz -- der Satz einer Bildzeile.
;   IN : d0.w = Bildzeile
;   OUT: a0 = Satz (ST_TAB, ST_REP, ST_TAB2).  Alle uebrigen Register bleiben.
;
; **Tempo (P1):** Welcher Satz zu welcher Zeile gehoert, steht in st_zsatz,
; einer Tabelle mit 200 Zeigern.  St_zeilen_pruefen rechnet sie nur neu,
; wenn sich etwas geaendert hat.  Wer viele Zeilen hintereinander zeichnet,
; ruft St_zeilen_pruefen einmal und dann je Zeile St_zeilensatz_schnell.
; ***************************************************************************
St_zeilensatz:
	bsr	St_zeilen_pruefen
	; weiter in St_zeilensatz_schnell

; ***************************************************************************
; St_zeilensatz_schnell -- wie St_zeilensatz, ohne Pruefung.  Nur nach
; St_zeilen_pruefen, und solange dazwischen weder Palette noch Modul noch
; Zeichenziel wechseln.  Zeilen ausserhalb 0..199 nehmen die naechste.
;   IN : d0.w = Bildzeile   OUT: a0 = Satz.  Alle uebrigen Register bleiben.
; ***************************************************************************
St_zeilensatz_schnell:
	move.w	d0,-(sp)
	bpl.b	szs_nneg
	moveq	#0,d0
szs_nneg:
	cmp.w	#ST_ZEILEN,d0
	bcs.b	szs_drin
	move.w	#ST_ZEILEN-1,d0
szs_drin:
	add.w	d0,d0
	add.w	d0,d0
	lea	st_zsatz,a0
	move.l	0(a0,d0.w),a0
	move.w	(sp)+,d0
	rts

; ***************************************************************************
; St_zeilen_pruefen -- Plaetze, Saetze und st_zsatz auf den Stand bringen.
; Alle Register bleiben.
;
; Zwei Stufen.  **Der kurze Stempel:** die geltende Rasterliste (st_rl),
; Letzte_RL, ob in einen Hilfsschirm gezeichnet wird, und VBL_counter.
; Steht er, ist nichts zu tun.  Sonst liest St_stand die Plaetze und sucht
; je Platz den Eintrag ueber den Inhalt der Palette; haben sich Plaetze,
; Eintraege oder ihr Bau geaendert, werden st_zsatz und die Register neu
; gebaut.
;
; **VBL_counter im kurzen Stempel:** Thalion fuellt eine Palette an Ort und
; Stelle neu (Load_map nach Current_pal), ohne dass sich Liste oder Modul
; aendern.  Der Inhalt wird darum einmal je Bild verglichen, nicht bei jedem
; Zeichnen; Laden dauert ohnehin mehrere Bilder.  Bis S1 lief der Vergleich
; bei jedem Aufruf, rund 28 % der Zeit auf der Karte.  Platz_setzen
; erzwingt den ganzen Weg (szp_rl = -1).
;
; **Tempo (P5): davor ein Vorstempel ohne Listenlauf.**  Gerufen wird bis
; zu 270 Mal je Bild (Messung 2026-10-03, ST, Karte).  Stehen VBL_counter,
; Module_Sp, Work_screen, Off_screen und Letzte_RL wie beim letzten Mal,
; ist nichts zu tun, ohne st_rl.  Was Thalion an einer Liste aendert, ohne
; dass sich davon etwas bewegt, faengt wie bisher der VBL_counter, also
; spaetestens im naechsten Bild.  szp_msp = -1 erzwingt den langen Weg.
;
; **The pre-stamp as three values (cloud handover 2D, point 3,
; 2026-11-17):** VBL_counter, Off_screen and Letzte_RL change only in the
; library (LIBRARY.S: Bibliothek_vbl, Update_screen; FADE_SUP.S: Set_fade),
; and each of those places bumps Frame_stamp.  Thalion writes Work_screen
; (CONTROLS.S, INVENTOR.S) and Module_Sp (MODULE_C.S) itself, so those two
; are still compared.  ST_ZP_FAST does the same compare inline in the fast
; entries (Unmasked_icon, Masked_icon, Pm2_schnell).  Frame_stamp is read
; and kept first on the long way: a bump while it runs only makes the next
; call take the long way again.
; ***************************************************************************
St_zeilen_pruefen:
	move.l	d0,-(sp)
	move.w	Frame_stamp,d0
	cmp.w	szp_stamp,d0
	bne.b	szp_lang
	move.l	Work_screen,d0
	cmp.l	szp_ws,d0
	bne.b	szp_lang
	move.l	Module_Sp,d0
	cmp.l	szp_msp,d0
	bne.b	szp_lang
	move.l	(sp)+,d0
	rts
szp_lang:
	move.l	(sp)+,d0
	IFND	NO_TILEPAIRS
	tst.l	st_tp_ru
	bne.b	szp_tp_da
	jsr	st_tp_suchen		; once: Thalion's map loop (st_paar)
szp_tp_da:
	ENDC
	IFD	SPEICHERSONDE
	bsr	Speicher_sonde
	ENDC
	movem.l	d0-d1,-(sp)
	move.w	Frame_stamp,szp_stamp	; first (above)
	move.l	Module_Sp,szp_msp
	move.l	Work_screen,szp_ws
	bsr	st_rl
	move.l	d0,st_rl_jetzt
	move.l	Work_screen,d1
	cmp.l	Off_screen,d1
	sne	d1			; gesetzt: Hilfsschirm
	cmp.b	st_hilfs_flag,d1
	bne.b	szp_neu
	cmp.l	szp_rl,d0
	bne.b	szp_neu
	move.l	Letzte_RL,d1
	cmp.l	szp_letzte,d1
	bne.b	szp_neu
	move.w	VBL_counter,d1
	cmp.w	szp_vbl,d1
	beq.b	szp_out
szp_neu:
	move.l	d0,szp_rl
	move.l	Letzte_RL,szp_letzte
	move.w	VBL_counter,szp_vbl
	move.l	Work_screen,d1
	cmp.l	Off_screen,d1
	sne	st_hilfs_flag
	bsr	St_stand
szp_out:
	movem.l	(sp)+,d0-d1
	rts

; ST_ZP_FAST Dn -- St_zeilen_pruefen's pre-stamp inline: Dn is taken (a
; register the caller has saved or does not need), all else is preserved.
ST_ZP_FAST	MACRO
	move.w	Frame_stamp,\1
	cmp.w	szp_stamp,\1
	bne.b	szpf_lang\@
	move.l	Work_screen,\1
	cmp.l	szp_ws,\1
	bne.b	szpf_lang\@
	move.l	Module_Sp,\1
	cmp.l	szp_msp,\1
	beq.b	szpf_gut\@
szpf_lang\@:
	bsr	St_zeilen_pruefen
szpf_gut\@:
	ENDM

; ***************************************************************************
; St_stand -- die Plaetze der geltenden Rasterliste und ihre Eintraege.
;   IN : d0 = st_rl_jetzt.  Alle Register bleiben.
;
; Die Liste ist die des obersten Moduls, geerbt vom Modul darunter
; (Erkenntnis 264, wie Farbbank), ohne die die zuletzt gesetzte
; (Letzte_RL).  Jede R_palette ist ein Platz: ab ihrer Zeile, ihre Palette,
; ihr Platz in Bank_ist.  Der erste gilt ab Zeile 0.  Ohne Liste gilt der
; zweite Platz (Bank 0 beim Falcon) fuer das ganze Bild.
;
; **Die Tabelle folgt der Palette der Liste**, nicht dem, was gerade steht
; (Erkenntnis 240): Thalion zeichnet im Dunkeln und blendet danach ein.
; Die Register dagegen kommen aus Bank_ist (st_regs_bauen), grouped by the
; places of the list on screen (st_pz, st_gezeigt_lesen, finding 401).
;
; Der Hilfsschirm (Create_object_graphics) nimmt fuer alle Zeilen einen
; Satz: den des ersten Platzes, dessen Palette nicht Main_pal ist, sonst den
; ersten (st_pl_hilfs), wie Bank 0 bei Farbbank.
; ***************************************************************************
St_stand:
	addq.b	#1,st_farb_belegt	; Drogen_farben keeps out (st_pz, the list)
	movem.l	d0-d4/d7/a0-a4,-(sp)
	move.w	#-1,st_nr_neu		; Platz mit Batch: noch keiner (241)
	clr.l	st_nr_lneu
	moveq	#-1,d4			; Platz fuer den Hilfsschirm, noch keiner
	moveq	#0,d1			; Plaetze
	lea	st_pl,a2
	tst.l	d0
	bne.b	sst_liste
	move.l	Letzte_RL,d0
	beq.b	sst_ohne
sst_liste:
	move.l	d0,a3		; a3 = Rasterliste (st_platz_eintrag braucht a0)
	move.l	d0,st_nr_lneu
	move.l	d0,a0
	bsr	st_himmel_pal		; St_bauen keeps the sky colour alone
sst_lauf:
	move.b	(a3),d0
	cmp.b	#RL_END,d0
	beq.b	sst_ende
	cmp.b	#RL_PAL,d0
	bne.b	sst_range
	cmp.w	#PLAETZE,d1
	bcc.b	sst_ende		; mehr Plaetze hat keine Liste Thalions
	moveq	#0,d0
	move.b	1(a3),d0
	tst.w	d1
	bne.b	sst_zeile
	moveq	#0,d0			; der erste Platz gilt ab Zeile 0
sst_zeile:
	move.w	d0,PL_ZEILE(a2)
	move.w	d1,PL_BANK(a2)
	move.l	2(a3),a1
	cmpa.l	#Batch,a1		; Palette, die erst nach dem Zeichnen kommt
	bne.b	sst_kein_batch
	move.w	d1,st_nr_neu
sst_kein_batch:
	cmpa.l	#Main_pal,a1
	beq.b	sst_eintrag
	tst.w	d4
	bpl.b	sst_eintrag
	move.w	d1,d4
sst_eintrag:
	bsr	st_platz_eintrag
	lea	PL_SZ(a2),a2
	addq.w	#1,d1
	addq.l	#6,a3
	bra.b	sst_lauf
sst_range:
	addq.l	#8,a3			; R_range: Verlaeufe bleiben flach
	bra.b	sst_lauf
sst_ende:
	tst.w	d1
	bne.b	sst_gezaehlt
sst_ohne:
	clr.l	sky_pal			; no sky either
	lea	st_pl,a2		; eine Liste ohne Palette oder keine
	clr.w	PL_ZEILE(a2)
	move.w	#1,PL_BANK(a2)
	lea	Bank_ist+64,a1
	bsr	st_platz_eintrag
	moveq	#1,d1
sst_gezaehlt:
	tst.w	d4
	bpl.b	sst_hilfs
	moveq	#0,d4
sst_hilfs:
	move.w	d1,st_pl_n
	move.w	d4,st_pl_hilfs
	move.b	st_hilfs_flag,d0
	ext.w	d0
	move.w	d0,st_pl_flag
	bsr	St_nr_stand
	bsr	st_gezeigt_lesen	; the places of the list on screen (401)
	; ---- Stempel: st_pl_n bis zum Ende von st_pz ----
	lea	st_pl_n,a0
	lea	st_pl_alt,a1
	moveq	#ST_PL_BLOCK/2-1,d0
sst_v:	cmpm.w	(a0)+,(a1)+
	dbne	d0,sst_v
	beq.b	sst_out
	lea	st_pl_n,a0
	lea	st_pl_alt,a1
	moveq	#ST_PL_BLOCK/2-1,d0
sst_k:	move.w	(a0)+,(a1)+
	dbf	d0,sst_k
	bsr	st_zeilen_bauen
	bsr	st_zplatz_bauen
	bsr	St_zeiger_bilder
	bsr	st_regs_bauen
	tst.b	st_nr_jetzt
	beq.b	sst_out
	bsr	St_nr_zeichnen		; die Palette kam: mit ihr neu zeichnen
sst_out:
	movem.l	(sp)+,d0-d4/d7/a0-a4
	subq.b	#1,st_farb_belegt
	rts

; st_himmel_pal -- the palette of the sky's area in the raster list a0:
; the R_palette last before the R_range of Current_sky.  sky_pal = that
; palette (0: no sky), sky_farbe = the range's colour.  St_bauen gives the
; colour a register of its own in that palette, so the sky steps
; (st_regs_bauen) change nothing else.  All registers are kept.
st_himmel_pal:
	movem.l	d0/a0-a1,-(sp)
	clr.l	sky_pal
	sub.l	a1,a1			; the last palette
shp_lauf:
	move.b	(a0),d0
	cmp.b	#RL_END,d0
	beq.b	shp_raus
	cmp.b	#RL_PAL,d0
	bne.b	shp_range
	move.l	2(a0),a1
	addq.l	#6,a0
	bra.b	shp_lauf
shp_range:
	cmpi.l	#Current_sky,4(a0)
	beq.b	shp_da
	addq.l	#8,a0
	bra.b	shp_lauf
shp_da:
	move.l	a1,sky_pal
	moveq	#0,d0
	move.b	2(a0),d0
	and.w	#31,d0
	move.w	d0,sky_farbe
shp_raus:
	movem.l	(sp)+,d0/a0-a1
	rts

; Den Eintrag fuer die Palette a1 suchen oder bauen, in den Platz a2.
; Veraendert d0/d2-d3/a0.
st_platz_eintrag:
	move.l	PL_EINTRAG(a2),d0	; meist hat ihn der Platz schon
	beq.b	spe_suchen
	move.l	d0,a0
	bsr	St_gleich
	beq.b	spe_da
spe_suchen:
	bsr.b	st_blende		; eine Lichtstufe: Tabelle behalten
	beq.b	spe_da
	lea	st_cache,a0
	move.w	st_anzahl,d2
	subq.w	#1,d2
	bmi.b	spe_neu
spe_s:	bsr	St_gleich
	beq.b	spe_da
	lea	SE_SIZE(a0),a0
	dbf	d2,spe_s
spe_neu:
	bsr	st_opfer
	bsr	St_from_file		; precomputed (STPAL.DAT)?
	beq.b	spe_da
	bsr	St_bauen
spe_da:
	move.l	a0,PL_EINTRAG(a2)
	move.w	SE_S+ST_GEN(a0),PL_GEN(a2)
	move.l	a1,SE_QUELLE(a0)
	move.w	Map_nr,SE_KARTE(a0)
	rts

; ***************************************************************************
; st_blende -- ist die Palette a1 eine neue Lichtstufe, und welcher Eintrag
; gehoert zu ihr?
;   IN : a1 = Palette.  OUT: Z gesetzt und a0 = Eintrag, wenn ja.
;   Veraendert d0/d2/a0.
;
; Thalion blendet die Lichtstufe in 3D an Ort und Stelle: Set_D3_light_level
; (Dungeon) und Set_C3_light_level (Stadt) schreiben die Farben 0..15
; geblendet nach Current_pal und rufen Reset_current_RL.  Fuer den Inhalt
; ist das eine neue Palette; St_bauen braucht rund eine Sekunde und rechnet
; neue Gruppen, und bis das Bild neu steht, passen Register und gezeichnete
; Punkte nicht zusammen (Nutzer, 2026-10-04: falsche Farben beim Wechsel in
; die Daemmerung).
;
; Gemeint ist eine Blende, und dafuer ist der Weg schon da (docs/12,
; Blenden): die Tabelle bleibt, die Register rechnet st_regs_bauen aus
; Bank_ist, also aus den geblendeten Farben.  Als Lichtstufe gilt, was
; Current_pal ist, auf derselben Karte (Map_nr; ein Load_map fuellt
; Current_pal neu) und die Farben 16..31 gleich laesst.  Der Eintrag
; uebernimmt dann die Farben 0..15 als Schluessel; ST_GEN bleibt, Merkliste
; und Kacheln gelten weiter.
; ***************************************************************************
st_blende:
	cmpa.l	#Current_pal,a1
	bne.b	sbl_nein
	lea	st_cache,a0
	move.w	st_anzahl,d2
	subq.w	#1,d2
	bmi.b	sbl_nein
sbl_e:	cmpa.l	SE_QUELLE(a0),a1
	bne.b	sbl_w
	move.w	Map_nr,d0
	cmp.w	SE_KARTE(a0),d0
	bne.b	sbl_w
	movem.l	a2-a3,-(sp)		; Farben 16..31 gleich?
	lea	SE_KEY+32(a0),a2
	lea	32(a1),a3
	moveq	#8-1,d0
sbl_v:	cmpm.l	(a2)+,(a3)+
	dbne	d0,sbl_v
	movem.l	(sp)+,a2-a3		; movem laesst die Bedingungen stehen
	beq.b	sbl_ja
sbl_w:	lea	SE_SIZE(a0),a0
	dbf	d2,sbl_e
sbl_nein:
	moveq	#1,d0			; Z frei
	rts
sbl_ja:
	; A computed table (St_bauen) for a map entered in the dark, now at a
	; light level STPAL.DAT holds exactly (full light): take the file's
	; table.  Kept, the dark groups put the bright colours together
	; (user, 2026-11-08: Spannenberg from the house, T112).
	tst.w	SE_HAND(a0)
	bne.b	sbl_key
	bsr	St_from_file		; fills the key too
	beq.b	sbl_z
sbl_key:
	movem.l	a2-a3,-(sp)		; Schluessel: die Farben 0..15
	lea	SE_KEY(a0),a2
	move.l	a1,a3
	moveq	#8-1,d0
sbl_k:	move.l	(a3)+,(a2)+
	dbf	d0,sbl_k
	movem.l	(sp)+,a2-a3
sbl_z:	moveq	#0,d0			; Z gesetzt
	rts

; Ein Eintrag zum Neubauen: ein freier, sonst reihum, aber keiner, den ein
; Platz gerade traegt.  OUT: a0.  Veraendert d0/d3.
st_opfer:
	moveq	#ST_EINTRAEGE-1,d3
sto_l:	move.w	st_naechster,d0
	move.w	d0,-(sp)
	addq.w	#1,d0
	cmp.w	#ST_EINTRAEGE,d0
	bcs.b	sto_n
	moveq	#0,d0
sto_n:	move.w	d0,st_naechster
	move.w	(sp)+,d0
	mulu.w	#SE_SIZE,d0
	lea	st_cache,a0
	add.l	d0,a0
	cmp.w	#ST_EINTRAEGE,st_anzahl
	bcc.b	sto_voll
	addq.w	#1,st_anzahl		; noch frei
	rts
sto_voll:
	cmpa.l	st_pl+PL_EINTRAG,a0
	beq.b	sto_weiter
	cmpa.l	st_pl+PL_SZ+PL_EINTRAG,a0
	beq.b	sto_weiter
	cmpa.l	st_pl+2*PL_SZ+PL_EINTRAG,a0
	beq.b	sto_weiter
	cmpa.l	st_pz+PL_EINTRAG,a0	; nor one the screen shows (401)
	beq.b	sto_weiter
	cmpa.l	st_pz+PL_SZ+PL_EINTRAG,a0
	beq.b	sto_weiter
	cmpa.l	st_pz+2*PL_SZ+PL_EINTRAG,a0
	beq.b	sto_weiter
	rts
sto_weiter:
	dbf	d3,sto_l
	rts

; st_zsatz fuellen: je Bildzeile der Satz des Platzes, in dessen Bereich sie
; liegt; im Hilfsschirm ueberall der von st_pl_hilfs.  (st_zplatz, for the
; pointer, follows the places on screen: st_zplatz_bauen.)
; Alle Register bleiben.
st_zeilen_bauen:
	movem.l	d0-d2/d7/a0-a2/a4,-(sp)
	lea	st_zsatz,a4
	lea	st_pl,a1
	moveq	#0,d1			; Nummer des Platzes
	move.w	st_pl_n,d2
	subq.w	#1,d2			; Plaetze, die noch beginnen
	tst.b	st_hilfs_flag
	beq.b	szb_los
	move.w	st_pl_hilfs,d1
	move.w	d1,d0
	mulu.w	#PL_SZ,d0
	add.l	d0,a1
	moveq	#0,d2
szb_los:
	move.l	PL_EINTRAG(a1),a0
	lea	SE_S(a0),a0
	moveq	#0,d7			; Zeile
szb_zeile:
	tst.w	d2
	beq.b	szb_satz
	cmp.w	PL_SZ+PL_ZEILE(a1),d7
	bcs.b	szb_satz
	lea	PL_SZ(a1),a1		; hier beginnt der naechste Platz
	addq.w	#1,d1
	subq.w	#1,d2
	move.l	PL_EINTRAG(a1),a0
	lea	SE_S(a0),a0
	bra.b	szb_zeile
szb_satz:
	move.l	a0,(a4)+
	addq.w	#1,d7
	cmp.w	#ST_ZEILEN,d7
	bcs.b	szb_zeile
	movem.l	(sp)+,d0-d2/d7/a0-a2/a4
	rts

; ***************************************************************************
; st_gezeigt_lesen -- the places of the list whose colours are on screen
; (st_pz, st_pz_n), for the registers and the pointer.  Alle Register
; bleiben.
;
; **Finding 401: the registers show the list Set_fade set last
; (Letzte_RL), the drawing follows the top module's (st_pl).**  Thalion's
; Pop_Module takes the module off the stack before Exit_module, so its
; DisExit fades out while the module below is already on top (Exit of the
; inventory, the end of a combat).  On the Amiga and the Falcon the
; colours on screen change only in Set_fade, so the old picture fades out
; as it was.  On the ST a register means a group of colours, and the
; groups came from the top module's list: the inventory's pixels showed
; through the map's groups, the middle of the screen in wrong colours until
; it was black (user, 2026-11-18, STE and Mega STE; Hatari VBL 3115-3128).
; Now the groups of the registers follow Letzte_RL; the list of the new
; picture takes over when Set_fade sets it or fades it in, as Thalion
; draws it in the dark first (finding 240).  Without Letzte_RL, or when it
; is the drawing list, or has no palette: the drawing places.
; ***************************************************************************
st_gezeigt_lesen:
	movem.l	d0-d3/a0-a3,-(sp)
	move.l	Letzte_RL,d0
	beq.b	sgl_kopie
	cmp.l	st_nr_lneu,d0		; the list the drawing places came from
	beq.b	sgl_kopie
	move.l	d0,a3
	move.l	d0,a0
	bsr	st_himmel_pal		; St_bauen keeps the sky colour alone
	lea	st_pz,a2
	moveq	#0,d1			; Plaetze
sgl_lauf:
	move.b	(a3),d0
	cmp.b	#RL_END,d0
	beq.b	sgl_ende
	cmp.b	#RL_PAL,d0
	bne.b	sgl_range
	cmp.w	#PLAETZE,d1
	bcc.b	sgl_ende
	moveq	#0,d0
	move.b	1(a3),d0
	tst.w	d1
	bne.b	sgl_zeile
	moveq	#0,d0			; der erste Platz gilt ab Zeile 0
sgl_zeile:
	move.w	d0,PL_ZEILE(a2)
	move.w	d1,PL_BANK(a2)
	move.l	2(a3),a1
	bsr	st_platz_eintrag
	lea	PL_SZ(a2),a2
	addq.w	#1,d1
	addq.l	#6,a3
	bra.b	sgl_lauf
sgl_range:
	addq.l	#8,a3			; R_range: Verlaeufe bleiben flach
	bra.b	sgl_lauf
sgl_ende:
	tst.w	d1
	beq.b	sgl_kopie		; no palette in it: as drawn
	move.w	d1,st_pz_n
	bra.b	sgl_out
sgl_kopie:
	move.w	st_pl_n,st_pz_n
	lea	st_pl,a0
	lea	st_pz,a1
	moveq	#PLAETZE*PL_SZ/2-1,d0
sgl_k:	move.w	(a0)+,(a1)+
	dbf	d0,sgl_k
sgl_out:
	movem.l	(sp)+,d0-d3/a0-a3
	rts

; st_zplatz_bauen -- st_zplatz: per screen line the number of the place on
; screen (st_pz) whose range holds it, for the pointer image in the VBL.
; Alle Register bleiben.
st_zplatz_bauen:
	movem.l	d0-d2/a1-a2,-(sp)
	lea	st_zplatz,a2
	lea	st_pz,a1
	moveq	#0,d1			; Nummer des Platzes
	move.w	st_pz_n,d2
	subq.w	#1,d2			; Plaetze, die noch beginnen
	moveq	#0,d0			; Zeile
szpb_zeile:
	tst.w	d2
	beq.b	szpb_satz
	cmp.w	PL_SZ+PL_ZEILE(a1),d0
	bcs.b	szpb_satz
	lea	PL_SZ(a1),a1		; hier beginnt der naechste Platz
	addq.w	#1,d1
	subq.w	#1,d2
	bra.b	szpb_zeile
szpb_satz:
	move.b	d1,(a2)+
	addq.w	#1,d0
	cmp.w	#ST_ZEILEN,d0
	bcs.b	szpb_zeile
	movem.l	(sp)+,d0-d2/a1-a2
	rts

; St_zeiger_bilder -- das Zeigerbild einmal je Platz, mit dessen Satz
; (st_zg_bilder: je Platz MPTR_H Zeilen zu vier Worten).  Hauptprogramm:
; gerufen, wenn die Plaetze neu sind (St_stand) und wenn der Zeiger wechselt
; (Pointer_convert).  Unter zeiger_sperre, damit der VBL kein halbes Bild
; abholt (269).  Alle Register bleiben.
St_zeiger_bilder:
	movem.l	d0-d6/a0-a4,-(sp)
	move.l	st_zg_quelle,d0
	beq.b	szi_raus
	addq.b	#1,zeiger_sperre
	lea	st_pz,a4		; the places on screen (st_gezeigt_lesen)
	lea	st_zg_bilder,a1
	move.w	st_pz_n,d6
	subq.w	#1,d6
	bmi.b	szi_frei
szi_platz:
	move.l	st_zg_quelle,a3
	move.l	PL_EINTRAG(a4),a2
	lea	SE_S+ST_TAB2(a2),a2
	moveq	#MPTR_H-1,d5
szi_zeile:
	move.w	(a3)+,d0
	move.w	(a3)+,d1
	move.w	(a3)+,d2
	move.w	d0,d3
	or.w	d1,d3
	or.w	d2,d3			; Ebene 3 und 4: Farbe 24 + Wert
	move.w	d3,d4
	bsr	St_block		; vier Worte nach (a1)+
	dbf	d5,szi_zeile
	lea	PL_SZ(a4),a4
	dbf	d6,szi_platz
szi_frei:
	IFD	POINTER_PER_LINE
	; The shifted lines of Zeiger_vbild are made from these images: all
	; are stale now, each is made again on its first use.
	IFNE	(PLAETZE*16)&3
	FAIL	"st_zg_vda is cleared in longs"
	ENDC
	lea	st_zg_vda,a1
	moveq	#PLAETZE*16/4-1,d0
szi_v:	clr.l	(a1)+
	dbf	d0,szi_v
	IFD	ZEIGER_VCHECK
	addq.l	#1,szc_bilder
	ENDC
	ENDC
	subq.b	#1,zeiger_sperre
szi_raus:
	movem.l	(sp)+,d0-d6/a0-a4
	rts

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
	rts
szf_tab:
	move.l	a0,-(sp)
	bsr	St_zeilensatz
	move.b	ST_TAB(a0,d1.w),d1	; d1 < 32: das obere Byte ist schon 0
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
	move.w	d6,d0			; Masken in beide Worte
	swap	d6
	move.w	d0,d6
	move.w	d2,d0
	swap	d2
	move.w	d0,d2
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
	jsr	St_blit_box		; at the end of the file
	movem.l	(sp)+,d0-d7/a0-a6
	rts
sbf_cpu:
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
	bra.b	sbf_reg
sbf_tab:
	move.b	ST_TAB(a0,d1.w),d1	; d1 < 32: das obere Byte ist 0
sbf_reg:
	cmp.w	a4,d1
	beq.b	sbf_gleich
	move.w	d1,a4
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
	tst.b	st_ohne_movep
	beq.b	smv_gruppe
	bsr	St_movep_zeile_060	; 68060: one row without movep
	bra	smv_zeile_aus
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
	move.l	(a3)+,ZN*SCRROW+4(a1)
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
	bsr	St_zeile_amiga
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

; ***************************************************************************
; St_block_cache -- a larger block of Thalion's (Amiga format) from the
; block cache.  From Pub_zeilen's live path, with its inputs:
;   IN : a0 = source at the first visible block, a1 = target, a2.w = screen
;        line, d3.w = visible blocks, d4.w = offset bits, d5.w = planes,
;        d6.w = width of the source in blocks, d7 = offset bits<<16 +
;        lines-1
;   OUT: Z set: drawn.  Z clear: nothing drawn, the caller converts.
;        All registers stay.
;
; **Tempo (combat, 2026-11-13):** Thalion draws the tactic field's
; background (`Draw_tactic_window`, COMBAT/TACTIC.S: 96 x 67, three planes)
; in every frame of a combat round, always the same.  Only a single symbol
; came from St_kachel; this block went through St_zeile_amiga row by row,
; 554 k cycles a frame, 58 % of the input phase (profile of the user's
; savestate, 5.95 VBL a frame).  Our layer only (goal 1: the hardware layer
; may cache at run time); Thalion's code and data stay as they are.
;
; A slot holds the key (source address, planes, width, offset bits, lines,
; blocks), the set and its build (ST_GEN) of every line, **a full copy of
; the source** and the converted lines.  It holds only for the same content
; (finding 271): Get_block stores backgrounds again and again at the same
; address, and Thalion writes memory without a library call too, so the
; source is compared in full, not by a checksum or Data_change_count.  A
; block too big for a slot goes the old way.
;
; **One central cache** (user, 2026-11-13: "einen zentralen Cache ...
; groß genug dimensionieren"), for St_block_cache here and for
; Quelle_aufweiten, the masked blocks.  T116 had two caches of fixed
; slots (4 x 15 KB, 8 x 3.7 KB); the combat background (320 x 96, five
; planes, 19200 source bytes) fitted neither and went through
; St_zeile_amiga in every frame of a monster zoom, 2.0 M cycles, 42 % of a
; 30-VBL frame (profile of the user's savestate, T118ST, 2026-11-13).  Now
; one pool (CC_BASE in BSS plus pieces from TOS, below) holds each block in exactly the room it needs
; (sets, source copy, converted lines), filled as a ring; a directory of
; CC_N entries holds the keys.  A new block takes the room behind the last
; one (from the start again at the end) and pushes out whatever lay there;
; a block found again stays where it is.  So what comes every frame
; (tactic field, combat background, the two symbols) stays, and one-off
; blocks only pass through.
;
; Switch NO_BLOCKCACHE: the way back, for both; BLOCKCHECK: on a hit
; convert as well and count differences (bchk_hits, bchk_diffs, read in the
; debugger).
; ***************************************************************************
; the directory entry of a block
CE_ADR		= 0			; .l source (0: entry empty)
CE_D7		= 4			; .l offset bits<<16 + lines-1
CE_PLANES	= 8			; .w d5
CE_WIDTH	= 10			; .w d6
CE_BLOCKS	= 12			; .w d3
CE_SETS		= 14			; .l its room in the pool: per line .l set, .w its ST_GEN
CE_SRC		= 18			; .l then the copy of the source
CE_RES		= 22			; .l then the converted lines
CE_END		= 26			; .l behind its room
CE_HIT		= 30			; .b found again in this round of the ring (cc_runde)
CE_SIZE		= 32
; CCMESS (measuring, Hatari): per caller (ccm_wer: 0 St_block_cache, 24
; Quelle_aufweiten, 48 St_cache_take) longs +0 hits, +4 part hits, +8
; misses, +12 fills, +16 bytes allocated, +20 misses whose key was pushed
; out lately (ccm_hist); ccm_ev the blocks pushed out, ccm_wrap the rounds,
; ccm_grow and ccm_shrink the pieces taken (cc_wachsen) and given back (cc_runde).
CCM	macro
	IFD	CCMESS
	move.l	a0,-(sp)
	lea	ccm_z,a0
	adda.w	ccm_wer,a0
	addq.l	#1,\1(a0)
	move.l	(sp)+,a0
	ENDC
	endm
CC_N		= 128			; directory entries, a power of two (cc_hand);
				; 128 since the user's word, 2026-11-14 (64 held 46
				; entries in forward7, 362 KB)
; The pool's size: T118 found 128 KB too small (six animation frames of the
; lizards' zoom, 11 KB each, pushed the combat background, 35 KB, out);
; 512 KB (user 2026-11-14) held the zoom's word rows, about 22 KB a shape,
; eleven shapes at once in forward5; 768 KB since the evening of that day.
; **Elastic since 2026-11-17** (E43, user: "los"): CC_BASE in BSS, and up
; to CC_STUECKE pieces of CC_STUECK bytes from TOS above it, so the most is
; still 768 KB.  A piece is taken only when a block in use is in the
; ring's way (since 2026-11-19, below) and the
; largest free block keeps MEM_RESERVE behind it (cc_wachsen, Mem_make_room
; in MEMORY.S); pieces go back,
; the last first, when Thalion's memory runs short (St_speicher_abgeben,
; MEM_FULL_HOOK in vorspann.i) and in Kill_unclaimed_memory.  A block lies
; whole in one segment; the largest is below 64 KB (CC_SRC_MAX + CC_RES_MAX
; + the sets), so it fits a piece.
; **E44 (user, 2026-11-19):** the reserve is MEM_RESERVE (vorspann.i), the
; same for the parks and main's kept file blocks.  To grow, the pool may
; push out revisit items, kept file blocks and parks, the oldest first
; (Mem_alt_weg, MEMORY.S); they never push out the pool.  The pool goes
; last because it speeds up the map the party stands on, every frame.
; **By use since 2026-11-19** (user: "nutzung, anstatt erstellung"): the
; size follows the blocks found again, not the blocks made.  Main's cycle
; on a 4 MB STE (Spannenberg, Lyramion, tavern, eight times) took a piece
; on every fifth visit and never gave it back: each map entry draws the
; layout picture once (320 x 163, three planes, 46 KB, a new source address
; or new content each time), found again almost never, and it alone drove
; the ring round; the blocks found again were 13, 7 KB.  Now each entry
; carries CE_HIT (found again in this round, a clock of one round of the
; ring).  When cc_alloc would push out such a block, it takes a piece
; instead and goes on there (cc_wachsen); the block stays.  At the end of
; a round cc_runde gives the last piece back if no block of it was found
; again and no block in use had to go.  The order of pushing out stays the
; ring's (by creation, no copying).  Measured (Hatari STE 4 MB, CCMESS):
; main's cycle 0 to 1 piece instead of up to 7; the imps' combat on map
; 449 (main's T47 save, rounds until the hero falls) 0 to 1 piece instead
; of 7, no block in use pushed out, every frame change at the same VBL as
; with the old ring.  Growing only at the end of a round (the first try)
; let a new combat round push out 13 blocks in use (105 KB), about 50 VBL
; later there.
; Switch CC_GIERIG (a test, Hatari only): the pool takes every piece TOS
; has at its first block, without the reserve, so Thalion's next requests
; fail and must be served by St_speicher_abgeben (counted in cc_abgaben).
CC_BASE		= 256*1024		; bytes of the pool in BSS (segment 0)
CC_STUECK	= 64*1024		; a piece from TOS
	IFD	CC_GIERIG
CC_STUECKE	= 48
	ELSE
CC_STUECKE	= 8			; pieces at most: 256 + 512 = 768 KB
	ENDC
CC_SRC_MAX	= 32000			; source bytes of a block at most (.w, sbc_len)
CC_RES_MAX	= 32000			; result bytes of St_cache_take at most (.w)
CC_TAG_MIN	= $100			; St_cache_take's tags: never the planes of a block
CC_TAG_ZOOM	= $100			; the ST monster zoom (COMBAT_SUP.S)
	IFNE	SCRROW-160
	FAIL	"ST_LIB.S: sbc_copy assumes 20 blocks a line"
	ENDC

St_block_cache:
	movem.l	d0-d7/a0-a5,-(sp)
	IFD	CCMESS
	clr.w	ccm_wer
	ENDC
	bsr	sbc_slot
	bne.b	sbc_no
	; ---- draw: the converted lines to the target, unrolled (no dbf per
	; block); d3 <= 20 blocks, a line of the screen ----
	move.l	9*4(sp),a1		; the target, as saved
	move.w	d3,d1
	add.w	d1,d1
	add.w	d1,d1			; 2 moves of 2 bytes a block
	lea	sbc_cp_end,a4
	sub.w	d1,a4			; the entry for d3 blocks
	move.w	d7,d0			; lines-1
	move.w	sbc_skip,d2		; behind each line (a part of a bigger block)
sbc_dzeile:
	move.l	a1,a2
	jmp	(a4)
	REPT	2*SCRROW/8
	move.l	(a3)+,(a2)+
	ENDR
sbc_cp_end:
	adda.w	d2,a3
	lea	SCRROW(a1),a1
	dbf	d0,sbc_dzeile
	moveq	#0,d0			; Z: drawn
	movem.l	(sp)+,d0-d7/a0-a5	; movem keeps the flags
	rts
sbc_no:
	moveq	#1,d0			; not Z: the caller converts
	movem.l	(sp)+,d0-d7/a0-a5
	rts

; ***************************************************************************
; sbc_slot -- find a block in the central cache, or build it there.  Only
; after St_zeilen_pruefen.
;   IN : a0 = source, a2.w = first screen line, d3.w = blocks a line in the
;        result, d4.w = offset bits, d5.w = planes, d6.w = width of the
;        source in blocks, d7 = offset bits<<16 + lines-1
;   OUT: Z set: a3 = the converted lines, d3*8 bytes a line, then
;        sbc_skip bytes to the next line (0, unless the block came as a
;        part of a bigger one, sbc_part).
;        Z clear: the block is too big for the cache.
;   Destroys d0-d2, a1, a3, a4.
; ***************************************************************************
sbc_slot:
	; ---- does the block fit? ----
	cmp.w	#ST_ZEILEN,d7
	bcc	sbc_s_no		; lines-1 >= 200, unsigned: also negative
	cmp.w	#SCRROW/8,d3
	bhi	sbc_s_no		; wider than a line of the screen
	moveq	#0,d1
	move.w	d7,d1
	addq.w	#1,d1			; lines
	moveq	#0,d0
	move.w	d3,d0
	lsl.w	#3,d0			; converted bytes a line
	mulu.w	d1,d0
	move.l	d0,sbc_res		; at most 20*8*200 = 32000
	moveq	#0,d2
	move.w	d5,d2
	mulu.w	d6,d2			; source words a line
	mulu.w	d1,d2
	moveq	#0,d0
	move.w	d6,d0
	sub.w	d3,d0			; the invisible words of the last line
	sub.l	d0,d2
	add.l	d2,d2			; source bytes from a0 on
	cmp.l	#CC_SRC_MAX,d2
	bhi	sbc_s_no
	move.w	d2,sbc_len
	; ---- the set and its build of every line, now: from st_zsatz, the
	; build read again only where the set changes ----
	move.w	d4,-(sp)
	lea	sbc_now,a3
	sub.l	a4,a4			; the set of the line before: none
	move.w	d7,d1			; lines-1
	move.w	a2,d0
	bmi.b	sbc_set_k		; lines outside 0..199: clamp each
	move.w	d0,d2
	add.w	d1,d2
	cmp.w	#ST_ZEILEN,d2
	bcc.b	sbc_set_k
	add.w	d0,d0
	add.w	d0,d0
	lea	st_zsatz,a1
	add.w	d0,a1
sbc_set_f:
	move.l	(a1)+,d2
	cmp.l	a4,d2
	beq.b	sbc_set_fg
	move.l	d2,a4
	move.w	ST_GEN(a4),d4
sbc_set_fg:
	move.l	d2,(a3)+
	move.w	d4,(a3)+
	dbf	d1,sbc_set_f
	bra.b	sbc_set_aus
sbc_set_k:
	move.l	a0,-(sp)
sbc_set_kl:
	bsr	St_zeilensatz_schnell	; a0 = set of line d0, clamped
	move.l	a0,(a3)+
	move.w	ST_GEN(a0),(a3)+
	addq.w	#1,d0
	dbf	d1,sbc_set_kl
	move.l	(sp)+,a0
sbc_set_aus:
	move.w	(sp)+,d4
	; ---- find the block by its key ----
	lea	st_cdir,a4
	moveq	#CC_N-1,d0
sbc_find:
	cmpa.l	CE_ADR(a4),a0
	beq.b	sbc_key
sbc_next:
	lea	CE_SIZE(a4),a4
	dbf	d0,sbc_find
	bsr	sbc_part		; a part of a bigger block?
	beq.b	sbc_part_ok
	bra	sbc_alloc
sbc_part_ok:
	rts				; Z: a3, sbc_skip
sbc_refill:				; same key, other sets or source
	bsr	sbc_part
	beq.b	sbc_part_ok
	bra	sbc_fill		; build it anew in the same room
sbc_key:
	cmp.l	CE_D7(a4),d7
	bne.b	sbc_next
	cmp.w	CE_PLANES(a4),d5
	bne.b	sbc_next
	cmp.w	CE_WIDTH(a4),d6
	bne.b	sbc_next
	cmp.w	CE_BLOCKS(a4),d3
	bne.b	sbc_next
	; ---- same sets, same builds? ----
	lea	sbc_now,a3
	move.l	CE_SETS(a4),a1
	move.w	d7,d1
	mulu.w	#3,d1
	addq.w	#2,d1			; 3 words a line, minus one
sbc_cmps:
	cmpm.w	(a3)+,(a1)+
	dbne	d1,sbc_cmps
	bne	sbc_refill		; same key, same room: build it anew there
	; ---- the same source, in full (finding 271) ----
	move.l	a0,a1
	move.l	CE_SRC(a4),a3
	move.w	sbc_len,d1
	lsr.w	#2,d1
	subq.w	#1,d1
	bmi.b	sbc_cmpw
sbc_cmpl:
	cmpm.l	(a1)+,(a3)+
	dbne	d1,sbc_cmpl
	bne	sbc_refill
sbc_cmpw:
	btst	#1,sbc_len+1
	beq.b	sbc_hit
	cmpm.w	(a1)+,(a3)+
	bne	sbc_refill
sbc_hit:
	st	CE_HIT(a4)
	CCM	0
	IFD	BLOCKCHECK
	addq.l	#1,bchk_hits
	movem.l	a0/a2,-(sp)
	lea	bchk_buf,a1
	bsr	sbc_convert
	movem.l	(sp)+,a0/a2
	lea	bchk_buf,a1
	move.l	CE_RES(a4),a3
	move.l	sbc_res,d1
	lsr.l	#2,d1
	subq.l	#1,d1
sbc_chk:
	cmpm.l	(a1)+,(a3)+
	beq.b	sbc_chk1
	addq.l	#1,bchk_diffs
sbc_chk1:
	dbf	d1,sbc_chk
	ENDC
	bra	sbc_s_ja
	; ---- a new block: its room behind the last one in the pool ----
sbc_alloc:
	IFD	CCMESS
	move.l	d7,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	ccm_zurueck
	ENDC
	CCM	8
	move.w	d7,d0
	addq.w	#1,d0
	mulu.w	#6,d0			; the sets
	moveq	#0,d1
	move.w	sbc_len,d1
	add.l	d1,d0			; the source
	add.l	sbc_res,d0		; the converted lines: d0 = its room
	bsr	cc_alloc		; a4, its room from CE_SETS
	move.l	CE_SETS(a4),d1
	move.w	d7,d0
	addq.w	#1,d0
	mulu.w	#6,d0
	add.l	d1,d0
	move.l	d0,CE_SRC(a4)
	moveq	#0,d1
	move.w	sbc_len,d1
	add.l	d1,d0
	move.l	d0,CE_RES(a4)
	; ---- build: key, sets, source, converted lines ----
sbc_fill:
	CCM	12
	sf	CE_HIT(a4)		; new content: not yet found again
	move.l	a0,CE_ADR(a4)
	move.l	d7,CE_D7(a4)
	move.w	d5,CE_PLANES(a4)
	move.w	d6,CE_WIDTH(a4)
	move.w	d3,CE_BLOCKS(a4)
	lea	sbc_now,a3
	move.l	CE_SETS(a4),a1
	move.w	d7,d1
	mulu.w	#3,d1
	addq.w	#2,d1
sbc_cpys:
	move.w	(a3)+,(a1)+
	dbf	d1,sbc_cpys
	move.l	a0,a3
	move.l	CE_SRC(a4),a1
	move.w	sbc_len,d1
	lsr.w	#2,d1
	subq.w	#1,d1
	bmi.b	sbc_cpyw
sbc_cpyl:
	move.l	(a3)+,(a1)+
	dbf	d1,sbc_cpyl
sbc_cpyw:
	btst	#1,sbc_len+1
	beq.b	sbc_cpyd
	move.w	(a3)+,(a1)+
sbc_cpyd:
	movem.l	a0/a2,-(sp)
	move.l	CE_RES(a4),a1
	bsr	sbc_convert
	movem.l	(sp)+,a0/a2
sbc_s_ja:
	move.l	CE_RES(a4),a3
	clr.w	sbc_skip		; gapless
	moveq	#0,d0			; Z: a3 holds the lines
	rts
sbc_s_no:
	moveq	#1,d0			; not Z
	rts

; ***************************************************************************
; sbc_part -- after a miss: is the block a part of a bigger cached one?
; Thalion puts the combat background back only where the monsters stood,
; as rectangles out of the same picture (Put_unmasked_block with the source
; inside it); while a monster grows, the rectangle changes from frame to
; frame, and each new one was converted in full (0.9 M cycles on average,
; user's Hatari savestate, lizards zooming in, 2026-11-14), though the whole
; background lay converted in the cache.  St_zeile_amiga converts every
; block of 16 points on its own, so a part of the converted lines is the
; part converted.
;   A cached block (not a St_cache_take result: those have tags as planes)
;   holds this one when it has the same planes, source width and offset
;   bits, this source lies inside its source on whole blocks of plane 0,
;   and its lines and blocks reach far enough.  Then the sets of the lines
;   and the source words of the part are compared (finding 271), and only
;   those.
;   IN : as sbc_slot, with sbc_now built.
;   OUT: Z: a3 = the part's first converted line, sbc_skip = bytes behind
;        each line.  Not Z: none.  Destroys d0-d2, a1, a3; keeps a4.
; ***************************************************************************
sbc_part:
	movem.l	d4/a2/a4-a5,-(sp)
	tst.w	d3
	beq	sbp_none
	lea	st_cdir,a4
	moveq	#CC_N-1,d4
sbp_entry:
	tst.l	CE_ADR(a4)
	beq	sbp_next
	cmp.w	CE_PLANES(a4),d5
	bne	sbp_next
	cmp.w	CE_WIDTH(a4),d6
	bne	sbp_next
	move.l	CE_D7(a4),d0
	eor.l	d7,d0
	swap	d0
	tst.w	d0
	bne	sbp_next		; other offset bits
	move.l	a0,d1
	sub.l	CE_ADR(a4),d1
	bcs	sbp_next		; before its source
	move.l	CE_RES(a4),d0
	sub.l	CE_SRC(a4),d0		; its source bytes
	cmp.l	d0,d1
	bcc	sbp_next		; behind it
	move.l	CE_SRC(a4),a5
	add.l	d1,a5			; the part in its copy of the source
	move.w	d5,d0
	mulu.w	d6,d0
	add.w	d0,d0			; source bytes a line (all planes)
	divu.w	d0,d1			; d1.w = first line in it, high: byte in the line
	move.l	d1,d0
	swap	d0
	btst	#0,d0
	bne	sbp_next
	lsr.w	#1,d0			; first block in it
	cmp.w	d6,d0
	bcc	sbp_next		; not in plane 0
	add.w	d3,d0
	cmp.w	CE_BLOCKS(a4),d0
	bhi	sbp_next		; wider than its converted lines
	sub.w	d3,d0
	move.w	d1,d2
	add.w	d7,d2
	cmp.w	CE_D7+2(a4),d2
	bhi	sbp_next		; longer than it
	; ---- the sets of the part's lines ----
	move.l	CE_SETS(a4),a1
	move.w	d1,d2
	mulu.w	#6,d2
	add.l	d2,a1
	lea	sbc_now,a3
	move.w	d7,d2
	mulu.w	#3,d2
	addq.w	#2,d2			; 3 words a line, minus one
sbp_sets:
	cmpm.w	(a3)+,(a1)+
	dbne	d2,sbp_sets
	bne	sbp_next
	; ---- where the part's lines are ----
	mulu.w	CE_BLOCKS(a4),d1
	add.w	d0,d1
	lsl.l	#3,d1
	add.l	CE_RES(a4),d1
	move.l	d1,a2
	; ---- the part's source words, plane row by plane row ----
	move.l	a0,a1
	move.l	a5,a3
	move.w	d6,d0
	sub.w	d3,d0
	add.w	d0,d0
	move.w	d0,a5			; behind the d3 words of a plane row
	move.w	d7,d2
	addq.w	#1,d2
	mulu.w	d5,d2
	subq.w	#1,d2			; plane rows - 1
sbp_row:
	move.w	d3,d1
	subq.w	#1,d1
sbp_word:
	cmpm.w	(a1)+,(a3)+
	dbne	d1,sbp_word
	bne	sbp_next
	adda.w	a5,a1
	adda.w	a5,a3
	dbf	d2,sbp_row
	; ---- found ----
	st	CE_HIT(a4)		; the bigger block is used again
	CCM	4
	move.w	CE_BLOCKS(a4),d0
	sub.w	d3,d0
	lsl.w	#3,d0
	move.w	d0,sbc_skip
	IFD	BLOCKCHECK
	addq.l	#1,bchk_hits
	addq.l	#1,bchk_parts
	movem.l	a0/a2,-(sp)
	lea	bchk_buf,a1
	bsr	sbc_convert
	movem.l	(sp)+,a0/a2
	lea	bchk_buf,a1
	move.l	a2,a3
	move.w	d7,d2
sbp_chk_line:
	move.w	d3,d1
	add.w	d1,d1
	subq.w	#1,d1			; 2 longs a block
sbp_chk:
	cmpm.l	(a1)+,(a3)+
	beq.b	sbp_chk1
	addq.l	#1,bchk_diffs
sbp_chk1:
	dbf	d1,sbp_chk
	adda.w	sbc_skip,a3
	dbf	d2,sbp_chk_line
	ENDC
	move.l	a2,a3
	moveq	#0,d0			; Z
	movem.l	(sp)+,d4/a2/a4-a5	; movem keeps the flags
	rts
sbp_next:
	lea	CE_SIZE(a4),a4
	dbf	d4,sbp_entry
sbp_none:
	moveq	#1,d0			; not Z
	movem.l	(sp)+,d4/a2/a4-a5
	rts

; ***************************************************************************
; cc_alloc -- room of d0.l bytes behind the last block in the pool (from the
; start again at the end), and a directory entry for it.  Whatever lay in
; that room is pushed out; a free entry is taken, or, the directory being
; full, the hand takes one in turn.  A block found again in this round
; (CE_HIT) is not pushed out while a new piece may be had (cc_wachsen);
; the ring goes on in that piece.  The ring runs through the segments in
; order (cc_seg: 0 the BSS part, 1..cc_n_st the pieces); behind the last
; cc_runde starts it at segment 0 again.
;   OUT: a4 = the entry, CE_SETS(a4) = its room, CE_END(a4) = behind it,
;        CE_ADR(a4) = 0 until the caller fills it.  Destroys d0-d2, a1.
; ***************************************************************************
cc_alloc:
	movem.l	d3-d4,-(sp)
	move.l	d0,d3			; the bytes
	IFD	CCMESS
	move.l	a0,-(sp)
	lea	ccm_z+16,a0
	adda.w	ccm_wer,a0
	add.l	d0,(a0)
	move.l	(sp)+,a0
	ENDC
	IFD	CC_GIERIG
	tst.b	cc_gierig_da
	bne.b	cca_seg
	st	cc_gierig_da
cca_gier:
	bsr	cc_wachsen
	beq.b	cca_gier
	ENDC
cca_seg:
	move.w	cc_seg,d0
	bsr	cc_grenzen		; d1 = start, d4 = end of segment d0
	move.l	cc_next,d0
	beq.b	cca_0			; 0: its start
	move.l	d0,d1
cca_0:	move.l	d1,d2
	add.l	d3,d2			; behind it
	cmp.l	d4,d2
	bls.b	cca_1
	; ---- it does not fit: the next segment ----
	clr.l	cc_next
	move.w	cc_seg,d0
	addq.w	#1,d0
	cmp.w	cc_n_st,d0
	bls.b	cca_next
	bsr	cc_runde		; behind the last: d0 = where the next round starts
cca_next:
	move.w	d0,cc_seg
	bra.b	cca_seg
cca_1:
	; ---- a block in the way that was found again in this round: one
	; piece more instead, if there may be one, and on there; the block
	; stays (by use: the pool grows only for what is used) ----
	lea	st_cdir,a1
	moveq	#CC_N-1,d0
cca_hit:
	tst.l	CE_ADR(a1)
	beq.b	cca_hit_n
	tst.b	CE_HIT(a1)
	beq.b	cca_hit_n
	cmp.l	CE_END(a1),d1
	bcc.b	cca_hit_n		; it ends before d1
	cmp.l	CE_SETS(a1),d2
	bls.b	cca_hit_n		; it starts behind d2
	movem.l	d1-d2,-(sp)
	bsr	cc_wachsen		; Z: d0.w = the new piece
	movem.l	(sp)+,d1-d2		; (movem keeps the flags)
	bne.b	cca_frei		; no piece: it goes after all
	clr.l	cc_next
	bra	cca_next
cca_hit_n:
	lea	CE_SIZE(a1),a1
	dbf	d0,cca_hit
cca_frei:
	move.l	d2,cc_next
	movem.l	(sp)+,d3-d4
	; ---- push out what lies in [d1, d2); a free entry to a4 ----
	lea	st_cdir,a1
	sub.l	a4,a4
	moveq	#CC_N-1,d0
cca_ev:
	tst.l	CE_ADR(a1)
	beq.b	cca_ev_frei
	cmp.l	CE_END(a1),d1
	bcc.b	cca_ev_next		; it ends before d1
	cmp.l	CE_SETS(a1),d2
	bls.b	cca_ev_next		; it starts behind d2
	bsr	cc_raus			; overlaps: out
cca_ev_frei:
	cmpa.w	#0,a4
	bne.b	cca_ev_next
	move.l	a1,a4
cca_ev_next:
	lea	CE_SIZE(a1),a1
	dbf	d0,cca_ev
	cmpa.w	#0,a4
	bne.b	cca_room
	; the directory is full: the hand takes an entry in turn
	move.w	cc_hand,d0
	addq.w	#1,d0
	and.w	#CC_N-1,d0
	move.w	d0,cc_hand
	mulu.w	#CE_SIZE,d0
	lea	st_cdir,a4
	add.l	d0,a4
	tst.l	CE_ADR(a4)
	beq.b	cca_room
	exg	a1,a4
	bsr	cc_raus			; the hand's entry: out
	exg	a1,a4
cca_room:
	sf	CE_HIT(a4)
	move.l	d1,CE_SETS(a4)
	move.l	d2,CE_END(a4)
	clr.l	CE_ADR(a4)		; found only once filled
	rts

; cc_raus -- entry a1 leaves the directory, its room is overwritten.  A
; block found again in this round counts for cc_runde (cc_treffer).
; Keeps all registers.
cc_raus:
	tst.b	CE_HIT(a1)
	beq.b	ccr_0
	addq.w	#1,cc_treffer
ccr_0:
	IFD	CCMESS
	movem.l	d0/a0,-(sp)
	move.l	CE_END(a1),d0
	sub.l	CE_SETS(a1),d0
	lea	ccm_ev,a0
	tst.b	CE_HIT(a1)
	beq.b	ccmr_0
	addq.l	#8,a0
ccmr_0:	addq.l	#1,(a0)+
	add.l	d0,(a0)
	move.w	ccm_hpos,d0
	addq.w	#1,d0
	and.w	#CCM_HN-1,d0
	move.w	d0,ccm_hpos
	mulu.w	#12,d0
	lea	ccm_hist,a0
	add.l	d0,a0
	move.l	CE_ADR(a1),(a0)+
	move.l	CE_D7(a1),(a0)+
	move.w	CE_PLANES(a1),(a0)+
	move.w	CE_WIDTH(a1),(a0)+
	movem.l	(sp)+,d0/a0
	ENDC
	clr.l	CE_ADR(a1)
	rts

; cc_runde -- the ring has gone round its last segment: its size follows
; what is used (user, 2026-11-19: by use, not by creation).  Pieces are
; taken in cc_alloc, when a block in use is in the way.  A round in which
; no block in use had to go (cc_treffer counts those, when no piece could
; be had) gives the last piece back, unless a block in it was found again
; in this round; then the next round starts at segment 0.  Every entry's
; CE_HIT is cleared for the next round, so a block counts only while it
; is used (a clock: one round of the ring).
; One-off blocks (the layout picture drawn once per map, 46 KB, measured
; 2026-11-19) only pass through and no longer make it grow.
;   OUT: d0.w = the segment the next round starts in.  Changes d1-d2/a1,
;        keeps a0.
cc_runde:
	move.l	a0,-(sp)
	IFD	CCMESS
	addq.l	#1,ccm_wrap
	ENDC
	tst.w	cc_treffer
	bne.b	ccrd_0			; used blocks went (no piece): keep all
	move.w	cc_n_st,d0
	beq.b	ccrd_0			; no piece to give
	move.l	d4,-(sp)
	bsr	cc_grenzen		; d1 = start, d4 = end of the last piece
	lea	st_cdir,a1
	moveq	#CC_N-1,d2
ccrd_l:	tst.l	CE_ADR(a1)
	beq.b	ccrd_w
	tst.b	CE_HIT(a1)
	beq.b	ccrd_w
	cmp.l	CE_SETS(a1),d1
	bhi.b	ccrd_w			; it lies before the piece
	cmp.l	CE_SETS(a1),d4
	bhi.b	ccrd_hat		; in the piece and used: it stays
ccrd_w:	lea	CE_SIZE(a1),a1
	dbf	d2,ccrd_l
	move.l	(sp)+,d4
	bsr	cc_stueck_weg
	IFD	CCMESS
	addq.l	#1,ccm_shrink
	ENDC
	bra.b	ccrd_0
ccrd_hat:
	move.l	(sp)+,d4
ccrd_0:	moveq	#0,d0			; from the start
ccrd_neu:
	clr.w	cc_treffer
	lea	st_cdir+CE_HIT,a1
	moveq	#CC_N-1,d2
ccrd_c:	sf	(a1)
	lea	CE_SIZE(a1),a1
	dbf	d2,ccrd_c
	move.l	(sp)+,a0
	rts

	IFD	CCMESS
; ccm_zurueck -- measuring: a miss; was its key pushed out lately?  IN a0,
; d0.l = D7 field, d1.w = planes field, d2.w = width field.  Keeps all.
ccm_zurueck:
	movem.l	d3/a1,-(sp)
	lea	ccm_hist,a1
	move.w	#CCM_HN-1,d3
ccmz_l:	cmpa.l	(a1),a0
	bne.b	ccmz_n
	cmp.l	4(a1),d0
	bne.b	ccmz_n
	cmp.w	8(a1),d1
	bne.b	ccmz_n
	cmp.w	10(a1),d2
	bne.b	ccmz_n
	clr.l	(a1)
	CCM	20
	bra.b	ccmz_x
ccmz_n:	lea	12(a1),a1
	dbf	d3,ccmz_l
ccmz_x:	movem.l	(sp)+,d3/a1
	rts
CCM_HN		= 256
	ENDC

; cc_grenzen -- segment d0.w of the pool: d1 = its start, d4 = its end.
; Changes nothing else.
cc_grenzen:
	tst.w	d0
	bne.b	ccg_stueck
	move.l	#st_cpool,d1
	move.l	#st_cpool+CC_BASE,d4
	rts
ccg_stueck:
	move.l	a0,-(sp)
	lea	cc_stuecke-4,a0
	move.w	d0,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	0(a0,d1.w),d1
	move.l	d1,d4
	add.l	#CC_STUECK,d4
	move.l	(sp)+,a0
	rts

; cc_wachsen -- one more piece for the pool, if there may be one: fewer
; than CC_STUECKE, not in an interrupt (GEMDOS), and the largest free block
; keeps MEM_RESERVE behind it; for that the oldest revisit items go first,
; kept file blocks and parks (Mem_make_room in MEMORY.S, E44; CC_GIERIG
; takes the piece without the reserve).  OUT: Z set and d0.w = its
; segment number; else Z clear.  Changes d0-d2/a1.
cc_wachsen:
	move.w	cc_n_st,d0
	cmp.w	#CC_STUECKE,d0
	bcc	ccw_nein
	move.w	sr,d0
	and.w	#$0700,d0
	cmp.w	#$0300,d0
	bhi.b	ccw_nein		; an interrupt: no GEMDOS
	IFND	CC_GIERIG
	move.l	#CC_STUECK,d0		; the piece, beyond the reserve
	moveq	#3,d1			; its mode: TT-RAM first (Malloc on TOS 1.0x)
	jsr	Mem_make_room		; MEMORY.S, E44; Z: no room
	beq.b	ccw_nein
	ENDC
	move.l	#CC_STUECK,d0
	moveq	#3,d1
	jsr	Mxalloc_or_Malloc
	tst.l	d0
	beq.b	ccw_nein
	lea	cc_stuecke,a1
	move.w	cc_n_st,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	d0,0(a1,d1.w)
	addq.w	#1,cc_n_st
	moveq	#0,d0
	IFD	CCMESS
	addq.l	#1,ccm_grow
	ENDC
	move.w	cc_n_st,d0		; its number; not 0, so test it apart
	cmp.w	d0,d0			; Z
	rts
ccw_nein:
	moveq	#1,d0			; not Z
	rts

; cc_stueck_weg -- the last piece of the pool back to TOS; the blocks in it
; leave the directory, and a ring standing in it starts again at segment 0.
; OUT: d0.l = 1 if a piece went, 0 (Z) if there was none.  Changes d1-d2/a0-a1.
cc_stueck_weg:
	move.w	cc_n_st,d0
	beq.b	csw_nix
	bsr	cc_grenzen		; d1 = start, d4 = end: d4 is saved here
	move.l	d4,-(sp)
	lea	st_cdir,a1
	moveq	#CC_N-1,d2
csw_l:	tst.l	CE_ADR(a1)
	beq.b	csw_w
	cmp.l	CE_SETS(a1),d1
	bhi.b	csw_w			; it starts before the piece
	cmp.l	CE_SETS(a1),d4
	bls.b	csw_w			; or behind it
	clr.l	CE_ADR(a1)		; in the piece: out
csw_w:	lea	CE_SIZE(a1),a1
	dbf	d2,csw_l
	move.l	(sp)+,d4
	move.w	cc_seg,d0
	cmp.w	cc_n_st,d0
	bne.b	csw_frei
	clr.w	cc_seg			; the ring stood in it
	clr.l	cc_next
csw_frei:
	subq.w	#1,cc_n_st
	move.l	d1,-(sp)
	move.w	#Mfree,-(sp)
	Gemdos
	addq.l	#6,sp
	moveq	#1,d0
	rts
csw_nix:
	moveq	#0,d0
	rts

; ***************************************************************************
; St_speicher_abgeben -- MEM_FULL_HOOK (vorspann.i): Speicher_holen got no
; memory, after every revisit item went back, kept blocks and parks
; (Mem_alt_weg, E44).  Gives back one working cache's memory a call: the
; last piece of the central cache, then one of the 3D renderer's wall forms
; (E33, D3_tex_give: the last form made; never inside a frame).  The cache before the forms: it grows again by itself,
; while a form given back is not made again before the map's lists change.
; Last the copies of the running 3D map (sab_weg, given back, not parked):
; the next 3D frame makes them again.  Without this step a 2 MB STE with
; MUSIC=OFF ran out of memory at the imps' combat on map 449 while 216 KB
; of copies stood (Hatari, 2026-12-05).  Never the BSS.
;   IN : d2.l = the length asked for (not used: what one piece gives back is
;        not known before, as TOS places blocks itself; Speicher_holen calls
;        again until it gets its memory or d0 = 0).
;   OUT: d0.l = 0 if nothing was left to give, else 1.
;   All other registers are preserved.  It never asks the memory list.
; ***************************************************************************
St_speicher_abgeben:
	bsr.b	ssa_caches		; d0 = 1: a cache gave something
	bne.b	ssa_rts
	tst.l	sab_block
	beq.b	ssa_rts			; no copies: d0 = 0
	movem.l	d1-d7/a0-a6,-(sp)
	sf	d7			; given back, not parked
	bsr	sab_weg
	movem.l	(sp)+,d1-d7/a0-a6
	moveq	#1,d0
ssa_rts:
	rts

; ssa_caches -- the working caches only (St_speicher_abgeben without the
; copies), for sab_malloc, which makes the copies.  IN, OUT and registers
; as St_speicher_abgeben.
ssa_caches:
	movem.l	d1-d7/a0-a6,-(sp)
	IFD	CC_GIERIG
	addq.l	#1,cc_abgaben
	ENDC
	bsr	cc_stueck_weg		; d0 = 1: a piece went
	bne.b	ssa_aus
	move.l	4(sp),d2		; the length asked for
	jsr	D3_tex_give		; E33: one form of the renderer, d0 = 0: none
ssa_aus:
	movem.l	(sp)+,d1-d7/a0-a6
	rts

; ***************************************************************************
; St_cache_take -- the central cache for another user in our layer (T118:
; offered to the ST monster zoom in COMBAT_SUP.S, which converts the same
; source rows again in every frame).  A result computed from a source is
; kept in the pool and found again while the key and the source are the
; same; the source is compared in full on every call (finding 271), so
; whatever wrote it in between, the result holds.
;   IN : a0 = source (even), d0.w = its bytes (even, 2..CC_SRC_MAX),
;        d1.w = result bytes (even, 2..CC_RES_MAX), d2.l = the caller's key
;        (all that decides the result besides the source), d3.w = the
;        caller's tag (CC_TAG_*, >= $100: never the planes of a block),
;        a1 = the caller's converter.
;   OUT: d0.l = 0, Z: a3 = the result, d1 bytes.  It holds until the next
;        call of the cache (St_cache_take, St_block_cache, Quelle_aufweiten),
;        so take it and draw before calling Put_unmasked_block & co.
;        d0.l = -1, N: not cached (too big, bad call, NO_BLOCKCACHE); the
;        caller goes its own way.  All other registers stay.
;   The converter is called on a miss with a3 = the room for the result and
;   d1-d7/a0-a2/a4-a6 as the caller passed them (d0 undefined); it writes
;   the d1 bytes and may destroy all registers.
;   BLOCKCHECK: on a hit the converter runs into bchk_buf as well, and the
;   longs that differ are counted with the blocks' (bchk_hits, bchk_diffs).
; ***************************************************************************
St_cache_take:
	movem.l	d1-d7/a0-a2/a4-a6,-(sp)
	IFD	CCMESS
	move.w	#48,ccm_wer
	ENDC
	IFD	NO_BLOCKCACHE
	bra	sct_no
	ELSE
	; ---- a fitting call? ----
	cmp.w	#CC_TAG_MIN,d3
	bcs	sct_no
	move.w	d0,d4
	or.w	d1,d4
	btst	#0,d4
	bne	sct_no			; odd
	move.w	d0,d4
	subq.w	#2,d4
	cmp.w	#CC_SRC_MAX-2,d4
	bhi	sct_no			; 0, or too big (unsigned)
	move.w	d1,d4
	subq.w	#2,d4
	cmp.w	#CC_RES_MAX-2,d4
	bhi	sct_no
	; ---- find it by its key ----
	lea	st_cdir,a4
	moveq	#CC_N-1,d4
sct_find:
	cmpa.l	CE_ADR(a4),a0
	beq.b	sct_key
sct_next:
	lea	CE_SIZE(a4),a4
	dbf	d4,sct_find
	bra.b	sct_alloc
sct_key:
	cmp.w	CE_PLANES(a4),d3
	bne.b	sct_next
	cmp.l	CE_D7(a4),d2
	bne.b	sct_next
	cmp.w	CE_WIDTH(a4),d0
	bne.b	sct_next
	cmp.w	CE_BLOCKS(a4),d1
	bne.b	sct_next
	; ---- the same source, in full (finding 271) ----
	move.l	a0,a5
	move.l	CE_SRC(a4),a3
	move.w	d0,d4
	lsr.w	#2,d4
	subq.w	#1,d4
	bmi.b	sct_cmpw
sct_cmpl:
	cmpm.l	(a5)+,(a3)+
	dbne	d4,sct_cmpl
	bne.b	sct_fill		; same key, same room: build it anew there
sct_cmpw:
	btst	#1,d0
	beq.b	sct_hit
	cmpm.w	(a5)+,(a3)+
	bne.b	sct_fill
sct_hit:
	st	CE_HIT(a4)
	CCM	0
	IFD	BLOCKCHECK
	addq.l	#1,bchk_hits
	lea	bchk_buf,a3
	bsr	sct_call
	lea	bchk_buf,a5
	move.l	CE_RES(a4),a3
	move.w	2(sp),d4		; d1 as passed: the result bytes
	lsr.w	#1,d4
	subq.w	#1,d4
sct_chk:
	cmpm.w	(a5)+,(a3)+
	beq.b	sct_chk1
	addq.l	#1,bchk_diffs
sct_chk1:
	dbf	d4,sct_chk
	ENDC
	bra	sct_ja
	; ---- a new result: its room behind the last block ----
sct_alloc:
	IFD	CCMESS
	movem.l	d0-d2,-(sp)
	exg	d0,d2			; D7 field: the key; width field: source bytes
	move.w	d3,d1			; planes field: the tag
	bsr	ccm_zurueck
	movem.l	(sp)+,d0-d2
	ENDC
	CCM	8
	moveq	#0,d4
	move.w	d0,d4
	moveq	#0,d5
	move.w	d1,d5
	move.l	d4,d0
	add.l	d5,d0			; source copy and result
	bsr	cc_alloc		; destroys d0-d2, a1
	move.l	CE_SETS(a4),d0		; no sets: the copy comes first
	move.l	d0,CE_SRC(a4)
	add.l	d4,d0
	move.l	d0,CE_RES(a4)
	movem.l	(sp),d1-d2		; as passed
	move.w	d4,d0
	; ---- build: key, source copy, result ----
sct_fill:
	CCM	12
	sf	CE_HIT(a4)
	move.l	a0,CE_ADR(a4)
	move.l	d2,CE_D7(a4)
	move.w	d3,CE_PLANES(a4)
	move.w	d0,CE_WIDTH(a4)
	move.w	d1,CE_BLOCKS(a4)
	move.l	a0,a5
	move.l	CE_SRC(a4),a3
	move.w	d0,d4
	lsr.w	#2,d4
	subq.w	#1,d4
	bmi.b	sct_cpyw
sct_cpyl:
	move.l	(a5)+,(a3)+
	dbf	d4,sct_cpyl
sct_cpyw:
	btst	#1,d0
	beq.b	sct_cpyd
	move.w	(a5)+,(a3)+
sct_cpyd:
	move.l	CE_RES(a4),a3
	bsr	sct_call
sct_ja:
	move.l	CE_RES(a4),a3
	moveq	#0,d0			; Z: a3 holds the result
	bra.b	sct_aus
	ENDC	; NO_BLOCKCACHE
sct_no:
	moveq	#-1,d0			; N: not cached
sct_aus:
	movem.l	(sp)+,d1-d7/a0-a2/a4-a6
	tst.l	d0
	rts

	IFND	NO_BLOCKCACHE
; sct_call -- the caller's converter into a3, with the caller's registers.
; Keeps a4.
sct_call:
	move.l	a4,-(sp)
	move.l	a3,-(sp)
	movem.l	3*4(sp),d1-d7/a0-a2/a4-a6 ; as passed (a3, a4, return above)
	move.l	(sp)+,a3
	jsr	(a1)
	move.l	(sp)+,a4
	rts
	ENDC

; sbc_convert -- the lines of a block into a buffer, gapless (d3*8 bytes a
; line), with the sets in sbc_now.  IN: a0 = source, a1 = buffer, d3..d7 as
; sbc_slot.  Destroys d0-d2, a0-a3.
sbc_convert:
	move.l	a0,a3
	lea	sbc_now,a0
	move.w	d5,d2
	mulu.w	d6,d2
	add.w	d2,d2			; next source line: d5 plane lines
	move.w	d3,d1
	lsl.w	#3,d1			; next buffer line
	move.w	d7,d0
sbc_czeile:
	move.l	(a0),a2
	addq.l	#6,a0
	lea	ST_TAB2(a2),a2
	bsr	St_zeile_amiga
	add.w	d2,a3
	add.w	d1,a1
	dbf	d0,sbc_czeile
	rts

; ***************************************************************************
; Nachreichen: eine Palette, die erst nach dem Zeichnen kommt (Erkenntnis 241)
;
; Thalions Ereignisbild (ShowPicTxt_Mod, auch GameOver_Mod) zeigt den
; unteren Teil mit der Palette in Batch: `R_palette Middle_Y+1,Batch ; !!!`.
; Gezeichnet werden Layout, Kaesten und Bild aber, **bevor** Thalion die
; Palette nach Batch kopiert (EVENTS.S ShowPicTxt_ModInit).  Amiga und
; Falcon schreiben Farbnummern, denen ist das gleich.  Der ST setzt beim
; Zeichnen Nummer -> Register mit der Tabelle der Palette, die gerade in
; Batch steht, und das war eine alte: das Bild kam gelb und blau (Nutzer,
; 2026-10-04, Savestate).  Umrechnen geht danach nicht mehr, die Tabelle
; legt mehrere Nummern auf ein Register.
;
; Darum: Solange ein Platz der Liste Batch traegt und sich deren Inhalt
; noch nicht geaendert hat, schreiben Pub_zeilen und Box_fuellen mit,
; was sie in diesen Platz zeichnen, die Quelle als Abschrift.  Aendert sich
; der Inhalt, zeichnet St_stand alles noch einmal, mit der neuen Tabelle,
; in beide Schirme.  Danach wird nicht mehr mitgeschrieben, bis die Liste
; wechselt.  Thalions Code bleibt unberuehrt.
;
; Ein Satz in st_nr_puffer:
;   .l Laenge des Satzes, .w Art (1 Pub_zeilen, 2 Box_fuellen),
;   .l Ziel minus Work_screen, dann je Art:
;   1: .w a2, d5, d6, .l d7, .w bl_anzahl, die Quelle   (Kopf 22 Byte)
;   2: .w d0, d2, d3, a2, .l a3                          (Kopf 22 Byte)
; Was Masked_icon zeichnet, wird nicht mitgeschrieben (angenommen: vor
; dem Fuellen von Batch zeichnet Thalion dort nichts Maskiertes).
; ***************************************************************************

; St_nr_stand -- aus St_stand, nachdem die Plaetze stehen.  Alle Register
; bleiben.
St_nr_stand:
	movem.l	d0-d2/a0,-(sp)
	move.w	st_nr_neu,d0
	bmi	snrs_aus		; kein Platz mit Batch
	tst.b	st_hilfs_flag
	bne	snrs_out		; Hilfsschirm: beim naechsten Mal
	mulu.w	#PL_SZ,d0
	lea	st_pl,a0
	add.w	d0,a0
	move.l	PL_EINTRAG(a0),d0
	move.w	PL_GEN(a0),d1
	move.l	st_nr_lneu,d2
	tst.w	st_nr_zustand
	beq	snrs_beginn
	cmp.l	st_nr_liste,d2
	bne	snrs_beginn		; eine andere Liste: von vorn
	cmp.w	#1,st_nr_zustand
	bne	snrs_out		; fertig oder voll
	cmp.l	st_nr_eintrag,d0
	bne	snrs_neu
	cmp.w	st_nr_gen,d1
	beq	snrs_out
snrs_neu:
	tst.l	st_nr_laenge
	beq	snrs_merken		; noch nichts gezeichnet: weiter mitschreiben
	st	st_nr_jetzt
	move.w	#2,st_nr_zustand
	bra	snrs_merken
snrs_beginn:
	move.w	#1,st_nr_zustand
	move.l	d2,st_nr_liste
	clr.l	st_nr_laenge
	move.w	PL_ZEILE(a0),st_nr_zeile
snrs_merken:
	move.l	d0,st_nr_eintrag
	move.w	d1,st_nr_gen
	bra	snrs_out
snrs_aus:
	clr.w	st_nr_zustand
	clr.l	st_nr_laenge
snrs_out:
	movem.l	(sp)+,d0-d2/a0
	rts

; St_nr_pub -- aus Pub_zeilen, mit dessen Eingaben.  Alle Register
; bleiben.
St_nr_pub:
	movem.l	d0-d3/a0-a1/a3,-(sp)
	tst.b	st_nr_aktiv
	bne	snrp_out
	tst.b	st_hilfs_flag
	bne	snrp_out
	move.w	a2,d0			; letzte Zeile im Platz mit Batch?
	add.w	d7,d0
	cmp.w	st_nr_zeile,d0
	blt	snrp_out
	; Laenge der Quelle in Worten: bis zum letzten sichtbaren Block der
	; letzten Ebene der letzten Zeile, nicht weiter
	move.w	d5,d0
	mulu.w	d6,d0			; Worte je Zeile
	moveq	#0,d1
	move.w	d7,d1
	mulu.w	d0,d1			; ganze Zeilen davor
	move.w	d5,d0
	subq.w	#1,d0
	mulu.w	d6,d0
	add.l	d0,d1
	moveq	#0,d0
	move.w	bl_anzahl,d0
	add.l	d0,d1			; d1 = Worte
	move.l	d1,d2
	add.l	d2,d2
	add.l	#22,d2			; d2 = Laenge des Satzes
	bsr	snr_platz		; a3 = Satz, oder voll
	bcs.b	snrp_out
	move.l	d2,(a3)+
	move.w	#1,(a3)+
	move.l	a1,d0
	sub.l	Work_screen,d0
	move.l	d0,(a3)+
	move.w	a2,(a3)+
	move.w	d5,(a3)+
	move.w	d6,(a3)+
	move.l	d7,(a3)+
	move.w	bl_anzahl,(a3)+
	bra.b	snrp_k
snrp_l:	move.w	(a0)+,(a3)+
snrp_k:	subq.l	#1,d1
	bpl.b	snrp_l
	addq.w	#1,Data_change_count		; der Puffer ist Quelle fuer St_kachel
snrp_out:
	movem.l	(sp)+,d0-d3/a0-a1/a3
	rts

; St_nr_box -- aus Box_fuellen, mit dessen Eingaben.  Alle Register
; bleiben.
St_nr_box:
	movem.l	d1-d2/a3,-(sp)
	tst.b	st_nr_aktiv
	bne.b	snrb_out
	tst.b	st_hilfs_flag
	bne.b	snrb_out
	move.w	a2,d1
	add.w	d3,d1
	cmp.w	st_nr_zeile,d1
	blt.b	snrb_out
	move.l	a3,-(sp)
	moveq	#22,d2
	bsr	snr_platz
	bcs.b	snrb_voll
	move.l	d2,(a3)+
	move.w	#2,(a3)+
	move.l	a0,d1
	sub.l	Work_screen,d1
	move.l	d1,(a3)+
	move.w	d0,(a3)+
	move.l	8(sp),d1		; d2 vom Aufrufer (unter a3 und d1)
	move.w	d1,(a3)+
	move.w	d3,(a3)+
	move.w	a2,(a3)+
	move.l	(sp),(a3)+		; a3 vom Aufrufer
snrb_voll:
	addq.l	#4,sp
snrb_out:
	movem.l	(sp)+,d1-d2/a3
	rts

; Platz fuer d2.l Byte in st_nr_puffer.  OUT: a3 = Satz, st_nr_laenge
; schon erhoeht; Carry: voll, dann wird nicht mehr nachgereicht.
snr_platz:
	move.l	st_nr_laenge,a3
	add.l	d2,a3
	cmpa.l	#ST_NR_GROESSE,a3
	bhi.b	snrpl_voll
	move.l	a3,st_nr_laenge
	sub.l	d2,a3
	add.l	#st_nr_puffer,a3
	andi.b	#$FE,ccr		; Carry aus
	rts
snrpl_voll:
	move.w	#3,st_nr_zustand
	ori.b	#1,ccr
	rts

; St_nr_zeichnen -- alles Mitgeschriebene noch einmal, in Off_screen und
; Schirm_vorn.  Aus St_stand, wenn Plaetze und Tabellen neu stehen.  Die
; Aufrufe darin finden St_zeilen_pruefen auf dem Stand (der Stempel ist
; schon gesetzt) und schreiben nicht mit (st_nr_aktiv).  Alle Register
; bleiben.
St_nr_zeichnen:
	movem.l	d0-d7/a0-a6,-(sp)
	sf	st_nr_jetzt
	st	st_nr_aktiv
	move.w	bl_anzahl,-(sp)
	lea	st_nr_puffer,a6
	move.l	a6,a5
	add.l	st_nr_laenge,a5
snrz_satz:
	cmpa.l	a5,a6
	bcc.b	snrz_fertig
	move.l	Off_screen,d1
	bsr.b	snrz_einer
	move.l	Schirm_vorn,d1
	cmp.l	Off_screen,d1
	beq.b	snrz_weiter
	bsr.b	snrz_einer
snrz_weiter:
	add.l	(a6),a6
	bra.b	snrz_satz
snrz_fertig:
	move.w	(sp)+,bl_anzahl
	sf	st_nr_aktiv
	clr.l	st_nr_laenge
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Ein Satz (a6) in den Schirm d1.
snrz_einer:
	cmp.w	#1,4(a6)
	bne.b	snrz_box
	move.l	d1,a1
	add.l	6(a6),a1
	move.w	10(a6),a2
	move.w	12(a6),d5
	move.w	14(a6),d6
	move.l	16(a6),d7
	move.w	20(a6),bl_anzahl
	lea	22(a6),a0
	bra	Pub_zeilen
snrz_box:
	move.l	d1,a0
	add.l	6(a6),a0
	move.w	10(a6),d0
	move.w	12(a6),d2
	move.w	14(a6),d3
	move.w	16(a6),a2
	move.l	18(a6),a3
	bra	Box_fuellen

; ***************************************************************************
; St_kachel -- ein Symbol Thalions (ein Block breit, sechzehn Zeilen, je
; Zeile d5 Ebenenworte) im Schirmformat, aus dem Kachelspeicher.
;   IN : a0 = Quelle, a2 = ST_TAB2 des Satzes, d4.w = Versatzbits (nur die
;        Ebenen ab d5), d5.w = Ebenen der Quelle
;   OUT: a3 = 16 Zeilen zu vier Worten (128 Byte), dahinter 16 Maskenworte
;        (1 = durchsichtig).  Alle uebrigen Register bleiben.  Der Inhalt
;        gilt bis zum naechsten Aufruf.
;
; **Tempo (P3): jedes Symbol nur einmal umsetzen** (Nutzer, 2026-10-01:
; zur Laufzeit, in unserer Hardwareschicht).  Die Karte zeichnet Thalion
; in jedem Bild ganz neu, rund 160 Symbole; umgesetzt kostete das rund
; 28 VBL je Bild.  Ein Platz in st_kachel haelt Quelle, Tabelle, ihren Bau,
; Versatz, Ebenen und eine Pruefsumme der Quelle, dazu das Ergebnis.
; Gefunden wird er ueber die Quelladresse.
;
; **Neue Grafik an alter Adresse: der Ladestand** (P5, Nutzer 2026-10-03).
; Laedt Thalion einen anderen Kachelsatz in denselben Speicher, stimmt die
; Adresse, der Inhalt nicht.  Bis P4 fing das eine Pruefsumme (erstes
; Langwort jeder zweiten Zeile), 7,7 % der Zeit auf der Karte und dabei
; nicht sicher.  Jetzt zaehlt Data_change_count bei allem, was Grafik in den
; Speicher bringt: Speicher holen (MEMORY.S), Datei lesen, Entpacken
; (FILES_SUP.S), Hintergrund sichern (Get_block_orig); ein Platz gilt nur mit
; dem Stand, unter dem er gebaut wurde.  Auf der Karte kommt keins davon
; vor (Messung: kein Aufruf in 500 VBL Laufen).
;
; Dazu je Zeile die Maske fuer Masked_icon (P5): ein Bit je Punkt, 1 wo
; das Register 0 ist, also durchsichtig.
;
; **1024 places since 2026-11-20** (was 2048, 384 KB; Falcon Tempo's wish,
; the user's direction: memory used well on a 4 MB STE).  Measured in
; Hatari (STE 8 MHz, EmuTOS, Lyramion and Spannenberg): in 3D nothing calls
; St_kachel; the 2D map standing has no miss at 1024 places (340 in 300 VBL
; at 512), walking draws 205 frames in 1200 VBL with 1024 and with 2048
; places.  A table that grows from TOS by use was built and dropped: on a
; 4 MB STE it grew while walking and cost about 50 VBL once (rebuilding
; every tile), 196 frames instead of 205, and on 2 MB it did not fit.
; ***************************************************************************
ST_KACHEL_N	= 1024			; Plaetze, Zweierpotenz
KA_QUELLE	= 0			; .l
KA_TAB		= 4			; .l a2
KA_GEN		= 8			; .w ST_GEN der Tabelle
KA_VERS		= 10			; .w
KA_EBENEN	= 12			; .w
KA_LADE		= 14			; .w Data_change_count beim Bau
KA_STAMP	= 16			; .l build number of the slot, never 0 (st_paar)
KA_MIX		= 20			; .w rows neither opaque nor transparent (ST_BLIT)
KA_BILD		= 32			; 16 Zeilen zu vier Worten
KA_MASKE	= KA_BILD+16*8		; 16 Worte
KA_GR		= KA_MASKE+16*2		; 192 Byte

St_kachel:
	; Hit path (2D plan step 1): only d0 is saved, the rest only when the
	; slot is rebuilt.  The key stays complete (finding 271).
	move.l	d0,-(sp)
	move.l	a0,d0
	lsr.l	#5,d0
	and.w	#ST_KACHEL_N-1,d0
	mulu.w	#KA_GR,d0
	lea	st_kachel,a3
	add.l	d0,a3
	cmpa.l	KA_QUELLE(a3),a0
	bne.b	ska_neu
	cmpa.l	KA_TAB(a3),a2
	bne.b	ska_neu
	move.w	ST_GEN-ST_TAB2(a2),d0	; Bau des Satzes
	cmp.w	KA_GEN(a3),d0
	bne.b	ska_neu
	cmp.w	KA_VERS(a3),d4
	bne.b	ska_neu
	cmp.w	KA_EBENEN(a3),d5
	bne.b	ska_neu
	move.w	Data_change_count,d0
	cmp.w	KA_LADE(a3),d0
	bne.b	ska_neu
	lea	KA_BILD(a3),a3
	move.l	(sp)+,d0
	rts
ska_neu:
	movem.l	d0-d7/a0-a2/a4,-(sp)	; d0 again: register_pruefen.py reads this list
	move.l	a3,a4
	move.l	a0,KA_QUELLE(a4)
	move.l	a2,KA_TAB(a4)
	move.w	ST_GEN-ST_TAB2(a2),KA_GEN(a4)
	move.w	d4,KA_VERS(a4)
	move.w	d5,KA_EBENEN(a4)
	move.w	Data_change_count,KA_LADE(a4)
	addq.l	#1,st_ka_marke
	move.l	st_ka_marke,KA_STAMP(a4)
	IFND	NO_TILEPAIRS
	tst.b	st_tp_offen		; the underlay's slot may be this one:
	beq.b	ska_frei		; one held back goes to the screen first
	bsr	st_tp_nachholen
ska_frei:
	clr.l	st_tp_ziel
	ENDC
	; ---- umsetzen: sechzehn Zeilen, ein Block ----
	move.l	a0,a3
	lea	KA_BILD(a4),a1
	moveq	#1,d6			; ein Block: Ebenenworte liegen nebeneinander
	moveq	#1,d3
	moveq	#16-1,d7
	move.w	d5,d2
	add.w	d2,d2			; naechste Quellzeile: d5 Worte
ska_zeile:
	bsr	St_zeile_amiga
	addq.l	#8,a1
	add.w	d2,a3
	dbf	d7,ska_zeile
	; ---- die Masken: 1 = Register 0 ----
	lea	KA_BILD(a4),a1
	lea	KA_MASKE(a4),a3
	moveq	#16-1,d7
	IFD	ST_BLIT
	moveq	#0,d6			; mixed rows (st_maskiert_16)
	ENDC
ska_maske:
	movem.w	(a1)+,d0-d3
	or.w	d1,d0
	or.w	d2,d0
	or.w	d3,d0
	not.w	d0
	move.w	d0,(a3)+
	IFD	ST_BLIT
	beq.b	skm_rein		; opaque
	cmp.w	#-1,d0
	beq.b	skm_rein		; transparent
	addq.w	#1,d6
skm_rein:
	ENDC
	dbf	d7,ska_maske
	IFD	ST_BLIT
	move.w	d6,KA_MIX(a4)
	ENDC
	lea	KA_BILD(a4),a3
	movem.l	(sp)+,d0-d7/a0-a2/a4
	move.l	(sp)+,d0
	rts

; ST_KACHEL_FAST Dn -- St_kachel's hit inline (2026-11-20; Unmasked_icon,
; Masked_icon): the same slot and key, the slot by shifts instead of mulu;
; on a miss St_kachel itself.  IN as St_kachel; OUT a3 = KA_BILD of the
; slot.  Dn is taken, all else is preserved.
	IFNE	KA_GR-192
	FAIL	"ST_LIB.S: ST_KACHEL_FAST takes KA_GR = 64 + 128"
	ENDC
	IFGT	ST_KACHEL_N-1024
	FAIL	"ST_LIB.S: ST_KACHEL_FAST takes the slot from a0's low word"
	ENDC
ST_KACHEL_FAST	MACRO
	moveq	#0,\1
	move.w	a0,\1
	add.w	\1,\1
	and.w	#(ST_KACHEL_N-1)<<6,\1	; ((a0>>5) & (N-1)) * 64
	lea	st_kachel,a3
	add.l	\1,a3
	add.l	\1,\1
	add.l	\1,a3			; + *128: the slot
	cmpa.l	KA_QUELLE(a3),a0
	bne.b	skf_neu\@
	cmpa.l	KA_TAB(a3),a2
	bne.b	skf_neu\@
	move.w	ST_GEN-ST_TAB2(a2),\1
	cmp.w	KA_GEN(a3),\1
	bne.b	skf_neu\@
	cmp.w	KA_VERS(a3),d4
	bne.b	skf_neu\@
	cmp.w	KA_EBENEN(a3),d5
	bne.b	skf_neu\@
	move.w	Data_change_count,\1
	cmp.w	KA_LADE(a3),\1
	beq.b	skf_ok\@
skf_neu\@:
	bsr	St_kachel
	bra.b	skf_da\@
skf_ok\@:
	lea	KA_BILD(a3),a3
skf_da\@:
	ENDM

; ***************************************************************************
; Quelle_aufweiten -- Quelle_aufweiten des ST, derselbe Vertrag:
;   IN : a0 = Quelle (Amiga-Format), d1 = Y, d4 = Farbversatz, d5 = Ebenen,
;        d6 = Bloecke, d7 = Zeilen
;   OUT: a0 = pmo_puffer (Schirmformat, vier Ebenen) oder 0.  Alle
;        uebrigen Register bleiben.
; ***************************************************************************
Quelle_aufweiten:
	movem.l	d0-d7/a1-a5,-(sp)
	move.w	d6,d0
	mulu.w	d7,d0
	mulu.w	#TROW,d0
	cmp.l	#PMO_MAX,d0
	bhi	sqa_zuviel
	moveq	#-1,d0			; Versatzbits: von d5 bis zur Amiga-Tiefe
	lsl.w	d5,d0
	and.w	#(1<<Data_depth)-1,d0
	and.w	d4,d0
	move.w	d0,d4
	move.w	d6,d3			; alle Bloecke
	subq.w	#1,d7
	bmi.b	sqa_fertig
	bsr	St_zeilen_pruefen
	IFND	NO_BLOCKCACHE
	; ---- Tempo (combat, 2026-11-13): from the central block cache (see
	; St_block_cache), copied to pmo_puffer, so the contract stays ----
	move.w	d1,a2			; first line
	swap	d7
	move.w	d4,d7
	swap	d7			; offset bits<<16 + lines-1
	IFD	CCMESS
	move.w	#24,ccm_wer
	ENDC
	bsr	sbc_slot
	bne.b	sqa_live
	lea	pmo_puffer,a1
	move.w	sbc_skip,a2		; behind each line (a part, sbc_part)
	move.w	d7,d1			; lines-1
sqa_kzeile:
	move.w	d3,d0
	add.w	d0,d0			; 2 longs a block
	subq.w	#1,d0
sqa_kopie:
	move.l	(a3)+,(a1)+
	dbf	d0,sqa_kopie
	adda.w	a2,a3
	dbf	d1,sqa_kzeile
	bra.b	sqa_fertig
sqa_live:
	move.w	a2,d1
	ENDC
	move.l	a0,a3
	lea	pmo_puffer,a1
	move.w	d1,d2
sqa_zeile:
	move.w	d2,d0
	bsr	St_zeilensatz_schnell
	lea	ST_TAB2(a0),a2
	bsr	St_zeile_amiga
	move.w	d5,d0
	mulu.w	d6,d0
	add.l	d0,a3
	add.l	d0,a3
	move.w	d6,d0
	mulu.w	#TROW,d0
	add.l	d0,a1
	addq.w	#1,d2
	dbf	d7,sqa_zeile
sqa_fertig:
	lea	pmo_puffer,a0
	bra.b	sqa_out
sqa_zuviel:
	sub.l	a0,a0
sqa_out:
	movem.l	(sp)+,d0-d7/a1-a5
	rts

; ***************************************************************************
; Get_block_orig -- Get_block des ST fuer d5 < SCHIRM_FORMAT (Amiga-Format).
;   IN : a0 = Ziel, d0/d1 = linke obere Ecke (x Vielfaches von 16),
;        d5 = Ebenen des Ziels, d6 = Bloecke, d7 = Zeilen
;   Alle Register bleiben.
;
; Je Punkt Register r -> Farbe Rep[r] der Bildzeile; davon die unteren d5
; Bits in die Ebenenzeilen, Zeile fuer Zeile, darin Ebene fuer Ebene.
;
; Fewer than five planes (finding 400): Thalion puts such a block back with
; the colour offset d4 = 32 - 2^d5, the top of the palette.  The only caller,
; Get_tactic_window in COMBAT/TACTIC.S, saves with d5 = 3, and
; Draw_tactic_window puts it back with d4 = 24.  Rep[r] is the lowest colour
; of the group, so it may lie below that range: register 4 of Tactic_pal
; holds colours 23 and 28; Rep gave 23, its three bits 7 came back as
; colour 31, and the tactic field turned light beige.  So for d5 < 5 a
; register takes a colour of 32 - 2^d5 .. 31 when one of them is in its
; group (sgb_rep); 24 + (c & 7) is then c again, in the same register.
; Built once per set, not per line.
; ***************************************************************************
Get_block_orig:
	addq.w	#1,Data_change_count		; neuer Inhalt im Ziel (St_kachel)
	movem.l	d0-d7/a0-a6,-(sp)
	clr.l	sgb_satz		; sgb_rep is built anew in each call
	move.w	d5,sgb_tiefe
	move.w	d6,d2
	add.w	d2,d2
	move.w	d2,sgb_schritt		; Abstand zweier Ebenenzeilen im Ziel
	move.l	a0,a5			; a5 = Zielzeile
	move.w	d1,sgb_zeile
	lsr.w	#4,d0
	move.l	Work_screen,a1
	mulu.w	#SCRROW,d1
	add.l	d1,a1
	mulu.w	#TROW,d0
	add.l	d0,a1			; a1 = Schirmzeile, erster Block
	subq.w	#1,d7
	bmi	sgb_out
	move.w	d7,sgb_rest		; d7 braucht die Punktschleife
	bsr	St_zeilen_pruefen
sgb_zeile_lauf:
	move.w	sgb_zeile,d0
	bsr	St_zeilensatz_schnell
	lea	ST_REP(a0),a4		; a4 = Rep
	cmp.w	#5,sgb_tiefe
	bcc.b	sgb_rep_da		; five planes: any colour of the group
	lea	sgb_rep,a4
	cmp.l	sgb_satz,a0
	beq.b	sgb_rep_da		; same set as the line before
	move.l	a0,sgb_satz
	move.l	ST_REP(a0),(a4)		; start from Rep
	move.l	ST_REP+4(a0),4(a4)
	move.l	ST_REP+8(a0),8(a4)
	move.l	ST_REP+12(a0),12(a4)
	moveq	#1,d7
	move.w	sgb_tiefe,d0
	lsl.w	d0,d7			; 2^d5
	moveq	#32,d0
	sub.w	d7,d0			; the first colour of the range
sgb_rep_c:
	moveq	#0,d1
	move.b	ST_TAB(a0,d0.w),d1
	move.b	d0,0(a4,d1.w)		; register -> a colour of the range
	addq.w	#1,d0
	cmp.w	#32,d0
	bcs.b	sgb_rep_c
sgb_rep_da:
	move.l	a1,a2			; Schirmblock
	move.l	a5,a3			; Zielspalte, Ebene 0
	move.w	d6,d4
	subq.w	#1,d4
	bmi	sgb_naechste
	move.w	d4,sgb_n
sgb_block:
	; ---- Durchgang 1: sechzehn Punkte -> Farben in sgb_punkte ----
	move.w	(a2)+,d0
	move.w	(a2)+,d1
	move.w	(a2)+,d2
	move.w	(a2)+,d3
	lea	sgb_punkte,a6
	moveq	#15,d7
sgb_p1:	moveq	#0,d5
	add.w	d3,d3
	addx.w	d5,d5
	add.w	d2,d2
	addx.w	d5,d5
	add.w	d1,d1
	addx.w	d5,d5
	add.w	d0,d0
	addx.w	d5,d5			; r
	move.b	0(a4,d5.w),(a6)+	; n = Rep[r]
	dbf	d7,sgb_p1
	; ---- Durchgang 2: Farben -> fuenf Ebenenworte ----
	lea	sgb_punkte,a6
	moveq	#15,d7
sgb_p2:	move.b	(a6)+,d5
	lsr.b	#1,d5
	addx.w	d0,d0
	lsr.b	#1,d5
	addx.w	d1,d1
	lsr.b	#1,d5
	addx.w	d2,d2
	lsr.b	#1,d5
	addx.w	d3,d3
	lsr.b	#1,d5
	addx.w	d4,d4
	dbf	d7,sgb_p2
	; ---- die unteren sgb_tiefe Ebenen ablegen ----
	move.l	a3,a6
	move.w	sgb_schritt,d7
	move.w	sgb_tiefe,d5
	move.w	d0,(a6)
	subq.w	#1,d5
	ble.b	sgb_abgelegt
	add.w	d7,a6
	move.w	d1,(a6)
	subq.w	#1,d5
	beq.b	sgb_abgelegt
	add.w	d7,a6
	move.w	d2,(a6)
	subq.w	#1,d5
	beq.b	sgb_abgelegt
	add.w	d7,a6
	move.w	d3,(a6)
	subq.w	#1,d5
	beq.b	sgb_abgelegt
	add.w	d7,a6
	move.w	d4,(a6)
sgb_abgelegt:
	addq.l	#2,a3
	subq.w	#1,sgb_n
	bpl	sgb_block
sgb_naechste:
	move.w	sgb_tiefe,d0		; naechste Zielzeile: d5 Ebenenzeilen
	mulu.w	sgb_schritt,d0
	add.l	d0,a5
	lea	SCRROW(a1),a1
	addq.w	#1,sgb_zeile
	subq.w	#1,sgb_rest
	bpl	sgb_zeile_lauf
sgb_out:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ***************************************************************************
; Masked_icon -- Put_masked_icon des ST, derselbe Vertrag:
;   a0 = Bild (je Zeile d5 Ebenenworte), d0/d1 = Ecke (x Vielfaches von
;   16), d4 = Farbbasis, d5 = Ebenen der Quelle.  Sechzehn Zeilen, ein Block.
;   Alle Register bleiben.
; Die Farbe nimmt den Satz der ersten Zeile (S2; bis S1 die Tabelle von
; Bank 0).  Ein Symbol ueber einer Bereichsgrenze bekommt so unten die
; Register des oberen Bereichs.
;
; Speed (2026-11-20, profile in Hatari: the 2D map standing spends about
; 160 k cycles a frame here, 68 calls): the tile hit and the set of the
; first row inline (ST_KACHEL_FAST, as St_zeilensatz_schnell), and the
; pair of underlay and overlay (st_paar, the switch NO_TILEPAIRS) when
; Thalion's map loop draws this overlay right onto the underlay it has
; just drawn (Unmasked_icon).  Since 2026-11-26 the row's place comes from
; st_zofs instead of a mulu, and an underlay Unmasked_icon held back for
; this overlay is drawn first when the pair is not taken (st_tp_offen).
; ***************************************************************************
Masked_icon:
	movem.l	d0-d2/d4/d6-d7/a0-a4,-(sp)
	ST_ZP_FAST d2
	move.l	a0,a3			; Quelle
	move.l	Work_screen,a4
	and.w	#$FFF0,d0
	lsr.w	#1,d0			; x/16 * TROW
	add.w	d0,a4
	move.w	d1,d0			; S2: der Satz der ersten Zeile, as
	bmi	smk_aussen		; St_zeilensatz_schnell
	cmp.w	#ST_ZEILEN,d0
	bcc	smk_aussen
	add.w	d0,d0
	add.w	d0,d0
	lea	st_zofs,a2
	add.l	0(a2,d0.w),a4		; a4 = Ziel (the row from st_zofs)
smk_drin:
	lea	st_zsatz,a2
	move.l	0(a2,d0.w),a2
	lea	ST_TAB2(a2),a2
	moveq	#-1,d2			; Versatzbits: ab d5, unter 32
	lsl.w	d5,d2
	and.w	#(1<<Data_depth)-1,d2
	and.w	d2,d4
	move.l	a3,a0
	ST_KACHEL_FAST d2		; P3: a3 = sechzehn Zeilen zu vier Worten
	IFND	NO_TILEPAIRS
	move.l	st_tp_ziel,d2		; the underlay just drawn here?
	cmp.l	a4,d2
	bne.b	smk_einzeln
	move.w	Frame_stamp,d2
	cmp.w	st_tp_fs,d2
	bne.b	smk_einzeln		; a VBL or another frame since
	move.l	11*4+12(sp),d2		; behind the movem: Thalion's loop?
	cmp.l	st_tp_rm,d2
	bne.b	smk_einzeln
	jsr	st_paar
	bra.b	smk_out
smk_einzeln:
	tst.b	st_tp_offen		; an underlay held back must come first
	beq.b	smk_mischen
	jsr	st_tp_nachholen
smk_mischen:
	ENDC
	jsr	st_maskiert_16
smk_out:
	movem.l	(sp)+,d0-d2/d4/d6-d7/a0-a4
	rts
smk_aussen:				; first row outside the picture: the place
	move.w	d1,d2			; by mulu, the set of the nearest row
	mulu.w	#SCRROW,d2
	add.l	d2,a4
	moveq	#0,d0
	tst.w	d1
	bmi	smk_drin
	move.w	#(ST_ZEILEN-1)*4,d0
	bra	smk_drin

; ***************************************************************************
; Unmasked_icon -- Put_unmasked_icon of the ST (2D plan step 1, docs/05c),
; the same contract: a0 = icon (Thalion's format), d0.w/d1.w = corner (x
; rounded down to 16), d4.w = colour offset, d5.w = planes of the source.
; All registers are preserved.
;
; The map draws about 160 tiles per frame; on the generic path
; (Put_unmasked_icon -> pub_ohne_ca -> Pub_zeilen -> St_kachel) a tile
; cost 3.1 k cycles, 0.65 k of them the copy (profile 2026-10-21).  This
; entry takes exactly the case the map has: 1..5 planes, x on the screen,
; rows 0..ST_ZEILEN-16 with one set over all sixteen, no late palette
; recording (finding 241).  Everything else goes to sui_allgemein with the
; registers as received.  The result is that of the generic tile path.
;
; Since 2026-11-20 the tile hit is inline (ST_KACHEL_FAST) and the row's
; address comes from st_zofs.  Called from Thalion's map loop, it also
; leaves the tile for the overlay that may follow (st_tp_ziel, st_paar).
;
; **Held back (2026-11-26):** when the overlay does follow, st_paar writes
; all sixteen rows of the place, so the underlay's own copy was written
; for nothing (half the places of a frame, about 37 k cycles).  Behind the
; call Thalion's loop tests the overlay word of the place (a2) and its
; status bits (a5, Overlay_in_sky_bit); st_tp_suchen checks those words in
; Thalion's code and takes the bit.  The same test here, on Thalion's
; registers as they reach this entry: if the overlay follows, the copy
; waits (st_tp_offen).  It goes to the screen in st_tp_nachholen whenever
; the pair is not drawn: Masked_icon without the pair, a tile slot rebuilt
; (St_kachel), the next Unmasked_icon.  Between the two calls Thalion runs
; only Get_icon_frame_address, which draws nothing.
; ***************************************************************************
Unmasked_icon:
	IFND	NO_TILEPAIRS
	tst.b	st_tp_offen		; an underlay held back (none expected)
	beq.b	sui_los
	jsr	st_tp_nachholen
sui_los:
	ENDC
	cmp.w	#ST_ZEILEN-16,d1
	bhi	sui_allgemein		; auch negativ
	cmp.w	#SCRW-1,d0
	bhi	sui_allgemein
	tst.w	d5
	beq	sui_allgemein
	cmp.w	#Data_depth,d5
	bhi	sui_allgemein
	movem.l	d0-d2/d4/a1-a3,-(sp)	; a0 stays (ST_KACHEL_FAST, St_kachel)
	ST_ZP_FAST d2
	cmp.w	#1,st_nr_zustand
	beq	sui_zurueck		; mitschreiben: der allgemeine Weg
	move.w	d1,d2
	add.w	d2,d2
	add.w	d2,d2
	lea	st_zsatz,a3
	move.l	0(a3,d2.w),a2
	cmpa.l	15*4(a3,d2.w),a2
	bne	sui_zurueck		; Satzgrenze im Symbol (P5)
	lea	ST_TAB2(a2),a2
	moveq	#-1,d1			; Versatzbits: ab d5, unter 32
	lsl.w	d5,d1
	and.w	#(1<<Data_depth)-1,d1
	and.w	d1,d4
	lea	st_zofs,a1
	move.l	0(a1,d2.w),a1
	add.l	Work_screen,a1
	and.w	#$FFF0,d0
	lsr.w	#1,d0			; x/16 * TROW
	add.w	d0,a1
	ST_KACHEL_FAST d1		; a3 = sechzehn Zeilen zu vier Worten
	IFND	NO_TILEPAIRS
	move.l	7*4+12(sp),d1		; behind the movem: Thalion's loop?
	cmp.l	st_tp_ru,d1		; (st_tp_suchen, from szp_lang)
	bne.b	sui_kein_paar
	move.l	a1,st_tp_ziel
	move.l	a3,st_tp_bild		; the tile's rows
	move.w	Frame_stamp,st_tp_fs
	move.w	st_tp_bit,d2		; Thalion's test that follows, with
	bmi.b	sui_kopie		; Thalion's registers (st_tp_suchen)
	move.l	5*4(sp),a2		; a2: this place's overlay word
	move.w	(a2),d1
	beq.b	sui_kopie		; no overlay
	lsl.w	#3,d1
	move.l	-8+2(a5,d1.w),d1	; a5: the icon data, its status bits
	btst	d2,d1
	bne.b	sui_kopie		; in the sky: drawn later, not here
	st	st_tp_offen		; the overlay comes next: st_paar draws both
	movem.l	(sp)+,d0-d2/d4/a1-a3
	rts
sui_kein_paar:
	clr.l	st_tp_ziel
sui_kopie:
	ENDC
ZN	SET	0
	REPT	16
	move.l	(a3)+,ZN*SCRROW(a1)
	move.l	(a3)+,ZN*SCRROW+4(a1)
ZN	SET	ZN+1
	ENDR
	movem.l	(sp)+,d0-d2/d4/a1-a3
	rts
sui_zurueck:
	movem.l	(sp)+,d0-d2/d4/a1-a3
sui_allgemein:
	IFND	NO_TILEPAIRS
	clr.l	st_tp_ziel
	ENDC
	; The generic body behind the hook in Put_unmasked_icon (LIBRARY.S).
	jmp	pui_allgemein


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
	IFD	ZEIGER_VCHECK
	addq.l	#1,szc_pcv
	ENDC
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
	IFD	ZEIGER_VCHECK
	addq.l	#1,szc_quer
	ENDC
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
	IFD	ZEIGER_VCHECK
	; The reference, the way before: Zeiger_bild, then zvs_schieben
	; (LIBRARY.S) into szc_ref; any difference counts in szc_diff.
	move.l	a0,-(sp)		; the answer
	addq.l	#1,szc_n
	move.l	8(sp),d1		; d1 as it came
	bsr	Zeiger_bild
	lea	szc_ref,a1
	bsr	zvs_schieben
	lea	szc_ref,a0
	move.l	(sp),a1
	moveq	#MPTR_H*2*TROW/4-1,d0
szc_v:	cmpm.l	(a0)+,(a1)+
	dbne	d0,szc_v
	beq.b	szc_gleich
	addq.l	#1,szc_diff
szc_gleich:
	move.l	(sp)+,a0
	ENDC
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
	IFD	ZEIGER_VCHECK
	addq.l	#1,szc_bau
	ENDC
	move.l	a0,-(sp)		; shifted as zvs_schieben does
	move.w	d0,d4
	lsl.w	#7,d4			; * MPTR_H*8
	lea	st_zg_bilder,a3
	add.w	d4,a3
	moveq	#MPTR_H-1,d5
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
	move.l	(sp)+,a0
	lea	st_zg_vda,a3
	st	0(a3,d6.w)		; only now: the VBL may come in between
szl_raus:
	rts
	ENDC

; ***************************************************************************
; st_rl -- die Rasterliste, die gilt: die des obersten Moduls, sonst die des
; naechsten darunter, das eine hat (Erkenntnis 264, wie Farbbank).
;   OUT: d0 = Rasterliste oder 0.  Alle uebrigen Register bleiben.
; ***************************************************************************
st_rl:
	move.l	a0,-(sp)
	move.l	Module_Sp,d0
	beq.b	srl_out
	move.l	d0,a0
srl_modul:
	move.l	Raster_list_ptr(a0),d0
	bne.b	srl_out
	lea	-Module_data_size(a0),a0	; das Modul darunter
	cmpa.l	#ModStack_start,a0
	bcc.b	srl_modul
	moveq	#0,d0
srl_out:
	move.l	(sp)+,a0
	rts

; a0 = Eintrag, a1 = Palette.  Z gesetzt, wenn gleich.  Alle Register bleiben.
St_gleich:
	movem.l	a2-a3,-(sp)
	move.l	a0,a2
	move.l	a1,a3
	REPT	15			; P4: ohne Schleife
	cmpm.l	(a2)+,(a3)+
	bne.b	stg_raus
	ENDR
	cmpm.l	(a2)+,(a3)+
stg_raus:
	movem.l	(sp)+,a2-a3		; movem laesst die Bedingungen stehen
	rts

; ***************************************************************************
; **DEVIATION (goal 2) D1: precomputed palettes.**
;
; St_bauen needs about one second on 8 MHz for every palette it has not
; seen.  The build therefore reduces every palette the game puts into a
; raster list (Palettes.amb, Main_pal, Tactic_pal, Automap_pal, the combat
; palettes) the same way and writes the result into STPAL.DAT
; (tools/st_palettes.py build); hand corrections come from
; tools/st_palettes.txt.  The ST loads the file once at start; a palette
; found there costs a copy instead of St_bauen.  Thalion's colours still
; come from the original files at run time; the file is only the key to
; find an entry.  Without the file, or for a palette not in it (a fade
; in between, another game version), St_bauen computes as before.
;
; One entry (STP_GROESSE bytes, big-endian, written by the tool):
;   32 words  the palette as Thalion has it (the key)
;   32 bytes  colour -> register (ST_TAB)
;   16 bytes  register -> representative colour (ST_REP)
;   16 words  register values on the STE, $0RGB, 0..15 per channel
;   16 words  register values on the plain ST, on the same scale (the ST
;             shows the upper three bits of each channel)
; In front an 8 byte header: "STP1", .w entries, .w STP_GROESSE.
; ***************************************************************************
STP_KOPF = 8
STP_TAB	= 64
STP_REP	= 96
STP_STE	= 112
STP_ST	= 144
STP_GROESSE = 176		; ENTRY_SIZE in tools/st_palettes.py
STP_MAX	= 112			; MAX_ENTRIES in tools/st_palettes.py

	IFNE	STP_REP-STP_TAB-ST_REP
	FAIL	"St_from_file copies ST_TAB and ST_REP in one go"
	ENDC

; St_load_palettes -- read STPAL.DAT next to the game files (Datei_name puts
; AMBFILES\ in front when the folder is there).  Open_screen (ST.S) calls it
; once.  A missing, short or foreign file leaves stp_anzahl at 0: then
; St_bauen computes every palette.  All registers are kept.
St_load_palettes:
	movem.l	d0-d4/a0,-(sp)
	clr.w	stp_anzahl
	lea	stp_name,a0
	moveq	#0,d1			; number 0: the name is in a0
	jsr	Datei_name		; FILES_SUP.S
	clr.w	-(sp)			; Fopen(name, read)
	move.l	a0,-(sp)
	move.w	#Fopen,-(sp)
	Gemdos
	addq.l	#8,sp
	tst.l	d0
	bmi.b	slp_out
	move.w	d0,d3
	pea	stp_puffer		; Fread(handle, all that fits, buffer)
	move.l	#STP_KOPF+STP_GROESSE*STP_MAX,-(sp)
	move.w	d3,-(sp)
	move.w	#Fread,-(sp)
	Gemdos
	lea	12(sp),sp
	move.l	d0,d4			; bytes read (negative: error)
	move.w	d3,-(sp)		; Fclose(handle)
	move.w	#Fclose,-(sp)
	Gemdos
	addq.l	#4,sp
	lea	stp_puffer,a0
	cmp.l	#'STP1',(a0)
	bne.b	slp_out
	cmp.w	#STP_GROESSE,6(a0)
	bne.b	slp_out
	moveq	#0,d0
	move.w	4(a0),d0
	cmp.w	#STP_MAX,d0
	bhi.b	slp_out
	mulu.w	#STP_GROESSE,d0
	addq.l	#STP_KOPF,d0
	cmp.l	d4,d0			; all entries read?
	bgt.b	slp_out
	move.w	4(a0),stp_anzahl
slp_out:
	movem.l	(sp)+,d0-d4/a0
	rts

	SECTION	Fast_DATA,data
stp_name:	dc.b	"STPAL.DAT",0
	even
; Unmasked_icon: the offset of each screen row (2026-11-20, for mulu)
st_zofs:
ZN	SET	0
	REPT	ST_ZEILEN
	dc.l	ZN*SCRROW
ZN	SET	ZN+1
	ENDR
; Drogen_farben: a value -9..22 clipped to 0..15 as the STE's nibble (32
; bytes, from sdf_tab+9 indexed by the value), then the nibble as 0..15.
sdf_tab:	dc.b	0,0,0,0,0,0,0,0,0
		dc.b	0,8,1,9,2,10,3,11,4,12,5,13,6,14,7,15
		dc.b	15,15,15,15,15,15,15
		dc.b	0,2,4,6,8,10,12,14,1,3,5,7,9,11,13,15
	even
; The sky of 3D cities (st_regs_bauen): 0 keeps it flat, else the number
; of steps over the lines that show (at most one a line, SKY_MAX).  Read
; whenever the list for Timer B is built, so a new value holds from the
; next one on (entering a map, a light level, a fade).  8 for the STE at
; 8 MHz (user, 2026-11-19, after main's measuring: +0.19..0.30 VBL a 3D
; frame); main sets it per machine and from AMBER.INF later.
Sky_steps:	dc.w	8
sky_nib:	dc.b	0,1,1,2,1,2,2,3,1,2,2,3,2,3,3,4	; points in a nibble
	even
sky_eins:	dcb.w	SKY_MAX,1	; sky_mittel: a step none of whose lines shows
	SECTION	Program,code

; St_from_file -- fill entry a0 for palette a1 from STPAL.DAT.
;   OUT: Z set if the file has it.  All registers are kept.
;
; First the palette exactly as it is.  Then, for Current_pal on a 3D map,
; its bright form: Thalion dims colours 0..15 from Backup_pal into
; Current_pal (Set_D3_light_level, Set_C3_light_level) and leaves 16..31,
; so Backup_pal plus Current_pal 16..31 is the palette the file holds.  A
; map entered in the dark thus gets the file's groups and hand lines like
; one entered at full light and dimmed later; srp_hand scales the
; registers by the dimmed colours (SE_HSUMME from the file palette).  Before
; (2026-10-17) St_bauen regrouped the dimmed palette, and in Grandfather's
; cellar ceiling and floor fell into one near-black register; the brown
; floor that this way gives is right, the Amiga shows a darker brown
; ceiling and a lighter brown floor (user, 2026-11-22).
; Fades and later light levels keep the entry (st_blende); its registers
; follow the colours through SE_HSUMME (srp_hand).
St_from_file:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,a5			; a5 = entry
	move.w	stp_anzahl,d7
	beq	sff_nein
	subq.w	#1,d7
	lea	stp_puffer+STP_KOPF,a4
	move.w	d7,d6
sff_g:	move.l	a4,a0			; the key is at the start, like SE_KEY
	bsr	St_gleich
	beq.b	sff_da
	lea	STP_GROESSE(a4),a4
	dbf	d6,sff_g
	bsr	sff_hell_suchen		; a light level: its bright form
	bne	sff_nein
sff_da:
	addq.w	#1,st_gen		; new number: Merkliste and Kacheln expire
	move.w	st_gen,SE_S+ST_GEN(a5)
	move.l	a1,a2			; key: the palette as it stands
	move.l	a5,a3
	moveq	#16-1,d0
sff_k:	move.l	(a2)+,(a3)+
	dbf	d0,sff_k
	lea	STP_TAB(a4),a2		; table and representatives
	lea	SE_S+ST_TAB(a5),a3
	moveq	#(32+16)/4-1,d0
sff_t:	move.l	(a2)+,(a3)+
	dbf	d0,sff_t
	move.l	a4,-(sp)		; stb_ebenen changes a4
	lea	SE_S(a5),a0
	bsr	stb_ebenen
	move.l	(sp)+,a4
	bsr	st_rmaske
	lea	STP_STE(a4),a2		; the values for this machine
	tst.b	Feinbasis		; STE and later: four bits per channel
	bne.b	sff_ste
	lea	STP_ST(a4),a2
sff_ste:
	lea	SE_HWERT(a5),a3
	moveq	#8-1,d0
sff_w:	move.l	(a2)+,(a3)+
	dbf	d0,sff_w
	lea	st_summe,a0		; the file palette per register
	moveq	#16*4-1,d0
sff_s0:	clr.w	(a0)+
	dbf	d0,sff_s0
	move.l	a4,a2			; (the bright one; a1 may be dimmed)
	lea	SE_S+ST_TAB(a5),a4
	move.w	SE_RMASKE(a5),d3
	bsr	b0st_summieren
	lea	st_summe,a2
	lea	SE_HSUMME(a5),a3
	moveq	#16*8/4-1,d0
sff_s1:	move.l	(a2)+,(a3)+
	dbf	d0,sff_s1
	move.w	#1,SE_HAND(a5)
	moveq	#0,d0			; Z set; movem keeps the flags
	movem.l	(sp)+,d0-d7/a0-a6
	rts
sff_nein:
	moveq	#1,d0			; Z clear
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ***************************************************************************
; St_bauen -- einen Eintrag rechnen.
;   IN : a0 = Eintrag, a1 = Palette.  Alle Register bleiben.
;
; 1. Die Rampe: Thalions Farben 26..31, doppelte nur einmal.  Show_layout
;    legt den Rahmen mit Farbversatz 24 und drei Ebenen, benutzt sind
;    26..31; Fenster (Window_colour 28), Schrift (31) und Inventar auch.
;    Hoechstens ST_RAMPE_REG Gruppen, nur unter sich (wie Schritt 3).
; 2. Die uebrigen Farben 1..25, ohne doppelte und ohne die Werte der Rampe,
;    auf die freien Register: hoechstens 15 Gruppen insgesamt.
; 3. Gruppen: wenige Punkte -- jeder eine.  Sonst die Mitten nach dem
;    weitesten Punkt (ohne feste Mitten der erste Punkt, dann immer der, der
;    von allen Mitten am weitesten liegt), danach acht Runden k-means; die
;    Mitten der Rampe bleiben dabei stehen.  Die Mitten rechnen in
;    Viertelstufen (0..60), gerundet auf die 16 Stufen des STE.
; 4. Tabelle: jede Farbe zur naechsten Mitte, Register = Mitte + 1; eine
;    Farbe der Rampe nur zu einer Mitte der Rampe.  Stellvertreter: die
;    erste Farbe mit diesem Register, sonst die, die der Mitte am naechsten
;    liegt.
;
; **Rampenschutz** (Nutzer, 2026-10-04): Ohne ihn fasste k-means Stufen der
; Rampe mit Kartenfarben zusammen, und das Grau glitt ins Moosgruene ab
; (Inventar mit Main_pal: Hintergrund gruenlich, Figur braun).  Eine
; Kartenfarbe darf ein Rampenregister mitbenutzen, der Abstand dorthin zaehlt
; aber doppelt (stb_naechste), sonst nimmt die Rampe bunten Farben ihr
; Register.  In den Wert eines Rampenregisters rechnen nur Farben der Rampe
; (SE_RMASKE, b0st_summieren).  Bilder und Wahl der Werte:
; tools/st_palettes.py, docs/12.
; ***************************************************************************
ST_RAMPE_ERSTE = 26		; Thalions UI-Rampe: 26..31
ST_RAMPE_REG = 5		; so viele Register hoechstens fuer sie

St_bauen:
	movem.l	d0-d7/a0-a6,-(sp)
	addq.w	#1,st_gen		; neue Nummer: Merkliste und Kacheln verfallen
	move.l	a0,a5			; a5 = Eintrag
	move.w	st_gen,SE_S+ST_GEN(a5)
	clr.w	SE_HAND(a5)		; registers from the group means
	; ---- Schluessel ----
	move.l	a1,a2
	move.l	a5,a3
	moveq	#32-1,d0
stb_k:	move.w	(a2)+,(a3)+
	dbf	d0,stb_k
	; ---- 1. die Rampe, doppelte nur einmal ----
	lea	st_rampe,a3
	moveq	#0,d6
	lea	ST_RAMPE_ERSTE*2(a1),a2
	moveq	#32-ST_RAMPE_ERSTE-1,d2
stb_r1:	move.w	(a2)+,d0
	and.w	#$0FFF,d0
	lea	st_rampe,a0
	move.w	d6,d1
	subq.w	#1,d1
	bmi.b	stb_r3
stb_r2:	cmp.w	(a0)+,d0
	beq.b	stb_r4
	dbf	d1,stb_r2
stb_r3:	move.w	d0,(a3)+
	addq.w	#1,d6
stb_r4:	dbf	d2,stb_r1
	move.w	d6,st_nrp
	; ... gruppiert, nur unter sich
	lea	st_rampe,a0
	lea	st_pkt,a3
	move.w	d6,st_np
	subq.w	#1,d6
stb_r5:	move.w	(a0)+,(a3)+
	dbf	d6,stb_r5
	clr.w	st_nf
	moveq	#ST_RAMPE_REG,d5
	cmp.w	st_np,d5
	bls.b	stb_r6
	move.w	st_np,d5
stb_r6:	bsr	stb_mitten
	move.w	st_nc,st_nf		; ab hier stehen sie fest
	moveq	#0,d4
	bsr	stb_stufen
	; ---- 1b. the sky colour alone (st_himmel_pal), unless in the ramp ----
	move.w	#-1,st_allein
	cmpa.l	sky_pal,a1
	bne.b	stb_a_aus
	move.w	sky_farbe,d0
	beq.b	stb_a_aus
	cmp.w	#ST_RAMPE_ERSTE,d0
	bcc.b	stb_a_aus
	add.w	d0,d0
	move.w	0(a1,d0.w),d0
	and.w	#$0FFF,d0
	lea	st_rampe,a0
	move.w	st_nrp,d1
	subq.w	#1,d1
stb_a1:	cmp.w	(a0)+,d0
	dbeq	d1,stb_a1
	beq.b	stb_a_aus
	move.w	d0,st_allein
stb_a_aus:
	; ---- 2. die uebrigen Farben 1..25 ----
	lea	st_pkt,a3
	moveq	#0,d6
	lea	2(a1),a2
	moveq	#ST_RAMPE_ERSTE-1-1,d2
stb_p1:	move.w	(a2)+,d0
	and.w	#$0FFF,d0
	cmp.w	st_allein,d0		; the sky colour: a register of its own
	beq.b	stb_p5
	lea	st_rampe,a0		; ein Wert der Rampe gehoert dorthin
	move.w	st_nrp,d1
	subq.w	#1,d1
stb_p2:	cmp.w	(a0)+,d0
	beq.b	stb_p5
	dbf	d1,stb_p2
	lea	st_pkt,a0
	move.w	d6,d1
	subq.w	#1,d1
	bmi.b	stb_p4
stb_p3:	cmp.w	(a0)+,d0
	beq.b	stb_p5
	dbf	d1,stb_p3
stb_p4:	move.w	d0,(a3)+
	addq.w	#1,d6
stb_p5:	dbf	d2,stb_p1
	move.w	d6,st_np
	moveq	#15,d5
	tst.w	st_allein
	bmi.b	stb_p6
	moveq	#14,d5			; one register for the sky colour
stb_p6:	bsr	stb_mitten
	move.w	st_nf,d4
	bsr	stb_stufen
	tst.w	st_allein
	bmi.b	stb_p7
	lea	st_mit,a4		; the sky colour's centre, the last
	move.w	st_nc,d4
	move.w	d4,d0
	mulu.w	#6,d0
	add.w	d0,a4
	move.w	st_allein,d0
	bsr	stb_viertel
	addq.w	#1,st_nc
	bsr	stb_stufen
stb_p7:
	; ---- 4. Tabellen ----
	move.w	(a5),SE_MITTE(a5)	; Register 0: Farbe 0
	move.w	st_nc,SE_NC(a5)
	lea	SE_S(a5),a0
	move.l	a1,a2
	bsr	stb_satz
	bsr.b	st_rmaske
	move.w	#-1,st_allein		; stb_satz: only for St_bauen
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Rampenregister: in ihren Wert rechnen nur Farben der Rampe.  SE_RMASKE
; aus der Tabelle des Eintrags a5.  Veraendert d0/d1/d7.
st_rmaske:
	moveq	#0,d1
	moveq	#ST_RAMPE_ERSTE,d7
stb_m:	move.b	SE_S+ST_TAB(a5,d7.w),d0
	bset	d0,d1
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	stb_m
	move.w	d1,SE_RMASKE(a5)
	rts

; stb_mitten -- Mitten fuer die Punkte in st_pkt (st_np) nach st_mit, hinter
; die st_nf festen, die stehen bleiben.  IN: d5.w = Mitten insgesamt.
; OUT: st_nc.  Veraendert d0-d7/a0/a3/a4.
stb_mitten:
	lea	st_mit,a4
	move.w	st_nf,d0
	mulu.w	#6,d0
	add.w	d0,a4			; a4 = erste freie Mitte
	move.w	d5,d0
	sub.w	st_nf,d0		; freie Mitten
	move.w	st_np,d6
	cmp.w	d0,d6
	bhi.b	stm_kmeans
	; wenige Punkte: jeder eine Mitte
	move.w	st_nf,d0
	add.w	d6,d0
	move.w	d0,st_nc
	lea	st_pkt,a3
	subq.w	#1,d6
	bmi.b	stm_out
stm_jeder:
	move.w	(a3)+,d0
	bsr	stb_viertel		; -> (a4)+
	dbf	d6,stm_jeder
stm_out:
	rts
stm_kmeans:
	move.w	d5,st_nc
	move.w	st_nf,d5		; Mitten bisher
	bne.b	stm_weit
	move.w	st_pkt,d0		; ohne feste Mitten: der erste Punkt
	bsr	stb_viertel
	moveq	#1,d5
stm_weit:
	cmp.w	st_nc,d5
	bcc.b	stm_runden
	; den Punkt suchen, dessen naechste Mitte am weitesten liegt
	lea	st_pkt,a3
	move.w	st_np,d4
	subq.w	#1,d4
	moveq	#-1,d7			; groesster Abstand bisher
	moveq	#0,d6			; sein Punkt
stm_w1:	move.w	(a3)+,d0
	move.w	d5,d2
	bsr	stb_naechste		; d1 = Abstand zur naechsten der d2 Mitten
	cmp.l	d7,d1
	ble.b	stm_w2
	move.l	d1,d7
	move.w	d0,d6
stm_w2:	dbf	d4,stm_w1
	move.w	d6,d0
	bsr	stb_viertel		; neue Mitte ans Ende (a4 zeigt dorthin)
	addq.w	#1,d5
	bra.b	stm_weit
stm_runden:
	; acht Runden k-means
	moveq	#8-1,d7
stm_runde:
	; Summen leeren: je Mitte R, G, B, Anzahl (Worte)
	lea	st_summe,a0
	moveq	#16*4-1,d0
stm_s0:	clr.w	(a0)+
	dbf	d0,stm_s0
	lea	st_pkt,a3
	move.w	st_np,d4
	subq.w	#1,d4
stm_s1:	move.w	(a3)+,d0
	move.w	st_nc,d2
	bsr	stb_naechste		; d3 = Nummer der Mitte
	lea	st_summe,a0
	lsl.w	#3,d3
	add.w	d3,a0
	move.w	d0,d1			; R4
	lsr.w	#6,d1
	and.w	#$3C,d1
	add.w	d1,(a0)+
	move.w	d0,d1			; G4
	lsr.w	#2,d1
	and.w	#$3C,d1
	add.w	d1,(a0)+
	move.w	d0,d1			; B4
	lsl.w	#2,d1
	and.w	#$3C,d1
	add.w	d1,(a0)+
	addq.w	#1,(a0)
	dbf	d4,stm_s1
	; freie Mitten = Mittel (gerundet); leere Gruppen bleiben
	move.w	st_nf,d0
	lea	st_summe,a0
	move.w	d0,d1
	lsl.w	#3,d1
	add.w	d1,a0
	lea	st_mit,a4
	mulu.w	#6,d0
	add.w	d0,a4
	move.w	st_nc,d4
	sub.w	st_nf,d4
	subq.w	#1,d4
stm_m1:	move.w	6(a0),d2		; Anzahl
	beq.b	stm_m2
	moveq	#2,d3			; drei Kanaele
stm_m3:	moveq	#0,d0
	move.w	(a0)+,d0
	move.w	d2,d1
	lsr.w	#1,d1
	add.l	d1,d0			; runden
	divu.w	d2,d0
	move.w	d0,(a4)+
	dbf	d3,stm_m3
	addq.l	#2,a0
	bra.b	stm_m4
stm_m2:	addq.l	#8,a0
	addq.l	#6,a4
stm_m4:	dbf	d4,stm_m1
	dbf	d7,stm_runde
	rts

; stb_stufen -- die Mitten d4..st_nc-1 auf die 16 Stufen: v = (c4 + 2) / 4,
; als $0RGB nach SE_MITTE (a5 = Eintrag) und als v*4 zurueck nach st_mit
; (fuer die Tabellen).  Veraendert d0/d3-d5/a3/a4.
stb_stufen:
	lea	st_mit,a4
	move.w	d4,d0
	mulu.w	#6,d0
	add.w	d0,a4
	lea	SE_MITTE+2(a5),a3
	add.w	d4,a3
	add.w	d4,a3
	move.w	st_nc,d0
	sub.w	d4,d0
	subq.w	#1,d0
	bmi.b	stu_out
	move.w	d0,d4
stu_r1:	moveq	#0,d5			; $0RGB
	moveq	#2,d3
stu_r2:	move.w	(a4),d0
	addq.w	#2,d0
	lsr.w	#2,d0
	cmp.w	#15,d0
	bls.b	stu_r3
	moveq	#15,d0
stu_r3:	lsl.w	#4,d5
	or.w	d0,d5
	lsl.w	#2,d0
	move.w	d0,(a4)+
	dbf	d3,stu_r2
	move.w	d5,(a3)+
	dbf	d4,stu_r1
stu_out:
	rts

; $0RGB in d0 als R4, G4, B4 nach (a4)+.  Veraendert d1.
stb_viertel:
	move.w	d0,d1
	lsr.w	#6,d1
	and.w	#$3C,d1
	move.w	d1,(a4)+
	move.w	d0,d1
	lsr.w	#2,d1
	and.w	#$3C,d1
	move.w	d1,(a4)+
	move.w	d0,d1
	lsl.w	#2,d1
	and.w	#$3C,d1
	move.w	d1,(a4)+
	rts

; Naechste Mitte zu $0RGB in d0, gesucht unter den ersten d2 Mitten
; (st_mit).  Zu den st_nf festen (der Rampe) zaehlt der Abstand doppelt.
; OUT: d1.l = Abstand, d3.w = Nummer.  d0, d2, d4-d7 bleiben.
stb_naechste:
	movem.l	d2/d4-d6/a2,-(sp)
	lea	st_mit,a2
	move.l	#$7FFFFFFF,d5
	moveq	#0,d6			; Nummer der laufenden Mitte
	subq.w	#1,d2
stn_l:	bsr.b	st_abstand		; d1
	cmp.w	st_nf,d6
	bcc.b	stn_frei
	add.l	d1,d1			; Mitte der Rampe: Abstand doppelt
stn_frei:
	cmp.l	d5,d1
	bge.b	stn_w
	move.l	d1,d5
	move.w	d6,d3
stn_w:	addq.l	#6,a2
	addq.w	#1,d6
	dbf	d2,stn_l
	move.l	d5,d1
	movem.l	(sp)+,d2/d4-d6/a2
	rts

; Abstand von $0RGB in d0 zur Mitte (a2): R4, G4, B4.  OUT d1.l.  Veraendert d4.
st_abstand:
	move.w	d0,d4
	lsr.w	#6,d4
	and.w	#$3C,d4
	sub.w	(a2),d4
	muls.w	d4,d4
	move.l	d4,d1
	move.w	d0,d4
	lsr.w	#2,d4
	and.w	#$3C,d4
	sub.w	2(a2),d4
	muls.w	d4,d4
	add.l	d4,d1
	move.w	d0,d4
	lsl.w	#2,d4
	and.w	#$3C,d4
	sub.w	4(a2),d4
	muls.w	d4,d4
	add.l	d4,d1
	rts

; Einen Satz fuellen.  a0 = Satz, a2 = Palette (32 Worte).
; Veraendert d0-d7/a2-a4.
stb_satz:
	; ---- Tabelle ----
	clr.b	ST_TAB(a0)		; 0 bleibt 0
	lea	2(a2),a3
	moveq	#1,d7			; Farbe
sss_t:	move.w	(a3)+,d0
	and.w	#$0FFF,d0
	move.w	st_nc,d2		; (mindestens eine: die Rampe)
	tst.w	st_allein
	bmi.b	sss_t0
	move.w	d2,d3			; the sky colour: the last centre, alone
	subq.w	#1,d3
	cmp.w	st_allein,d0
	beq.b	sss_t3
	subq.w	#1,d2			; the others never there
sss_t0:	lea	st_rampe,a4		; ein Wert der Rampe nur zu ihren Mitten
	move.w	st_nrp,d1
	subq.w	#1,d1
sss_t1:	cmp.w	(a4)+,d0
	dbeq	d1,sss_t1
	bne.b	sss_t2
	move.w	st_nf,d2
sss_t2:	bsr	stb_naechste
sss_t3:	addq.w	#1,d3
	move.b	d3,ST_TAB(a0,d7.w)
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	sss_t
	; ---- Stellvertreter ----
	clr.b	ST_REP(a0)
	moveq	#1,d6			; Register
sss_r:	moveq	#1,d7
sss_r1:	cmp.b	ST_TAB(a0,d7.w),d6
	beq.b	sss_r3
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	sss_r1
	; keine Farbe hat dieses Register: die naechste zur Mitte
	; (kommt im Bild nicht vor, solange alle Zeichner die Tabelle nehmen)
	moveq	#1,d7
sss_r3:	move.b	d7,ST_REP(a0,d6.w)
	addq.w	#1,d6
	cmp.w	#16,d6
	bcs.b	sss_r
	; weiter in stb_ebenen

; Die Ebenenbits (ST_TAB2) aus der Tabelle des Satzes a0.
; Veraendert d0/d1/d7/a4.
stb_ebenen:
	lea	ST_TAB2(a0),a4
	moveq	#0,d7
sss_e:	moveq	#0,d0
	move.b	ST_TAB(a0,d7.w),d0
	moveq	#0,d1
	btst	#3,d0
	beq.b	sss_e3
	bset	#24,d1
sss_e3:	btst	#2,d0
	beq.b	sss_e2
	bset	#16,d1
sss_e2:	btst	#1,d0
	beq.b	sss_e1
	bset	#8,d1
sss_e1:	btst	#0,d0
	beq.b	sss_e0
	bset	#0,d1
sss_e0:	move.l	d1,(a4)+
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	sss_e
	rts

; ***************************************************************************
; Platz_setzen -- die Palette eines Platzes der Rasterliste (geblendet) in
; die Register.  Der ST-Ersatz fuer die Fassung in FADE_SUP.S, derselbe
; Vertrag:
;   a0 = 32 Worte $0RGB, d0.w = Platz (0..PLAETZE-1).  Alle Register bleiben.
;
; Mitgeschrieben wird in Bank_ist wie beim Falcon; Set_fade blendet beim
; Abblenden von dort.  Die Register rechnet st_regs_bauen aus Bank_ist.
; ***************************************************************************
Platz_setzen:
	addq.b	#1,st_farb_belegt	; Drogen_farben keeps out (Bank_ist)
	movem.l	d0-d1/a0-a1,-(sp)
	lea	Bank_ist,a1
	lsl.w	#6,d0
	add.w	d0,a1
	moveq	#32-1,d1
pls_m:	move.w	(a0)+,(a1)+
	dbf	d1,pls_m
	move.l	#-1,szp_rl		; den ganzen Weg: Set_fade kann eine neue
	move.l	#-1,szp_msp
	bsr	St_zeilen_pruefen	; Liste mit neuem Inhalt bringen
	bsr	st_regs_bauen
	movem.l	(sp)+,d0-d1/a0-a1
	subq.b	#1,st_farb_belegt
	rts

; ***************************************************************************
; Bank0_setzen -- 32 Farben nach Bank 0, beim Falcon der zweite Platz
; (Platzbank).  Fuer das Startmenue, das vor jedem Modul zeichnet.
;   a0 = 32 Worte $0RGB.  Alle Register bleiben.
; ***************************************************************************
Bank0_setzen:
	move.w	d0,-(sp)
	moveq	#1,d0
	bsr.b	Platz_setzen
	move.w	(sp)+,d0
	rts

; ***************************************************************************
; st_regs_bauen -- die 16 Register je Bereich und die Liste fuer Timer B.
; Alle Register bleiben.
;
; Je Platz: das Mittel der Farben jeder Gruppe, aus Bank_ist, also so, wie
; Set_fade sie gerade geblendet hat; die Gruppen sagt der Satz des Platzes
; on screen (st_pz: the list Set_fade set last, st_gezeigt_lesen, 401).  So bleibt die Tabelle waehrend einer Blende stehen, und was
; gezeichnet ist, stimmt.  Register 0 = Farbe 0 des Platzes.
;
; **Timer B nur, wo sich etwas aendert:** eine Grenze, hinter der dieselben
; 16 Werte stehen (Inventar: zweimal Main_pal), faellt weg.  Die Liste
; entsteht im freien der beiden Puffer und gilt ab dem Umsetzen von
; str_aktiv (ein Langwort): die VBL liest nie eine halbe.
;
; Counted up to two lines before the boundary (T118); St_raster_int waits
; out the rest (why: there).  On the TT Timer B probably counts each line
; twice (St_zfaktor, ST.S); assumed, not measured.  The Falcon at VGA counts
; each doubled pair once, as at RGB (T180).
;
; **The sky of 3D cities in steps** (user, 2026-11-19; main's wish in
; docs/05).  Thalion's C3_RL has R_range Map3D_Y,C3_raster_colour,
; C3_horizon,Current_sky: colour 9 takes a value of its own on each of the
; 72 lines above the horizon, which Set_C3_light_level dims with the light
; level.  Here the lines that show (sky_gewichte: Thalion's horizon picture
; hides the lowest ones, in Newlake from line 115, in the cities of
; palettes 13 and 14 from 111) are cut into Sky_steps steps; each is a
; record of its own that writes only the register of colour 9, with the
; mean of its part of the table, each line weighted by how much of it
; shows (sky_mittel), and one more at the horizon (line 121) sets the
; register back.  A step on the line of a boundary goes into its record.
; Sky_steps = 0 keeps the sky flat, as before.  Only where the gradient can
; show nothing else (srb_himmel_suchen): the range lies in one area, and no
; colour the 3D view (1..15) or the layout (24..31) draws shares the
; register.  Sky_steps is read here, so a new value holds from the next
; list on.
; ***************************************************************************
st_regs_bauen:
	addq.b	#1,st_farb_belegt	; Drogen_farben keeps out (str_puffer, st_summe)
	movem.l	d0-d7/a0-a6,-(sp)
	lea	str_puffer,a5
	cmpa.l	str_aktiv,a5
	bne.b	srb_frei
	lea	str_puffer+STR_GR,a5
srb_frei:
	move.l	a5,a3			; a3 = Schreibstelle
	clr.w	(a3)+			; Zahl der Grenzen
	lea	st_pz,a2		; the places on screen (st_gezeigt_lesen)
	move.l	a3,a1
	bsr	srb_platz		; erster Bereich
	move.l	PL_EINTRAG(a2),a0	; its representatives, for Drogen_farben
	lea	SE_S+ST_REP(a0),a0
	move.l	a0,str_rep
	lea	32(a3),a3
	move.l	a1,a4			; a4 = Werte des Bereichs davor
	moveq	#0,d6			; Zeile der letzten Grenze
	move.w	st_pz_n,d4		; d4: srb_platz braucht d5
	subq.w	#1,d4
	bsr	srb_himmel_suchen	; the sky's area, or none
	bra.b	srb_weiter
srb_grenze:
	lea	PL_SZ(a2),a2
	lea	2(a3),a1
	bsr	srb_platz
	; dieselben Werte wie davor?  Dann keine Grenze, und der Satz wird
	; vom naechsten Platz ueberschrieben (a4 bleibt auf den alten Werten).
	move.l	a1,a0
	move.l	a4,a6
	moveq	#8-1,d0
srb_v:	cmpm.l	(a0)+,(a6)+
	dbne	d0,srb_v
	beq.b	srb_weiter
	move.l	a1,a4			; ab hier gelten die neuen Werte
	; Counter: from the line behind the last boundary (at first line 0)
	; up to three before this one, so boundary - last - 2 lines; the two
	; lines before it St_raster_int waits out (T118).
	move.w	PL_ZEILE(a2),d1
	move.w	d1,d0
	sub.w	d6,d0
	subq.w	#STR_FRUEH,d0
	mulu.w	St_zfaktor,d0
	cmp.w	#1,d0
	bge.b	srb_z1
	moveq	#1,d0			; zu nah: eine Zeile spaeter
srb_z1:	cmp.w	#255,d0
	ble.b	srb_z2
	move.w	#255,d0			; mehr fasst Timer B nicht
srb_z2:	move.w	d0,(a3)
	lea	STR_SATZ(a3),a3
	move.w	d1,d6
	addq.w	#1,(a5)
	move.w	(a5),d0			; the area's representatives (Drogen_farben)
	lsl.w	#2,d0
	lea	str_rep,a6
	move.l	PL_EINTRAG(a2),a0
	lea	SE_S+ST_REP(a0),a0
	move.l	a0,0(a6,d0.w)
srb_weiter:
	cmpa.l	srb_himmel_pl,a2	; behind the sky's area: its steps
	bne.b	srb_kein_himmel
	bsr	srb_himmel
srb_kein_himmel:
	dbf	d4,srb_grenze
	; ---- sky steps: word 0 = what the counter reloads at the event ----
	lea	2+32(a5),a0
	move.w	(a5),d0
	bra.b	srb_w_weiter
srb_w_satz:
	tst.b	(a0)
	beq.b	srb_w_naechster		; a boundary of the list
	moveq	#1,d1			; the last: any, Timer B stops
	tst.w	d0
	beq.b	srb_w_setzen
	move.b	STR_SATZ+1(a0),d1	; the next record's counter
srb_w_setzen:
	move.w	d1,2(a0)
srb_w_naechster:
	lea	STR_SATZ(a0),a0
srb_w_weiter:
	dbf	d0,srb_w_satz
	move.w	St_zfaktor,d0
	mulu.w	#STR_FRUEH,d0
	move.b	d0,str_warte
	move.l	a5,str_aktiv		; ab jetzt gilt die neue Liste
	move.l	a5,str_sauber		; and it is clean (Drogen_farben starts from it)
	sf	sdf_drog
	; Ohne VBL-Haken (Raster_install fand keinen Platz) wenigstens den
	; ersten Bereich fuer das ganze Bild
	tst.l	ras_vblslot
	bne.b	srb_out
	lea	2(a5),a0
	lea	ST_PALETTE.w,a1
	moveq	#8-1,d0
srb_h:	move.l	(a0)+,(a1)+
	dbf	d0,srb_h
srb_out:
	movem.l	(sp)+,d0-d7/a0-a6
	subq.b	#1,st_farb_belegt
	rts

; srb_himmel_suchen -- the sky range of the list on screen (Letzte_RL): the
; R_range whose table is Current_sky.  Sets srb_himmel_pl to its area (the
; last place from its first line on, in st_pz), or 0 for a flat sky:
; Sky_steps = 0, no such range, a boundary inside it, or another colour
; the screen draws there in the register (1..15 the 3D view, 24..31 the
; layout).  sky_y0, sky_l, sky_n, sky_tab, sky_reg for srb_himmel.
; All registers are kept.
srb_himmel_suchen:
	movem.l	d0-d5/a0-a2,-(sp)
	clr.l	srb_himmel_pl
	move.w	Sky_steps,d3
	beq	shs_raus		; 0: flat, as before
	move.l	Letzte_RL,d0
	beq	shs_raus
	move.l	d0,a0
shs_lauf:
	move.b	(a0),d0
	cmp.b	#RL_END,d0
	beq	shs_raus
	cmp.b	#RL_PAL,d0
	bne.b	shs_range
	addq.l	#6,a0
	bra.b	shs_lauf
shs_range:
	cmpi.l	#Current_sky,4(a0)
	beq.b	shs_da
	addq.l	#8,a0
	bra.b	shs_lauf
shs_da:
	moveq	#0,d1
	move.b	1(a0),d1		; first line
	moveq	#0,d2
	move.b	3(a0),d2		; lines
	beq	shs_raus
	cmp.w	#SKY_MAX,d2
	bhi	shs_raus		; longer than sky_gew: flat
	cmp.w	d2,d3
	bls.b	shs_n
	move.w	d2,d3			; at most one step a line
shs_n:	cmp.w	#SKY_MAX,d3
	bls.b	shs_n2
	moveq	#SKY_MAX,d3
shs_n2:	move.w	d1,d4
	add.w	d2,d4			; the horizon line
	cmp.w	#ST_ZEILEN,d4
	bhi	shs_raus
	; the area: the last place from the first line on; none inside
	lea	st_pz,a1
	move.l	a1,a2
	move.w	st_pz_n,d0
	subq.w	#1,d0
shs_pl:	subq.w	#1,d0
	bmi.b	shs_pl_da
	lea	PL_SZ(a1),a1
	cmp.w	PL_ZEILE(a1),d1
	blo.b	shs_pl_hinter		; this place starts behind the first line
	move.l	a1,a2
	bra.b	shs_pl
shs_pl_hinter:
	cmp.w	PL_ZEILE(a1),d4
	bhi	shs_raus		; a boundary inside the range: flat
shs_pl_da:
	; the colour's register, and no other colour on screen in it
	move.l	PL_EINTRAG(a2),a1
	lea	SE_S+ST_TAB(a1),a1
	moveq	#0,d5
	move.b	2(a0),d5
	and.w	#31,d5			; the colour
	moveq	#0,d4
	move.b	0(a1,d5.w),d4		; its register
	beq.b	shs_raus
	moveq	#31,d0
shs_f:	cmp.w	d5,d0
	beq.b	shs_f2
	cmp.w	#15,d0
	bls.b	shs_f1
	cmp.w	#24,d0
	blo.b	shs_f2			; 16..23: not drawn in 3D cities
shs_f1:	cmp.b	0(a1,d0.w),d4
	beq.b	shs_raus		; shares the register: flat
shs_f2:	subq.w	#1,d0
	bne.b	shs_f
	move.w	d2,sky_l
	move.w	d5,d0
	bsr	sky_gewichte		; d0 = the lines up to the last that shows
	tst.w	d0
	beq.b	shs_raus		; no sky shows: flat
	move.w	d0,sky_bis
	cmp.w	d0,d3
	bls.b	shs_n3
	move.w	d0,d3			; at most one step a line that shows
shs_n3:	move.l	a2,srb_himmel_pl
	move.w	d1,sky_y0
	move.w	d3,sky_n
	move.l	4(a0),sky_tab
	add.w	d4,d4
	move.w	d4,sky_reg
shs_raus:
	movem.l	(sp)+,d0-d5/a0-a2
	rts

; sky_gewichte -- how much of each line of the sky range shows: sky_gew,
; one word a line, the points of the sky colour d0 the 3D view can show
; there.  Above Thalion's horizon picture (Lab_background, the last
; Horizon_height lines of the range, Draw_horizon) every line counts 144;
; the picture is opaque and its sky is the sky colour itself, so in its
; lines the points of that colour count (user, 2026-11-19: the city's
; skyline hides the lowest, warmest lines of Current_sky).  Without a
; picture every line counts fully.  Read from the preshift at shift 0
; (row: 72 bytes, eight points in four bytes, plane 0..3, then a copy);
; kept for the same block, map, colour and length, since a fade builds the
; list every step.  IN: d0 = colour, sky_l.  OUT: d0 = the lines from the
; first up to the last with a weight (0: none).  All other registers kept.
sky_gewichte:
	movem.l	d1-d7/a0-a2,-(sp)
	move.w	d0,d6			; the colour
	move.w	sky_l,d7
	moveq	#0,d5			; the picture, 0: none
	cmp.w	#15,d6
	bhi.b	skg_ohne		; not a colour of the 3D view
	cmp.w	#Horizon_height,d7
	blo.b	skg_ohne
	tst.b	Horizon_flag
	beq.b	skg_ohne
	moveq	#0,d0
	move.b	Horizon_preshift_handle,d0
	jsr	Mem_eintrag
	beq.b	skg_ohne
	cmp.l	#Horizon_height*144*16,MEM_LEN(a0)
	bne.b	skg_ohne		; the number names another block (243)
	move.l	MEM_ADR(a0),d5
skg_ohne:
	cmp.l	sky_gk_adr,d5
	bne.b	skg_neu
	move.w	Map_nr,d0
	cmp.w	sky_gk_karte,d0
	bne.b	skg_neu
	cmp.w	sky_gk_farbe,d6
	bne.b	skg_neu
	cmp.w	sky_gk_l,d7
	beq	skg_bis			; as last time
skg_neu:
	move.l	d5,sky_gk_adr
	move.w	Map_nr,sky_gk_karte
	move.w	d6,sky_gk_farbe
	move.w	d7,sky_gk_l
	lea	sky_gew,a1
	move.w	d7,d0			; lines at full weight
	tst.l	d5
	beq.b	skg_ve
	sub.w	#Horizon_height,d0
	bra.b	skg_ve
skg_vl:	move.w	#144,(a1)+
skg_ve:	dbf	d0,skg_vl
	tst.l	d5
	beq.b	skg_bis
	; per plane a byte that, xored in, sets the bits "as the colour":
	; $FF where the colour's bit is clear; plane 0 in the top byte
	moveq	#0,d1
	moveq	#0,d0			; the plane
skg_xl:	lsl.l	#8,d1
	btst	d0,d6
	bne.b	skg_x1
	move.b	#$FF,d1
skg_x1:	addq.w	#1,d0
	cmp.w	#4,d0
	blo.b	skg_xl
	move.l	d1,d6
	move.l	d5,a0
	lea	sky_nib,a2
	lea	sky_gew,a1
	add.w	d7,a1
	add.w	d7,a1
	lea	-Horizon_height*2(a1),a1	; the picture's first line
	moveq	#Horizon_height-1,d4
skg_z:	moveq	#0,d3			; this line's points
	moveq	#144/8-1,d2
skg_g:	move.l	(a0)+,d0		; eight points, plane 0..3
	eor.l	d6,d0
	move.l	d0,d1
	swap	d1
	and.w	d1,d0
	move.w	d0,d1
	lsr.w	#8,d1
	and.w	d1,d0			; the points of the colour, top byte 0
	moveq	#15,d1
	and.w	d0,d1
	add.b	0(a2,d1.w),d3
	lsr.b	#4,d0
	add.b	0(a2,d0.w),d3
	dbf	d2,skg_g
	lea	144-72(a0),a0		; behind the row's copy
	move.w	d3,(a1)+
	dbf	d4,skg_z
skg_bis:
	lea	sky_gew,a1
	move.w	sky_gk_l,d0
skg_b:	subq.w	#1,d0
	bmi.b	skg_b0
	move.w	d0,d1
	add.w	d1,d1
	tst.w	0(a1,d1.w)
	beq.b	skg_b
skg_b0:	addq.w	#1,d0			; up to the last line that shows
	movem.l	(sp)+,d1-d7/a0-a2
	rts

; srb_himmel -- the sky steps, behind the records of their area.
;   IN : a2 = the area (st_pz), d4 = places still to come, a3 = where the
;        next record goes, a4 = the registers in force, a5 = the list,
;        d6 = line of the last record.  OUT: a3, a4, d6, the list as after
;        a record.  All other registers are kept.
srb_himmel:
	movem.l	d0-d3/d5/d7/a0-a1/a6,-(sp)
	lea	srb_basis,a0		; the area's registers, without the sky
	move.l	a4,a1
	moveq	#8-1,d0
shm_b:	move.l	(a1)+,(a0)+
	dbf	d0,shm_b
	move.w	sky_reg,d5
	moveq	#0,d7			; step
shm_lauf:
	move.w	d7,d1
	mulu.w	sky_bis,d1
	divu.w	sky_n,d1		; its first line in the range
	move.w	d7,d2
	addq.w	#1,d2
	mulu.w	sky_bis,d2
	divu.w	sky_n,d2		; behind its last
	bsr	sky_mittel		; d0 = the register word
	add.w	sky_y0,d1		; its line on screen
	bsr.b	shm_satz
	addq.w	#1,d7
	cmp.w	sky_n,d7
	blo.b	shm_lauf
	; at the horizon back to the palette's value, unless a boundary is there
	move.w	sky_y0,d1
	add.w	sky_l,d1
	tst.w	d4
	beq.b	shm_zurueck
	cmp.w	PL_SZ+PL_ZEILE(a2),d1
	beq.b	shm_raus
shm_zurueck:
	lea	srb_basis,a0
	move.w	0(a0,d5.w),d0
	bsr.b	shm_satz
shm_raus:
	movem.l	(sp)+,d0-d3/d5/d7/a0-a1/a6
	rts

; One step: register d5/2 = d0 from line d1 on.  On the line of the last
; record it goes into that record; the same registers as in force: none.
; Changes d0/d2/a0-a1/a6.
shm_satz:
	cmp.w	d6,d1
	bne.b	shz_neu
	move.w	d0,0(a4,d5.w)
	rts
shz_neu:
	lea	srb_basis,a0
	lea	2(a3),a1
	moveq	#8-1,d2
shz_k:	move.l	(a0)+,(a1)+
	dbf	d2,shz_k
	lea	2(a3),a1
	move.w	d0,0(a1,d5.w)
	move.l	a1,a0
	move.l	a4,a6
	moveq	#8-1,d2
shz_v:	cmpm.l	(a0)+,(a6)+
	dbne	d2,shz_v
	beq.b	shz_raus
	move.l	a1,a4			; from here these registers
	move.w	d1,d0
	sub.w	d6,d0			; lines from the last record
	mulu.w	St_zfaktor,d0
	cmp.w	#255,d0
	bls.b	shz_z
	move.w	#255,d0
shz_z:	move.b	d5,(a3)			; kind: a sky step, register d5/2
	move.b	d0,1(a3)
	lea	STR_SATZ(a3),a3
	move.w	d1,d6
	addq.w	#1,(a5)
	move.w	(a5),d0			; the area's representatives (Drogen_farben)
	lsl.w	#2,d0
	lea	str_rep,a6
	move.l	PL_EINTRAG(a2),a0
	lea	SE_S+ST_REP(a0),a0
	move.l	a0,0(a6,d0.w)
shz_raus:
	rts

; sky_mittel -- one sky step's register word: the mean of the table's lines
; d1 up to d2 (behind), per channel, each line weighted by how much of it
; shows (sky_gew; a step none of whose lines shows takes the plain mean),
; dimmed as Set_fade stands (sky_art, sky_stufe, Bereiche_sammeln), in the
; STE's bits.  OUT: d0.  All other registers are kept.
sky_mittel:
	movem.l	d1-d7/a0-a1,-(sp)
	lea	sky_gew,a1
srm_neu:
	move.w	d1,d0
	add.w	d0,d0
	move.l	sky_tab,a0
	add.w	d0,a0
	add.w	d0,a1
	move.w	d2,d6
	sub.w	d1,d6
	subq.w	#1,d6			; lines in the step (at least one), -1
	moveq	#0,d3			; red
	moveq	#0,d4			; green
	moveq	#0,d5			; blue
	moveq	#0,d7			; the weights
srm_l:	move.w	(a0)+,d0
	move.w	(a1)+,d1		; this line's weight
	add.w	d1,d7
	move.w	d0,d2
	lsr.w	#8,d2
	and.w	#15,d2
	mulu.w	d1,d2
	add.l	d2,d3
	move.w	d0,d2
	lsr.w	#4,d2
	and.w	#15,d2
	mulu.w	d1,d2
	add.l	d2,d4
	and.w	#15,d0
	mulu.w	d1,d0
	add.l	d0,d5
	dbf	d6,srm_l
	tst.w	d7
	bne.b	srm_w
	movem.l	(sp),d1-d2		; nothing of it shows: the plain mean
	lea	sky_eins,a1
	bra.b	srm_neu
srm_w:	moveq	#0,d6			; $0RGB
	move.l	d3,d0
	bsr.b	srm_kanal
	move.l	d4,d0
	bsr.b	srm_kanal
	move.l	d5,d0
	bsr.b	srm_kanal
	move.w	d6,d0
	bsr	st_ste_wort
	movem.l	(sp)+,d1-d7/a0-a1
	rts
; d0.l = a channel's weighted sum, d7 = the weights: d6 = d6 << 4 | the
; dimmed mean.  Changes d0/d1.
srm_kanal:
	moveq	#0,d1
	move.w	d7,d1
	lsr.w	#1,d1
	add.l	d1,d0
	divu.w	d7,d0
	move.b	sky_art,d1
	beq.b	srk_w
	subq.b	#1,d1
	bne.b	srk_aus
	cmp.w	sky_stufe,d0		; in from black: at most the step
	bls.b	srk_w
	move.w	sky_stufe,d0
	bra.b	srk_w
srk_aus:
	sub.w	sky_stufe,d0		; out to black
	bpl.b	srk_w
	moveq	#0,d0
srk_w:	lsl.w	#4,d6
	or.w	d0,d6
	rts

; Die 16 Registerworte eines Platzes.  a2 = Platz (st_pl), a1 = Ziel.
; a1 und a2 bleiben, veraendert d0-d5/d7/a0.
srb_platz:
	movem.l	a1-a3,-(sp)
	lea	st_summe,a0		; je Register R, G, B, Anzahl
	moveq	#16*4-1,d0
srp_l:	clr.w	(a0)+
	dbf	d0,srp_l
	lea	Bank_ist,a3
	move.w	PL_BANK(a2),d0
	lsl.w	#6,d0
	add.w	d0,a3			; a3 = Farben des Platzes
	move.l	PL_EINTRAG(a2),a0
	movem.l	a4,-(sp)
	lea	SE_S+ST_TAB(a0),a4
	move.w	SE_RMASKE(a0),d3
	move.l	a3,a2
	bsr	b0st_summieren		; veraendert a1
	movem.l	(sp)+,a4
	movem.l	(sp),a1			; Ziel zurueck
	; Register 0: Farbe 0
	move.w	(a3),d0
	and.w	#$0FFF,d0
	bsr	st_ste_wort
	move.w	d0,(a1)+
	lea	st_summe+8,a2		; Register 1..15
	tst.w	SE_HAND(a0)
	bne.b	srp_hand
	moveq	#15-1,d7
srp_r:	move.w	6(a2),d2		; Anzahl
	bne.b	srp_r1
	moveq	#0,d0			; leer: schwarz
	addq.l	#8,a2
	bra.b	srp_r3
srp_r1:
	moveq	#0,d5
	moveq	#2,d3
srp_r2:
	moveq	#0,d0
	move.w	(a2)+,d0
	move.w	d2,d1
	lsr.w	#1,d1
	add.l	d1,d0
	divu.w	d2,d0
	lsl.w	#4,d5
	or.w	d0,d5
	dbf	d3,srp_r2
	addq.l	#2,a2
	move.w	d5,d0
srp_r3:
	bsr	st_ste_wort
	move.w	d0,(a1)+
	dbf	d7,srp_r
srp_fertig:
	movem.l	(sp)+,a1-a3
	rts

; The registers of an entry from STPAL.DAT (SE_HAND): each channel of the
; value in the file scaled with what Thalion's fade or light level made of
; the group, value * now / file, both as sums over the group's colours
; (now: Bank_ist, file: SE_HSUMME).  At full brightness that is the value
; itself, in black it is 0, so the precomputed and hand-set values fade like
; Thalion's colours.  A channel that is 0 in the file palette takes the mean
; as without the file; a register without colours keeps its value.
srp_hand:
	movem.l	d4/d6/a4,-(sp)		; st_regs_bauen counts in d4, keeps d6/a4
	lea	SE_HSUMME+8(a0),a3
	lea	SE_HWERT+2(a0),a4
	moveq	#15-1,d7
srh_r:	move.w	(a4)+,d4		; the value from the file
	move.w	6(a2),d6		; colours in the group
	bne.b	srh_g
	move.w	d4,d0			; none: the value as it is
	addq.l	#8,a2
	addq.l	#8,a3
	bra.b	srh_w
srh_g:	moveq	#0,d5			; $0RGB
	moveq	#8,d3			; the channel: shift 8, 4, 0
srh_k:	moveq	#0,d0
	move.w	(a2)+,d0		; sum now
	move.w	(a3)+,d1		; sum in the file palette
	beq.b	srh_mittel
	move.w	d4,d2
	lsr.w	d3,d2
	and.w	#15,d2
	mulu.w	d2,d0			; value * now
	moveq	#0,d2
	move.w	d1,d2
	lsr.w	#1,d2
	add.l	d2,d0			; rounded
	divu.w	d1,d0			; / file
	cmp.w	#15,d0
	bls.b	srh_kanal
	moveq	#15,d0
	bra.b	srh_kanal
srh_mittel:
	moveq	#0,d2			; the mean, rounded
	move.w	d6,d2
	lsr.w	#1,d2
	add.l	d2,d0
	divu.w	d6,d0
srh_kanal:
	lsl.w	#4,d5
	or.w	d0,d5
	subq.w	#4,d3
	bpl.b	srh_k
	addq.l	#2,a2			; past the count
	addq.l	#2,a3
	move.w	d5,d0
srh_w:	bsr	st_ste_wort
	move.w	d0,(a1)+
	dbf	d7,srh_r
	movem.l	(sp)+,d4/d6/a4
	bra.b	srp_fertig

; Farben 1..31 aus (a2) nach Tabelle (a4) in st_summe aufaddieren.  d3.w =
; SE_RMASKE: in ein Register mit gesetztem Bit rechnen nur die Farben der
; Rampe (St_bauen, Rampenschutz).
b0st_summieren:
	moveq	#1,d7
b0su_f:	move.w	d7,d0
	add.w	d0,d0
	move.w	0(a2,d0.w),d0		; $0RGB
	moveq	#0,d1
	move.b	0(a4,d7.w),d1		; Register
	btst	d1,d3
	beq.b	b0su_ja
	cmp.w	#ST_RAMPE_ERSTE,d7
	bcs.b	b0su_n			; Kartenfarbe im Rampenregister: zaehlt nicht
b0su_ja:
	lsl.w	#3,d1
	lea	st_summe,a1
	add.w	d1,a1
	move.w	d0,d1
	lsr.w	#8,d1
	and.w	#15,d1
	add.w	d1,(a1)+
	move.w	d0,d1
	lsr.w	#4,d1
	and.w	#15,d1
	add.w	d1,(a1)+
	move.w	d0,d1
	and.w	#15,d1
	add.w	d1,(a1)+
	addq.w	#1,(a1)
b0su_n:	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	b0su_f
	rts

; $0RGB (je vier Bit) in d0 -> Farbwort des STE: je Kanal das unterste Bit
; oben (Bit 3), die oberen drei darunter.  Der ST liest nur die drei.
; Veraendert d1.
st_ste_wort:
	move.w	d0,d1
	and.w	#$0EEE,d1		; obere drei Bits je Kanal ...
	lsr.w	#1,d1			; ... eine Stelle tiefer
	and.w	#$0111,d0		; unterstes Bit je Kanal ...
	lsl.w	#3,d0			; ... nach Bit 3
	or.w	d1,d0
	rts

; ***************************************************************************
; Palette_anfang -- Grundstellung beim Oeffnen des Schirms, wie beim Falcon:
; erster Platz Main_pal, die anderen schwarz, keine Liste gesetzt.  Ohne
; Rasterliste gilt der zweite Platz, die Register sind also schwarz.
; Alle Register bleiben.
; ***************************************************************************
Palette_anfang:
	movem.l	d0/a0,-(sp)
	clr.l	Letzte_RL
	addq.w	#1,Frame_stamp		; St_zeilen_pruefen (Platz_setzen forces it too)
	lea	Main_pal,a0
	moveq	#0,d0
	bsr	Platz_setzen
	lea	Schwarz,a0
	moveq	#2,d0
	bsr	Platz_setzen
	moveq	#1,d0
	bsr	Platz_setzen
	movem.l	(sp)+,d0/a0
	rts

; ***************************************************************************
; St_raster_vbl -- je Bild: die Register des ersten Bereichs setzen und
; Timer B auf die erste Grenze stellen.  Raster_vbl (RASTER.S) ruft es aus
; der VBL-Warteschlange.  Alle Register bleiben.
;
; **Ein Interrupt je Grenze, nicht je Zeile** (Nutzer, 2026-10-02).  Timer
; B zaehlt im Ereigniszaehlmodus die Bildzeilen von TBDR herunter und loest
; bei null aus; den Zaehler fuer die naechste Grenze setzt St_raster_int.
; Auf der Karte ist das eine Grenze je Bild, im Kampf zwei, im Inventar
; keine.
; ***************************************************************************
St_raster_vbl:
	movem.l	d0/a0-a1,-(sp)
	clr.b	MFP+MFP_TBCR		; anhalten, was vom letzten Bild laeuft
	move.l	str_aktiv,d0
	beq.b	srv_out			; noch keine Liste
	move.l	d0,a0
	move.w	(a0)+,d0		; Grenzen
	lea	ST_PALETTE.w,a1
	REPT	8
	move.l	(a0)+,(a1)+		; erster Bereich
	ENDR
	tst.w	d0
	beq.b	srv_keine
	move.w	d0,str_rest
	move.l	a0,str_zeiger
	move.b	1(a0),MFP+MFP_TBDR	; angehalten: laedt auch den Zaehler
	move.b	#$FE,MFP+MFP_IPRA
	bset	#0,MFP+MFP_IERA
	bset	#0,MFP+MFP_IMRA
	move.b	#8,MFP+MFP_TBCR		; Ereigniszaehlmodus: Bildzeilen
	move.l	#St_raster_int,VEC_TIMERB.w	; the last frame may end on a step
	move.b	str_warte,d0		; running: only the reload (T118)
	tst.b	(a0)
	beq.b	srv_reload
	bsr	shi_setzen		; a sky step first
	move.b	3(a0),d0		; its next counter at once
srv_reload:
	move.b	d0,MFP+MFP_TBDR
	bra.b	srv_out
srv_keine:
	bclr	#0,MFP+MFP_IERA
srv_out:
	movem.l	(sp)+,d0/a0-a1
	rts

; ***************************************************************************
; St_raster_int -- Timer B: die 16 Register des naechsten Bereichs.
;
; **Load first, then wait for the border.**  Writing 16 registers takes
; about 300 cycles with everything around it, the border between two lines
; is about 190 cycles long.  So Timer B fires early: the interrupt loads
; the values into registers and waits until the line before the boundary
; has ended (bit 0 in IPRA).  Then everything goes out with one movem,
; about 80 cycles.
;
; **Since T118 the counter restarts by itself** (user, 2026-11-13: a whole
; line flickered at the tactic field and the portrait edge).  Before, the
; interrupt stopped Timer B and loaded one line; came it in late (another
; MFP interrupt on IPL 6 running, the YM player's Timer A or D, TOS's
; Timer C, the keyboard), the restart missed the line end, and the
; palette changed a whole line late.  Now the reload value str_warte is in
; TBDR before Timer B fires (St_raster_vbl and here), so the MFP reloads
; the counter at the very event, however late the interrupt comes.  And
; it fires two lines early (STR_FRUEH): the interrupt may come up to about
; 700 cycles late instead of about 180.  The waiting costs two lines a
; boundary, about 1000 cycles.  Measured with the TEMPORARY switch
; TIMERB_CHECK (loop turns before the write, per boundary).
;
; Wartet die Schleife zu lange (keine Bildzeile mehr), gibt sie nach rund
; 15 Zeilen auf und setzt trotzdem.
;
; **A sky step writes one register at once** (user, 2026-11-19; records
; of kind 2*r, st_regs_bauen).  It fires on the line end before its line,
; changes only the sky's colour, and its counter runs on without a stop:
; the record before put the next counter into TBDR, which the MFP reloads
; at the event itself (word 0 of the step).  So a late interrupt changes
; the colour a few points late, never the lines after.  Each handler sets
; the reload for the next event: str_warte before a boundary, the step's
; word 0 before a step.  The steps have a handler of their own,
; St_himmel_int; whoever arms a step sets the vector (shi_setzen).
; ***************************************************************************
St_raster_int:
	movem.l	d0-d7/a0-a2,-(sp)
	move.l	str_zeiger,a0
	addq.l	#2,a0			; hinter den Zaehler
	movem.l	(a0)+,d1-d7/a2		; die 16 Werte
	; The counter already runs on str_warte (reloaded at the event that
	; called us); the acknowledge cleared the pending bit.
	move.w	#300,d0
sri_warte:
	btst	#0,MFP+MFP_IPRA
	dbne	d0,sri_warte
	lea	ST_PALETTE.w,a1
	movem.l	d1-d7/a2,(a1)		; im Rand vor der ersten Zeile
	IFD	TIMERB_CHECK		; TEMPORARY diagnostic: how long it waited
	move.w	#300,d1
	sub.w	d0,d1			; loop turns; late = more than a line
	cmp.w	#63,d1
	bls.s	tbc_c
	moveq	#63,d1
tbc_c:	move.w	str_rest,d0		; which boundary: 1 = the last
	cmp.w	#3,d0
	bls.s	tbc_r
	moveq	#3,d0
tbc_r:	subq.w	#1,d0
	lsl.w	#8,d0			; 64 longs a boundary
	lsl.w	#2,d1
	add.w	d1,d0
	lea	tbc_hist,a1
	addq.l	#1,(a1,d0.w)
	ENDC
	clr.b	MFP+MFP_TBCR
	move.b	#$FE,MFP+MFP_IPRA
	subq.w	#1,str_rest
	beq.b	sri_ende		; letzte Grenze: Timer bleibt aus
	move.l	a0,str_zeiger
	move.b	1(a0),MFP+MFP_TBDR	; stopped: loads the counter too
	move.b	#8,MFP+MFP_TBCR
	move.b	str_warte,d0		; running: only the reload
	tst.b	(a0)
	beq.b	sri_reload
	bsr	shi_setzen		; before a sky step: its handler
	move.b	3(a0),d0		; and its word 0
sri_reload:
	move.b	d0,MFP+MFP_TBDR
sri_ende:
	move.b	#$FE,MFP+MFP_ISRA	; Timer B quittieren
	movem.l	(sp)+,d0-d7/a0-a2
	rte

; ***************************************************************************
; St_himmel_int -- Timer B on a sky step: one register, at once.
;
; **The write comes first** (user, 2026-11-20: "zeiger auf aktuelle farbe
; holen, farbregister setzen, zeiger [...] weitersetzen und dann raus").
; Timer B fires at the end of the line before the step; the border up to
; the next line's first point is about 190 cycles.  The first handler for
; the steps went through St_raster_int's dispatch and searched the value:
; about 140 cycles to the write, which with the interrupt's entry (about
; 70) landed it at point 73 to 85 of the next line, 40 to 50 points into
; the 3D view, a little further each frame (Hatari, T157 second build,
; EmuTOS and TOS 1.62 alike; the user saw it on the STE).  Here the write
; is the first instruction, about 20 cycles in, and needs no register:
; the pointer to the colour is the instruction's source (word r of the
; record), its target register r.  shi_setzen writes both in before the
; first step of a frame (the sky has one register), and each step moves
; the source on to the next record.  Then the bookkeeping: the next
; record, its counter's reload;
; after the last record Timer B stops for the frame (in 3D cities the
; horizon step is the last: nothing follows the sky in Thalion's C3_RL);
; before a boundary back to St_raster_int.
; ***************************************************************************
St_himmel_int:
shi_w:	move.w	str_puffer,ST_PALETTE.w	; shi_setzen: the colour, register r
	add.l	#STR_SATZ,shi_w+2	; the next step's colour
	tst.b	st_icache
	beq.b	shi_c
	bsr	St_icache_leeren	; 68020+: the changed source is fetched
shi_c:
	move.l	a0,-(sp)
	move.l	str_zeiger,a0
	subq.w	#1,str_rest
	beq.b	shi_aus			; the last record
	lea	STR_SATZ(a0),a0
	move.l	a0,str_zeiger
	tst.b	(a0)
	beq.b	shi_grenze
	move.b	3(a0),MFP+MFP_TBDR	; another step: its word 0
	bra.b	shi_q
shi_grenze:
	move.b	str_warte,MFP+MFP_TBDR	; a boundary next
	move.l	#St_raster_int,VEC_TIMERB.w
	bra.b	shi_q
shi_aus:
	clr.b	MFP+MFP_TBCR
shi_q:	move.b	#$FE,MFP+MFP_ISRA	; Timer B quittieren
	move.l	(sp)+,a0
	rte

; shi_setzen -- the next event is the sky step a0: Timer B's vector to
; St_himmel_int, its write aimed at the record's register (kind = 2*r):
; source a0+2+2r (long absolute), target $FFFF8240+2r (short absolute),
; the instruction's extension words.  Called with Timer B stopped or from
; St_raster_int, so the handler never runs half written.  Changes d0.
shi_setzen:
	moveq	#0,d0
	move.b	(a0),d0			; 2 * r
	addq.w	#2,d0
	move.l	a0,shi_w+2
	add.l	d0,shi_w+2		; the source: word r of the record
	add.w	#$823E,d0		; (ST_PALETTE-2) & $FFFF: register r
	move.w	d0,shi_w+6		; the target, short absolute
	move.l	#St_himmel_int,VEC_TIMERB.w
	tst.b	st_icache
	beq.b	shs_c
	bsr	St_icache_leeren
shs_c:	rts

; ***************************************************************************
; St_movep_zeile_060 -- one row of St_movep_schirm on a 68060, without movep
; (it has none; each one traps).  SMV_HAELFTE gives each half in movep
; order, PLANE_SWAP (D3_SUP.S, the Falcon's way) turns the two into the
; four plane words.  It stands here, not in St_movep_schirm, so that main's
; bsr Platz_setzen in FADE_SUP.S keeps its reach.
;   IN : a0 = buffer, a1 = screen row, d4.w = groups - 1, a2..a6 as in
;        St_movep_schirm.  OUT: a0, a1 behind the row; d0/d1/d3-d7 changed.
; ***************************************************************************
St_movep_zeile_060:
	SMV_HAELFTE
	move.l	d7,d0			; the left eight points, movep order
	SMV_HAELFTE
	move.l	d7,d3			; the right eight
	PLANE_SWAP			; d0 = W0:W2, d3 = W1:W3
	move.w	d0,4(a1)
	move.w	d3,6(a1)
	swap	d0
	swap	d3
	move.w	d0,(a1)
	move.w	d3,2(a1)
	addq.l	#8,a1
	dbf	d4,St_movep_zeile_060
	rts

; ***************************************************************************
; St_cpu_lesen -- the processor from the cookie _CPU, for code that differs
; from the 68000 (an STE or Mega STE with an accelerator, Hatari's STE with
; a 68020/030; user 2026-11-23).  No cookie jar or no _CPU: a 68000, as
; Code_changed assumes.  Sets st_ab_68010 (exception frames carry a format
; word) and st_icache (instruction cache: 0 none, 1 68020/030, 2 68040/060).
; Sets st_ohne_movep on a 68060 (it has no movep; each one traps):
; St_abschrift_zeigen and St_movep_schirm then write plane words.
; Supervisor.  Keeps all registers.
; ***************************************************************************
St_cpu_lesen:
	move.l	d0,-(sp)
	sf	st_ab_68010
	sf	st_icache
	sf	st_ohne_movep
	jsr	Cpu_kennung		; d0 = _CPU, -1 without it
	tst.l	d0
	bmi.b	scl_x
	cmp.l	#10,d0
	scc	st_ab_68010
	cmp.l	#20,d0
	bcs.b	scl_x
	move.b	#1,st_icache
	cmp.l	#40,d0
	bcs.b	scl_x
	move.b	#2,st_icache
	cmp.l	#60,d0
	scc	st_ohne_movep
scl_x:	move.l	(sp)+,d0
	rts

; St_icache_leeren -- the instruction cache cleared after code was changed
; (as Code_changed, from the flag instead of the cookie: also in Timer B).
; Only with st_icache set.  Supervisor.  Keeps all registers.
St_icache_leeren:
	move.l	d0,-(sp)
	cmp.b	#2,st_icache
	beq.b	sil_040
	dc.w	$4E7A,$0002		; movec cacr,d0
	or.w	#$0008,d0		; CI: clear the instruction cache
	dc.w	$4E7B,$0002		; movec d0,cacr
	bra.b	sil_x
sil_040:
	dc.w	$F4F8			; cpusha bc (68040, 68060)
sil_x:	move.l	(sp)+,d0
	rts

; ***************************************************************************
; St_tos_vor_an / St_tos_vor_aus -- TOS's MFP handlers let Timer B in (E45,
; user 2026-11-20: "geh so vor").
;
; Every MFP interrupt runs at IPL 6, so while TOS's Timer C handler (200 Hz)
; or its keyboard/mouse handler (ACIA) runs, Timer B waits, although the MFP
; ranks it higher.  The boundaries survive that (they fire STR_FRUEH lines
; early and wait); a sky step writes at once.  Measured (Hatari STE,
; scratch switch SKYCHECK, Newlake and the user's save VOR BRUNNEN,
; standing): 0.6 to 0.75 % of the sky steps came one or two lines late,
; about one frame in fifteen; with the wrapper on Timer C none of 45,000.
; The wrapper on the ACIA is the same for a moving mouse (assumed, not
; measured: Hatari cannot replay the mouse).
;
; Each wrapper drops the mask to 5 and goes on into TOS's handler.  The
; MFP runs in software end-of-interrupt mode (TOS), so while a handler is
; in service the MFP holds back every lower channel; what can come in is
; Timer B and Timer A (both ours: raster, YM; the RS232 ones are TOS's and
; unused).  Timer C (channel 5) is below the ACIA (6), so in the Timer C
; wrapper the ACIA stays masked (IMRB bit 6) until TOS's handler returns:
; TOS's two handlers still never run inside each other (key repeat and the
; keyboard buffer).  A request of the ACIA meanwhile stays pending and comes
; at the unmask.  For that return the wrapper builds a second frame with
; the interrupted SR (supervisor bit set), so TOS's rte comes back here.
; From the 68010 on a frame ends in a format word; without it TOS's rte on a
; 68020/030 took the interrupted SR for the format and left the stack wrong
; (bus errors at $484, user 2026-11-23, Hatari STE with a 68030).
;
; Hooked in Open_screen, unhooked in Close_screen (also on the emergency
; exit).  Cost about 100 cycles a Timer C tick, some 400 a frame.  Way back:
; -DTOS_IPL6=1 keeps TOS's vectors.  Keeps all registers.
; ***************************************************************************
MFP_IMRB	= $15			; Interrupt Mask B: ACIA bit 6
VEC_TIMERC	= $114
VEC_ACIA	= $118

St_tos_vor_an:
	bsr	St_cpu_lesen		; before any of our handlers runs
	bsr	St_spur_an
	IFND	TOS_IPL6
	tst.b	stv_da
	bne.b	stva_x
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	VEC_TIMERC.w,stv_tos_tc
	move.l	VEC_ACIA.w,stv_tos_acia
	move.l	#St_tc_vor,VEC_TIMERC.w
	move.l	#St_acia_vor,VEC_ACIA.w
	st	stv_da
	move.w	(sp)+,sr
stva_x:
	ENDC
	rts

St_tos_vor_aus:
	bsr	St_spur_aus
	IFND	TOS_IPL6
	tst.b	stv_da
	beq.b	stvo_x
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	stv_tos_tc,VEC_TIMERC.w
	move.l	stv_tos_acia,VEC_ACIA.w
	bset	#6,MFP+MFP_IMRB		; as TOS had it (only we mask it)
	sf	stv_da
	move.w	(sp)+,sr
stvo_x:
	ENDC
	rts

	IFND	TOS_IPL6
St_tc_vor:
	btst	#6,MFP+MFP_IMRB
	beq.b	stc_ohne		; ACIA masked already: nothing to give back
	bclr	#6,MFP+MFP_IMRB		; the ACIA waits for TOS's Timer C
	move.w	#$2500,sr		; Timer B may come in now
	tst.b	st_ab_68010
	bne.b	stc_f8
	pea	stc_zurueck(pc)		; a second frame: TOS's rte comes back
	move.w	4(sp),-(sp)		; the interrupted SR
	bra.b	stc_sr
stc_f8:	move.w	#$0114,-(sp)		; 68010+: format 0, Timer C's vector offset
	pea	stc_zurueck(pc)
	move.w	6(sp),-(sp)		; the interrupted SR
stc_sr:	or.w	#$2000,(sp)		; in supervisor mode
	move.l	stv_tos_tc,-(sp)
	rts				; into TOS's Timer C
stc_zurueck:
	bset	#6,MFP+MFP_IMRB		; the ACIA again
	rte
stc_ohne:
	move.w	#$2500,sr
	move.l	stv_tos_tc,-(sp)
	rts

St_acia_vor:
	move.w	#$2500,sr		; Timer B may come in now
	move.l	stv_tos_acia,-(sp)
	rts				; into TOS's ACIA handler
	ENDC

; ***************************************************************************
; St_spur_an / St_spur_aus -- vector 24 (spurious interrupt) to an rte while
; the game runs (STacy with a 68030 at 40 MHz, bug reports of 2026-11-21).
;
; St_tc_vor masks the ACIA in IMRB and lowers the mask to 5 at once;
; St_raster_vbl turns Timer B off under IPL 4.  If that channel had just
; requested, the MFP still drives IRQ 6 for some of its own clocks after
; the write.  A fast CPU takes the interrupt in that gap, the MFP gives no
; vector for the masked channel, the acknowledge ends in a bus error, and
; the CPU takes vector 24: TOS's handler shows bombs.  The spurious
; interrupt itself is harmless (the request stays pending in the MFP and
; comes at the unmask), so the handler only counts it.  At 8 MHz on the
; 68000 the gap is over before the mask drops.  Hatari does not model it.
; Also with -DTOS_IPL6 (St_raster_vbl has the same race).  Keeps all
; registers.
; ***************************************************************************
VEC_SPURIOUS	= $60

St_spur_an:
	tst.l	stv_tos_spur
	bne.b	ssa_x
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	VEC_SPURIOUS.w,stv_tos_spur
	move.l	#St_spurious,VEC_SPURIOUS.w
	move.w	(sp)+,sr
ssa_x:	rts

St_spur_aus:
	tst.l	stv_tos_spur
	beq.b	sso_x
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	stv_tos_spur,VEC_SPURIOUS.w
	clr.l	stv_tos_spur
	move.w	(sp)+,sr
sso_x:	rts

St_spurious:
	addq.l	#1,st_spurious		; for a savestate or a debugger
	rte

; ***************************************************************************
; Swap_check -- after the swap, is the new screen really shown?  Called from
; Anzeige_setzen (LIBRARY.S) once VBL_counter has changed.
;
; STacy with a 68030 at 40 MHz (hotfix 0.9.5.1i, 2026-11-29): a few times a
; second, standing in 2D, a frame showed the back screen while the game
; redrew it (pointer, HDOBs and the front layer missing).  Assumed: the
; shifter loads the video base at the start of the frame, but our VBL count
; (in TOS's VBL queue) runs later, behind TOS's VBL work and any interrupt at
; IPL 5 or 6.  A base written in that gap counts as taken although it is
; not.  The video counter tells: if it is not inside the new screen (with its
; border lines for the shake), wait one more VBL.  At most two extra VBLs,
; so an unexpected counter cannot hang the game.  Counted for a savestate
; or a debugger:
;   st_swap_late      the counter in the old screen: taken a frame late;
;   st_swap_torn      the counter in neither screen: the shifter reloaded
;                     the base between its high and its middle byte (torn
;                     video base, main's docs/05 "Open: functions"), or an
;                     unexpected counter;
;   st_swap_deferred  (St_base_write_ok) the base left to the VBL; such a
;                     swap is late by design and not counted again here.
; Supervisor.  Keeps all registers.
; ***************************************************************************
VIDEO_CNT_H	= $FFFF8205		; video address counter, high/mid/low
VIDEO_CNT_M	= $FFFF8207
VIDEO_CNT_L	= $FFFF8209

Swap_check:
	movem.l	d0-d3,-(sp)
	moveq	#1,d3			; at most two more VBLs
sc_neu:
	bsr.b	st_videozaehler		; d0 = the counter
	move.l	Schirm_vorn,d1
	beq.b	sc_x
	bsr.b	sc_drin
	bcs.b	sc_x			; inside the new screen
	tst.b	st_base_spaeter
	bne.b	sc_warten_an		; the VBL writes it: counted already
	move.l	Off_screen,d1
	bsr.b	sc_drin
	bcs.b	sc_spaet		; still the old screen
	addq.l	#1,st_swap_torn		; neither screen
	bra.b	sc_warten_an
sc_spaet:
	addq.l	#1,st_swap_late
sc_warten_an:
	move.w	VBL_counter,d0		; the base stays written: next frame
sc_warten:
	cmp.w	VBL_counter,d0
	beq.b	sc_warten
	dbf	d3,sc_neu
sc_x:	sf	st_base_spaeter
	movem.l	(sp)+,d0-d3
	rts

; sc_drin -- is the counter d0 inside the screen at d1, with its border
; lines (the shake, SCHIRM_RAND above and below)?  OUT: C set: inside.
; Changes d1.
sc_drin:
	neg.l	d1
	add.l	d0,d1			; counter - screen
	add.l	#SCHIRM_RAND*SCRROW,d1
	cmp.l	#(SCRH+2*SCHIRM_RAND)*SCRROW,d1
	rts

; st_videozaehler -- d0.l = the video counter ($FF8205/07/09).  It runs
; while it is read byte by byte; a carry between two reads would put it
; 256 bytes or 64 KB off (a false st_swap_torn), so the high and the middle
; byte are read again until they agree.  Changes d1.
st_videozaehler:
	moveq	#0,d0
	move.b	VIDEO_CNT_H.w,d0
	swap	d0
	move.b	VIDEO_CNT_M.w,d0
	lsl.w	#8,d0
	move.b	VIDEO_CNT_L.w,d0
	moveq	#0,d1
	move.b	VIDEO_CNT_H.w,d1
	swap	d1
	move.b	VIDEO_CNT_M.w,d1
	lsl.w	#8,d1			; its low byte 0
	eor.l	d0,d1
	and.l	#$FFFF00,d1
	bne.b	st_videozaehler		; a carry in between: once more
	rts

; ***************************************************************************
; St_base_write_ok -- BASE_WRITE_OK (vorspann.i) for the ST: may
; Base_on_swap (LIBRARY.S) write a new high byte of the video base now?
; The shifter reloads the base from the registers at the start of each
; frame; if that falls between the high and the middle byte, one frame
; shows memory 64 KB away (torn video base).  The reload comes after the
; last line of the shown screen, in the lower border or the blank, and
; there the counter stands still at the screen's end, so how close the
; reload is cannot be seen: from BASE_MARGIN lines before the end on, the
; answer is "not now", and the VBL writes the base right after the reload
; (Basis_setzen), one VBL later.  BASE_MARGIN covers an interrupt between
; the two writes (some thousand cycles; a line is 512 cycles at 8 MHz) and
; the shake: the base written now may lie up to SCHIRM_RAND lines from the
; one the counter runs on.  A counter outside the shown screen is
; unexpected: "not now" too, the safe way.
;   IN : d0.l = the new base, whose high byte differs from the written one
;        (not used: only where the beam is counts).  Outside the VBL,
;        supervisor.
;   OUT: Z clear: write now; Z set: not now (counted in st_swap_deferred,
;        st_base_spaeter tells Swap_check).  All registers stay.
; ***************************************************************************
BASE_MARGIN	= SCHIRM_RAND+8		; lines before the end: "not now"

St_base_write_ok:
	movem.l	d0-d2,-(sp)
	bsr.b	st_videozaehler		; d0 = the counter
	moveq	#0,d1			; the base written now, the one shown
	move.b	VIDEO_BASE_H.w,d1
	swap	d1
	move.b	VIDEO_BASE_M.w,d1
	lsl.w	#8,d1
	tst.b	Feinbasis
	beq.b	sbw_grob
	move.b	VIDEO_BASE_L.w,d1	; the low byte from the STE on
sbw_grob:
	sub.l	d1,d0			; counter - base
	add.l	#SCHIRM_RAND*SCRROW,d0
	cmp.l	#(SCHIRM_RAND+SCRH-BASE_MARGIN)*SCRROW,d0
	scs	d2			; set: now
	bcs.b	sbw_x
	addq.l	#1,st_swap_deferred
	st	st_base_spaeter
sbw_x:	tst.b	d2			; Z set: not now
	movem.l	(sp)+,d0-d2		; (movem leaves the flags)
	rts

; ***************************************************************************
; E12, Weg B: Abschriften der 3D-Bloecke in Registernummern (docs/12,
; Erkenntnis 242).
;
; Der 3D-Puffer (MOVEP_ptr) traegt Farbnummern 0..15, und St_movep_schirm
; setzt jedes Bild alle 144x144 Punkte ueber ST_TAB in Register um (1,27 Mio.
; Takte).  Alles, was Thalion in den Puffer malt, kopiert er unveraendert aus
; drei Sorten Bloecken: Waende (Wall_handles, mit den Overlays darin),
; Objekte (Object_handles) und der vorgeschobene Horizont
; (Horizon_preshift_handle); dazu die Fuellfarben Sky_colour und
; Floor_colour.  Alle haben das Format des Puffers: je acht Punkte vier
; Byte, Ebene 0..3.  Durchsichtig ist "alle vier Bits null", und Register 0
; gehoert der Farbe 0 allein.
;
; **Thalions Bloecke bleiben unveraendert.**  Hier entsteht eine Abschrift in
; Registernummern, in einem eigenen Speicherblock ausserhalb der
; Handle-Tabelle (die hat nur 199 Plaetze).  Waehrend eines 3D-Bilds gibt
; Claim_pointer fuer diese Handles die Abschrift heraus; dann steht im Puffer
; schon das Register, und Show_MOVEP_screen kopiert nur noch (St_abschrift_
; zeigen).  Sky_colour und Floor_colour stehen fuer die Dauer des Bilds in
; Registern und danach wieder wie zuvor.
;
; Ablauf:
;   - The frame starts with Claim_pointer on MOVEP_handle, if the block has
;     the size of the MOVEP buffer: Thalion claims it in Update_3D_display
;     before anything else and only there.  The size check matters: until
;     the next 3D map allocates its buffer, MOVEP_handle names a freed
;     handle whose number may already belong to another block (finding 243).
;     St_abschrift_bild checks, allocates the copies and sets sab_aktiv.
;   - Ende ist Show_MOVEP_screen (D3_SUP.S): St_abschrift_zeigen.
;   - Colouring is lazy: a copy is coloured when Thalion first claims its
;     handle in a frame with the current set (sab_ok, sab_eins_faerben), so
;     a map change colours only what the first picture shows, the rest when
;     it comes into view.  If the set of the 3D rows changes (another entry
;     or ST_GEN), all copies count as uncoloured again; a light level does
;     not change it (st_blende).
;   - If Thalion frees a handle that has a copy (Free_memory) or invalidates
;     it (Invalidate_memory: overlays are painted), all copies go
;     (St_abschrift_weg), but the block is parked, not given back: up to
;     SAB_PARKS maps keep their coloured copies, keyed by the set, the
;     length and the file entry the block holds (MEM_KEY, main 122ee4b),
;     or, for a block without a valid key (walls with overlays: Thalion
;     loads them unique and invalidates them, 3D_MAP.S), two checksums of
;     Thalion's block (sab_parken).  The key stays right across a reload
;     from disk; the switch PARKCHECK computes the checksums on every key
;     hit as well and counts differences (pkc_treffer, pkc_diff).  Coloring
;     first looks there (sab_aus_park), so town -> house -> town colours the
;     town once.  A park of the set becomes the copies again, its pieces
;     as they are, and what it lacks gets a piece of its own: nothing is
;     copied (sab_park_nehmen, E44; up to SAB_STUECKE pieces).  Parks go when less than MEM_RESERVE stays free, when the
;     copies of a new map find no memory, and in Kill_unclaimed_memory.
; Der alte Weg (St_movep_schirm) bleibt, wenn kein Speicher da ist oder die
; 144 Zeilen nicht einen Satz haben.  Floors and ceilings (68020+: an
; accelerated ST, the ST build on a Falcon or a TT) keep the copies since
; 2026-12-04: our texel loop writes registers through Floor_spread
; (sab_boden_tabelle, D3_FLOOR.S); only Thalion's own Draw_floor
; (D3_THALION, D3CHECK's inner run) takes the old way.
; ***************************************************************************

; St_alt_alter -- MEM_OLD_HOOK (vorspann.i, E44): OUT d0.l = the stamp
; (mem_uhr) of the oldest park, 0 if none.  All other registers are kept.
; St_alt_weg -- MEM_OLD_GO_HOOK: the oldest park goes back to TOS.  All
; registers but d0 are kept.  Neither calls the memory list.
St_alt_alter:
	movem.l	d1/a0/a2,-(sp)
	bsr	sab_aeltester		; a2, Z: none (d0 = 0)
	beq.b	saa_aus
	move.l	PK_ALTER(a2),d0
saa_aus:
	movem.l	(sp)+,d1/a0/a2
	rts

St_alt_weg:
	movem.l	d1/a0/a2,-(sp)
	bsr	sab_aeltester
	beq.b	saw_aus
	bsr	sab_park_frei
saw_aus:
	movem.l	(sp)+,d1/a0/a2
	rts

; ***************************************************************************
; St_abschrift_zeiger -- der Haken in Claim_pointer (MEMORY.S).
;   IN : d0.b = Handle, a0 = sein Eintrag in memtab (gueltig)
;   OUT: d0 = Adresse: im 3D-Bild die Abschrift, wenn es eine gibt, sonst
;        MEM_ADR(a0).  Alle uebrigen Register bleiben.
; ***************************************************************************
SAB_MOVEP_LEN	equ	(144*144)/2+100	; Thalion's MOVEP buffer (3D_MAP.S)
SAB_PARKS	equ	6		; maps whose coloured copies are kept (E44: 2 before)
SAB_PE		equ	128		; copies per park
; TEX_RESERVE: free memory the 3D renderer's wall forms must leave
; (D3_TEX.S, Falcon Tempo's E33; FALCON_LIB.S has 0).  The reserves of the
; parks and of the central cache are thresholds on the same free memory,
; not amounts of their own, so the larger of the two, not their sum (user,
; 2026-11-18).  Since E44 (2026-11-19) all of them are MEM_RESERVE.
TEX_RESERVE	equ	MEM_RESERVE
SAB_STUECKE	equ	4		; pieces of a park or of the copies (E44)
PK_BLOCK	equ	0		; .l * SAB_STUECKE the pieces at TOS, the
				; used ones first; PK_BLOCK 0: park empty
PK_ALTER	equ	4*SAB_STUECKE	; .l when parked or last used (mem_uhr, E44)
PK_N		equ	PK_ALTER+4	; .w entries
PK_KEY		equ	PK_N+2		; 16 bytes: ST_TAB 0..15 of the set
PK_E		equ	PK_KEY+16	; the entries
PE_ADR		equ	0		; .l the copy in one of the pieces
PE_LEN		equ	4		; .l MEM_LEN of Thalion's block
PE_SUM		equ	8		; .l its checksums (sab_kennung)
PE_HASH		equ	12
PE_KEY		equ	16		; .l MEM_KEY of Thalion's block, 0: none
PE_SZ		equ	20
PK_SZ		equ	PK_E+SAB_PE*PE_SZ

; It runs on every claim, about 110 times a 3D frame (Falcon Tempo's wish,
; 2026-12-05), so the common cases come first and save no more than they
; use: outside a frame no register; a block coloured with this set, or one
; without a copy, only a1.  Only a copy not yet coloured asks D3_tex_owns
; and colours.  sab_tab is read on every call, never remembered: copies
; come only at the start of a frame (St_abschrift_bild) and go only all
; together, with sab_aktiv (sab_weg).
St_abschrift_zeiger:
	cmp.b	MOVEP_handle,d0
	beq.b	saz_movep
saz_kein_bild:
	tst.b	sab_aktiv
	bne.b	saz_bild
	move.l	MEM_ADR(a0),d0		; no frame with copies runs
	rts
saz_movep:
	; Between Remove_3D_map_data and the next allocation MOVEP_handle still
	; names the freed handle, and Allocate_memory hands the number out
	; again: only Thalion's MOVEP buffer itself starts a frame (finding 243).
	cmp.l	#SAB_MOVEP_LEN,MEM_LEN(a0)
	bne.b	saz_kein_bild
	bsr	St_abschrift_bild	; Beginn eines 3D-Bilds
	move.l	MEM_ADR(a0),d0
	rts
saz_bild:
	move.l	a1,-(sp)
	and.w	#$FF,d0			; d0.w = handle
	lea	sab_ok,a1
	tst.b	0(a1,d0.w)
	bne.b	saz_da			; coloured with this set
	add.w	d0,d0
	add.w	d0,d0
	lea	sab_tab,a1
	tst.l	0(a1,d0.w)
	bne.b	saz_neu			; a copy, not yet coloured
saz_original:
	move.l	MEM_ADR(a0),d0		; no copy: Thalion's block
	move.l	(sp)+,a1
	rts
saz_da:	add.w	d0,d0
	add.w	d0,d0
	lea	sab_tab,a1
saz_tab:
	move.l	0(a1,d0.w),d0		; a1 = sab_tab, d0.w = handle*4
	beq.b	saz_original
	move.l	(sp)+,a1
	rts
saz_neu:
	move.l	d1,-(sp)
	move.w	d0,d1
	lsr.w	#2,d1			; d1.w = handle
	move.w	d1,d0
	jsr	D3_tex_owns		; E33: a block the renderer draws from its
	tst.l	d0			; own form needs no copy; Thalion's block
	bne.b	saz_neu_original	; goes out uncoloured.  Not kept in sab_ok:
					; the answer can change between frames
	bsr	sab_eins_faerben	; colours, sets sab_ok (Z: no copy)
	beq.b	saz_neu_original
	move.w	d1,d0
	move.l	(sp)+,d1
	add.w	d0,d0
	add.w	d0,d0
	bra.b	saz_tab			; a1 = sab_tab still: both calls keep it
saz_neu_original:
	move.l	(sp)+,d1
	bra.b	saz_original

; ***************************************************************************
; St_abschrift_weg -- the hook in Free_memory and Invalidate_memory.
;   IN : d0.b = handle.  If it has a copy, all copies go and their block is
;   parked (St_abschrift_parken).
; St_abschrift_alle_weg -- all copies, all parks and the central cache's
;   pieces go back to TOS (Kill_unclaimed_memory, Thalion's way out of a
;   full memory).
;   All registers are preserved.
; ***************************************************************************
St_abschrift_weg:
	movem.l	d0/a0,-(sp)
	and.w	#$FF,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	sab_tab,a0
	tst.l	0(a0,d0.w)
	movem.l	(sp)+,d0/a0		; movem laesst die Bedingungen stehen
	bne.b	St_abschrift_parken
	rts

St_abschrift_parken:
	movem.l	d0-d7/a0-a6,-(sp)
	st	d7
	bsr	sab_weg
	movem.l	(sp)+,d0-d7/a0-a6
	rts

St_abschrift_alle_weg:
	movem.l	d0-d7/a0-a6,-(sp)
	sf	d7
	bsr	sab_weg
	bsr	sab_parks_weg
sawa_st:
	bsr	cc_stueck_weg		; and the central cache's pieces (E43)
	bne.b	sawa_st
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; sab_weg -- all copies go; their block is parked (d7.b set) or given back.
; Changes d0-d6/a0-a4.
sab_weg:
	bsr	sab_ende		; ein laufendes Bild faellt auf den alten Weg
	tst.l	sab_block
	beq.b	sw_leer
	lea	sab_block,a0		; the pieces leave the copies first
	lea	spk_bloecke,a1
	moveq	#SAB_STUECKE-1,d0
sw_b:	move.l	(a0),(a1)+
	clr.l	(a0)+
	dbf	d0,sw_b
	tst.b	d7
	beq.b	sw_frei
	bsr	sab_parken		; reads sab_tab, sab_ok, sab_satz
	bra.b	sw_leer
sw_frei:
	lea	spk_bloecke,a0
	bsr	sab_stuecke_frei
sw_leer:
	lea	sab_tab,a0
	move.w	#256-1,d0
sw_l:	clr.l	(a0)+
	dbf	d0,sw_l
	bsr	sab_ok_leeren
	clr.l	sab_satz
	rts

; ***************************************************************************
; St_abschrift_bild -- Beginn eines 3D-Bilds.  Alle Register bleiben.
; ***************************************************************************
St_abschrift_bild:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	sab_ende		; ein Bild ohne Show (sollte nicht sein)
	; Floors and ceilings (68020+): ours write registers through
	; Floor_spread (below), so the copies stay.  Thalion's Draw_floor and
	; Draw_ceiling write colour numbers: with D3_THALION, and in D3CHECK's
	; inner run, the frame takes the old way, so D3CHECK compares two
	; pictures in colour numbers.
	IFD	D3_THALION
	tst.b	Floor_ceiling_status
	bne	sbb_aus
	ENDC
	IFD	D3CHECK
	tst.b	Floor_ceiling_status
	bne	sbb_aus
	ENDC
	; ---- ein Satz fuer alle 144 Zeilen ----
	bsr	St_zeilen_pruefen
	move.w	#Map3D_Y,d0
	bsr	St_zeilensatz_schnell
	move.l	a0,a2			; a2 = Satz
	move.w	#144-2,d7
sbb_z:	addq.w	#1,d0
	bsr	St_zeilensatz_schnell
	cmpa.l	a0,a2
	bne	sbb_aus
	dbf	d7,sbb_z
	; ---- hat jedes Handle des Bilds eine Abschrift? ----
	bsr	sab_handles_pruefen	; Z: alle da
	beq.b	sbb_da
	bsr	St_abschrift_parken	; a new handle: the old copies are parked
	bsr	sab_park_nehmen		; Z: a whole park is the block again
	beq.b	sbb_da
	bsr	sab_anlegen		; Z: angelegt
	bne	sbb_aus			; kein Speicher: alter Weg
sbb_da:
	; ---- gefaerbt mit diesem Satz? ----
	cmpa.l	sab_satz,a2
	bne.b	sbb_faerben
	move.w	ST_GEN(a2),d0
	cmp.w	sab_gen,d0
	beq.b	sbb_gefaerbt
sbb_faerben:
	bsr	sab_ok_leeren		; colour each copy on its first use
	move.l	ST_TAB(a2),sab_schluessel	; the key of the parks
	move.l	ST_TAB+4(a2),sab_schluessel+4
	move.l	ST_TAB+8(a2),sab_schluessel+8
	move.l	ST_TAB+12(a2),sab_schluessel+12
	move.l	a2,sab_satz
	move.w	ST_GEN(a2),sab_gen
sbb_gefaerbt:
	; ---- Fuellfarben fuer dieses Bild in Registern ----
	bsr	sab_tabellen
	move.l	Sky_colour,d0
	move.l	d0,sab_himmel
	bsr	sab_ein_langwort
	move.l	d0,Sky_colour
	move.l	Floor_colour,d0
	move.l	d0,sab_boden
	bsr	sab_ein_langwort
	move.l	d0,Floor_colour
	bsr	sab_boden_tabelle	; Floor_spread: the texels in registers
	st	sab_aktiv
	lea	ST_TAB(a2),a0		; the renderer's forms in this set's colours
	bra.b	sbb_tex
sbb_aus:
	sub.l	a0,a0			; way 3: the colour numbers themselves
sbb_tex:
	move.l	#TEX_RESERVE,d1		; what the forms must leave free
	jsr	D3_tex_frame		; E33 (D3_TEX.S): all registers stay
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; sab_ende -- ein laufendes Bild beenden: Fuellfarben zurueck, sab_aktiv aus.
; Floor_spread goes back to Thalion's colours whether a frame ran or not
; (Show_MOVEP_screen calls this after D3_frame_end, which draws the last
; deferred floor).  Alle Register bleiben.
sab_ende:
	move.l	#fl_spread,Floor_spread
	tst.b	sab_aktiv
	beq.b	sae_aus
	sf	sab_aktiv
	move.l	sab_himmel,Sky_colour
	move.l	sab_boden,Floor_colour
sae_aus:
	rts

; sab_boden_tabelle -- the texel table of floor and ceiling for the set a2:
; entry c = what fl_spread holds for the register colour c gets in the 3D
; rows (the mapping the copies use, ST_TAB), so the floor writes registers
; as the copied walls do and Show_MOVEP_screen only copies.  Floor_spread
; points at it until sab_ende (D3_FLOOR.S, the head).  Colour 0 keeps
; register 0.  Alle Register bleiben.
sab_boden_tabelle:
	movem.l	d0-d1/a0-a1,-(sp)
	lea	fl_spread,a0
	lea	sab_spread,a1
	moveq	#0,d0
sbt_c:	moveq	#15,d1
	and.b	ST_TAB(a2,d0.w),d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	0(a0,d1.w),(a1)+
	addq.w	#1,d0
	cmp.w	#16,d0
	bcs.b	sbt_c
	move.l	#sab_spread,Floor_spread
	movem.l	(sp)+,d0-d1/a0-a1
	rts

; sab_handles_pruefen -- jedes Handle des Bilds (Waende, Objekte, Horizont)
; mit Abschrift?  OUT: Z gesetzt, wenn ja.  Veraendert d0-d2/a0-a1.
; sab_handles -- dieselbe Liste: fuer jedes Handle (d0.w, nicht null)
; einmal a1 rufen (auch doppelte).  Veraendert d0-d2/a0, und was a1 tut.
sab_handles_pruefen:
	lea	sabp_eins,a1
	sf	sab_fehlt
	bsr.b	sab_handles
	tst.b	sab_fehlt
	rts
sabp_eins:
	movem.l	d0/a0,-(sp)
	add.w	d0,d0
	add.w	d0,d0
	lea	sab_tab,a0
	tst.l	0(a0,d0.w)
	bne.b	sabp_da
	st	sab_fehlt
sabp_da:
	movem.l	(sp)+,d0/a0
	rts

sab_handles:
	lea	Wall_handles,a0
	move.w	Nr_of_walls,d1
	bsr.b	sabh_reihe
	lea	Object_handles,a0
	move.w	Nr_of_objects,d1
	bsr.b	sabh_reihe
	tst.b	Horizon_flag
	beq.b	sabh_aus
	lea	Horizon_preshift_handle,a0
	moveq	#1,d1
	bsr.b	sabh_reihe
sabh_aus:
	rts
sabh_reihe:
	bra.b	sabh_e
sabh_l:	moveq	#0,d0
	move.b	(a0)+,d0
	beq.b	sabh_e
	movem.l	d1/a0,-(sp)
	jsr	(a1)
	movem.l	(sp)+,d1/a0
sabh_e:	dbf	d1,sabh_l
	rts

; sab_anlegen -- einen Block fuer alle Abschriften holen und verteilen.
; Vorher ist sab_tab leer.  OUT: Z gesetzt, wenn angelegt; sonst bleibt
; sab_tab leer.  Veraendert d0-d7/a0-a1.
sab_anlegen:
	clr.l	sab_summe
	lea	saba_zaehlen,a1		; 1. Laengen zaehlen, jedes Handle einmal
	bsr.b	sab_handles
	move.l	sab_summe,d0
	beq.b	saba_nichts
	bsr	sab_malloc		; gives up parks if it must
	tst.l	d0
	beq.b	saba_nichts
	move.l	d0,sab_block
	move.l	d0,sab_frei
	bsr.b	sab_verteilen		; 2. Adressen verteilen
	clr.l	sab_satz		; noch nicht gefaerbt
	bsr	sab_ok_leeren
	moveq	#0,d0			; Z
	rts

; sab_verteilen -- each copy counted (-1 in sab_tab) gets its place, from
; sab_frei on.  Changes d0-d1/a0.
sab_verteilen:
	lea	sab_tab,a0
	moveq	#0,d0			; Handle
saba_v:	cmp.l	#-1,(a0)
	bne.b	saba_vw
	movem.l	d0/a0,-(sp)
	jsr	Mem_eintrag		; a0 = Eintrag
	move.l	MEM_LEN(a0),d1
	movem.l	(sp)+,d0/a0
	addq.l	#3,d1
	and.w	#-4,d1
	move.l	sab_frei,(a0)
	add.l	d1,sab_frei
saba_vw:
	addq.l	#4,a0
	addq.w	#1,d0
	cmp.w	#256,d0
	bcs.b	saba_v
	rts
saba_nichts:
	lea	sab_tab,a0		; die Zaehlmarken wieder weg
	move.w	#256-1,d0
saba_l:	clr.l	(a0)+
	dbf	d0,saba_l
	moveq	#1,d0			; Z frei
	rts

saba_zaehlen:
	movem.l	d0-d1/a0-a1,-(sp)
	move.w	d0,d1
	add.w	d1,d1
	add.w	d1,d1
	lea	sab_tab,a1
	tst.l	0(a1,d1.w)
	bne.b	sabz_aus		; schon gezaehlt
	jsr	Mem_eintrag
	beq.b	sabz_aus		; Handle ohne Block
	move.l	#-1,0(a1,d1.w)
	move.l	MEM_LEN(a0),d0
	addq.l	#3,d0
	and.w	#-4,d0
	add.l	d0,sab_summe
sabz_aus:
	movem.l	(sp)+,d0-d1/a0-a1
	rts

; sab_park_nehmen -- a park of the set a2 that has copies of the picture
; becomes the copies again, its pieces as they are: nothing is copied, and
; the map is not in memory twice (E44, user 2026-11-19).  The copies the
; park lacks (what was not in view last time) get a piece of their own and
; are coloured on first use as before.  A park with SAB_STUECKE pieces that
; lacks something is not taken: sab_anlegen makes one block and copies
; from the park (sab_aus_park), so the pieces come together again.
; Matching is that of sab_aus_park: key and length, or length and checksums.
; IN: a2 = the set.  OUT: Z set if taken: sab_block, sab_tab, sab_ok,
; sab_summe, sab_satz, sab_gen and sab_schluessel are set; else sab_tab and
; sab_ok stay empty.  Changes d0-d7/a0-a1/a3-a4.
sab_park_nehmen:
	IFD	PARKCHECK
	moveq	#1,d0			; the switch checks every key hit: copy
	rts
	ENDC
	move.l	a2,-(sp)		; the set
	lea	sab_parks,a2
	moveq	#SAB_PARKS-1,d0
spn_p:	tst.l	PK_BLOCK(a2)
	beq	spn_pw
	move.l	(sp),a0			; the same set?
	lea	ST_TAB(a0),a0
	lea	PK_KEY(a2),a1
	moveq	#4-1,d1
spn_k:	cmpm.l	(a0)+,(a1)+
	dbne	d1,spn_k
	bne.b	spn_pw
	move.w	d0,-(sp)
	clr.w	spn_treffer
	clr.l	spn_neu
	clr.l	sab_summe
	bsr	sab_ok_leeren
	lea	spn_eins,a1		; each handle: its copy in the park, or counted
	bsr	sab_handles
	move.w	(sp)+,d0
	tst.w	spn_treffer
	beq.b	spn_nicht		; nothing of the picture in it
	tst.l	spn_neu
	beq.b	spn_nehmen		; all there
	tst.l	PK_BLOCK+(SAB_STUECKE-1)*4(a2)
	beq.b	spn_nehmen		; a free place for one more piece
spn_nicht:
	bsr	spn_leeren
spn_pw:	lea	PK_SZ(a2),a2
	dbf	d0,spn_p
	move.l	(sp)+,a2
	moveq	#1,d0			; Z frei: none
	rts
spn_nehmen:
	lea	PK_BLOCK(a2),a0		; the pieces are the copies again,
	lea	sab_block,a1		; the slot is free
	moveq	#SAB_STUECKE-1,d1
spn_s:	move.l	(a0),(a1)+
	clr.l	(a0)+
	dbf	d1,spn_s
	move.l	(sp)+,a2
	move.l	spn_neu,d0		; what the park lacks: a piece of its own
	beq.b	spn_fertig
	bsr	sab_malloc		; may give parks back; this one is out
	tst.l	d0
	beq.b	spn_kein
	lea	sab_block,a0		; into the first free place
spn_f:	tst.l	(a0)+
	bne.b	spn_f
	move.l	d0,-4(a0)
	move.l	d0,sab_frei
	bsr	sab_verteilen
spn_fertig:
	move.l	ST_TAB(a2),sab_schluessel
	move.l	ST_TAB+4(a2),sab_schluessel+4
	move.l	ST_TAB+8(a2),sab_schluessel+8
	move.l	ST_TAB+12(a2),sab_schluessel+12
	move.l	a2,sab_satz		; coloured with this set: sab_ok
	move.w	ST_GEN(a2),sab_gen
	moveq	#0,d0			; Z
	rts
spn_kein:
	lea	sab_block,a0		; no memory: the park goes, the old way
	bsr	sab_stuecke_frei
	bsr	spn_leeren
	moveq	#1,d0			; Z frei
	rts

; spn_leeren -- sab_tab and sab_ok empty again.  Changes d1/a0.
spn_leeren:
	lea	sab_tab,a0
	move.w	#256-1,d1
spnl_l:	clr.l	(a0)+
	dbf	d1,spnl_l
	bra	sab_ok_leeren

; spn_eins -- for sab_handles: the copy of handle d0.w in the park a2 into
; sab_tab and sab_ok (spn_treffer), else -1 and its length in spn_neu.
; Each length goes into sab_summe.  Keeps a1/a2; changes d0-d7/a0/a3/a4.
spn_eins:
	move.w	d0,d6
	add.w	d6,d6
	add.w	d6,d6
	lea	sab_tab,a0
	tst.l	0(a0,d6.w)
	bne	spne_aus		; seen before
	move.w	d0,-(sp)
	jsr	Mem_eintrag		; a0 = entry
	beq	spne_ohne		; no block: no copy (as sab_anlegen)
	move.l	a0,a3
	move.l	MEM_LEN(a3),d3
	move.l	d3,d0
	addq.l	#3,d0
	and.w	#-4,d0
	add.l	d0,sab_summe
	bsr	sab_schluessel_von
	move.l	d0,d5			; its key, 0: none
	sf	d7			; checksums not computed yet
	lea	PK_E(a2),a4
	move.w	PK_N(a2),d4
	bra.b	spne_e
spne_l:	cmp.l	PE_LEN(a4),d3
	bne.b	spne_w
	tst.l	d5
	beq.b	spne_summe		; no key: by the checksums
	cmp.l	PE_KEY(a4),d5
	beq.b	spne_da
	bra.b	spne_w
spne_summe:
	tst.l	PE_KEY(a4)		; parked with a key: it has no checksums
	bne.b	spne_w
	move.w	d4,-(sp)
	bsr	sap_summen		; d1/d2, once
	move.w	(sp)+,d4
	cmp.l	PE_SUM(a4),d1
	bne.b	spne_w
	cmp.l	PE_HASH(a4),d2
	beq.b	spne_da
spne_w:	lea	PE_SZ(a4),a4
spne_e:	dbf	d4,spne_l
	lea	sab_tab,a0		; not in the park: counted for the new piece
	move.l	#-1,0(a0,d6.w)
	move.l	d3,d0
	addq.l	#3,d0
	and.w	#-4,d0
	add.l	d0,spn_neu
	bra.b	spne_ohne
spne_da:
	lea	sab_tab,a0
	move.l	PE_ADR(a4),0(a0,d6.w)
	move.w	(sp),d0
	lea	sab_ok,a0		; coloured with this set already
	st	0(a0,d0.w)
	addq.w	#1,spn_treffer
spne_ohne:
	addq.l	#2,sp
spne_aus:
	rts

; sab_tabellen -- st_mv_s und st_mv_t fuer den Satz a2 bereitstellen.
; Alle Register bleiben.
sab_tabellen:
	movem.l	d0/a0,-(sp)
	tst.b	st_mv_s_fertig
	bne.b	sabt_s
	bsr	st_mv_s_bauen
sabt_s:	move.l	a2,a0
	cmpa.l	st_mv_satz,a0
	bne.b	sabt_neu
	move.w	ST_GEN(a0),d0
	cmp.w	st_mv_gen,d0
	beq.b	sabt_aus
sabt_neu:
	bsr	st_mv_bauen
sabt_aus:
	movem.l	(sp)+,d0/a0
	rts

; sab_ein_langwort -- acht Punkte d0 (movep-Lage) in Register.  Nach
; sab_tabellen.  Alle uebrigen Register bleiben.
sab_ein_langwort:
	movem.l	d5-d7/a0/a2-a6,-(sp)
	move.l	d0,sab_puffer
	lea	sab_puffer,a0
	bsr	sab_zeiger_tabellen
	SMV_HAELFTE
	move.l	d7,d0
	movem.l	(sp)+,d5-d7/a0/a2-a6
	rts

; a2 = st_mv_s, a3..a6 = st_mv_t Byte 0..3, wie in St_movep_schirm.
sab_zeiger_tabellen:
	lea	st_mv_s,a2
	lea	st_mv_t,a3
	lea	256*4(a3),a4
	lea	256*4(a4),a5
	lea	256*4(a5),a6
	rts

; sab_eins_faerben -- colour the copy of one handle for the current set,
; from a park if one has it.  IN: d1.w = handle, a0 = its memtab entry.
; OUT: Z set if the handle has no copy.  All registers are preserved.
sab_eins_faerben:
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	d1,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	sab_tab,a1
	move.l	0(a1,d0.w),d0
	beq.b	sef_aus			; no copy: Z
	lea	sab_ok,a1
	st	0(a1,d1.w)
	move.l	d0,a1			; Ziel
	bsr	sab_aus_park		; Z: found and copied
	beq.b	sef_fertig
	move.l	sab_satz,a2
	bsr	sab_tabellen		; st_mv_s, st_mv_t fuer a2
	move.l	MEM_LEN(a0),d4
	addq.l	#3,d4
	lsr.l	#2,d4			; Langworte
	move.l	MEM_ADR(a0),a0		; Quelle
	bsr	sab_block_faerben
sef_fertig:
	moveq	#1,d0			; Z frei
sef_aus:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; sab_block_faerben -- d4.l longwords from a0 (Thalion's block) to a1 (the
; copy) in register numbers.  After sab_tabellen.  Changes d4-d7/a0-a1.
sab_block_faerben:
	movem.l	a2-a6,-(sp)
	bsr	sab_zeiger_tabellen
	bra.b	sbf_e
sbf_l:	SMV_HAELFTE
	move.l	d7,(a1)+
sbf_e:	subq.l	#1,d4
	bpl	sbf_l
	movem.l	(sp)+,a2-a6
	rts

; sab_kennung -- two checksums over d4.l longwords from a0 (below 65536,
; the largest block is the horizon with 11520): d1 the sum, d2 rotated and
; xor-ed, so the order counts too.  Changes d0-d2/d4/a0.
sab_kennung:
	moveq	#0,d1
	moveq	#0,d2
	subq.l	#1,d4
	bmi.b	skn_aus
skn_l:	move.l	(a0)+,d0
	add.l	d0,d1
	rol.l	#1,d2
	eor.l	d0,d2
	dbf	d4,skn_l
skn_aus:
	rts

; sab_schluessel_von -- the file entry a block holds, as a park keys it.
; IN: a0 = memtab entry.  OUT: d0.l = MEM_KEY, 0 (Z set) if it has none or
; is invalid (Thalion changed it after loading).  All else is preserved.
sab_schluessel_von:
	moveq	#0,d0
	btst	#ART_UNGUELTIG,MEM_ART(a0)
	bne.b	ssv_aus
	move.l	MEM_KEY(a0),d0
ssv_aus:
	rts

; sab_aus_park -- a parked copy of this block with this set?  Then copy it.
; IN: a0 = memtab entry, a1 = the copy.  A block with a key (sab_schluessel_
; von) is found by key and length; one without by length and checksums,
; which are only computed when a park with the same set has an entry of
; the same length.  OUT: Z set if copied.  All registers are preserved.
sab_aus_park:
	movem.l	d0-d7/a0-a5,-(sp)
	move.l	a0,a3			; Eintrag
	bsr.b	sab_schluessel_von
	move.l	d0,a5			; its key, 0: none
	move.l	MEM_LEN(a3),d3
	sf	d7			; checksums not computed yet
	lea	sab_parks,a2
	moveq	#SAB_PARKS-1,d6
sap_p:	tst.l	PK_BLOCK(a2)
	beq.b	sap_pw
	lea	PK_KEY(a2),a0		; the same set?
	lea	sab_schluessel,a4
	moveq	#4-1,d0
sap_k:	cmpm.l	(a0)+,(a4)+
	dbne	d0,sap_k
	bne.b	sap_pw
	lea	PK_E(a2),a4
	move.w	PK_N(a2),d5
	bra.b	sap_ee
sap_el:	cmp.l	PE_LEN(a4),d3
	bne.b	sap_ew
	move.l	a5,d0
	beq.b	sap_summe		; no key: by the checksums
	cmp.l	PE_KEY(a4),d0
	bne.b	sap_ew
	IFD	PARKCHECK
	bsr.b	sap_summen
	addq.l	#1,pkc_treffer
	cmp.l	PE_SUM(a4),d1
	bne.b	sap_anders
	cmp.l	PE_HASH(a4),d2
	beq.b	sap_treffer
sap_anders:
	addq.l	#1,pkc_diff
	ENDC
	bra.b	sap_treffer
sap_summe:
	tst.l	PE_KEY(a4)		; parked with a key: it has no checksums
	bne.b	sap_ew
	bsr.b	sap_summen
	cmp.l	PE_SUM(a4),d1
	bne.b	sap_ew
	cmp.l	PE_HASH(a4),d2
	bne.b	sap_ew
sap_treffer:
	addq.l	#1,mem_uhr		; used now: the park is new again (E44)
	move.l	mem_uhr,PK_ALTER(a2)
	move.l	PE_ADR(a4),a0		; found: copy it
	move.l	d3,d4
	addq.l	#3,d4
	lsr.l	#2,d4
	bra.b	sap_ce
sap_cl:	move.l	(a0)+,(a1)+
sap_ce:	subq.l	#1,d4
	bpl.b	sap_cl
	moveq	#0,d0			; Z
	bra.b	sap_aus
sap_ew:	lea	PE_SZ(a4),a4
sap_ee:	dbf	d5,sap_el
sap_pw:	lea	PK_SZ(a2),a2
	dbf	d6,sap_p
	moveq	#1,d0			; Z frei: none
sap_aus:
	movem.l	(sp)+,d0-d7/a0-a5
	rts

; sap_summen -- the checksums of the block a3 (length d3) into d1/d2, once
; per sab_aus_park (d7).  Changes d0/d4/a0.
sap_summen:
	tst.b	d7
	bne.b	sapsu_aus
	st	d7
	move.l	MEM_ADR(a3),a0
	move.l	d3,d4
	lsr.l	#2,d4
	bsr	sab_kennung
sapsu_aus:
	rts

; sab_parken -- keep the pieces spk_bloecke (the copies) as a park, or give
; them back if no copy is coloured.  An empty park slot is taken, else the oldest is
; given back.  Afterwards MEM_RESERVE must stay free (sab_reserve).
; Reached from Free_memory, Kill_memory, Invalidate_memory and
; Kill_all_memory through MEM_FREE_HOOK, so sab_reserve calls the memory
; list from inside it: Mem_alt_weg touches only kept entries (MEM_ADR 0),
; never the one these routines hold (in use).
; Changes d0-d6/a0-a4.
sab_parken:
	tst.l	sab_satz
	beq	spk_frei		; never coloured
	lea	sab_parks,a2		; an empty slot?
	moveq	#SAB_PARKS-1,d6
spk_s:	tst.l	PK_BLOCK(a2)
	beq.b	spk_leer
	lea	PK_SZ(a2),a2
	dbf	d6,spk_s
	bsr	sab_aeltester		; no: the oldest goes
	bsr	sab_park_frei
spk_leer:
	clr.w	PK_N(a2)
	lea	PK_E(a2),a4
	lea	sab_tab,a0
	lea	sab_ok,a1
	moveq	#0,d4			; Handle
spk_h:	move.l	(a0)+,d1		; the copy
	beq.b	spk_hw
	tst.b	0(a1,d4.w)		; coloured with the current set?
	beq.b	spk_hw
	cmp.w	#SAB_PE,PK_N(a2)
	bcc.b	spk_hw
	movem.l	d1/d4/a0,-(sp)
	move.w	d4,d0
	jsr	Mem_eintrag
	beq.b	spk_ohne
	move.l	d1,PE_ADR(a4)
	move.l	MEM_LEN(a0),PE_LEN(a4)
	bsr	sab_schluessel_von	; d0 = the file entry it holds, or 0
	move.l	d0,PE_KEY(a4)
	IFND	PARKCHECK
	bne.b	spk_gekannt		; with a key: no checksums
	ENDC
	move.l	PE_LEN(a4),d4
	lsr.l	#2,d4
	move.l	MEM_ADR(a0),a0
	bsr	sab_kennung
	move.l	d1,PE_SUM(a4)
	move.l	d2,PE_HASH(a4)
spk_gekannt:
	lea	PE_SZ(a4),a4
	addq.w	#1,PK_N(a2)
spk_ohne:
	movem.l	(sp)+,d1/d4/a0
spk_hw:	addq.w	#1,d4
	cmp.w	#256,d4
	bcs.b	spk_h
	tst.w	PK_N(a2)
	beq.b	spk_frei
	lea	spk_bloecke,a0
	lea	PK_BLOCK(a2),a1
	moveq	#SAB_STUECKE-1,d0
spk_b:	move.l	(a0)+,(a1)+
	dbf	d0,spk_b
	addq.l	#1,mem_uhr		; the clock of the kept file blocks (E44)
	move.l	mem_uhr,PK_ALTER(a2)
	lea	sab_schluessel,a0
	lea	PK_KEY(a2),a1
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	bsr	spk_doppelt		; the same copies parked before go
	bra	sab_reserve
spk_frei:
	lea	spk_bloecke,a0
	bra	sab_stuecke_frei

; spk_doppelt -- an older park of the same set whose every entry the new
; park a2 holds too (the same length and key, or without a key the same
; checksums: what sab_aus_park takes as the same) goes back.  A map visited
; again parks the same copies again (E44: Spannenberg three times, three
; parks of 152 K).  A park of another map with the same set keeps what the
; new one lacks, so it stays.  Changes d0-d1/d3-d4/a0-a1/a3-a4.
spk_doppelt:
	lea	sab_parks,a3
	moveq	#SAB_PARKS-1,d3
spd_p:	cmp.l	a2,a3
	beq.b	spd_pw
	tst.l	PK_BLOCK(a3)
	beq.b	spd_pw
	lea	PK_KEY(a2),a0		; the same set?
	lea	PK_KEY(a3),a1
	moveq	#4-1,d0
spd_k:	cmpm.l	(a0)+,(a1)+
	dbne	d0,spd_k
	bne.b	spd_pw
	lea	PK_E(a3),a4		; every entry of the old park ...
	move.w	PK_N(a3),d4
	bra.b	spd_ee
spd_el:	lea	PK_E(a2),a0		; ... in the new one?
	move.w	PK_N(a2),d1
	bra.b	spd_ne
spd_nl:	move.l	PE_LEN(a4),d0
	cmp.l	PE_LEN(a0),d0
	bne.b	spd_nw
	move.l	PE_KEY(a4),d0
	cmp.l	PE_KEY(a0),d0
	bne.b	spd_nw
	tst.l	d0
	bne.b	spd_da			; the same key
	move.l	PE_SUM(a4),d0
	cmp.l	PE_SUM(a0),d0
	bne.b	spd_nw
	move.l	PE_HASH(a4),d0
	cmp.l	PE_HASH(a0),d0
	beq.b	spd_da
spd_nw:	lea	PE_SZ(a0),a0
spd_ne:	dbf	d1,spd_nl
	bra.b	spd_pw			; not there: the old park stays
spd_da:	lea	PE_SZ(a4),a4
spd_ee:	dbf	d4,spd_el
	exg	a2,a3			; all there: it goes
	bsr	sab_park_frei
	exg	a2,a3
spd_pw:	lea	PK_SZ(a3),a3
	dbf	d3,spd_p
	rts

; sab_reserve -- give revisit items back, the oldest first, kept file
; blocks and parks alike, until the largest free block has MEM_RESERVE
; (Mem_make_room in MEMORY.S, E44).  The park just made is the newest, so
; it goes last.  Changes d0.
sab_reserve:
	moveq	#0,d0			; the reserve only
	jmp	Mem_make_room

; sab_malloc -- d0.l bytes for the copies, TT-RAM first (Mxalloc mode 3:
; the processor reads them, so they need no ST-RAM, whatever the program
; header's flags say); without memory the revisit
; items go, the oldest first (Mem_alt_weg, E44), then the working caches
; (ssa_caches: never the copies it is making), and it tries again after each.  OUT: d0 = block or
; 0.  Changes d1/a0.
sab_malloc:
	move.l	a2,-(sp)
	move.l	d0,-(sp)
sml_l:	move.l	(sp),d0
	moveq	#3,d1
	jsr	Mxalloc_or_Malloc
	tst.l	d0
	bne.b	sml_aus
	jsr	Mem_alt_weg		; a kept block or a park, the oldest
	bne.b	sml_l
	bsr	ssa_caches		; then a piece of the pool or a form
	tst.l	d0
	beq.b	sml_aus			; nothing left: d0 = 0
	bra.b	sml_l
sml_aus:
	addq.l	#4,sp
	move.l	(sp)+,a2
	rts

; sab_aeltester -- OUT: a2 = the oldest park in use, d0 = a2; Z set if none.
; Changes d0-d1/a0.
sab_aeltester:
	sub.l	a2,a2
	lea	sab_parks,a0
	moveq	#SAB_PARKS-1,d1
sae_l:	tst.l	PK_BLOCK(a0)
	beq.b	sae_w
	move.l	a2,d0
	beq.b	sae_neu
	move.l	PK_ALTER(a0),d0
	cmp.l	PK_ALTER(a2),d0
	bcc.b	sae_w
sae_neu:
	move.l	a0,a2
sae_w:	lea	PK_SZ(a0),a0
	dbf	d1,sae_l
	move.l	a2,d0
	rts

; sab_park_frei -- give the park a2 back to TOS.  Changes d0.
sab_park_frei:
	movem.l	d1/a0,-(sp)
	lea	PK_BLOCK(a2),a0
	bsr.b	sab_stuecke_frei
	movem.l	(sp)+,d1/a0
	rts

; sab_stuecke_frei -- the pieces a0 (SAB_STUECKE longs, 0: none) back to
; TOS; the list is cleared.  Changes d0-d1/a0.
sab_stuecke_frei:
	moveq	#SAB_STUECKE-1,d1
ssf_l:	move.l	(a0),d0
	beq.b	ssf_w
	clr.l	(a0)
	move.l	d0,-(sp)
	move.w	#Mfree,-(sp)
	Gemdos
	addq.l	#6,sp
ssf_w:	addq.l	#4,a0
	dbf	d1,ssf_l
	rts

; sab_parks_weg -- all parks back to TOS.  Changes d0/d6/a2.
sab_parks_weg:
	lea	sab_parks,a2
	moveq	#SAB_PARKS-1,d6
spw_l:	bsr.b	sab_park_frei
	lea	PK_SZ(a2),a2
	dbf	d6,spw_l
	rts

; sab_ok_leeren -- every copy counts as uncoloured.  All registers are
; preserved.
sab_ok_leeren:
	movem.l	d0/a0,-(sp)
	lea	sab_ok,a0
	moveq	#256/4-1,d0
sol_l:	clr.l	(a0)+
	dbf	d0,sol_l
	movem.l	(sp)+,d0/a0
	rts

	IFD	SPEICHERSONDE
; ***************************************************************************
; Speicher_sonde -- diagnostic switch SPEICHERSONDE (cloud handover 2D,
; point 1, step 1: how much memory a shared cache could have).  From the
; long way of St_zeilen_pruefen, never in an interrupt (IPL above 3: out).
; Asks TOS for the largest free block and for all free memory (takes the
; blocks one by one, at most 16, and gives them back), adds up the lengths
; of the handles (MEMORY.S), the E12 copies (sab_summe) and their parks.
; Keeps the values of now, the minimum of the free memory and what was in
; use at that moment, and the maxima.  Read in the debugger (sps_wert).
;   All registers are preserved.
; ***************************************************************************
SPS_AUFRUFE	equ	0		; calls
SPS_GROSS	equ	1		; largest free block now
SPS_FREI	equ	2		; all free memory now
SPS_HANDLES	equ	3		; lengths of the handles now
SPS_ZAHL	equ	4		; handles in use now
SPS_ABSCHR	equ	5		; E12 copies now (sab_summe if sab_block)
SPS_PARKS	equ	6		; parked copies now (their lengths)
SPS_MIN_FREI	equ	7		; the minimum of SPS_FREI
SPS_MIN_GROSS	equ	8		; SPS_GROSS at that moment
SPS_MIN_HANDLES	equ	9		; SPS_HANDLES at that moment
SPS_MIN_ABSCHR	equ	10		; SPS_ABSCHR at that moment
SPS_MIN_PARKS	equ	11		; SPS_PARKS at that moment
SPS_MIN_VBL	equ	12		; VBL_counter at that moment
SPS_MAX_HANDLES	equ	13
SPS_MAX_ZAHL	equ	14
SPS_MAX_ABSCHR	equ	15
SPS_MAX_PARKS	equ	16
SPS_N		equ	17

Speicher_sonde:
	movem.l	d0-d4/a0-a3,-(sp)
	move.w	sr,d0
	and.w	#$0700,d0
	cmp.w	#$0300,d0
	bhi	sps_aus			; an interrupt: no GEMDOS
	lea	sps_wert,a3
	addq.l	#1,SPS_AUFRUFE*4(a3)
	; the handles
	lea	memtab,a0
	moveq	#0,d1
	moveq	#0,d2
	move.w	#MEM_MAX-1,d3
sps_h:	tst.l	MEM_ROH(a0)
	beq.b	sps_hw
	add.l	MEM_LEN(a0),d1
	addq.l	#1,d2
sps_hw:	lea	MEM_SZ(a0),a0
	dbra	d3,sps_h
	move.l	d1,SPS_HANDLES*4(a3)
	move.l	d2,SPS_ZAHL*4(a3)
	; the E12 copies and their parks
	moveq	#0,d1
	tst.l	sab_block
	beq.b	sps_a
	move.l	sab_summe,d1
sps_a:	move.l	d1,SPS_ABSCHR*4(a3)
	moveq	#0,d1
	lea	sab_parks,a0
	moveq	#SAB_PARKS-1,d3
sps_p:	tst.l	PK_BLOCK(a0)
	beq.b	sps_pw
	move.w	PK_N(a0),d4
	lea	PK_E(a0),a1
	bra.b	sps_pe
sps_pl:	move.l	PE_LEN(a1),d2
	addq.l	#3,d2
	and.w	#-4,d2
	add.l	d2,d1
	lea	PE_SZ(a1),a1
sps_pe:	dbra	d4,sps_pl
sps_pw:	lea	PK_SZ(a0),a0
	dbra	d3,sps_p
	move.l	d1,SPS_PARKS*4(a3)
	; TOS: the largest block, then all blocks
	move.l	#-1,-(sp)
	move.w	#Malloc,-(sp)
	Gemdos
	addq.l	#6,sp
	lea	sps_wert,a3
	move.l	d0,SPS_GROSS*4(a3)
	moveq	#0,d4			; the sum
	clr.w	sps_k
sps_t:	cmp.w	#16,sps_k
	bhs.b	sps_tf
	move.l	#-1,-(sp)
	move.w	#Malloc,-(sp)
	Gemdos
	addq.l	#6,sp
	move.l	d0,d3
	ble.b	sps_tf
	move.l	d3,-(sp)
	move.w	#Malloc,-(sp)
	Gemdos
	addq.l	#6,sp
	tst.l	d0
	beq.b	sps_tf
	add.l	d3,d4
	move.w	sps_k,d1
	add.w	d1,d1
	add.w	d1,d1
	lea	sps_bloecke,a0
	move.l	d0,0(a0,d1.w)
	addq.w	#1,sps_k
	bra.b	sps_t
sps_tf:	tst.w	sps_k
	beq.b	sps_tx
	subq.w	#1,sps_k
	move.w	sps_k,d1
	add.w	d1,d1
	add.w	d1,d1
	lea	sps_bloecke,a0
	move.l	0(a0,d1.w),-(sp)
	move.w	#Mfree,-(sp)
	Gemdos
	addq.l	#6,sp
	bra.b	sps_tf
sps_tx:	lea	sps_wert,a3
	move.l	d4,SPS_FREI*4(a3)
	cmp.l	#1,SPS_AUFRUFE*4(a3)
	beq.b	sps_neu_min		; the first call sets the minimum
	cmp.l	SPS_MIN_FREI*4(a3),d4
	bcc.b	sps_max
sps_neu_min:
	move.l	d4,SPS_MIN_FREI*4(a3)
	move.l	SPS_GROSS*4(a3),SPS_MIN_GROSS*4(a3)
	move.l	SPS_HANDLES*4(a3),SPS_MIN_HANDLES*4(a3)
	move.l	SPS_ABSCHR*4(a3),SPS_MIN_ABSCHR*4(a3)
	move.l	SPS_PARKS*4(a3),SPS_MIN_PARKS*4(a3)
	moveq	#0,d0
	move.w	VBL_counter,d0
	move.l	d0,SPS_MIN_VBL*4(a3)
sps_max:
	lea	SPS_HANDLES*4(a3),a0	; HANDLES, ZAHL: maxima in MAX_HANDLES, MAX_ZAHL
	lea	SPS_MAX_HANDLES*4(a3),a1
	moveq	#2-1,d3
	bsr.b	sps_maxima
	lea	SPS_ABSCHR*4(a3),a0	; ABSCHR, PARKS: in MAX_ABSCHR, MAX_PARKS
	lea	SPS_MAX_ABSCHR*4(a3),a1
	moveq	#2-1,d3
	bsr.b	sps_maxima
sps_aus:
	movem.l	(sp)+,d0-d4/a0-a3
	rts

sps_maxima:
	move.l	(a0)+,d0
	cmp.l	(a1),d0
	bls.b	sps_mw
	move.l	d0,(a1)
sps_mw:	addq.l	#4,a1
	dbra	d3,sps_maxima
	rts
	ENDC

; ***************************************************************************
; St_abschrift_zeigen -- Show_MOVEP_screen im 3D-Bild mit Abschriften: der
; Puffer traegt schon Register, also nur kopieren, wie beim Falcon.
;   IN : wie St_movep_schirm (a0 Puffer, a1 Schirm, d6 Gruppen - 1,
;        d7 Zeilen - 1).  Beendet das Bild (Fuellfarben zurueck).
;   Alle Register bleiben.
;
; Tempo (2026-11-04): the 3D window has nine groups a row (d6 = 8); for it
; one movem fetches three groups and the movep go by displacement, without
; a group loop: 68 instead of 90 cycles a group, about 30 k a frame.
; Other widths take the plain loop.
;
; **68060** (st_ohne_movep, 2026-12-04): it has no movep, each one traps
; (2592 a frame).  There the two halves of a group become the four plane
; words in registers (PLANE_WORDS, D3_SUP.S, the Falcon's way).
; ***************************************************************************
St_abschrift_zeigen:
	movem.l	d0-d7/a0-a2,-(sp)
	tst.b	st_ohne_movep
	bne	sazg_060
	cmp.w	#8,d6
	bne.b	sazg_z
sazg_9:	movem.l	(a0)+,d0-d5
	movep.l	d0,0(a1)
	movep.l	d1,1(a1)
	movep.l	d2,8(a1)
	movep.l	d3,9(a1)
	movep.l	d4,16(a1)
	movep.l	d5,17(a1)
	movem.l	(a0)+,d0-d5
	movep.l	d0,24(a1)
	movep.l	d1,25(a1)
	movep.l	d2,32(a1)
	movep.l	d3,33(a1)
	movep.l	d4,40(a1)
	movep.l	d5,41(a1)
	movem.l	(a0)+,d0-d5
	movep.l	d0,48(a1)
	movep.l	d1,49(a1)
	movep.l	d2,56(a1)
	movep.l	d3,57(a1)
	movep.l	d4,64(a1)
	movep.l	d5,65(a1)
	lea	SCRROW(a1),a1
	dbf	d7,sazg_9
	bra.b	sazg_aus
sazg_z:	move.l	a1,a2
	move.w	d6,d4
sazg_g:	move.l	(a0)+,d0
	movep.l	d0,0(a2)		; die linken acht Punkte, Ebenen 0..3
	move.l	(a0)+,d0
	movep.l	d0,1(a2)		; die rechten acht Punkte
	addq.l	#8,a2
	dbf	d4,sazg_g
	lea	SCRROW(a1),a1
	dbf	d7,sazg_z
	bra.b	sazg_aus
sazg_060:
	move.l	a1,a2
	move.w	d6,d4
sazg_6g:
	move.l	(a0)+,d0		; L0 L1 L2 L3
	move.l	(a0)+,d3		; R0 R1 R2 R3
	PLANE_WORDS			; D3_SUP.S: the four plane words to (a2)
	addq.l	#8,a2
	dbf	d4,sazg_6g
	lea	SCRROW(a1),a1
	dbf	d7,sazg_060
sazg_aus:
	bsr	sab_ende
	movem.l	(sp)+,d0-d7/a0-a2
	rts

; St_abschrift_aktiv: fuer Show_MOVEP_screen.  Z frei, wenn ein 3D-Bild mit
; Abschriften laeuft.  Alle Register bleiben.
St_abschrift_aktiv:
	tst.b	sab_aktiv
	rts

	SECTION	Fast_BSS,bss
	even
st_cache:	ds.b	SE_SIZE*ST_EINTRAEGE
st_mv_s:	ds.l	4*256		; St_movep_schirm: je Ebene p Bit k -> Bit 4k+p
st_mv_t:	ds.l	4*256		; je Byte der Nibbles die Schirmebenen
st_mv_p:	ds.l	16		; je Farbe 0..15 die Ebenenbits, movep-Lage
st_mv_satz:	ds.l	1		; fuer diesen Satz gilt st_mv_t
st_mv_gen:	ds.w	1		; und dessen Bau
st_mv_s_fertig:	ds.b	1
	even
st_anzahl:	ds.w	1		; belegte Eintraege
st_naechster:	ds.w	1		; der naechste zu ersetzende
st_pkt:		ds.w	64		; Farben $0RGB, ohne doppelte
st_np:		ds.w	1
st_rampe:	ds.w	32-ST_RAMPE_ERSTE	; die Werte der Rampe, ohne doppelte
st_nrp:		ds.w	1
st_nf:		ds.w	1		; Mitten der Rampe, stehen fest (vorn in st_mit)
st_mit:		ds.w	3*16		; Mitten in Viertelstufen
st_nc:		ds.w	1
st_summe:	ds.w	4*16		; je Gruppe R, G, B, Anzahl
st_gen:		ds.w	1		; zaehlt jedes St_bauen
stp_anzahl:	ds.w	1		; entries in STPAL.DAT (0: none loaded)
stp_puffer:	ds.b	STP_KOPF+STP_GROESSE*STP_MAX	; STPAL.DAT, about 20 KB
st_rl_jetzt:	ds.l	1		; St_zeilen_pruefen: geltende Rasterliste
szp_rl:		ds.l	1		; kurzer Stempel (-1: ungueltig)
szp_letzte:	ds.l	1
szp_vbl:	ds.w	1
szp_msp:	ds.l	1		; Vorstempel (P5); -1: ungueltig
szp_ws:		ds.l	1
szp_stamp:	ds.w	1		; Frame_stamp at the last long way
st_hilfs_flag:	ds.b	1		; gesetzt: Zeichnen in einen Hilfsschirm
	even
; St_stand: die Plaetze; st_pl_n bis Ende st_pl ist der Stempel
st_pl_n:	ds.w	1		; Plaetze
st_pl_hilfs:	ds.w	1		; Platz fuer den Hilfsschirm
st_pl_flag:	ds.w	1		; st_hilfs_flag, als Teil des Stempels
		ds.w	1
st_pl:		ds.b	PLAETZE*PL_SZ
st_pz_n:	ds.w	1		; places of the list on screen (st_gezeigt_lesen)
		ds.w	1
st_pz:		ds.b	PLAETZE*PL_SZ
ST_PL_BLOCK = 8+PLAETZE*PL_SZ+4+PLAETZE*PL_SZ
st_pl_alt:	ds.b	ST_PL_BLOCK	; was zuletzt gebaut wurde
str_puffer:	ds.b	2*STR_GR	; zwei Listen fuer Timer B
	IFD	TIMERB_CHECK
	even
tbc_hist:	ds.l	3*64		; TEMPORARY: wait turns per boundary
	ENDC
str_aktiv:	ds.l	1		; die geltende (0: noch keine)
stv_tos_tc:	ds.l	1		; TOS's Timer C vector (St_tos_vor_an, E45)
stv_tos_acia:	ds.l	1		; TOS's ACIA vector
stv_tos_spur:	ds.l	1		; TOS's vector 24 (St_spur_an), 0: not hooked
st_spurious:	ds.l	1		; spurious interrupts counted (St_spurious)
st_swap_late:	ds.l	1		; swaps the shifter took a frame late (Swap_check)
st_swap_torn:	ds.l	1		; video counter in neither screen (Swap_check)
st_swap_deferred: ds.l	1		; new high byte left to the VBL (St_base_write_ok)
str_zeiger:	ds.l	1		; St_raster_int: naechste Grenze
str_rest:	ds.w	1		; Grenzen in diesem Bild
str_warte:	ds.b	1		; lines the interrupt waits out (TBDR reload)
stv_da:		ds.b	1		; set: the wrappers hang in (E45)
st_ab_68010:	ds.b	1		; St_cpu_lesen: set, frames carry a format word
st_icache:	ds.b	1		; St_cpu_lesen: 0 none, 1 68020/030, 2 68040/060
st_ohne_movep:	ds.b	1		; St_cpu_lesen: set on a 68060 (no movep)
st_base_spaeter: ds.b	1		; set: St_base_write_ok left the base to the VBL
st_farb_belegt:	ds.b	1		; > 0: Platz_setzen, St_stand, st_regs_bauen run
	even
sdf_drog:	ds.b	1		; set: str_aktiv is a shifted list (Drogen_farben)
	even
Dr_tab:		ds.l	32		; Drogen_farben: per colour .w red (1) or blue (0), .w offset
Dr_lauf:	ds.w	1
	even
str_sauber:	ds.l	1		; the list st_regs_bauen built last (clean)
str_rep:	ds.l	PLAETZE+SKY_MAX+1	; per area of it: ST_REP of its set
; The sky steps (srb_himmel_suchen, srb_himmel, Bereiche_sammeln)
srb_himmel_pl:	ds.l	1		; the sky's area in st_pz (0: a flat sky)
sky_tab:	ds.l	1		; the R_range's table (Current_sky)
sky_y0:		ds.w	1		; its first line
sky_l:		ds.w	1		; its lines
sky_n:		ds.w	1		; steps, from Sky_steps
sky_bis:	ds.w	1		; the range's lines up to the last that shows
sky_gew:	ds.w	SKY_MAX		; per line of it: how much shows (sky_gewichte)
sky_gk_adr:	ds.l	1		; sky_gew holds for this horizon block (0: none),
sky_gk_karte:	ds.w	1		; this map,
sky_gk_farbe:	ds.w	1		; this colour
sky_gk_l:	ds.w	1		; and this length
sky_reg:	ds.w	1		; 2 * the register of its colour
sky_stufe:	ds.w	1		; Set_fade's step (Bereiche_schritt)
srb_basis:	ds.w	16		; the area's registers, without the sky
sky_art:	ds.b	1		; 0 as the table, 1 in from black, 2 out to black
	even
sky_pal:	ds.l	1		; st_himmel_pal: the sky area's palette (0: none)
sky_farbe:	ds.w	1		; and the sky's colour
st_allein:	ds.w	1		; St_bauen: value of the sky colour, -1 none
sff_hell:	ds.w	32		; St_from_file: the bright form of a light level
; Nachreichen (St_nr_stand, Erkenntnis 241)
st_nr_zustand:	ds.w	1		; 0 aus, 1 mitschreiben, 2 fertig, 3 voll
st_nr_neu:	ds.w	1		; St_stand: Platz mit Batch, -1 keiner
st_nr_zeile:	ds.w	1		; ab dieser Bildzeile gilt Batch
st_nr_gen:	ds.w	1		; Bau des Eintrags (PL_GEN)
st_nr_liste:	ds.l	1		; die Rasterliste, fuer die mitgeschrieben wird
st_nr_lneu:	ds.l	1		; St_stand: die geltende
st_nr_eintrag:	ds.l	1		; Eintrag des Platzes (PL_EINTRAG)
st_nr_laenge:	ds.l	1		; belegt in st_nr_puffer
st_nr_jetzt:	ds.b	1		; gesetzt: St_stand zeichnet nach
st_nr_aktiv:	ds.b	1		; gesetzt: es wird nachgezeichnet
	even
ST_NR_GROESSE = 48*1024			; Layout 19560 + Bild 18400 + Kaesten
st_nr_puffer:	ds.b	ST_NR_GROESSE
st_zg_quelle:	ds.l	1		; Zeigerbild Thalions (Pointer_convert)
st_zg_bilder:	ds.b	PLAETZE*MPTR_H*8	; Zeigerbild je Platz (St_zeiger_bilder)
st_zplatz:	ds.b	ST_ZEILEN	; Platz je Bildzeile, fuer den VBL
	even
	IFD	POINTER_PER_LINE
st_zg_vda:	ds.b	PLAETZE*16	; set: this place and shift is made
st_zg_vbilder:	ds.b	PLAETZE*16*MPTR_H*2*TROW	; Zeiger_vbild, 12 KB
	IFD	ZEIGER_VCHECK
szc_n:		ds.l	1		; calls of Zeiger_vbild
szc_diff:	ds.l	1		; of them different from the old way
szc_quer:	ds.l	1		; of them across two places
szc_bau:	ds.l	1		; shifts made (first uses)
szc_bilder:	ds.l	1		; St_zeiger_bilder (pointer or places new)
szc_pcv:	ds.l	1		; Pointer_convert (the pointer new)
szc_ref:	ds.b	MPTR_H*2*TROW	; the reference
	ENDC
	ENDC
st_zsatz:	ds.l	ST_ZEILEN	; Satz je Bildzeile
; 1024 places since 2026-11-20 (was 4096, 128 KB): measured in Hatari, 0
; calls in 3D and on the 2D map standing; in windows and walking 4096
; places missed 4,978 and 1,130 times in 300 VBL, 1024 places 5,301 and
; 1,319, some 0.4 % of a VBL more.
ST_MERK_N = 1024			; Plaetze der Merkliste, Zweierpotenz
st_merk:	ds.b	32*ST_MERK_N	; 32 KB
sza_tiefe:	ds.w	1		; St_zeile_amiga
sza_schritt:	ds.w	1
sza_vers:	ds.w	1
sza_n:		ds.w	1
sgb_tiefe:	ds.w	1		; Get_block_orig
sgb_schritt:	ds.w	1
sgb_zeile:	ds.w	1
sgb_n:		ds.w	1
sgb_rest:	ds.w	1
sgb_satz:	ds.l	1		; the set sgb_rep was built from (0: none)
sgb_punkte:	ds.b	16
sgb_rep:	ds.b	16		; Rep for d5 < 5 (finding 400)
st_kachel:	ds.b	KA_GR*ST_KACHEL_N ; 192 KB, St_kachel (P3, P5)
st_ka_marke:	ds.l	1		; the last KA_STAMP given
	IFND	NO_TILEPAIRS
ST_PAAR_N	= 256			; places for pairs, a power of two
ST_PAAR_GR	= 8+128			; two stamps, sixteen rows of four words
st_tp_ru:	ds.l	1		; st_tp_suchen: 0 not yet, -1 none
st_tp_rm:	ds.l	1
st_tp_ziel:	ds.l	1		; the underlay's place on the screen, 0 none
st_tp_bild:	ds.l	1		; its tile's rows (KA_BILD)
st_tp_bit:	ds.w	1		; st_tp_suchen: Thalion's sky bit, -1 none
st_tp_offen:	ds.b	1		; set: that underlay is not on the screen yet
	even
st_paare:	ds.b	ST_PAAR_N*ST_PAAR_GR ; 34 KB, st_paar
st_tp_fs:	ds.w	1		; Frame_stamp then
st_paar_lru:	ds.b	ST_PAAR_N/2	; per set: the place to build next
	even
	ENDC
	even
	even
st_cpool:	ds.b	CC_BASE		; the central block cache (sbc_slot), segment 0
st_cdir:	ds.b	CE_SIZE*CC_N	; its directory
cc_next:	ds.l	1		; where the next block goes, 0: the segment's start
cc_stuecke:	ds.l	CC_STUECKE	; the pieces from TOS, segments 1..cc_n_st
cc_n_st:	ds.w	1		; pieces now
cc_seg:		ds.w	1		; the segment the ring stands in
	IFD	CC_GIERIG
cc_abgaben:	ds.l	1		; calls of St_speicher_abgeben
cc_gierig_da:	ds.b	1
	even
	ENDC
sbc_res:	ds.l	1		; converted bytes of this block
cc_hand:	ds.w	1		; directory full: the entry to take next
cc_treffer:	ds.w	1		; blocks found again and pushed out in this round
	IFD	CCMESS
ccm_z:		ds.l	3*6		; per caller, see CCM
ccm_ev:		ds.l	4		; pushed out: not found again n, bytes; found again n, bytes
ccm_hand:	ds.l	1		; unused (the hand's entries count in ccm_ev)
ccm_wrap:	ds.l	1		; rounds of the ring
ccm_grow:	ds.l	1		; pieces taken
ccm_shrink:	ds.l	1		; pieces given back by cc_runde
ccm_wer:	ds.w	1
ccm_hpos:	ds.w	1
ccm_hist:	ds.b	12*CCM_HN	; keys pushed out lately
	ENDC
sbc_now:	ds.b	6*ST_ZEILEN	; the set and build of each line, now
sbc_len:	ds.w	1		; source bytes of this block
sbc_skip:	ds.w	1		; sbc_slot's result: bytes behind each line
	IFD	BLOCKCHECK
bchk_hits:	ds.l	1
bchk_diffs:	ds.l	1		; longs that differ, over all hits
bchk_parts:	ds.l	1		; of the hits: parts of a bigger block (sbc_part)
bchk_buf:	ds.b	20*8*ST_ZEILEN
	ENDC
; E12, Abschriften der 3D-Bloecke (St_abschrift_*)
sab_tab:	ds.l	256		; je Handle die Abschrift (0: keine; -1 beim Zaehlen)
sab_block:	ds.l	SAB_STUECKE	; the pieces at TOS (sab_malloc), the used ones
				; first; sab_block 0: no copies
spk_bloecke:	ds.l	SAB_STUECKE	; sab_weg -> sab_parken
spn_neu:	ds.l	1		; sab_park_nehmen: what the park lacks
sab_frei:	ds.l	1		; beim Verteilen: naechste freie Stelle
sab_summe:	ds.l	1		; beim Zaehlen: Laenge aller Abschriften
sab_satz:	ds.l	1		; gefaerbt mit diesem Satz (0: noch nicht)
sab_himmel:	ds.l	1		; Sky_colour, wie Thalion es hatte
sab_boden:	ds.l	1		; Floor_colour, ebenso
sab_puffer:	ds.l	1		; sab_ein_langwort
sab_spread:	ds.l	16		; sab_boden_tabelle: Floor_spread in registers
sab_gen:	ds.w	1		; und dessen Bau (ST_GEN)
spn_treffer:	ds.w	1		; sab_park_nehmen: copies found in the park
sab_aktiv:	ds.b	1		; gesetzt: ein 3D-Bild mit Abschriften laeuft
sab_fehlt:	ds.b	1		; sab_handles_pruefen
	even
	SECTION	Fast_BSS,bss
	even
sab_ok:		ds.b	256		; per handle: copy coloured with the current set
sab_schluessel:	ds.b	16		; ST_TAB 0..15 of that set, the key of the parks
	IFD	PARKCHECK
pkc_treffer:	ds.l	1		; park hits by key
pkc_diff:	ds.l	1		; of them with other checksums (must stay 0)
	ENDC
sab_parks:	ds.b	PK_SZ*SAB_PARKS	; parked copies of earlier maps
	even
	IFD	SPEICHERSONDE
sps_wert:	ds.l	SPS_N		; Speicher_sonde, one dump (order below)
sps_bloecke:	ds.l	16
sps_k:		ds.w	1
	ENDC
	even
	SECTION	Program,code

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
; ***************************************************************************
; Pm2_schnell -- Put_masked_block2 of the ST for the common case (2D plan
; step 3, docs/05c), called behind Block_beschneiden.
;   IN : a0 = source (Thalion's format, clipped), d0.w = X, d1.w = Y
;        (clipped), d4.w = colour offset, d5.w = planes, d6.w = blocks,
;        d7.w = rows (clipped), bl_links/bl_rechts
;   OUT: C clear = drawn; C set = not handled, the generic path follows.
;        All registers are preserved.
;
; Party and persons on the map are 16x32 figures; widened by
; Quelle_aufweiten and set by Maskiert_setzen they cost about 96 k
; cycles each (profile 2026-10-21).  Here each sixteen rows are a tile
; from St_kachel, set like Masked_icon.  Handled: one block wide, X on
; a block boundary and visible, 1..5 planes, a multiple of sixteen rows,
; each sixteen with one set.  The mask is the same as in Maskiert_setzen:
; register 0 is transparent.  All checks come before the first write.
; Everything else of 1..5 planes goes to Pm2_direct (since 2026-12-06):
; the generic path only takes our own data (SCHIRM_FORMAT) and blocks too
; big for the cache.
; ***************************************************************************
Pm2_schnell:
	tst.w	d5
	beq	spm_nein
	cmp.w	#Data_depth,d5
	bhi	spm_nein
	cmp.w	#1,d6
	bne	Pm2_direct		; wider: straight from the central cache
	movem.l	d0-d7/a0-a4,-(sp)
	move.w	d0,d2
	and.w	#15,d2
	bne	spm_zurueck		; Schiebeweite
	tst.w	bl_links
	bgt	spm_zurueck
	tst.w	bl_rechts
	bmi	spm_zurueck		; der Block liegt ausserhalb der CA
	move.w	d7,d3
	and.w	#15,d3
	bne	spm_zurueck		; kein Vielfaches von sechzehn Zeilen
	move.w	d1,d2
	bmi	spm_zurueck
	add.w	d7,d2
	cmp.w	#ST_ZEILEN,d2
	bhi	spm_zurueck
	ST_ZP_FAST d2
	; ---- Ziel ----
	move.l	Work_screen,a4
	move.w	d1,d2
	mulu.w	#SCRROW,d2
	add.l	d2,a4
	asr.w	#4,d0
	lsl.w	#3,d0			; * TROW
	add.w	d0,a4
	; ---- erst pruefen: je sechzehn Zeilen ein Satz ----
	add.w	d1,d1
	add.w	d1,d1			; d1 = Versatz in st_zsatz
	lsr.w	#4,d7
	subq.w	#1,d7
	move.w	d7,d3			; d3 = Streifen - 1
	lea	st_zsatz,a2
	add.w	d1,a2
spm_pruef:
	move.l	(a2),d0
	cmp.l	15*4(a2),d0
	bne	spm_zurueck
	lea	16*4(a2),a2
	dbf	d7,spm_pruef
	; ---- zeichnen ----
	moveq	#-1,d2			; Versatzbits: ab d5, unter 32
	lsl.w	d5,d2
	and.w	#(1<<Data_depth)-1,d2
	and.w	d2,d4
	move.w	d5,d2
	lsl.w	#5,d2			; sechzehn Zeilen zu d5 Worten
spm_streifen:
	lea	st_zsatz,a2
	move.l	0(a2,d1.w),a2
	lea	ST_TAB2(a2),a2
	jsr	St_kachel
	jsr	st_maskiert_16
	add.w	d2,a0
	add.w	#16*4,d1
	dbf	d3,spm_streifen
	movem.l	(sp)+,d0-d7/a0-a4
	andi.b	#$FE,ccr		; C aus: gezeichnet
	rts
spm_zurueck:
	movem.l	(sp)+,d0-d7/a0-a4
	bra	Pm2_direct		; not a tile: straight from the cache
spm_nein:
	ori.b	#1,ccr			; C an: der allgemeine Weg
	rts

; ***************************************************************************
; st_maskiert_16 -- set a tile from St_kachel with its mask (colour 0
; transparent), sixteen rows.
;   IN : a3 = tile (KA_BILD), a4 = target.
;   OUT: a4 sixteen rows further.  Changes d0, d6, d7, a1, a3.
; P5: the mask comes ready from the tile cache.  Fully transparent rows
; are skipped, fully opaque ones copied, the others mixed with long words
; (two planes at a time).  Since 2026-11-20 unrolled, a mixed long read
; and written once.  At the end of the file, so that the code in front of
; the bsr targets of LIBRARY.S and FADE_SUP.S does not grow; called by jsr.
; Behind Pm2_schnell, whose registers it changes (register_pruefen.py).
; ***************************************************************************
	IFNE	TROW-8
	FAIL	"ST_LIB.S: x/16*TROW is x/2"
	ENDC
SMI_ZEILE	MACRO
	move.w	(a1)+,d6
	beq.b	smv\@			; opaque
	cmp.w	#-1,d6
	beq.b	sml\@			; transparent
	move.w	d6,d0
	swap	d6
	move.w	d0,d6			; the mask in both words
	move.l	\1*SCRROW(a4),d0
	and.l	d6,d0
	or.l	(a3)+,d0
	move.l	d0,\1*SCRROW(a4)
	move.l	\1*SCRROW+4(a4),d0
	and.l	d6,d0
	or.l	(a3)+,d0
	move.l	d0,\1*SCRROW+4(a4)
	bra.b	smn\@
smv\@:
	move.l	(a3)+,\1*SCRROW(a4)
	move.l	(a3)+,\1*SCRROW+4(a4)
	bra.b	smn\@
sml\@:
	addq.l	#8,a3
smn\@:
	ENDM

st_maskiert_16:
	IFD	ST_BLIT
	tst.b	St_blitter
	beq.b	smi_cpu
	cmp.w	#ST_BLIT_MIN,KA_MIX-KA_BILD(a3)
	bcc	smi_blit
smi_cpu:
	ENDC
	lea	KA_MASKE-KA_BILD(a3),a1
ZN	SET	0
	REPT	16
	SMI_ZEILE ZN
ZN	SET	ZN+1
	ENDR
	lea	16*SCRROW(a4),a4
	rts

; ***************************************************************************
; Pm2_direct -- Put_masked_block2 of the ST for Thalion's data (1..5
; planes) of any width and any X, straight from the central cache.
;   IN : as Pm2_schnell.  OUT: C clear = drawn; C set = not handled (too
;        big for the cache, NO_BLOCKCACHE, NO_PM2DIRECT): the generic path
;        follows.  All registers are preserved.
;
; Until 2026-12-06 Quelle_aufweiten copied the cached lines into
; pmo_puffer and the generic Maskiert_setzen (LIBRARY.S) set them: per
; sixteen points it asked twice whether a block is visible (Bl_sichtbar),
; ORed the mask and shifted and set each plane into two blocks, about
; 1000 cycles per sixteen points, the copy on top; a front imp cost
; 223 k cycles (profile of the imps' combat, map 449, Hatari STE).  Here
; the visible target blocks are known before the loop, the converted lines
; are read where the cache keeps them (sbc_slot, the same entry, hits and
; parts as Quelle_aufweiten), and each target block is set once: its four
; plane words are the right part of source block t-1, kept from the step
; before, and the left part of source block t.  The mask is the OR of the
; four words set (the OR of shifted planes is the shifted OR), as in
; Maskiert_setzen, so it is not stored.  Transparent blocks are skipped,
; opaque ones written.  X on a block boundary takes a loop of longs.
; One difference to the generic path: that one draws nothing when the
; block is bigger than pmo_puffer (6144 bytes on the ST, PMO_MAX in
; LIBRARY.S); here the cache's limits hold (20 blocks, 199 lines).
; Switches: NO_PM2DIRECT the way back (the generic path as before);
; PM2CHECK draws both ways, keeps the generic one and counts (pm2c_*,
; read in the debugger) the calls, the calls with a difference, the
; longs that differ and the calls the generic path did not draw.
; At the end of the file, see st_maskiert_16.
; ***************************************************************************
; SPD_SET -- set one target block: d0-d3.w = its four plane words, a2 =
; target, a2 eight bytes further after it.  Changes d6.
SPD_SET	MACRO
	move.w	d0,d6
	or.w	d1,d6
	or.w	d2,d6
	or.w	d3,d6			; the mask, 1 = set
	beq.b	spt\@			; transparent
	cmp.w	#-1,d6
	beq.b	spv\@			; opaque
	not.w	d6			; 1 = keep the screen
	and.w	d6,(a2)
	or.w	d0,(a2)+
	and.w	d6,(a2)
	or.w	d1,(a2)+
	and.w	d6,(a2)
	or.w	d2,(a2)+
	and.w	d6,(a2)
	or.w	d3,(a2)+
	bra.b	spn\@
spv\@:
	move.w	d0,(a2)+
	move.w	d1,(a2)+
	move.w	d2,(a2)+
	move.w	d3,(a2)+
	bra.b	spn\@
spt\@:
	addq.l	#8,a2
spn\@:
	ENDM
; SPD_PL Dn -- the next plane word of the source (a4)+, shifted by d4:
; before, Dn = carry : last word; after, Dn = new carry : (left part OR
; carry).  Changes d5.
SPD_PL	MACRO
	moveq	#0,d5
	move.w	(a4)+,d5
	ror.l	d4,d5			; right part : left part
	swap	\1			; last word : carry
	or.w	\1,d5
	move.l	d5,\1
	ENDM
; SPD_CARRY Dn,offset -- the carry of the source word offset(a4) into Dn.
SPD_CARRY	MACRO
	moveq	#0,\1
	move.w	\2(a4),\1
	ror.l	d4,\1
	ENDM

Pm2_direct:
	IFD	NO_PM2DIRECT
	bra	spm_nein
	ELSE
	IFD	NO_BLOCKCACHE
	bra	spm_nein
	ELSE
	movem.l	d0-d7/a0-a6,-(sp)
	; ---- the cache entry, as Quelle_aufweiten finds it ----
	moveq	#-1,d0			; offset bits: from d5 to the Amiga depth
	lsl.w	d5,d0
	and.w	#(1<<Data_depth)-1,d0
	and.w	d0,d4
	move.w	d6,d3			; all blocks
	subq.w	#1,d7
	bmi	spd_aus			; no lines (Block_beschneiden: never)
	jsr	St_zeilen_pruefen
	move.w	d1,a2			; first line
	swap	d7
	move.w	d4,d7
	swap	d7			; offset bits<<16 + lines-1
	IFD	CCMESS
	move.w	#24,ccm_wer
	ENDC
	jsr	sbc_slot		; a3 = first line; destroys d0-d2, a1, a4
	bne	spd_nein		; too big for the cache
	; ---- source stride, target, shift ----
	move.w	d6,d0
	lsl.w	#3,d0
	add.w	sbc_skip,d0
	ext.l	d0
	move.l	d0,a0			; bytes from line to line in the cache
	move.w	d7,d5			; lines-1
	move.l	Work_screen,a1
	move.w	6(sp),d1		; Y, as passed
	mulu.w	#SCRROW,d1
	add.l	d1,a1
	move.w	2(sp),d0		; X, as passed
	move.w	d0,d4
	and.w	#15,d4			; the shift
	asr.w	#4,d0
	ext.l	d0
	lsl.l	#3,d0			; * TROW, X may lie left of the screen
	add.l	d0,a1			; target block 0 of the first line
	; ---- visible target blocks L..R ----
	move.w	bl_links,d0
	bpl.b	spd_l
	moveq	#0,d0			; L
spd_l:	move.w	d6,d1
	subq.w	#1,d1			; n-1, the last source block
	move.w	d1,d2
	tst.w	d4
	beq.b	spd_r0
	addq.w	#1,d2			; n: the right part of the last
spd_r0:	cmp.w	bl_rechts,d2
	ble.b	spd_r
	move.w	bl_rechts,d2		; R
spd_r:	cmp.w	d2,d0
	bgt	spd_aus			; nothing visible
	; the source blocks L..min(R, n-1); the spill (target n) on its own
	cmp.w	d1,d2
	ble.b	spd_ohne
	bset	#16,d4			; R = n: the spill (ror counts mod 64)
	move.w	d1,d2
spd_ohne:
	sub.w	d0,d2			; source blocks - 1 (-1: the spill only)
	move.w	d2,a5
	tst.w	d0
	beq.b	spd_l0
	bset	#17,d4			; L > 0: the carry from block L-1
spd_l0:	lsl.w	#3,d0
	add.w	d0,a1			; target block L
	add.w	d0,a3			; source block L
	; ---- the lines: a1 target, a3 source; end at a6 ----
	addq.w	#1,d5
	mulu.w	#SCRROW,d5
	lea	0(a1,d5.l),a6
	IFD	PM2CHECK
	bsr	pm2c_vorher
	ENDC
	tst.w	d4			; the shift (bits 16, 17 are flags)
	beq	spd_z
	; ---- X off the block boundary: each target block from two ----
spd_zeile:
	move.l	a1,a2
	move.l	a3,a4
	btst	#17,d4			; the carry from block L-1?
	beq.b	spd_c0
	SPD_CARRY d0,-8
	SPD_CARRY d1,-6
	SPD_CARRY d2,-4
	SPD_CARRY d3,-2
	bra.b	spd_c1
spd_c0:	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d3
spd_c1:	move.w	a5,d7
	bmi.b	spd_spill
spd_block:
	SPD_PL	d0
	SPD_PL	d1
	SPD_PL	d2
	SPD_PL	d3
	SPD_SET
	dbf	d7,spd_block
spd_spill:
	btst	#16,d4
	beq.b	spd_weiter
	swap	d0			; the carries as the last words
	swap	d1
	swap	d2
	swap	d3
	SPD_SET
spd_weiter:
	lea	SCRROW(a1),a1
	add.l	a0,a3
	cmpa.l	a6,a1
	bne	spd_zeile
	bra	spd_fertig
	; ---- X on a block boundary: longs ----
spd_z:
	move.l	a1,a2
	move.l	a3,a4
	move.w	a5,d7
spd_zblock:
	move.l	(a4)+,d0		; planes 0, 1
	move.l	(a4)+,d1		; planes 2, 3
	move.l	d0,d6
	or.l	d1,d6
	move.w	d6,d5
	swap	d6
	or.w	d5,d6			; the mask, 1 = set
	beq.b	spd_zt
	cmp.w	#-1,d6
	beq.b	spd_zv
	move.w	d6,d5
	swap	d6
	move.w	d5,d6
	not.l	d6			; 1 = keep, in both words
	and.l	d6,(a2)
	or.l	d0,(a2)+
	and.l	d6,(a2)
	or.l	d1,(a2)+
	dbf	d7,spd_zblock
	bra.b	spd_zweiter
spd_zv:	move.l	d0,(a2)+
	move.l	d1,(a2)+
	dbf	d7,spd_zblock
	bra.b	spd_zweiter
spd_zt:	addq.l	#8,a2
	dbf	d7,spd_zblock
spd_zweiter:
	lea	SCRROW(a1),a1
	add.l	a0,a3
	cmpa.l	a6,a1
	bne.b	spd_z
spd_fertig:
	IFD	PM2CHECK
	bsr	pm2c_vergleich
	ENDC
spd_aus:
	movem.l	(sp)+,d0-d7/a0-a6
	andi.b	#$FE,ccr		; C clear: drawn
	rts
spd_nein:
	movem.l	(sp)+,d0-d7/a0-a6
	bra	spm_nein
	ENDC	; NO_BLOCKCACHE
	ENDC	; NO_PM2DIRECT

	IFD	PM2CHECK
; pm2c_vorher -- PM2CHECK: the region Pm2_direct will set (target blocks
; L..R of every line), noted and saved.  All registers are preserved.
pm2c_vorher:
	movem.l	d0/a2,-(sp)
	move.l	a1,pm2c_start
	move.l	a6,pm2c_ende
	move.w	a5,d0
	addq.w	#1,d0
	btst	#16,d4
	beq.b	pcv_b
	addq.w	#1,d0			; the spill
pcv_b:	lsl.w	#3,d0
	move.w	d0,pm2c_breite
	lea	pm2c_alt,a2
	bsr.b	pm2c_aus
	movem.l	(sp)+,d0/a2
	rts
; pm2c_aus -- the region of the screen into a2; pm2c_ein from a2 back.
; Keep all registers.
pm2c_aus:
	movem.l	d0/a1-a3,-(sp)
	move.l	pm2c_start,a1
pca_z:	move.l	a1,a3
	move.w	pm2c_breite,d0
	lsr.w	#1,d0
	subq.w	#1,d0
pca_w:	move.w	(a3)+,(a2)+
	dbf	d0,pca_w
	lea	SCRROW(a1),a1
	cmpa.l	pm2c_ende,a1
	bne.b	pca_z
	movem.l	(sp)+,d0/a1-a3
	rts
pm2c_ein:
	movem.l	d0/a1-a3,-(sp)
	move.l	pm2c_start,a1
pce_z:	move.l	a1,a3
	move.w	pm2c_breite,d0
	lsr.w	#1,d0
	subq.w	#1,d0
pce_w:	move.w	(a2)+,(a3)+
	dbf	d0,pce_w
	lea	SCRROW(a1),a1
	cmpa.l	pm2c_ende,a1
	bne.b	pce_z
	movem.l	(sp)+,d0/a1-a3
	rts
; pm2c_vergleich -- PM2CHECK, after Pm2_direct has drawn: its picture
; noted, the region as before, the generic path drawn (Quelle_aufweiten,
; Maskiert_setzen) and compared; the generic picture stays.  All registers
; are preserved.
pm2c_vergleich:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	pm2c_neu,a2
	bsr.b	pm2c_aus
	lea	pm2c_alt,a2
	bsr.b	pm2c_ein
	addq.l	#1,pm2c_rufe
	movem.l	64(sp),d0-d7/a0-a6	; as passed to Pm2_direct
	jsr	Quelle_aufweiten
	cmpa.w	#0,a0
	beq.b	pcg_nicht		; the generic path draws nothing
	jsr	Maskiert_setzen
	move.l	pm2c_start,a1
	lea	pm2c_neu,a2
	moveq	#0,d2
pcg_z:	move.l	a1,a3
	move.w	pm2c_breite,d0
	lsr.w	#2,d0
	subq.w	#1,d0
pcg_l:	cmpm.l	(a2)+,(a3)+
	beq.b	pcg_g
	addq.l	#1,d2
pcg_g:	dbf	d0,pcg_l
	lea	SCRROW(a1),a1
	cmpa.l	pm2c_ende,a1
	bne.b	pcg_z
	add.l	d2,pm2c_diffs
	tst.l	d2
	beq.b	pcg_aus
	addq.l	#1,pm2c_falsch
	bra.b	pcg_aus
pcg_nicht:
	addq.l	#1,pm2c_nicht
pcg_aus:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

	SECTION	Fast_BSS,bss
	even
pm2c_rufe:	ds.l	1		; calls checked
pm2c_falsch:	ds.l	1		; calls with a difference
pm2c_diffs:	ds.l	1		; longs that differ
pm2c_nicht:	ds.l	1		; calls the generic path did not draw
pm2c_start:	ds.l	1
pm2c_ende:	ds.l	1
pm2c_breite:	ds.w	1
pm2c_alt:	ds.b	SCRROW*ST_ZEILEN
pm2c_neu:	ds.b	SCRROW*ST_ZEILEN
	SECTION	Program,code
	ENDC	; PM2CHECK

; ***************************************************************************
; The STE's blitter (05c a6, T165, passed 2026-11-27), only with
; St_blitter (STE, Mega ST, Mega STE, not PLAIN_ST); the picture is the
; CPU path's, to the pixel.  It runs without HOG and is restarted at once
; (BLIT_GO), so the CPU takes interrupts (Timer B, VBL) between the
; bursts.  On the ST the blitter takes the CPU's bus slots, so copies
; gain nothing; it pays where the CPU masks.  Measured in Hatari (2D
; map): the fill (St_blit_box) about 25 k cycles a frame less; the masked
; tiles (smi_blit) 1 to 4 k, since most overlays go through st_paar,
; which only copies: that part stays a measuring build (ST_BLIT).
; ***************************************************************************
BLT		= $FF8A00
BL_SXI		= $20			; .w source X increment
BL_SYI		= $22			; .w source Y increment
BL_SAD		= $24			; .l source address
BL_EM1		= $28			; .w end masks 1, 2, 3
BL_EM2		= $2A
BL_EM3		= $2C
BL_DXI		= $2E			; .w destination X increment
BL_DYI		= $30			; .w destination Y increment
BL_DAD		= $32			; .l destination address
BL_XC		= $36			; .w words per line
BL_YC		= $38			; .w lines
BL_HOP		= $3A			; .b halftone op (OP at $3B)
BL_OP		= $3B			; .b logic op
BL_LN		= $3C			; .b busy, hog, smudge, halftone line
BL_SKEW		= $3D			; .b FXSR, NFSR, skew
	IFND	ST_BLIT_MIN
ST_BLIT_MIN	= 10			; mixed rows from which a tile is blitted
	ENDC
BLIT_GO	MACRO
	move.b	#$80,BL_LN(\1)		; busy, no HOG, halftone line 0
bgo\@:	bset.b	#7,BL_LN(\1)		; restart while busy
	nop
	bne.b	bgo\@
	ENDM

	IFD	ST_BLIT
; smi_blit -- st_maskiert_16 by the blitter: the tile's 16 mask words
; (1 = transparent) into the halftone RAM, one per row; first the screen
; AND the mask (HOP 1, OP 1), then the tile ORed onto it (HOP 2, OP 7).
; The tile is 0 where the mask is 1 (St_kachel), so this is the CPU's
; (screen AND mask) OR tile.  Changes d0, a1 (st_maskiert_16: d0, d6, d7,
; a1, a3).  Taken from ST_BLIT_MIN mixed rows on (KA_MIX): a blit costs
; the same for every row, the CPU copies opaque rows and skips
; transparent ones.
smi_blit:
	lea	BLT,a1
ZN	SET	0
	REPT	8
	move.l	KA_MASKE-KA_BILD+ZN(a3),ZN(a1)
ZN	SET	ZN+4
	ENDR
	moveq	#-1,d0
	move.l	d0,BL_EM1(a1)		; end masks 1 and 2
	move.w	d0,BL_EM3(a1)
	move.w	#2,BL_DXI(a1)
	move.w	#SCRROW-6,BL_DYI(a1)	; four plane words a row
	move.l	a4,BL_DAD(a1)
	move.w	#4,BL_XC(a1)
	move.w	#16,BL_YC(a1)
	clr.b	BL_SKEW(a1)
	move.w	#$0101,BL_HOP(a1)	; halftone AND screen
	BLIT_GO	a1
	move.l	#$00020002,BL_SXI(a1)
	move.l	a3,BL_SAD(a1)
	move.l	a4,BL_DAD(a1)
	move.w	#16,BL_YC(a1)
	move.w	#$0207,BL_HOP(a1)	; tile OR screen
	BLIT_GO	a1
	lea	16*SCRROW(a4),a4
	rts
	ENDC				; ST_BLIT

	IFND	NO_BLITFILL
; St_blit_box -- Box_fuellen's rows by the blitter, called from
; Box_fuellen behind its masks.  All registers are preserved.
;   IN : a1 = first row's block, d6.w = left mask (1 = set), d2.w =
;        right mask (0 = none), d7.w = full blocks between, d3.w = rows - 1,
;        a2.w = first row (all rows on the screen), a3.w = colour
; Rows of one set (st_zsatz) are one run; per run the register as in
; Box_fuellen and four blits, one per plane (HOP 0, OP 0 or 15).
St_blit_box:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	BLT,a0
	move.w	d7,d0
	addq.w	#1,d0			; the left block and the full ones
	moveq	#-1,d1			; end mask 3
	tst.l	d2
	beq.b	sbb_kein_r
	addq.w	#1,d0
	move.w	d2,d1
sbb_kein_r:
	move.w	d6,BL_EM1(a0)		; one block: d6 holds both edges
	move.w	#-1,BL_EM2(a0)
	move.w	d1,BL_EM3(a0)
	move.w	d0,BL_XC(a0)
	move.w	#8,BL_DXI(a0)
	subq.w	#1,d0
	lsl.w	#3,d0
	neg.w	d0
	add.w	#SCRROW,d0
	move.w	d0,BL_DYI(a0)		; SCRROW - 8 * (blocks - 1)
	clr.b	BL_SKEW(a0)
	clr.b	BL_HOP(a0)		; all ones, no source
	move.w	a2,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	st_zsatz,a5
	add.w	d0,a5
sbb_lauf:
	move.l	(a5)+,a6		; the run's set, its first row taken
	move.w	d3,d5			; d3 = rows not taken - 1
	subq.w	#1,d3
	bmi.b	sbb_ziehen
sbb_mehr:
	cmpa.l	(a5)+,a6
	dbne	d3,sbb_mehr
	beq.b	sbb_ziehen		; all rows taken
	subq.l	#4,a5			; that row starts the next run
sbb_ziehen:
	sub.w	d3,d5			; the run's rows
	move.w	a3,d1			; the register, as in Box_fuellen
	beq.b	sbb_reg
	cmp.w	#1<<Data_depth,d1
	bcs.b	sbb_tab
	and.w	#15,d1
	bra.b	sbb_reg
sbb_tab:
	move.b	ST_TAB(a6,d1.w),d1	; d1 < 32: the upper byte is 0
sbb_reg:
	move.l	a1,d4
	moveq	#4-1,d7
sbb_ebene:
	move.l	d4,BL_DAD(a0)
	move.w	d5,BL_YC(a0)
	moveq	#0,d0			; plane bit 0: all zero
	lsr.b	#1,d1
	bcc.b	sbb_op
	moveq	#15,d0			; 1: all one
sbb_op:
	move.b	d0,BL_OP(a0)
	BLIT_GO	a0
	addq.l	#2,d4
	dbf	d7,sbb_ebene
	mulu.w	#SCRROW,d5
	add.l	d5,a1
	tst.w	d3
	bpl.b	sbb_lauf
	movem.l	(sp)+,d0-d7/a0-a6
	rts
	ENDC				; NO_BLITFILL

	IFND	NO_TILEPAIRS
; ***************************************************************************
; st_paar -- the pair of an underlay and the overlay drawn onto it, as one
; tile (2026-11-20, user: A and B, with a switch for the old way,
; NO_TILEPAIRS).
;   IN : a3 = the overlay's tile (KA_BILD), st_tp_bild = behind the
;        underlay's rows (Unmasked_icon), a4 = the place on the screen.
;   OUT: the pair drawn at a4.  Changes d0-d2, d6, d7, a0-a3.
;
; Thalion's map loop (Display_2D_map, MAP/2D_MAP.S) draws each place's
; underlay (Display_2D_underlay -> Put_unmasked_icon) and, if there is one,
; at once the overlay onto it (Display_2D_overlay -> Put_masked_icon);
; between the two runs only Get_icon_frame_address, which draws nothing.
; So the screen there holds exactly the underlay's tile, and the overlay
; mixed onto it is (underlay AND mask) OR overlay: built once here and then
; copied (32 longs instead of sixteen rows mixed on the screen, about 1 k
; cycles less an overlay).
;
; **The rule (like finding 271): only for Thalion's loop.**  Unmasked_icon
; leaves its tile only when its caller's return address is the one in the
; loop (st_tp_ru, behind "jsr Display_2D_underlay"), and Masked_icon takes
; it only at the same place and when its caller's return address is the
; one behind "jsr Display_2D_overlay" in the same loop (st_tp_rm), with
; Frame_stamp as then (no VBL, no other frame between).  A slot rebuilt
; in St_kachel (the overlay's miss) takes the tile away, as do the other
; ways of Unmasked_icon.  Any other caller, a measuring build
; whose wrappers put words on the stack (FRAME_CLOCK), or a loop not found
; (st_tp_suchen): the old way.
;
; A pair is found by the stamps of its two tiles (KA_STAMP, new at each
; build of a slot, never 0), so a rebuilt tile never meets an old pair.
; ST_PAAR_N places, two to a set, the one used longer ago is built over
; (st_paar_lru): direct-mapped, the 2D map standing built about 6 pairs a
; frame anew from collisions.
; ***************************************************************************
st_paar:
	sf	st_tp_offen		; the pair covers an underlay held back
	move.l	st_tp_bild,a1		; the underlay's rows
	move.l	KA_STAMP-KA_BILD(a1),d0
	move.l	KA_STAMP-KA_BILD(a3),d1
	move.w	d1,d2
	lsl.w	#3,d2
	eor.w	d0,d2
	and.w	#ST_PAAR_N/2-1,d2	; the set of two places
	lea	st_paar_lru,a2
	add.w	d2,a2			; its byte: the place to build next
	lsl.w	#4,d2
	lea	st_paare,a0
	add.w	d2,a0
	lsl.w	#4,d2
	add.w	d2,a0			; a0 = the set, *2*ST_PAAR_GR
	cmp.l	(a0),d0
	bne.b	spa_zweiter
	cmp.l	4(a0),d1
	bne.b	spa_zweiter
	move.b	#1,(a2)			; the other one goes next
	lea	8(a0),a3
	bra.b	spa_setzen
spa_zweiter:
	cmp.l	ST_PAAR_GR(a0),d0
	bne.b	spa_bauen
	cmp.l	ST_PAAR_GR+4(a0),d1
	bne.b	spa_bauen
	clr.b	(a2)
	lea	ST_PAAR_GR+8(a0),a3
	bra.b	spa_setzen
spa_bauen:
	tst.b	(a2)
	beq.b	spa_hier
	lea	ST_PAAR_GR(a0),a0
spa_hier:
	eor.b	#1,(a2)
	move.l	d0,(a0)+
	move.l	d1,(a0)+
	move.l	a0,d2			; the pair's rows
	lea	KA_MASKE-KA_BILD(a3),a2
	moveq	#16-1,d7
spa_zeile:
	move.w	(a2)+,d6
	move.w	d6,d0
	swap	d6
	move.w	d0,d6			; 1 = transparent, in both words
	move.l	(a1)+,d0
	and.l	d6,d0
	or.l	(a3)+,d0
	move.l	d0,(a0)+
	move.l	(a1)+,d0
	and.l	d6,d0
	or.l	(a3)+,d0
	move.l	d0,(a0)+
	dbf	d7,spa_zeile
	move.l	d2,a3
spa_setzen:
ZN	SET	0
	REPT	16
	move.l	(a3)+,ZN*SCRROW(a4)
	move.l	(a3)+,ZN*SCRROW+4(a4)
ZN	SET	ZN+1
	ENDR
	rts

; ***************************************************************************
; st_tp_suchen -- find Thalion's map loop, once (st_paar).
;   OUT: st_tp_ru, st_tp_rm = the return addresses behind the call of
;        Display_2D_underlay and behind the call of Display_2D_overlay that
;        follows within 48 bytes, the first such pair in Display_2D_map;
;        -1 each (odd, never a return address) if not found.  All
;        registers are preserved.
; A call is "jsr abs.l", "jsr d16(pc)", "bsr.w" or "bsr.b": vasm makes
; Thalion's jsr to a label of the same unit a bsr.w.  Also checked: both
; routines begin with Thalion's "movem.l d5/a0,-(sp)", so that the return
; address of their caller lies 12 bytes above that of Put_unmasked_icon or
; Put_masked_icon.
; ***************************************************************************
st_tp_suchen:
	movem.l	d0-d2/a0-a1,-(sp)
	moveq	#-1,d0
	move.l	d0,st_tp_ru
	move.l	d0,st_tp_rm
	move.w	d0,st_tp_bit
	cmp.l	#$48E70480,Display_2D_underlay
	bne	stps_out
	cmp.l	#$48E70480,Display_2D_overlay
	bne	stps_out
	lea	Display_2D_map,a0
	move.w	#1024/2-1,d0
	move.l	#Display_2D_underlay,d2
stps_u:
	bsr.b	stps_ruf
	cmp.l	d2,d1
	beq.b	stps_u_da
	addq.l	#2,a0
	dbf	d0,stps_u
	bra	stps_out
stps_u_da:
	move.l	a1,st_tp_ru		; for now; -1 again if no overlay
	move.l	a1,a0
	moveq	#48/2-1,d0
	move.l	#Display_2D_overlay,d2
stps_o:
	bsr.b	stps_ruf
	cmp.l	d2,d1
	beq.b	stps_o_da
	addq.l	#2,a0
	dbf	d0,stps_o
	moveq	#-1,d0
	move.l	d0,st_tp_ru
	bra	stps_out
stps_o_da:
	move.l	a1,st_tp_rm
	; Thalion's test between the two calls, word for word (Display_2D_map):
	; move.w (a2),d2 / beq.s / move.w d2,d3 / lsl.w #3,d3 /
	; move.l -8+2(a5,d3.w),d3 / btst #bit,d3 / bne.s, then the call.
	; Only then Unmasked_icon holds an underlay back (st_tp_bit).
	move.l	st_tp_ru,a1
	lea	18(a1),a1
	cmpa.l	a1,a0			; the call right behind the test?
	bne	stps_out
	lea	stps_test,a1
	move.l	st_tp_ru,a0
	moveq	#9-1,d0
stps_t:	move.w	(a0)+,d1
	and.w	(a1)+,d1		; the mask: bne.s/beq.s distances, the bit
	cmp.w	(a1)+,d1
	bne	stps_out
	dbf	d0,stps_t
	move.w	-4(a0),d1		; btst's bit number
	cmp.w	#31,d1
	bhi	stps_out
	move.w	d1,st_tp_bit
stps_out:
	movem.l	(sp)+,d0-d2/a0-a1
	rts
; stps_ruf -- the call at a0, if it is one.  OUT: d1 = its target (0 none),
; a1 = behind it.
stps_ruf:
	moveq	#0,d1
	cmp.w	#$4EB9,(a0)		; jsr abs.l
	bne.b	sr_pc
	move.l	2(a0),d1
	lea	6(a0),a1
	rts
sr_pc:
	cmp.w	#$4EBA,(a0)		; jsr d16(pc)
	beq.b	sr_d16
	cmp.w	#$6100,(a0)		; bsr.w
	beq.b	sr_d16
	move.b	(a0),d1
	cmp.b	#$61,d1			; bsr.b
	bne.b	sr_kein
	move.b	1(a0),d1
	ext.w	d1
	ext.l	d1
	lea	2(a0),a1
	add.l	a1,d1
	rts
sr_d16:
	move.w	2(a0),d1
	ext.l	d1
	add.l	a0,d1
	addq.l	#2,d1			; pc = behind the opcode word
	lea	4(a0),a1
	rts
sr_kein:
	moveq	#0,d1
	rts
; Thalion's words behind "jsr Display_2D_underlay", as mask and value.
stps_test:
	dc.w	$FFFF,$3412		; move.w (a2),d2
	dc.w	$FF00,$6700		; beq.s
	dc.w	$FFFF,$3602		; move.w d2,d3
	dc.w	$FFFF,$E74B		; lsl.w #3,d3
	dc.w	$FFFF,$2635,$FFFF,$30FA	; move.l -8+2(a5,d3.w),d3
	dc.w	$FFFF,$0803,$0000,$0000	; btst #bit,d3 (the bit: below)
	dc.w	$FF00,$6600		; bne.s

; st_tp_nachholen -- the underlay held back (st_tp_offen) to the screen:
; its tile at its place.  All registers are preserved.
st_tp_nachholen:
	movem.l	a3-a4,-(sp)
	sf	st_tp_offen
	move.l	st_tp_bild,a3
	move.l	st_tp_ziel,a4
	bsr	spa_setzen
	movem.l	(sp)+,a3-a4
	rts
	ENDC				; NO_TILEPAIRS

	SECTION	Program,code
; sff_hell_suchen -- St_from_file's second look-up: for Current_pal on a 3D
; map the bright form, Thalion's Backup_pal (colours 0..15 undimmed) with
; Current_pal 16..31.  Here at the end so that St_from_file stays short:
; more code in front of St_raster_vbl puts RASTER.S's bsr out of range.
;   IN : a1 = palette, d7.w = entries in STPAL.DAT - 1
;   OUT: Z set and a4 = the file's entry if found.  Changes d0/d6/a0/a2-a4.
sff_hell_suchen:
	cmpa.l	#Current_pal,a1
	bne.b	hsu_raus
	cmp.b	#Map_3D,Current_map_type	; as Thalion asks (MAP.S)
	bmi.b	hsu_nein		; 2D: Backup_pal belongs to an older map
	lea	Backup_pal,a2
	lea	sff_hell,a3
	moveq	#8-1,d0
hsu_k0:	move.l	(a2)+,(a3)+
	dbf	d0,hsu_k0
	lea	32(a1),a2		; colours 16..31 as they stand
	moveq	#8-1,d0
hsu_k1:	move.l	(a2)+,(a3)+
	dbf	d0,hsu_k1
	move.l	a1,-(sp)
	lea	sff_hell,a1
	lea	stp_puffer+STP_KOPF,a4
	move.w	d7,d6
hsu_g:	move.l	a4,a0
	bsr	St_gleich
	beq.b	hsu_da
	lea	STP_GROESSE(a4),a4
	dbf	d6,hsu_g
	move.l	(sp)+,a1		; move to a register keeps the flags
	rts				; Z clear: dbf ended on a mismatch
hsu_da:	move.l	(sp)+,a1
	rts				; Z set
hsu_nein:
	moveq	#1,d0			; Z clear
hsu_raus:
	rts

	IFD	TIMERB_PROBE
; ***************************************************************************
; St_timerb_probe -- diagnostic switch TIMERB_PROBE (T180).  PROGRAMS=ST on
; the Falcon shows the palette changes on wrong lines at VGA, right at RGB
; (user, 2026-12-06).  What does Timer B count there?  Open_screen (ST.S)
; calls it once, with the mode set and before Raster_install (MAIN.S):
; for TBP_N frames Timer B counts in event mode as St_raster_vbl arms it,
; and a VBL handler of its own, in front of TOS's, reads the counter and
; on the Falcon the Videl's line counter VFC.  Then the result goes to
; TIMERB.TXT beside the program, and the game starts as usual.
;
; Per frame: the events from one VBL to the next (Timer B fires at the
; first event and then every TBP_R events, so a late interrupt loses no
; event), on the Falcon the VFC at the first event and at event 1+TBP_R
; (VFC counts half lines: its step over TBP_R events says how many lines
; one event is) and at each VBL.  A late interrupt moves its VFC later,
; never earlier: the smallest values count.  The machine, the monitor, the
; mode and on the Falcon the Videl's timing registers head the file.
;   All registers are preserved.  Never in an interrupt.
; ***************************************************************************
TBP_SKIP	equ	3		; frames before the measuring (the mode settles)
TBP_N		equ	50		; frames measured
TBP_R		equ	64		; Timer B reload behind the first event
TBP_SZ		equ	10		; a frame's record: counter, interrupts, VFC at VBL, first, 1+TBP_R
TBP_VREGS	equ	16		; Videl registers in tbp_vadr
VIDEL_VFC	equ	$FFFF82A0	; Videl line counter, half lines (read only)
MFP_AER		equ	$03		; active edge (bit 3: Timer B's input)
MFP_VR		equ	$17		; vector register (bit 3: software end of interrupt)

St_timerb_probe:
	movem.l	d0-d7/a0-a4,-(sp)
	; ---- what the machine says, while TOS may still be called ----
	move.w	oldmode(a5),tbp_desk
	move.l	#'_MCH',d0
	jsr	St_cookie
	move.l	d0,tbp_mch
	move.w	#-1,tbp_monitor
	move.w	#-1,tbp_modus
	tst.b	St_falcon
	beq.b	tbp_kein_f
	move.w	#VgetMonitor,-(sp)
	Xbios
	addq.l	#2,sp
	move.w	d0,tbp_monitor
	move.w	#-1,-(sp)
	move.w	#VsetMode,-(sp)
	Xbios
	addq.l	#4,sp
	move.w	d0,tbp_modus
	lea	tbp_vadr,a0		; the Videl's timing registers
	lea	tbp_videl,a1
	moveq	#TBP_VREGS-1,d1
tbp_vr:	move.w	(a0)+,a2		; sign extended: $FFFF82xx
	move.w	(a2),(a1)+
	dbf	d1,tbp_vr
tbp_kein_f:
	move.b	MFP+MFP_AER,tbp_aer
	move.b	MFP+MFP_VR,tbp_vr_mfp
	move.b	$FFFF8260.w,tbp_shift
	; ---- take Timer B and the VBL ----
	clr.w	tbp_bild
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	$70.w,tbp_alt_vbl
	move.l	VEC_TIMERB.w,tbp_alt_tb
	move.b	MFP+MFP_TBCR,tbp_alt_tbcr
	move.b	MFP+MFP_IERA,tbp_alt_iera
	move.b	MFP+MFP_IMRA,tbp_alt_imra
	clr.b	MFP+MFP_TBCR
	move.l	#tbp_tb,VEC_TIMERB.w
	bset	#0,MFP+MFP_IERA
	bset	#0,MFP+MFP_IMRA
	move.l	#tbp_vbl,$70.w
	move.w	(sp)+,sr
	; ---- wait for the frames, at most three seconds (_hz_200) ----
	move.l	$4BA.w,d7
	add.l	#600,d7
tbp_w:	cmp.w	#TBP_SKIP+TBP_N+1,tbp_bild
	bhs.b	tbp_da
	cmp.l	$4BA.w,d7
	bhi.b	tbp_w
tbp_da:
	; ---- give back ----
	move.w	sr,-(sp)
	move.w	#$2700,sr
	clr.b	MFP+MFP_TBCR
	move.l	tbp_alt_vbl,$70.w
	move.l	tbp_alt_tb,VEC_TIMERB.w
	btst	#0,tbp_alt_iera
	bne.b	tbp_g1
	bclr	#0,MFP+MFP_IERA
tbp_g1:	btst	#0,tbp_alt_imra
	bne.b	tbp_g2
	bclr	#0,MFP+MFP_IMRA
tbp_g2:	move.b	#$FE,MFP+MFP_IPRA
	move.b	#$FE,MFP+MFP_ISRA
	move.b	tbp_alt_tbcr,MFP+MFP_TBCR
	move.w	(sp)+,sr
	bsr	tbp_schreiben
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; tbp_vbl -- the VBL: close the frame that ends here (Timer B's counter,
; its interrupts, the VFC), arm Timer B for the next one, then TOS's VBL.
; IPL 7 while it reads and arms, so Timer B does not come in between.
tbp_vbl:
	move.w	sr,-(sp)
	or.w	#$0700,sr
	movem.l	d0-d2/a0,-(sp)
	moveq	#0,d1
	tst.b	St_falcon
	beq.b	tbv_f
	move.w	VIDEL_VFC.w,d1
tbv_f:	moveq	#0,d0
	move.b	MFP+MFP_TBDR,d0		; running: the counter
	clr.b	MFP+MFP_TBCR
	move.w	tbp_bild,d2
	cmp.w	#TBP_SKIP+TBP_N+1,d2
	bhs.b	tbv_aus			; done: Timer B stays stopped
	tst.w	d2
	beq.b	tbv_neu			; the first VBL opens the first frame
	subq.w	#1,d2			; the record of the frame that ends here
	mulu.w	#TBP_SZ,d2
	lea	tbp_daten,a0
	add.l	d2,a0
	move.w	d0,(a0)+		; the counter
	move.w	tbp_ints,(a0)+		; the interrupts
	move.w	d1,(a0)+		; VFC at this VBL
	move.w	tbp_vfc_1,(a0)+		; VFC at the first event
	move.w	tbp_vfc_r,(a0)+		; VFC at event 1+TBP_R
tbv_neu:
	addq.w	#1,tbp_bild
	cmp.w	#TBP_SKIP+TBP_N+1,tbp_bild
	bhs.b	tbv_aus
	clr.w	tbp_ints
	clr.w	tbp_vfc_1
	clr.w	tbp_vfc_r
	move.b	#1,MFP+MFP_TBDR		; stopped: loads the counter too
	move.b	#$FE,MFP+MFP_IPRA
	move.b	#8,MFP+MFP_TBCR		; event count mode, as St_raster_vbl
	move.b	#TBP_R,MFP+MFP_TBDR	; running: only the reload
tbv_aus:
	movem.l	(sp)+,d0-d2/a0
	move.w	(sp)+,sr
	move.l	tbp_alt_vbl,-(sp)
	rts

; tbp_tb -- Timer B: count; on the Falcon the VFC at the first event and at
; event 1+TBP_R.
tbp_tb:
	move.l	d0,-(sp)
	addq.w	#1,tbp_ints
	move.w	tbp_ints,d0
	cmp.w	#2,d0
	bhi.b	tbt_q
	tst.b	St_falcon
	beq.b	tbt_q
	subq.w	#1,d0
	beq.b	tbt_1
	move.w	VIDEL_VFC.w,tbp_vfc_r
	bra.b	tbt_q
tbt_1:	move.w	VIDEL_VFC.w,tbp_vfc_1
tbt_q:	move.b	#$FE,MFP+MFP_ISRA
	move.l	(sp)+,d0
	rte

; tbp_schreiben -- the result as text to TIMERB.TXT.  Changes d0-d7, a0-a3.
tbp_schreiben:
	lea	tbp_text,a1
	lea	tbp_t_kopf,a0
	bsr	tbp_kopie
	move.l	tbp_mch,d0
	moveq	#8,d1
	bsr	tbp_hex
	lea	tbp_t_mon,a0
	bsr	tbp_kopie
	move.w	tbp_monitor,d0
	moveq	#4,d1
	bsr	tbp_hex
	lea	tbp_t_modus,a0
	bsr	tbp_kopie
	move.w	tbp_modus,d0
	moveq	#4,d1
	bsr	tbp_hex
	lea	tbp_t_desk,a0
	bsr	tbp_kopie
	move.w	tbp_desk,d0
	moveq	#4,d1
	bsr	tbp_hex
	lea	tbp_t_zf,a0
	bsr	tbp_kopie
	move.w	St_zfaktor,d0
	bsr	tbp_dez
	lea	tbp_t_aer,a0
	bsr	tbp_kopie
	move.b	tbp_aer,d0
	moveq	#2,d1
	bsr	tbp_hex
	lea	tbp_t_vr,a0
	bsr	tbp_kopie
	move.b	tbp_vr_mfp,d0
	moveq	#2,d1
	bsr	tbp_hex
	lea	tbp_t_shift,a0
	bsr	tbp_kopie
	move.b	tbp_shift,d0
	moveq	#2,d1
	bsr	tbp_hex
	tst.b	St_falcon
	beq.b	tbs_spalten
	lea	tbp_t_videl,a0
	bsr	tbp_kopie
	lea	tbp_vadr,a2
	lea	tbp_videl,a3
	moveq	#TBP_VREGS-1,d7
tbs_vr:	move.b	#' ',(a1)+
	move.w	(a2)+,d0
	moveq	#4,d1
	bsr	tbp_hex
	move.b	#'=',(a1)+
	move.w	(a3)+,d0
	moveq	#4,d1
	bsr	tbp_hex
	dbf	d7,tbs_vr
tbs_spalten:
	lea	tbp_t_spalten,a0
	bsr	tbp_kopie
	; ---- one line a frame ----
	lea	tbp_daten+(TBP_SKIP-1)*TBP_SZ,a2	; the frame before: its VBL
	moveq	#TBP_SKIP,d6
tbs_bild:
	move.w	d6,d0
	bsr	tbp_dez
	move.w	TBP_SZ+2(a2),d1		; interrupts
	moveq	#0,d0			; no interrupt: no event
	tst.w	d1
	beq.b	tbs_ev
	subq.w	#1,d1			; 1 + (n-1)*R + (R - counter)
	mulu.w	#TBP_R,d1
	move.l	d1,d0
	add.l	#1+TBP_R,d0
	moveq	#0,d1
	move.w	TBP_SZ+0(a2),d1
	sub.l	d1,d0
tbs_ev:	bsr	tbp_dez			; events
	move.w	TBP_SZ+2(a2),d0
	bsr	tbp_dez			; interrupts
	move.w	TBP_SZ+0(a2),d0
	bsr	tbp_dez			; the counter at the VBL
	move.w	4(a2),d0
	bsr	tbp_dez			; VFC at the VBL before
	move.w	TBP_SZ+6(a2),d0
	bsr	tbp_dez			; VFC at the first event
	move.w	TBP_SZ+8(a2),d0
	bsr	tbp_dez			; VFC at event 1+TBP_R
	move.w	TBP_SZ+4(a2),d0
	bsr	tbp_dez			; VFC at the VBL after
	move.b	#13,(a1)+
	move.b	#10,(a1)+
	lea	TBP_SZ(a2),a2
	addq.w	#1,d6
	cmp.w	#TBP_SKIP+TBP_N,d6
	blo.b	tbs_bild
	; ---- the file ----
	move.l	a1,d6
	sub.l	#tbp_text,d6
	clr.w	-(sp)			; Fcreate(name, 0)
	pea	tbp_name
	move.w	#Fcreate,-(sp)
	Gemdos
	addq.l	#8,sp
	tst.l	d0
	bmi.b	tbs_aus
	move.w	d0,d5
	pea	tbp_text		; Fwrite(handle, length, text)
	move.l	d6,-(sp)
	move.w	d5,-(sp)
	move.w	#Fwrite,-(sp)
	Gemdos
	lea	12(sp),sp
	move.w	d5,-(sp)		; Fclose(handle)
	move.w	#Fclose,-(sp)
	Gemdos
	addq.l	#4,sp
tbs_aus:
	rts

; tbp_kopie -- text a0 (end zero) to (a1)+.
tbp_kopie:
	move.b	(a0)+,(a1)+
	bne.b	tbp_kopie
	subq.l	#1,a1
	rts

; tbp_hex -- the low d1 nibbles of d0 as hex to (a1)+.  Changes d0-d2.
tbp_hex:
	move.w	d1,d2
	lsl.w	#2,d2
	ror.l	d2,d0			; the first nibble on top
	subq.w	#1,d1
tbh_l:	rol.l	#4,d0
	move.b	d0,d2
	and.w	#$F,d2
	move.b	tbp_ziffern(pc,d2.w),(a1)+
	dbf	d1,tbh_l
	rts
tbp_ziffern:
	dc.b	'0123456789ABCDEF'

; tbp_dez -- d0.w (unsigned) as a decimal number to (a1)+, right aligned
; in seven places.  Changes d0-d2, a0.
tbp_dez:
	and.l	#$FFFF,d0
	lea	tbp_zahl+8,a0
	moveq	#0,d2			; digits
tbd_l:	divu	#10,d0
	swap	d0
	add.b	#'0',d0
	move.b	d0,-(a0)
	clr.w	d0
	swap	d0
	addq.w	#1,d2
	tst.l	d0
	bne.b	tbd_l
	moveq	#7,d1
	sub.w	d2,d1
	bra.b	tbd_r
tbd_rl:	move.b	#' ',(a1)+
tbd_r:	dbf	d1,tbd_rl
	subq.w	#1,d2
tbd_k:	move.b	(a0)+,(a1)+
	dbf	d2,tbd_k
	rts

	SECTION	Fast_DATA,data
tbp_vadr:	dc.w	$820E,$8210,$8266,$8282,$8284,$8286,$8288,$828A
		dc.w	$828C,$82A2,$82A4,$82A6,$82A8,$82AA,$82AC,$82C2
tbp_name:	dc.b	'TIMERB.TXT',0
tbp_t_kopf:	dc.b	'TIMERB.TXT, Timer B probe (TIMERB_PROBE, T180)',13,10
		dc.b	'_MCH=',0
tbp_t_mon:	dc.b	' VgetMonitor=',0
tbp_t_modus:	dc.b	' VsetMode=',0
tbp_t_desk:	dc.b	' desktop=',0
tbp_t_zf:	dc.b	' St_zfaktor=',0
tbp_t_aer:	dc.b	13,10,'MFP AER=',0
tbp_t_vr:	dc.b	' VR=',0
tbp_t_shift:	dc.b	' 8260=',0
tbp_t_videl:	dc.b	13,10,'Videl',0
tbp_t_spalten:	dc.b	13,10,'  frame events   ints counter vfc_vbl  first   1+64 vfc_vbl',13,10,0
	even

	SECTION	Fast_BSS,bss
tbp_daten:	ds.b	(TBP_SKIP+TBP_N)*TBP_SZ
tbp_videl:	ds.w	TBP_VREGS
tbp_mch:	ds.l	1
tbp_alt_vbl:	ds.l	1
tbp_alt_tb:	ds.l	1
tbp_bild:	ds.w	1		; VBLs since the start of the probe
tbp_ints:	ds.w	1		; Timer B interrupts in this frame
tbp_vfc_1:	ds.w	1
tbp_vfc_r:	ds.w	1
tbp_monitor:	ds.w	1
tbp_modus:	ds.w	1
tbp_desk:	ds.w	1
tbp_alt_tbcr:	ds.b	1
tbp_alt_iera:	ds.b	1
tbp_alt_imra:	ds.b	1
tbp_aer:	ds.b	1
tbp_vr_mfp:	ds.b	1
tbp_shift:	ds.b	1
tbp_zahl:	ds.b	8
	even
tbp_text:	ds.b	4096
	SECTION	Program,code
	ENDC
