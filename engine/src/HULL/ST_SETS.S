; HULL/ST_SETS.S -- palettes to sets: the raster list in force, STPAL.DAT (D1), St_bauen, Platz_setzen, the registers per area (st_regs_bauen).
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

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
; Behind the entries the file may hold the mono hand patterns
; (tools/mono_patterns.py; read by ENGINEMO only, MONO_SETS.S mono_hand):
; "MON1", .w entries, .w STM_ZEILE, then one row per entry, colour 0..31 ->
; pattern, $FF: the computed one.  The colour ST reads no further than its
; entries.
STM_KOPF = 8
STM_ZEILE = 32
	IFD	ZIEL_MONO
STP_LESEN = STP_KOPF+STP_GROESSE*STP_MAX+STM_KOPF+STM_ZEILE*STP_MAX
	ELSE
STP_LESEN = STP_KOPF+STP_GROESSE*STP_MAX
	ENDC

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
	move.l	#STP_LESEN,-(sp)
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
	addq.l	#1,st_zs_ver		; B: a set's build changes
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
	IFD	MONO_POC
	jsr	Mono_order		; mono: colours to patterns (MONO_POC.S)
	ENDC
	IFD	ZIEL_MONO
	jsr	Mono_set		; ENGINEMO: values and patterns (MONO_SETS.S)
	ENDC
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
	addq.l	#1,st_zs_ver		; B: a set's build changes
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
	IFD	MONO_POC
	jsr	Mono_order		; mono: colours to patterns (MONO_POC.S)
	ENDC
	IFD	ZIEL_MONO
	jsr	Mono_set		; ENGINEMO: values and patterns (MONO_SETS.S)
	ENDC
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
	IFND	NO_SKYWAIT
	move.w	St_zfaktor,d1		; one line on to the line end it waits for
	ELSE
	moveq	#1,d1			; the last: any, Timer B stops
	tst.w	d0
	beq.b	srb_w_setzen
	move.b	STR_SATZ+1(a0),d1	; the next record's counter
	ENDC
srb_w_setzen:
	move.w	d1,2(a0)
srb_w_naechster:
	lea	STR_SATZ(a0),a0
srb_w_weiter:
	dbf	d0,srb_w_satz
	move.w	St_zfaktor,d0
	mulu.w	#STR_FRUEH,d0
	move.b	d0,str_warte
	IFND	NO_SKYGATE
	; the window st_himmel_frei keeps the blitter out of: from two lines
	; before the first sky step (it fires a line early, St_himmel_int) to
	; the horizon, in sc_drin's measure, with the shake on both sides
	sf	skf_an
	tst.l	srb_himmel_pl
	beq.b	srb_kein_fenster
	move.w	sky_y0,d0
	subq.w	#2,d0
	mulu.w	#SCRROW,d0
	move.l	d0,skf_lo
	move.w	sky_y0,d0
	add.w	sky_l,d0
	add.w	#2*SCHIRM_RAND,d0
	mulu.w	#SCRROW,d0
	move.l	d0,skf_hi
	st	skf_an
srb_kein_fenster:
	ENDC
	move.l	a5,str_aktiv		; ab jetzt gilt die neue Liste
	move.l	a5,str_sauber		; and it is clean (Drogen_farben starts from it)
	sf	sdf_drog
	; Ohne VBL-Haken (Raster_install fand keinen Platz) wenigstens den
	; ersten Bereich fuer das ganze Bild
	tst.l	ras_vblslot
	bne.b	srb_out
	IFD	ZIEL_MONO
	bra.b	srb_out			; mono: no register value is written
	ENDC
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
	IFND	NO_SKYWAIT
	lsr.w	#1,d0			; a step fires a line early: two lines apart
	bne.b	shs_n2b
	moveq	#1,d0
shs_n2b:
	ENDC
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
	IFND	NO_SKYWAIT
	beq.b	shz_in
	; one line behind the last record: it would have to fire on that
	; record's own line end, so into it, a line early.  Only a boundary
	; (steps are two lines apart), and above the sky's first line no point
	; shows the register (srb_himmel_suchen).
	move.w	d1,d2
	subq.w	#1,d2
	cmp.w	d6,d2
	ENDC
	bne.b	shz_neu
shz_in:	move.w	d0,0(a4,d5.w)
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
	IFND	NO_SKYWAIT
	subq.w	#1,d0			; a line early (St_himmel_int waits)
	bgt.b	shz_z0
	moveq	#1,d0			; too close: not before the line
shz_z0:
	ENDC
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

