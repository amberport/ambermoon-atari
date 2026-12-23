; HULL/ST_LINES.S -- a set per screen line: the places of the raster list, their sets, the line table, the pointer images per place.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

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
	addq.l	#1,st_zs_ver		; B: the sets of the lines may change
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
	IFD	ZIEL_MONO
	tst.b	st_hilfs_flag
	beq.b	szb_schirm
	jsr	mono_hilfs_satz		; read back without loss (MONO_SETS.S)
szb_schirm:
	ENDC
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
	IFD	ZIEL_MONO
	lea	mono_zeiger_tab2,a2	; fixed patterns, not the place's (D1)
	ELSE
	move.l	PL_EINTRAG(a4),a2
	lea	SE_S+ST_TAB2(a2),a2
	ENDC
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
	ENDC
	subq.b	#1,zeiger_sperre
szi_raus:
	movem.l	(sp)+,d0-d6/a0-a4
	rts

