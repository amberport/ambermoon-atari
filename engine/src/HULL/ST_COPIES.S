; HULL/ST_COPIES.S -- E12: the 3D blocks' copies in register numbers and their parks.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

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
;     from disk.  Coloring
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
; SAB_SCHLUESSEL -- sab_schluessel, the key of the parks, for the set a2:
; what the copies hold per colour (ST_TAB 0..15; mono: the patterns,
; mono_d3tab, sab_mono_karte).
SAB_SCHLUESSEL	MACRO
	IFD	ZIEL_MONO
	move.l	mono_d3tab,sab_schluessel
	move.l	mono_d3tab+4,sab_schluessel+4
	move.l	mono_d3tab+8,sab_schluessel+8
	move.l	mono_d3tab+12,sab_schluessel+12
	ELSE
	move.l	ST_TAB(a2),sab_schluessel
	move.l	ST_TAB+4(a2),sab_schluessel+4
	move.l	ST_TAB+8(a2),sab_schluessel+8
	move.l	ST_TAB+12(a2),sab_schluessel+12
	ENDC
	ENDM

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
	IFD	ZIEL_MONO
	tst.b	mono_fl_faellig		; floor and sky as a gradient (MONO_FLOOR.S)
	beq.b	saz_gefuellt
	jsr	Mono_fl_claim
saz_gefuellt:
	ENDC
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
	IFD	ZIEL_MONO
	bsr	sab_mono_karte		; mono_d3tab for the set a2
	ENDC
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
	SAB_SCHLUESSEL			; the key of the parks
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
	IFD	ZIEL_MONO
	st	mono_fl_faellig
	lea	mono_d3tab,a0		; the renderer's forms in this set's patterns
	ELSE
	lea	ST_TAB(a2),a0		; the renderer's forms in this set's colours
	ENDC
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
	IFD	ZIEL_MONO
	move.l	a2,-(sp)
	lea	mono_d3tab,a2		; mono: the colour's pattern
	and.b	0(a2,d0.w),d1
	move.l	(sp)+,a2
	ELSE
	and.b	ST_TAB(a2,d0.w),d1
	ENDC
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
	move.l	a2,-(sp)		; the set
	lea	sab_parks,a2
	moveq	#SAB_PARKS-1,d0
spn_p:	tst.l	PK_BLOCK(a2)
	beq	spn_pw
	move.l	(sp),a0			; the same set?
	IFD	ZIEL_MONO
	lea	mono_d3tab,a0		; mono: its patterns (sab_mono_karte)
	ELSE
	lea	ST_TAB(a0),a0
	ENDC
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
	SAB_SCHLUESSEL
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

	IFD	ZIEL_MONO
; sab_mono_karte -- mono_d3tab: colour 0..15 -> what the 3D buffer holds for
; it in the set a2: the pattern of its value, but
;   colour 0          0, see-through
;   a black colour    MONO_COVER: the renderer takes four zero bits as
;                     see-through (a column, a person let the wall behind
;                     through), so black needs a code that is not 0
;   the upper right dot without the upper left    the same shape with the
;                     upper left one (sdk_links): the output shows no such
;                     row (mono_paar_o), it is black's
; Where that change gives the pattern of the sky, another one with as many
; dots: Thalion's stars are plotted where Get_pixel reads the sky back.
; All registers stay.
MONO_COVER	equ	2		; only the upper right dot
sab_mono_karte:
	movem.l	d0-d3/a0-a1,-(sp)
	lea	ST_MUSTER(a2),a0
	lea	mono_d3tab,a1
	moveq	#-1,d3			; the sky's pattern, -1 none
	tst.l	sky_pal
	beq.b	sdk_s
	moveq	#0,d1
	move.w	sky_farbe,d0
	beq.b	sdk_s
	move.b	ST_TAB(a2,d0.w),d1
	moveq	#0,d3
	move.b	0(a0,d1.w),d3
sdk_s:	clr.b	(a1)+			; colour 0
	moveq	#1,d0
sdk_l:	moveq	#0,d1
	move.b	ST_TAB(a2,d0.w),d1
	move.b	0(a0,d1.w),d1
	bne.b	sdk_m
	moveq	#MONO_COVER,d1
	bra.b	sdk_n
sdk_m:	moveq	#3,d2
	and.w	d1,d2
	subq.w	#2,d2
	bne.b	sdk_n
	move.b	sdk_links(pc,d1.w),d1
	cmp.w	d3,d1
	bne.b	sdk_n
	move.b	sdk_anders(pc,d1.w),d1
sdk_n:	move.b	d1,(a1)+
	addq.w	#1,d0
	cmp.w	#16,d0
	bcs.b	sdk_l
	movem.l	(sp)+,d0-d3/a0-a1
	rts
sdk_links:				; 2 -> 1, chequer 6 -> 9, column 10 -> 5, 14 -> 13
	dc.b	0,0,1,0,0,0,9,0,0,0,5,0,0,0,13,0
sdk_anders:				; as many dots, not the same
	dc.b	0,4,0,0,0,9,0,0,0,5,0,0,0,7,0,0
	even
	ENDC

; sab_tabellen -- st_mv_s und st_mv_t fuer den Satz a2 bereitstellen.
; Alle Register bleiben.
sab_tabellen:
	movem.l	d0/a0,-(sp)
	IFD	ZIEL_MONO
	st	mono_mv_ebenen		; the copies' form (st_mv_bauen)
	tst.b	mono_mv_modus
	bne.b	sabt_m
	clr.l	st_mv_satz		; built in the M form: anew
sabt_m:
	ENDC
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
	bne.b	spk_gekannt		; with a key: no checksums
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
	IFD	ZIEL_MONO
	; ---- mono: the buffer holds each point's pattern as four planes
	; (mono_d3tab); spread into layout M: the upper row's long of sixteen
	; points from planes 0 and 1 (top left, top right), the lower's from
	; 2 and 3, a pair of plane bytes through one look in mono_paar (128 KB,
	; four looks a group instead of eight).  No set, no table per line.
	; The upper row looks in mono_paar_o, which shows a right dot only
	; beside a left one: alone it is black that covers (sab_mono_karte). ----
	movem.l	d0-d7/a0-a4,-(sp)
	lea	mono_paar,a2		; a pair of plane bytes in one look
	lea	mono_paar_o,a3		; the same for the upper row
sazm_z:	move.l	a1,a4
	move.w	d6,d4
sazm_g:	moveq	#0,d5
	move.w	(a0)+,d5		; planes 0 and 1 of the left eight
	add.l	d5,d5
	move.w	0(a3,d5.l),d0
	moveq	#0,d5
	move.w	(a0)+,d5		; planes 2 and 3
	add.l	d5,d5
	move.w	0(a2,d5.l),d1
	swap	d0
	swap	d1
	moveq	#0,d5
	move.w	(a0)+,d5		; the right eight
	add.l	d5,d5
	move.w	0(a3,d5.l),d0
	moveq	#0,d5
	move.w	(a0)+,d5
	add.l	d5,d5
	move.w	0(a2,d5.l),d1
	move.l	d0,(a4)+		; the upper row
	move.l	d1,ST_HALB-4(a4)	; the lower
	dbf	d4,sazm_g
	lea	SCRROW(a1),a1
	dbf	d7,sazm_z
	bsr	sab_ende
	movem.l	(sp)+,d0-d7/a0-a4
	rts
	ENDC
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

