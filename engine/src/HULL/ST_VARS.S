; HULL/ST_VARS.S -- the variables of the ST part.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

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
stp_puffer:	ds.b	STP_LESEN	; STPAL.DAT, about 20 KB (mono: 24 KB)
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
	IFND	NO_SKYGATE
skf_an:		ds.b	1		; set: sky steps on screen (st_himmel_frei)
	even
skf_lo:		ds.l	1		; their window, sc_drin's measure
skf_hi:		ds.l	1
	ENDC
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
sgb_bloecke:	ds.w	1
sgb_schirm:	ds.l	1		; the first screen block
sgb_sel:	ds.w	5*4		; per plane the four F offsets (a set)
sgb_ident:	ds.b	1		; every set gives its registers back
	even
	IFD	SGBCHECK
sgb_rep_zeiger:	ds.l	1
sgb_chk:	ds.l	2		; blocks checked, blocks that differ
	ENDC
sgb_schritt:	ds.w	1
sgb_zeile:	ds.w	1
sgb_code_key:	ds.w	5*4+2		; sgb_sel, sgb_tiefe, sgb_schritt of sgb_code
sgb_code:	ds.w	128		; the block loop (sgb_code_bauen), at most 242 bytes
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
sbc_res:	ds.l	1		; converted bytes of this block
cc_hand:	ds.w	1		; directory full: the entry to take next
cc_treffer:	ds.w	1		; blocks found again and pushed out in this round
cc_hash:	ds.l	CC_HN		; A: the first entry of each hash chain, 0: none
st_zs_ver:	ds.l	1		; B: changes of st_zsatz and of the sets' builds
cc_epoch:	ds.l	1		; C: changes of cc_ep_stand
cc_fills:	ds.l	1		; fills of entries (CE_FILL)
cc_ep_stand:	ds.l	1		; C: Frame_stamp<<16 + Data_change_count then
sbc_now_da:	ds.b	1		; B: sbc_now holds this call's sets
	even
	IFD	POOLCHECK
pchk_b:		ds.l	1		; B taken in sbc_slot
pchk_bd:	ds.l	1		;   of those, the sets differed
pchk_c:		ds.l	1		; C taken in sbc_slot
pchk_cd:	ds.l	1		;   of those, the source differed
pchk_p:		ds.l	1		; C taken in sbc_part
pchk_pd:	ds.l	1		;   of those, the part differed
pchk_t:		ds.l	1		; C taken in St_cache_take
pchk_w:		ds.l	1		; a twin taken in St_cache_take (diffs in pchk_td)
pchk_td:	ds.l	1		;   of those, the source differed
pchk_zb:	ds.l	4		; sbc_slot's full compares: n, bytes; twins n, bytes
pchk_zt:	ds.l	4		; the same for St_cache_take
pchk_wb:	ds.b	1		; this lookup took B
pchk_wc:	ds.b	1		; this lookup took C
	even
	ENDC
	IFD	CCMESS
ccm_z:		ds.l	4*6		; per caller, see CCM
ccm_sgb:	ds.l	2		; Get_block_orig with five planes; of those offered to the cache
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
sbc_schirm:	ds.l	1		; sbc_fill copies these screen lines (Get_block_orig), 0: converts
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
sab_parks:	ds.b	PK_SZ*SAB_PARKS	; parked copies of earlier maps
	even
	IFD	SPEICHERSONDE
sps_wert:	ds.l	SPS_N		; Speicher_sonde, one dump (order below)
sps_bloecke:	ds.l	16
sps_k:		ds.w	1
	ENDC
	even
	SECTION	Program,code

