; HULL/ST_BLOCKS.S -- a palette that comes after drawing (St_nr_*), the tile cache St_kachel, Quelle_aufweiten, Get_block_orig, the icons.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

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
	IFD	ZIEL_MONO
KA_GR		= KA_MASKE+16*4		; 224 bytes: mono masks are longs
	ELSE
KA_GR		= KA_MASKE+16*2		; 192 Byte
	ENDC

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
	IFD	ZIEL_MONO
	; ---- mono: the masks from the source, 1 = colour 0, two bits a
	; point (a black colour shows pattern 0 and is still opaque) ----
	lea	KA_MASKE(a4),a1
	move.l	a0,a3
	moveq	#16-1,d7
mkm_zeile:
	moveq	#0,d0
	move.w	d5,d6
	subq.w	#1,d6
	bmi.b	mkm_leer		; no planes: all transparent
	move.l	a3,a2
mkm_ebene:
	or.w	(a2)+,d0
	dbf	d6,mkm_ebene
mkm_leer:
	not.w	d0
	jsr	mono_maske
	move.l	d0,(a1)+
	add.w	d2,a3
	dbf	d7,mkm_zeile
	bra	ska_fertig
	ENDC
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
ska_fertig:
	lea	KA_BILD(a4),a3
	movem.l	(sp)+,d0-d7/a0-a2/a4
	move.l	(sp)+,d0
	rts

; ST_KACHEL_FAST Dn -- St_kachel's hit inline (2026-11-20; Unmasked_icon,
; Masked_icon): the same slot and key, the slot by shifts instead of mulu;
; on a miss St_kachel itself.  IN as St_kachel; OUT a3 = KA_BILD of the
; slot.  Dn is taken, all else is preserved.
	IFGT	ST_KACHEL_N-1024
	FAIL	"ST_LIB.S: ST_KACHEL_FAST takes the slot from a0's low word"
	ENDC
	IFD	ZIEL_MONO
	IFNE	KA_GR-224
	FAIL	"ST_LIB.S: ST_KACHEL_FAST takes KA_GR = 256 - 32 (mono)"
	ENDC
	ELSE
	IFNE	KA_GR-192
	FAIL	"ST_LIB.S: ST_KACHEL_FAST takes KA_GR = 64 + 128"
	ENDC
	ENDC
ST_KACHEL_FAST	MACRO
	moveq	#0,\1
	move.w	a0,\1
	IFD	ZIEL_MONO
	and.w	#(ST_KACHEL_N-1)<<5,\1	; ((a0>>5) & (N-1)) * 32
	lea	st_kachel,a3
	suba.l	\1,a3
	lsl.l	#3,\1
	add.l	\1,a3			; * (256 - 32): the slot
	ELSE
	add.w	\1,\1
	and.w	#(ST_KACHEL_N-1)<<6,\1	; ((a0>>5) & (N-1)) * 64
	lea	st_kachel,a3
	add.l	\1,a3
	add.l	\1,\1
	add.l	\1,a3			; + *128: the slot
	ENDC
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
	IFD	ZIEL_MONO
	bsr	sqa_masken_m		; the source's masks (Mono_maskiert_setzen)
	ENDC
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

	IFD	ZIEL_MONO
; sqa_masken_m -- per line and block of the source (a0, d5 planes, d6
; blocks, d7 lines) the OR of its planes into pmo_maske (MONO_LEAVES.S):
; 1 = opaque.  In layout M a dark colour shows pattern 0 and is still
; opaque, so Mono_maskiert_setzen takes the mask from here.  All registers
; stay.
sqa_masken_m:
	movem.l	d0-d4/a0-a3,-(sp)
	lea	pmo_maske,a1
	move.w	d6,d4
	add.w	d4,d4			; a plane line
	move.w	d7,d3
	subq.w	#1,d3
	bmi.b	sqm_raus
sqm_z:	move.l	a0,a2
	move.w	d6,d2
	subq.w	#1,d2
	bmi.b	sqm_n
sqm_b:	moveq	#0,d0
	move.l	a2,a3
	move.w	d5,d1
	subq.w	#1,d1
	bmi.b	sqm_leer
sqm_p:	or.w	(a3),d0
	add.w	d4,a3
	dbf	d1,sqm_p
sqm_leer:
	move.w	d0,(a1)+
	addq.l	#2,a2
	dbf	d2,sqm_b
sqm_n:	move.w	d5,d0
	mulu.w	d4,d0
	add.l	d0,a0			; the next source line
	dbf	d3,sqm_z
sqm_raus:
	movem.l	(sp)+,d0-d4/a0-a3
	rts
	ENDC

; ***************************************************************************
; Get_block_orig -- Get_block des ST fuer d5 < SCHIRM_FORMAT (Amiga-Format).
;   IN : a0 = Ziel, d0/d1 = linke obere Ecke (x Vielfaches von 16),
;        d5 = Ebenen des Ziels, d6 = Bloecke, d7 = Zeilen
;   Alle Register bleiben.
;
; Each point's register r becomes the colour Rep[r] of its line; its lowest
; d5 bits go into the plane lines, line by line, plane by plane.
;
; **Speed (dialogs on the STE, 2026-12-13, main's wish, user: "Los").**
; Opening a window took about 23 VBL of Get_block (options window, Hatari
; STE 8 MHz), its restore about 14 VBL of conversion.  Two steps:
;  1. Sixteen points at once: r = P0+2P1+4P2+8P3 from the four screen
;     words.  For a block the sixteen functions F[code] of P0 and P1 are
;     built (bit j = P0+2P1 of code: the point is set); per set, sgb_sel
;     holds for each plane p and each k = P2+2P3 the code whose bit j is
;     bit p of the colour of register 4k+j.  A plane word is then F of the
;     four codes, chosen by P2 and P3 (three selects).  About 1000 instead
;     of about 2400 cycles a block.  Since 2026-12-13 (the user: "los")
;     the block loop is code built per set (sgb_code_bauen): F straight
;     from P0 and P1, fixed offsets, no select between equal codes.
;     SGBCHECK converts the old way (point by point) as well and counts
;     blocks that differ (sgb_chk).
;  2. With five planes, when every set of the block gives each register
;     back (Tab[Rep[r]] = r, sgb_ident), converting the buffer again gives
;     the screen words just read.  So the block goes into the central
;     cache (sbc_slot, key as Put_unmasked_block's with d5 = 5: offset bits
;     0, the same line) with the screen lines as its converted lines;
;     Close_window's restore then is a hit.  A hit still needs the same
;     sets and the whole source equal (finding 271); BLOCKCHECK converts
;     on every hit and counts differences.  Without NO_BLOCKCACHE only.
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
	clr.l	sgb_satz		; sgb_sel is built anew in each call
	st	sgb_ident		; every set gives its registers back (sgb_satz_bauen)
	move.w	d5,sgb_tiefe
	move.w	d6,sgb_bloecke
	move.w	d6,d2
	add.w	d2,d2
	move.w	d2,sgb_schritt		; Abstand zweier Ebenenzeilen im Ziel
	move.l	a0,a5			; a5 = Zielzeile
	move.w	d1,sgb_zeile
	lsr.w	#4,d0
	move.l	Work_screen,a1
	mulu.w	#SCRROW,d1
	add.l	d1,a1
	IFD	ZIEL_MONO
	ext.l	d0			; Thalion leaves the upper word set (HDOBs: $001C)
	lsl.w	#2,d0			; layout M: 4 bytes a group
	ELSE
	mulu.w	#TROW,d0
	ENDC
	add.l	d0,a1			; a1 = Schirmzeile, erster Block
	move.l	a1,sgb_schirm		; for the cache entry
	subq.w	#1,d7
	bmi	sgb_out
	move.w	d7,sgb_rest
	bsr	St_zeilen_pruefen
sgb_zeile_lauf:
	move.w	sgb_zeile,d0
	bsr	St_zeilensatz_schnell
	cmp.l	sgb_satz,a0
	beq.b	sgb_sel_da		; same set as the line before
	move.l	a0,sgb_satz
	bsr	sgb_satz_bauen		; sgb_sel, sgb_ident
	bsr	sgb_code_bauen		; the block loop for this set
sgb_sel_da:
	move.w	sgb_bloecke,d7
	subq.w	#1,d7
	bmi.b	sgb_naechste
	IFD	ZIEL_MONO
	; ---- layout M: the line's groups as four words each, the pattern's
	; bits as planes (r = the pattern; ST_REP is by pattern in mono) ----
	move.w	sgb_bloecke,d0
	jsr	mono_entflechten	; MONO_DRAW.S
	lea	mono_gbuf,a2
	ELSE
	move.l	a1,a2			; Schirmblock
	ENDC
	move.l	a5,a3			; Zielspalte, Ebene 0
	jsr	sgb_code		; d7+1 blocks; d0-d7, a2, a3 change
	IFD	SGBCHECK
	IFD	ZIEL_MONO
	lea	mono_gbuf,a2		; every block again, the old way
	ELSE
	move.l	a1,a2			; every block again, the old way
	ENDC
	move.l	a5,a3
	move.w	sgb_bloecke,d7
	subq.w	#1,d7
sgb_chk_l:
	addq.l	#8,a2			; sgb_pruefen reads -8(a2)
	bsr	sgb_pruefen
	addq.l	#2,a3
	dbf	d7,sgb_chk_l
	ENDC
sgb_naechste:
	move.w	sgb_tiefe,d0		; naechste Zielzeile: d5 Ebenenzeilen
	mulu.w	sgb_schritt,d0
	add.l	d0,a5
	lea	SCRROW(a1),a1
	addq.w	#1,sgb_zeile
	subq.w	#1,sgb_rest
	bpl	sgb_zeile_lauf
	IFND	NO_BLOCKCACHE
	; Not in mono: a pattern no value of the line shows (drawn under
	; another set) has no colour that gives it back, so the screen words
	; are not what converting the buffer gives; the restore converts.
	IFND	ZIEL_MONO
	; ---- the restore from the central cache: five planes, every set
	; gives each register back, so converting the buffer again would give
	; the screen words just read ----
	cmp.w	#5,sgb_tiefe
	bne.b	sgb_out
	IFD	CCMESS
	addq.l	#1,ccm_sgb
	ENDC
	tst.b	sgb_ident
	beq.b	sgb_out
	movem.l	(sp),d0-d7/a0		; the inputs again
	tst.w	d6
	ble.b	sgb_out
	move.w	d1,a2			; first line
	move.w	d6,d3			; all blocks
	moveq	#0,d4			; no offset bits (Put_unmasked_block, d5 = 5)
	subq.w	#1,d7
	swap	d7
	clr.w	d7
	swap	d7			; offset bits 0 <<16 + lines-1
	IFD	CCMESS
	move.w	#72,ccm_wer
	addq.l	#1,ccm_sgb+4
	ENDC
	move.l	sgb_schirm,sbc_schirm
	bsr	sbc_slot		; Z clear: too big, nothing kept
	clr.l	sbc_schirm
	ENDC	; ZIEL_MONO
	ENDC
sgb_out:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; sgb_satz_bauen -- for the set a0 of a line: the register -> colour table
; (Rep; for d5 < 5 sgb_rep, finding 400) as sgb_sel: per plane p four words
; k = 0..3 (k = P2+2P3), each twice the code whose bit j = P0+2P1 is bit p
; of the colour of register 4k+j.  For d5 = 5 it clears sgb_ident when a
; register's colour leads to another register (Tab[Rep[r]] <> r: a
; register no colour has).  Keeps all registers.
sgb_satz_bauen:
	movem.l	d0-d3/a4/a6,-(sp)
	lea	ST_REP(a0),a4		; a4 = Rep
	cmp.w	#5,sgb_tiefe
	bcc.b	ssb_rep_da		; five planes: any colour of the group
	lea	sgb_rep,a4
	move.l	ST_REP(a0),(a4)		; start from Rep
	move.l	ST_REP+4(a0),4(a4)
	move.l	ST_REP+8(a0),8(a4)
	move.l	ST_REP+12(a0),12(a4)
	moveq	#1,d3
	move.w	sgb_tiefe,d0
	lsl.w	d0,d3			; 2^d5
	moveq	#32,d0
	sub.w	d3,d0			; the first colour of the range
ssb_rep_c:
	moveq	#0,d1
	move.b	ST_TAB(a0,d0.w),d1
	IFD	ZIEL_MONO
	lea	ST_MUSTER(a0),a6	; mono: the value's pattern is the register
	move.b	0(a6,d1.w),d1
	ENDC
	move.b	d0,0(a4,d1.w)		; register -> a colour of the range
	addq.w	#1,d0
	cmp.w	#32,d0
	bcs.b	ssb_rep_c
ssb_rep_da:
	IFD	SGBCHECK
	move.l	a4,sgb_rep_zeiger
	ENDC
	lea	sgb_sel,a6
	moveq	#9,d0
ssb_c:	clr.l	(a6)+
	dbf	d0,ssb_c
	moveq	#15,d0			; r
ssb_r:	moveq	#0,d1
	move.b	0(a4,d0.w),d1		; its colour
	cmp.w	#5,sgb_tiefe
	bcs.b	ssb_r_x
	cmp.b	ST_TAB(a0,d1.w),d0
	beq.b	ssb_r_x			; back to r
	sf	sgb_ident
ssb_r_x:
	move.w	d0,d2
	and.w	#3,d2
	moveq	#2,d3
	lsl.w	d2,d3			; bit j of the code, as a word offset
	move.w	d0,d2
	lsr.w	#2,d2
	add.w	d2,d2
	lea	sgb_sel,a6
	add.w	d2,a6			; word k of plane 0
	moveq	#5-1,d2
ssb_p:	lsr.b	#1,d1
	bcc.b	ssb_p0
	or.w	d3,(a6)
ssb_p0:	addq.l	#8,a6			; the same word of the next plane
	dbf	d2,ssb_p
	dbf	d0,ssb_r
	movem.l	(sp)+,d0-d3/a4/a6
	rts

; sgb_code_bauen -- the block loop for the set in sgb_sel, as code in
; sgb_code (dialogs on the STE, 2026-12-13, the user: "los").  Per block
; it reads P0..P3 (d0-d3), and per plane p it builds F of the four codes
; k = 0..3 of sgb_sel straight from d0 and d1 (one to three operations,
; F0 and F15 a moveq), chooses by P2, then by P3 (x ^ ((x ^ y) & s)),
; skips a select whose two codes are equal, and stores the word at
; p * sgb_schritt behind a3.  So no table of the sixteen functions, no
; offsets through a pointer.  The loop: d7 = blocks - 1, a2 = screen,
; a3 = target; d0-d7, a2, a3 change.  Built again only when sgb_sel,
; sgb_tiefe or sgb_schritt differ from the last build (sgb_code_key).
; 68020 and later: the instruction cache is cleared (the ST build on
; Falcon and TT).  Keeps all registers.
sgb_code_bauen:
	movem.l	d0-d7/a0-a2,-(sp)
	lea	sgb_sel,a1		; the same as last time?
	lea	sgb_code_key,a2
	moveq	#5*4/2-1,d0
scb_k:	cmpm.l	(a1)+,(a2)+
	bne.b	scb_neu
	dbf	d0,scb_k
	move.w	sgb_tiefe,d0
	cmp.w	(a2)+,d0
	bne.b	scb_neu
	move.w	sgb_schritt,d0
	cmp.w	(a2)+,d0
	beq	scb_aus
scb_neu:
	lea	sgb_sel,a1
	lea	sgb_code_key,a2
	moveq	#5*4/2-1,d0
scb_kk:	move.l	(a1)+,(a2)+
	dbf	d0,scb_kk
	move.w	sgb_tiefe,(a2)+
	move.w	sgb_schritt,(a2)+
	lea	sgb_code,a0
	move.l	#$4C9A000F,(a0)+	; movem.w (a2)+,d0-d3
	lea	sgb_sel,a1
	moveq	#0,d7			; the plane's offset behind a3
	move.w	sgb_tiefe,d6
	subq.w	#1,d6
scb_ebene:
	movem.w	(a1)+,d0-d3		; 2 * the codes of k = 0..3
	move.w	d0,d4
	moveq	#4,d5
	bsr	scb_f			; F(k0) -> d4
	cmp.w	d0,d1
	beq.b	scb_lo
	move.w	d1,d4
	moveq	#5,d5
	bsr	scb_f			; F(k1) -> d5
	move.l	#$B945CA42,(a0)+	; eor.w d4,d5 / and.w d2,d5
	move.w	#$BB44,(a0)+		; eor.w d5,d4: P3 = 0 in d4
scb_lo:
	cmp.w	d0,d2
	bne.b	scb_hi
	cmp.w	d1,d3
	beq.b	scb_st			; P3 does not matter
scb_hi:
	move.w	d2,d4
	moveq	#5,d5
	bsr	scb_f			; F(k2) -> d5
	cmp.w	d2,d3
	beq.b	scb_hi_da
	move.w	d3,d4
	moveq	#6,d5
	bsr	scb_f			; F(k3) -> d6
	move.l	#$BB46CC42,(a0)+	; eor.w d5,d6 / and.w d2,d6
	move.w	#$BD45,(a0)+		; eor.w d6,d5: P3 = 1 in d5
scb_hi_da:
	move.l	#$B945CA43,(a0)+	; eor.w d4,d5 / and.w d3,d5
	move.w	#$BB44,(a0)+		; eor.w d5,d4
scb_st:	tst.w	d7
	bne.b	scb_d16
	move.w	#$3684,(a0)+		; move.w d4,(a3)
	bra.b	scb_w
scb_d16:
	move.w	#$3744,(a0)+		; move.w d4,d16(a3)
	move.w	d7,(a0)+
scb_w:	add.w	sgb_schritt,d7
	dbf	d6,scb_ebene
	move.l	#$548B51CF,(a0)+	; addq.l #2,a3 / dbf d7,
	lea	sgb_code,a1
	move.l	a1,d0
	sub.l	a0,d0
	move.w	d0,(a0)+		; ... back to the movem
	move.w	#$4E75,(a0)+		; rts
	tst.b	st_icache
	beq.b	scb_aus
	jsr	St_icache_leeren
scb_aus:
	movem.l	(sp)+,d0-d7/a0-a2
	rts

; scb_f -- F of the code d4/2 (bit j = P0+2P1 set: the point is set) into
; the register d5 of the generated code, as one to three operations on d0
; (P0) and d1 (P1), written to (a0)+.  Keeps the other registers.
scb_f:
	movem.l	d4/d6/a2-a3,-(sp)
	lea	scb_folge,a2
	add.w	d4,d4
	add.w	d4,a2			; four bytes a code
	lea	scb_ops-4,a3
scf_l:	moveq	#0,d6
	move.b	(a2)+,d6
	beq.b	scf_x
	lsl.w	#2,d6
	move.w	0(a3,d6.w),d4		; the operation
	tst.w	2(a3,d6.w)
	bne.b	scf_unten
	move.w	d5,d6
	lsl.w	#8,d6
	add.w	d6,d6
	or.w	d6,d4			; the register in bits 9-11
	bra.b	scf_w
scf_unten:
	or.w	d5,d4			; the register in bits 0-2
scf_w:	move.w	d4,(a0)+
	bra.b	scf_l
scf_x:	movem.l	(sp)+,d4/d6/a2-a3
	rts
; the operations 1..10: the word, 1 = register in the low bits
scb_ops:
	dc.w	$7000,0			; 1 moveq #0,r
	dc.w	$70FF,0			; 2 moveq #-1,r
	dc.w	$3000,0			; 3 move.w d0,r
	dc.w	$3001,0			; 4 move.w d1,r
	dc.w	$4640,1			; 5 not.w r
	dc.w	$C041,0			; 6 and.w d1,r
	dc.w	$C040,0			; 7 and.w d0,r
	dc.w	$8041,0			; 8 or.w d1,r
	dc.w	$8040,0			; 9 or.w d0,r
	dc.w	$B340,1			; 10 eor.w d1,r
; per code (bit j = P0+2P1 of the point) the operations, 0 = end
scb_folge:
	dc.b	1,0,0,0			; 0: 0
	dc.b	3,8,5,0			; 1: ~(P0|P1)
	dc.b	4,5,7,0			; 2: P0&~P1
	dc.b	4,5,0,0			; 3: ~P1
	dc.b	3,5,6,0			; 4: ~P0&P1
	dc.b	3,5,0,0			; 5: ~P0
	dc.b	3,10,0,0		; 6: P0^P1
	dc.b	3,6,5,0			; 7: ~(P0&P1)
	dc.b	3,6,0,0			; 8: P0&P1
	dc.b	3,10,5,0		; 9: ~(P0^P1)
	dc.b	3,0,0,0			; 10: P0
	dc.b	4,5,9,0			; 11: P0|~P1
	dc.b	4,0,0,0			; 12: P1
	dc.b	3,5,8,0			; 13: ~P0|P1
	dc.b	3,8,0,0			; 14: P0|P1
	dc.b	2,0,0,0			; 15: all
	even

	IFD	SGBCHECK
; sgb_pruefen -- measuring: the block just stored (a3, behind the screen
; words a2) converted the old way, point by point through Rep, and
; compared plane by plane: sgb_chk +0 blocks, +4 blocks that differ.
; Keeps all registers.
sgb_pruefen:
	movem.l	d0-d7/a0/a4/a6,-(sp)
	addq.l	#1,sgb_chk
	movem.w	-8(a2),d0-d3
	move.l	sgb_rep_zeiger,a4
	lea	sgb_punkte,a6
	moveq	#15,d7
sgp_p1:	moveq	#0,d5
	add.w	d3,d3
	addx.w	d5,d5
	add.w	d2,d2
	addx.w	d5,d5
	add.w	d1,d1
	addx.w	d5,d5
	add.w	d0,d0
	addx.w	d5,d5			; r
	move.b	0(a4,d5.w),(a6)+	; n = Rep[r]
	dbf	d7,sgp_p1
	lea	sgb_punkte,a6
	moveq	#15,d7
sgp_p2:	move.b	(a6)+,d5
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
	dbf	d7,sgp_p2
	move.l	a3,a0
	move.w	sgb_schritt,d7
	move.w	sgb_tiefe,d5
	cmp.w	(a0),d0
	bne.b	sgp_anders
	subq.w	#1,d5
	ble.b	sgp_x
	add.w	d7,a0
	cmp.w	(a0),d1
	bne.b	sgp_anders
	subq.w	#1,d5
	beq.b	sgp_x
	add.w	d7,a0
	cmp.w	(a0),d2
	bne.b	sgp_anders
	subq.w	#1,d5
	beq.b	sgp_x
	add.w	d7,a0
	cmp.w	(a0),d3
	bne.b	sgp_anders
	subq.w	#1,d5
	beq.b	sgp_x
	add.w	d7,a0
	cmp.w	(a0),d4
	beq.b	sgp_x
sgp_anders:
	addq.l	#1,sgb_chk+4
sgp_x:	movem.l	(sp)+,d0-d7/a0/a4/a6
	rts
	ENDC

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
	ST_GRUPPE d0			; x/16 * the group's bytes on the screen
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
	ST_GRUPPE d0			; x/16 * the group's bytes on the screen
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
	move.l	(a3)+,ZN*SCRROW+ST_HALB(a1)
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


