; ***************************************************************************
; DMAMESS.S -- measuring program: Thalion's music on the STE's DMA sound
; against the YM, on real hardware.  Never delivered to players; for the
; question in docs/05 ("DMA music for the TT and accelerated STEs") and
; docs/05c.  Built by tools/dmamess/baue.sh into build/dmamess/.
;
; DMAMESS.TOS plays one of Thalion's songs (lieder.i, tools/dmamess/daten.py)
; in phases, each audible:
;   silence     the idle loop's speed without music (the base)
;   YM          Big Alec's version of the song (D6), if it has one
;   DMA 6258    Thalion's player and our mixer (engine/src/HULL/MUSIK_STE.S),
;               stereo, 6258 Hz
;   DMA 12517   the same at 12517 Hz
; On a Mega STE it runs the phases three times: 8 MHz, 16 MHz without cache,
; 16 MHz with cache ($FF8E21), and sets the register back at the end.
; Per phase it writes: the music's share of the processor (the idle loop
; against silence: everything the music costs, interrupts included); for
; the DMA phases also the time per tick of Thalion's player and of the
; mixer (MFP Timer C with _hz_200, steps of 26 us), pieces and underruns
; (playback overtook the mixer); for the YM only the share and the ticks
; (its player sets Timer C's control register anew each tick, so that
; clock does not time it).  Results on the screen and appended to
; DMAMESS.TXT in the current folder.
;
; Switch DMA_ZAEHL: DMAZAEHL.TOS, for Hatari: all 32 songs, each 1000 ticks
; at both rates without sound (as fast as the machine runs), with the
; counts of MUSIK_STE.S (STE_ZAEHL: what the player changes per tick) and
; the time of player and mixer per tick; into DMAZAEHL.TXT.
;
; The music runs from the VBL ($70, chained in front of TOS), as in the
; engine.  Supervisor from start to end.
; ***************************************************************************

DMAMESS		equ	1
	IFD	DMA_ZAEHL
STE_ZAEHL	equ	1
	ENDC

HZ_200		equ	$4BA
CONTERM		equ	$484
PHYSTOP		equ	$42E
FRCLOCK		equ	$466
SYSBASE		equ	$4F2
MFP_TCDR	equ	$FFFFFA23
MSTE_REG	equ	$FFFF8E21	; Mega STE: speed and cache
MSTE_16		equ	$02		; bit 1: 16 MHz   (as Hatari 2.6.1 has it:
MSTE_CACHE	equ	$01		; bit 0: cache     no cache at 8 MHz)

DM_ANLAUF_STILL	equ	200		; 1 s before measuring silence
DM_ANLAUF	equ	400		; 2 s before measuring music
DM_MESSZEIT	equ	2000		; 10 s measured
DM_TAKTE	equ	1000		; DMAZAEHL: ticks per song and rate

YM_START	equ	0
YM_TAKT		equ	4
YM_STOP		equ	8

Gemdos		MACRO
	trap	#1
	ENDM
Bios		MACRO
	trap	#13
	ENDM

; THALION n -- Thalion's player at +n (Music_init 0, Music_start 12,
; Music_stop 16), all registers kept around it.
THALION		MACRO
	movem.l	d0-d7/a0-a6,-(sp)
	jsr	Sa_spieler+\1
	movem.l	(sp)+,d0-d7/a0-a6
	ENDM

; TX a -- appends the string at a to the text (dm_s, a0 = cursor).
TX		MACRO
	lea	\1,a1
	bsr	dm_s
	ENDM

	INCLUDE	"lieder.i"		; the song(s) (daten.py): DM_YM ...

	SECTION	Program,code
start:
	lea	dm_stapel_ende,sp
	clr.l	-(sp)			; Super
	move.w	#32,-(sp)
	Gemdos
	addq.l	#6,sp
	move.l	d0,dm_alter_ssp
	lea	dm_text,a0
	move.l	a0,dm_gedruckt
	TX	dm_t_titel
	bsr	dm_maschine
	move.l	a0,dm_cursor
	bsr	dm_zeigen
	btst	#1,dm_snd+3		; 8-bit DMA sound?
	bne.s	.ste
	move.l	dm_cursor,a0
	TX	dm_t_kein_ste
	move.l	a0,dm_cursor
	bsr	dm_zeigen
	bra.s	.ende
.ste:
	IFD	DMA_ZAEHL
	bsr	dm_zaehlen
	tst.b	dm_f_da			; the first wrong piece, as it was
	beq.s	.gut
	clr.w	-(sp)			; Fcreate
	pea	dm_f_name
	move.w	#60,-(sp)
	Gemdos
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.gut
	move.w	d0,-(sp)		; (Fclose's handle)
	pea	dm_fehler		; Fwrite
	pea	dm_fehler_ende-dm_fehler
	move.w	d0,-(sp)
	move.w	#64,-(sp)
	Gemdos
	lea	12(sp),sp
	move.w	#62,-(sp)		; Fclose
	Gemdos
	addq.l	#4,sp
.gut:
	ELSE
	bsr	dm_messen
	ENDC
	bsr	dm_datei
.ende:	move.l	dm_cursor,a0
	TX	dm_t_taste
	move.l	a0,dm_cursor
	bsr	dm_zeigen
	move.w	#2,-(sp)		; Bconin(CON)
	move.w	#2,-(sp)
	Bios
	addq.l	#4,sp
	move.l	dm_alter_ssp,-(sp)	; back to user mode
	move.w	#32,-(sp)
	Gemdos
	addq.l	#6,sp
	clr.w	-(sp)			; Pterm0
	Gemdos

; ---------------------------------------------------------------------------
; dm_maschine -- cookies, TOS, memory, VBL rate into the text (a0).
dm_maschine:
	move.l	#'_MCH',d0
	bsr	dm_cookie
	move.l	d0,dm_mch
	move.l	#'_CPU',d0
	bsr	dm_cookie
	move.l	d0,dm_cpu
	move.l	#'_SND',d0
	bsr	dm_cookie
	move.l	d0,dm_snd
	cmp.l	#$00010010,dm_mch	; Mega STE
	seq	dm_megaste
	TX	dm_t_mch
	move.l	dm_mch,d0
	moveq	#8,d1
	bsr	dm_hex
	TX	dm_t_cpu
	move.l	dm_cpu,d0
	bsr	dm_dez
	TX	dm_t_snd
	move.l	dm_snd,d0
	moveq	#8,d1
	bsr	dm_hex
	TX	dm_t_tos
	move.l	SYSBASE.w,a1
	moveq	#0,d0
	move.w	2(a1),d0
	moveq	#4,d1
	bsr	dm_hex
	TX	dm_t_ram
	move.l	PHYSTOP.w,d0
	moveq	#10,d1
	lsr.l	d1,d0
	bsr	dm_dez
	TX	dm_t_kb
	move.l	HZ_200.w,d1		; VBLs in one second
.w1:	cmp.l	HZ_200.w,d1
	beq.s	.w1
	move.l	FRCLOCK.w,d2
	move.l	HZ_200.w,d1
	add.l	#200,d1
.w2:	cmp.l	HZ_200.w,d1
	bhi.s	.w2
	move.l	FRCLOCK.w,d0
	sub.l	d2,d0
	bsr	dm_dez
	TX	dm_t_hz
	tst.b	dm_megaste
	beq.s	.raus
	TX	dm_t_mste_vorher
	moveq	#0,d0
	move.b	MSTE_REG.w,d0
	move.b	d0,dm_mste_vorher
	moveq	#2,d1
	bsr	dm_hex
	TX	dm_t_zeile
.raus:	rts

; dm_cookie -- d0 = name -> d0 = value, 0 without it.
dm_cookie:
	move.l	$5A0.w,a1
	cmp.w	#0,a1
	beq.s	.nicht
.such:	tst.l	(a1)
	beq.s	.nicht
	cmp.l	(a1),d0
	beq.s	.da
	addq.l	#8,a1
	bra.s	.such
.da:	move.l	4(a1),d0
	rts
.nicht:	moveq	#0,d0
	rts

	IFND	DMA_ZAEHL
; ***************************************************************************
; dm_messen -- the phases, per speed mode.
; ***************************************************************************
dm_messen:
	bsr	dm_lied_laden
	move.l	$70.w,dm_alter_vbl	; the music from the VBL
	move.l	#dm_vbl,$70.w
	lea	dm_modi,a2
	tst.b	dm_megaste
	bne.s	.modus
	lea	dm_modus_fest,a2	; no Mega STE: as the machine runs
.modus:	move.b	(a2)+,d0
	bmi	.fertig
	move.l	a2,-(sp)
	move.l	dm_cursor,a0
	tst.b	dm_megaste
	beq.s	.ohne_schalter
	move.b	d0,MSTE_REG.w
	TX	dm_t_modus
	move.b	-1(a2),d0
	lea	dm_t_8,a1
	btst	#1,d0
	beq.s	.mhz
	lea	dm_t_16,a1
.mhz:	bsr	dm_s
	lea	dm_t_ohne_cache,a1
	btst	#0,d0
	beq.s	.cache
	lea	dm_t_mit_cache,a1
.cache:	bsr	dm_s
	TX	dm_t_geschrieben
	moveq	#0,d0
	move.b	-1(a2),d0
	moveq	#2,d1
	bsr	dm_hex
	TX	dm_t_gelesen
	moveq	#0,d0
	move.b	MSTE_REG.w,d0
	moveq	#2,d1
	bsr	dm_hex
	TX	dm_t_klammer_zu
	bra.s	.text
.ohne_schalter:
	TX	dm_t_wie_er_laeuft
.text:	move.l	a0,dm_cursor
	bsr	dm_zeigen
	moveq	#0,d7			; the phases
.phase:	move.w	d7,d0
	bsr	dm_phase
	addq.w	#1,d7
	cmp.w	#4,d7
	blo.s	.phase
	move.l	(sp)+,a2
	bra	.modus
.fertig:
	tst.b	dm_megaste
	beq.s	.zurueck
	move.b	dm_mste_vorher,MSTE_REG.w
.zurueck:
	move.l	dm_alter_vbl,$70.w
	rts

; dm_phase -- d0: 0 silence, 1 YM, 2 DMA 6258, 3 DMA 12517.  Plays,
; measures, stops, writes the line.  Changes d0-d6, a0-a6.
dm_phase:
	move.w	d0,dm_welche
	IFEQ	DM_YM
	cmp.w	#1,d0
	bne.s	.nicht_ym
	rts				; no YM version of the song
.nicht_ym:
	ENDC
	move.l	dm_cursor,a0		; the name, on the screen first
	lsl.w	#2,d0
	lea	dm_phasen_namen,a1
	move.l	(a1,d0.w),a1
	bsr	dm_s
	move.l	a0,dm_cursor
	bsr	dm_zeigen
	move.w	dm_welche,d0
	beq.s	.still
	cmp.w	#1,d0
	beq.s	.ym
	subq.w	#1,d0			; 1 = 6258, 2 = 12517
	move.b	d0,sd_wahl
	bsr	ste_install
	tst.b	sd_bereit
	beq	.raus
	st	Music_flag
	moveq	#0,d0			; Thalion's Music_start, part 0
	THALION	12
	move.b	#2,dm_art
	bra.s	.anlauf
.ym:
	IFNE	DM_YM
	move.b	CONTERM.w,dm_conterm	; key click and bell write the YM
	and.b	#%11111010,CONTERM.w
	moveq	#DM_YM,d0
	bsr	dm_ym_start
	move.b	#1,dm_art
	ENDC
.anlauf:
	move.l	#DM_ANLAUF,d0
	bra.s	.warten
.still:	move.l	#DM_ANLAUF_STILL,d0
.warten:
	bsr	dm_leerlauf
	move.w	sr,-(sp)		; the counters from now
	or.w	#$0700,sr
	lea	dm_stat_anfang,a0
	move.w	#(dm_stat_ende-dm_stat_anfang)/2-1,d0
.null:	clr.w	(a0)+
	dbf	d0,.null
	clr.l	sd_zahl
	clr.l	sd_direkt
	clr.l	sd_kopiert
	clr.l	sd_stumm
	clr.l	sd_ueberholt
	move.w	(sp)+,sr
	move.l	#DM_MESSZEIT,d0
	bsr	dm_leerlauf
	move.l	d0,dm_leer
	move.w	sr,-(sp)		; the counters until now
	or.w	#$0700,sr
	lea	dm_stat_anfang,a0
	lea	dm_stat_kopie,a1
	move.w	#(dm_stat_ende-dm_stat_anfang)/2-1,d0
.kopie:	move.w	(a0)+,(a1)+
	dbf	d0,.kopie
	move.l	sd_zahl,dm_k_zahl
	move.l	sd_direkt,dm_k_direkt
	move.l	sd_kopiert,dm_k_kopiert
	move.l	sd_stumm,dm_k_stumm
	move.l	sd_ueberholt,dm_k_ueberholt
	sf	dm_art			; the VBL stops playing
	move.w	(sp)+,sr
	move.w	dm_welche,d0		; stop
	beq.s	.zeile
	cmp.w	#1,d0
	beq.s	.ym_aus
	THALION	16			; Thalion's Music_stop
	move.w	#$000F,Paula_schatten+$96
	sf	Music_flag
	bsr	ste_remove
	bra.s	.zeile
.ym_aus:
	IFNE	DM_YM
	bsr	dm_ym_stop
	move.b	dm_conterm,CONTERM.w
	ENDC
.zeile:	bsr	dm_ergebnis
.raus:	rts

; dm_ergebnis -- the line of the phase dm_welche.
dm_ergebnis:
	move.l	dm_cursor,a0
	move.w	dm_welche,d0
	bne.s	.musik
	move.l	dm_leer,d0		; silence: the base
	move.l	d0,dm_basis
	TX	dm_t_leer
	bsr	dm_dez
	TX	dm_t_zeile
	bra	.raus
.musik:	TX	dm_t_anteil		; share = 1 - idle / base, in 0.1 %
	move.l	dm_basis,d1
	move.l	d1,d0
	sub.l	dm_leer,d0
	bpl.s	.pos
	moveq	#0,d0
.pos:
.klein:	cmp.l	#$FFFF,d1
	bls.s	.teilen
	lsr.l	#1,d1
	lsr.l	#1,d0
	bra.s	.klein
.teilen:
	tst.w	d1
	beq.s	.nix
	mulu	#1000,d0
	divu	d1,d0
	and.l	#$FFFF,d0
.nix:	bsr	dm_promille
	TX	dm_t_prozent
	cmp.w	#1,dm_welche
	bne.s	.dma
	TX	dm_t_takte		; no time per tick: the YM player sets
	move.l	dm_k_spieler+8,d0	; Timer C's control register anew, the
	bsr	dm_dez			; clock it would be read with
	TX	dm_t_zeile
	bra	.raus
.dma:	TX	dm_t_spieler
	lea	dm_k_spieler,a2
	bsr	dm_zeit
	TX	dm_t_mischer
	lea	dm_k_mischer,a2
	bsr	dm_zeit
	TX	dm_t_zeile
	TX	dm_t_stuecke
	move.l	dm_k_zahl,d0
	bsr	dm_dez
	TX	dm_t_ueberholt
	move.l	dm_k_ueberholt,d0
	bsr	dm_dez
	TX	dm_t_direkt
	move.l	dm_k_direkt,d0
	bsr	dm_dez
	TX	dm_t_kopiert
	move.l	dm_k_kopiert,d0
	bsr	dm_dez
	TX	dm_t_stumm
	move.l	dm_k_stumm,d0
	bsr	dm_dez
	TX	dm_t_zeile
.raus:	move.l	a0,dm_cursor
	bra	dm_zeigen

; ---------------------------------------------------------------------------
; dm_vbl -- in front of TOS's VBL: the YM (dm_art 1) or the mixer (2).
dm_vbl:
	movem.l	d0-d7/a0-a6,-(sp)
	move.b	dm_art,d0
	beq.s	.raus
	subq.b	#1,d0
	bne.s	.dma
	IFNE	DM_YM
	bsr	dm_ym_vbl
	ENDC
	bra.s	.raus
.dma:	bsr	ste_vbl
.raus:	movem.l	(sp)+,d0-d7/a0-a6
	move.l	dm_alter_vbl,-(sp)
	rts

; dm_leerlauf -- counts a loop for d0 steps of _hz_200, from the next step.
; -> d0 = the count.
dm_leerlauf:
	move.l	HZ_200.w,d1
.w:	cmp.l	HZ_200.w,d1
	beq.s	.w
	lea	HZ_200.w,a0
	move.l	(a0),d6
	add.l	d0,d6
	moveq	#0,d0
.l:	addq.l	#1,d0
	cmp.l	(a0),d6
	bhi.s	.l
	rts

	IFNE	DM_YM
; ---------------------------------------------------------------------------
; The YM block (MUSIK_YM.BIN of the build), as MUSIK_YM.S plays it:
; +0 start (d0 = piece), +4 the tick each 1/50 s by _hz_200, Timer C set
; back after each +4, +8 stop with the MFP bits of Timer A and D only.
dm_ym_start:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	dm_ym_block,a0
	jsr	YM_START(a0)
	movem.l	(sp)+,d0-d7/a0-a6
	move.b	$FFFFFA1D.w,d0
	and.b	#$70,d0
	move.b	d0,dm_ym_timer_c
	move.l	HZ_200.w,dm_ym_hz
	rts

dm_ym_stop:
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	sr,-(sp)
	or.w	#$0700,sr
	lea	$FFFFFA00.w,a1
	move.b	$07(a1),d4		; IERA
	move.b	$09(a1),d5		; IERB
	move.b	$13(a1),d6		; IMRA
	move.b	$15(a1),d7		; IMRB
	lea	dm_ym_block,a0
	jsr	YM_STOP(a0)
	lea	$FFFFFA00.w,a1
	move.b	$07(a1),d2		; IERA, bit 5 Timer A
	and.b	#$20,d2
	and.b	#$DF,d4
	or.b	d2,d4
	move.b	d4,$07(a1)
	move.b	$13(a1),d2		; IMRA
	and.b	#$20,d2
	and.b	#$DF,d6
	or.b	d2,d6
	move.b	d6,$13(a1)
	move.b	$09(a1),d2		; IERB, bit 4 Timer D
	and.b	#$10,d2
	and.b	#$EF,d5
	or.b	d2,d5
	move.b	d5,$09(a1)
	move.b	$15(a1),d2		; IMRB
	and.b	#$10,d2
	and.b	#$EF,d7
	or.b	d2,d7
	move.b	d7,$15(a1)
	move.w	(sp)+,sr
	movem.l	(sp)+,d0-d7/a0-a6
	rts

dm_ym_vbl:
	move.l	HZ_200.w,d0
	sub.l	dm_ym_hz,d0
	lsr.l	#2,d0			; ticks due
	beq.s	.raus
	cmp.l	#2,d0
	bls.s	.nach
	move.l	HZ_200.w,dm_ym_hz	; too far behind: start again
	moveq	#1,d0
	bra.s	.takt
.nach:	move.l	d0,d1
	lsl.l	#2,d1
	add.l	d1,dm_ym_hz
.takt:	move.w	d0,-(sp)
	bsr	dm_uhr_0
	lea	dm_ym_block,a0
	jsr	YM_TAKT(a0)
	move.b	$FFFFFA1D.w,d0
	move.b	d0,d1
	and.b	#$70,d1
	cmp.b	dm_ym_timer_c,d1
	beq.s	.gut
	and.b	#$0F,d0
	or.b	dm_ym_timer_c,d0
	move.b	d0,$FFFFFA1D.w
.gut:	bsr	dm_uhr_1
	move.w	(sp)+,d0
	subq.w	#1,d0
	bne.s	.takt
.raus:	rts
	ENDC				; DM_YM
	ENDC				; not DMA_ZAEHL

	IFD	DMA_ZAEHL
; ***************************************************************************
; dm_zaehlen -- every song, both rates, DM_TAKTE pieces each without sound.
; ***************************************************************************
dm_zaehlen:
	move.l	dm_cursor,a0
	TX	dm_t_zaehl_kopf
	move.l	a0,dm_cursor
	bsr	dm_zeigen
	lea	dm_lieder,a3
	move.w	#DM_ANZAHL-1,d7
.lied:	move.l	a3,dm_lied_satz
	moveq	#1,d6			; rate 1, then 2
.rate:	move.b	d6,sd_wahl
	bsr	ste_rate
	move.l	dm_lied_satz,a3
	bsr	dm_lied_laden
	bsr	sz_loeschen
	lea	dm_stat_anfang,a0
	move.w	#(dm_stat_ende-dm_stat_anfang)/2-1,d0
.null:	clr.w	(a0)+
	dbf	d0,.null
	clr.l	sd_direkt
	clr.l	sd_kopiert
	clr.l	sd_stumm
	clr.l	dm_p_falsch
	clr.l	dm_p_zustand
	st	Music_flag
	moveq	#0,d0
	THALION	12
	move.w	#DM_TAKTE-1,d5
.takt:	movem.l	d5-d7,-(sp)
	bsr	sd_stueck
	bsr	dm_pruefen
	movem.l	(sp)+,d5-d7
	dbf	d5,.takt
	THALION	16
	move.w	#$000F,Paula_schatten+$96
	sf	Music_flag
	lea	dm_stat_anfang,a0
	lea	dm_stat_kopie,a1
	move.w	#(dm_stat_ende-dm_stat_anfang)/2-1,d0
.kopie:	move.w	(a0)+,(a1)+
	dbf	d0,.kopie
	bsr	dm_zaehl_zeile
	addq.b	#1,d6
	cmp.b	#2,d6
	bls	.rate
	move.l	dm_lied_satz,a3
	lea	14(a3),a3
	dbf	d7,.lied
	rts

; dm_zaehl_zeile -- one line per song and rate.
dm_zaehl_zeile:
	movem.l	d6-d7,-(sp)
	move.l	dm_cursor,a0
	move.l	dm_lied_satz,a3
	moveq	#0,d0
	move.w	(a3),d0
	bsr	dm_dez
	lea	dm_t_6258,a1
	cmp.b	#1,sd_wahl
	beq.s	.r
	lea	dm_t_12517,a1
.r:	bsr	dm_s
	TX	dm_t_spieler
	lea	dm_k_spieler,a2
	bsr	dm_zeit
	TX	dm_t_mischer
	lea	dm_k_mischer,a2
	bsr	dm_zeit
	TX	dm_t_direkt
	move.l	sd_direkt,d0
	bsr	dm_dez
	TX	dm_t_kopiert
	move.l	sd_kopiert,d0
	bsr	dm_dez
	TX	dm_t_stumm
	move.l	sd_stumm,d0
	bsr	dm_dez
	TX	dm_t_p_falsch
	move.l	dm_p_falsch,d0
	bsr	dm_dez
	TX	dm_t_p_zustand
	move.l	dm_p_zustand,d0
	bsr	dm_dez
	TX	dm_t_zeile
	cmp.b	#1,sd_wahl		; the counts once per song
	bne	.raus
	TX	dm_t_z_takte
	move.l	sz_takte,d0
	bsr	dm_dez
	TX	dm_t_z_lclen
	move.l	sz_takte_lclen,d0
	bsr	dm_dez
	TX	dm_t_z_welle
	move.l	sz_takte_welle,d0
	bsr	dm_dez
	TX	dm_t_z_klassen
	lea	sz_klassen,a2
	moveq	#4,d7
.kl:	move.l	(a2)+,d0
	bsr	dm_dez
	move.b	#' ',(a0)+
	dbf	d7,.kl
	TX	dm_t_zeile
	lea	sz_kanal,a2
	lea	sz_starts,a4
	moveq	#0,d7
.kanal:	TX	dm_t_z_kanal
	move.l	d7,d0
	bsr	dm_dez
	TX	dm_t_z_an
	move.l	sz_an(a2),d0
	bsr	dm_dez
	TX	dm_t_z_start
	move.l	(a4)+,d0
	bsr	dm_dez
	TX	dm_t_z_lclen2
	move.l	sz_lclen(a2),d0
	bsr	dm_dez
	TX	dm_t_z_kurz
	move.l	sz_kurz(a2),d0
	bsr	dm_dez
	TX	dm_t_z_welle2
	move.l	sz_welle(a2),d0
	bsr	dm_dez
	TX	dm_t_z_lang
	move.l	sz_lang(a2),d0
	bsr	dm_dez
	TX	dm_t_zeile
	lea	sz_groesse(a2),a2
	addq.w	#1,d7
	cmp.w	#4,d7
	blo	.kanal
.raus:	move.l	a0,dm_cursor
	bsr	dm_zeigen
	movem.l	(sp)+,d6-d7
	rts
	ENDC				; DMA_ZAEHL

	IFD	DMA_ZAEHL
; ---------------------------------------------------------------------------
; dm_pruefen -- after sd_stueck: the same piece again, the plain way (each
; sample with the check for the block's end, as the measuring build of
; 2026-11-27 mixed), from the channels as they were after the tick
; (dm_vorher, saved by dm_uhr_1).  Counts pieces whose bytes differ from
; the ring (dm_p_falsch) and channels whose position afterwards differs
; (dm_p_zustand).  Changes d0-d7, a0-a5.
dm_pruefen:
	lea	dm_ref,a5
	move.w	sd_stueck_b,d0
	subq.w	#1,d0
.n:	clr.b	(a5)+
	dbf	d0,.n
	lea	Paula_schatten+$A0,a3
	lea	dm_vorher,a4
	lea	sd_kanaele,a2
	moveq	#0,d7
.kanal:	tst.b	sk_an(a4)
	beq	.naechster
	move.w	6(a3),d0		; period, step as the mixer
	cmp.w	#SD_PER_MIN,d0
	bhs.s	.p
	move.w	#SD_PER_MIN,d0
.p:	moveq	#0,d3
	move.w	sd_k,d3
	divu	d0,d3
	move.l	d3,d4
	move.w	sd_k+2,d4
	divu	d0,d4			; d4.w fraction
	and.l	#$FFFF,d3		; d3 bytes
	moveq	#0,d0			; volume
	move.w	8(a3),d0
	and.w	#$7F,d0
	cmp.w	#64,d0
	bls.s	.v
	moveq	#64,d0
.v:	lsl.w	#8,d0
	lea	sd_lautst,a1
	add.l	d0,a1
	lea	dm_ref,a5		; 0 and 3 left, 1 and 2 right
	cmp.w	#1,d7
	beq.s	.rechts
	cmp.w	#2,d7
	bne.s	.links
.rechts:
	addq.l	#1,a5
.links:	move.l	sk_zeiger(a4),a0
	move.l	sk_laenge(a4),d2
	move.l	sk_pos(a4),d6
	move.w	sk_bruch(a4),d5
	move.w	sd_n,d1
	subq.w	#1,d1
	moveq	#0,d0
.s:	move.b	(a0,d6.l),d0
	move.b	(a1,d0.w),d0
	add.b	d0,(a5)
	addq.l	#2,a5
	add.w	d4,d5
	addx.l	d3,d6
.ende:	cmp.l	d2,d6
	blo.s	.drin
	sub.l	d2,d6
	move.w	d1,-(sp)
	bsr	sd_holen
	move.w	(sp)+,d1
	bra.s	.ende
.drin:	dbf	d1,.s
	cmp.l	sk_zeiger(a2),a0	; the state afterwards
	bne.s	.zustand
	cmp.l	sk_laenge(a2),d2
	bne.s	.zustand
	cmp.l	sk_pos(a2),d6
	bne.s	.zustand
	cmp.w	sk_bruch(a2),d5
	beq.s	.naechster
.zustand:
	addq.l	#1,dm_p_zustand
.naechster:
	lea	16(a3),a3
	lea	sk_groesse(a4),a4
	lea	sk_groesse(a2),a2
	addq.w	#1,d7
	cmp.w	#4,d7
	blo	.kanal
	move.l	#sd_ring,a0		; the bytes
	add.l	dm_schreib_vorher,a0
	lea	dm_ref,a1
	move.w	sd_stueck_b,d0
	subq.w	#1,d0
.c:	cmpm.b	(a0)+,(a1)+
	bne.s	.falsch
	dbf	d0,.c
	rts
.falsch:
	addq.l	#1,dm_p_falsch
	tst.b	dm_f_da			; the first one, for Hatari
	bne	.raus
	st	dm_f_da
	move.l	dm_lied_satz,a0
	move.w	(a0),dm_f_lied
	move.b	sd_wahl,dm_f_rate
	move.l	#sd_ring,a0
	add.l	dm_schreib_vorher,a0
	lea	dm_f_ring,a1
	move.w	#SD_N_HOECHST*2-1,d0
.f1:	move.b	(a0)+,(a1)+
	dbf	d0,.f1
	lea	dm_ref,a0
	move.w	#SD_N_HOECHST*2-1,d0
.f2:	move.b	(a0)+,(a1)+
	dbf	d0,.f2
	lea	dm_vorher,a0
	moveq	#4*sk_groesse-1,d0
.f3:	move.b	(a0)+,(a1)+
	dbf	d0,.f3
	lea	Paula_schatten+$A0,a0
	moveq	#63,d0
.f4:	move.b	(a0)+,(a1)+
	dbf	d0,.f4
	lea	sd_arbeit,a0
	moveq	#4*sw_groesse-1,d0
.f5:	move.b	(a0)+,(a1)+
	dbf	d0,.f5
	lea	sd_arbeit,a2		; what each channel read, and its block
	lea	dm_vorher,a3
	moveq	#3,d1
.f6:	move.l	sw_quelle(a2),a0
	move.w	#639,d0
.f7:	move.b	(a0)+,(a1)+
	dbf	d0,.f7
	move.l	sk_zeiger(a3),a0
	move.w	#639,d0
.f8:	move.b	(a0)+,(a1)+
	dbf	d0,.f8
	lea	sw_groesse(a2),a2
	lea	sk_groesse(a3),a3
	dbf	d1,.f6
.raus:	rts
	ENDC

; ---------------------------------------------------------------------------
; dm_lied_laden -- the song of record a3 (DMA_ZAEHL) or the first, copied
; fresh into dm_arbeit (Thalion's Music_init turns its offsets into
; pointers, in place), then Music_init as Set_music calls it.
dm_lied_laden:
	movem.l	d0-d7/a0-a6,-(sp)
	IFND	DMA_ZAEHL
	lea	dm_lieder,a3
	ENDC
	move.l	2(a3),d0		; length
	move.l	6(a3),a0		; data
	lea	dm_arbeit,a1
	addq.l	#3,d0
	lsr.l	#2,d0
	subq.l	#1,d0
.k:	move.l	(a0)+,(a1)+
	subq.l	#1,d0
	bpl.s	.k
	move.w	#$000F,Paula_schatten+$96
	lea	Paula_schatten,a6
	bsr	sd_dmacon
	lea	dm_arbeit,a0
	THALION	0			; Thalion's Music_init
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ---------------------------------------------------------------------------
; The clock: dm_jetzt -> d0 = _hz_200 * 192 + Timer C steps (26.04 us).
; dm_uhr_0/1/2 (SD_UHR in MUSIK_STE.S): start of a piece, after the tick,
; after the mixing.  Statistics per part: sum, maximum, count (dm_k_*).
; All registers stay.
dm_jetzt:
	move.l	d1,-(sp)
.l:	move.l	HZ_200.w,d1
	moveq	#0,d0
	move.b	MFP_TCDR.w,d0
	cmp.l	HZ_200.w,d1
	bne.s	.l
	neg.w	d0
	add.w	#192,d0			; steps in this 1/200 s
	lsl.l	#6,d1			; * 192
	add.l	d1,d0
	add.l	d1,d1
	add.l	d1,d0
	move.l	(sp)+,d1
	rts

dm_uhr_0:
	move.l	d0,-(sp)
	bsr	dm_jetzt
	move.l	d0,dm_t
	move.l	(sp)+,d0
	rts

dm_uhr_1:
	movem.l	d0/a2,-(sp)
	IFD	DMA_ZAEHL
	movem.l	a0-a1,-(sp)		; the channels after the tick, for
	lea	sd_kanaele,a0		; dm_pruefen
	lea	dm_vorher,a1
	move.w	#4*sk_groesse/2-1,d0
.k:	move.w	(a0)+,(a1)+
	dbf	d0,.k
	move.l	sd_schreib,dm_schreib_vorher
	movem.l	(sp)+,a0-a1
	ENDC
	lea	dm_spieler,a2
	bra.s	dm_uhr_teil

dm_uhr_2:
	movem.l	d0/a2,-(sp)
	lea	dm_mischer,a2
dm_uhr_teil:
	addq.l	#1,8(a2)		; count
	bsr	dm_jetzt
	move.l	d0,-(sp)
	sub.l	dm_t,d0
	add.l	d0,(a2)			; sum
	cmp.l	4(a2),d0
	bls.s	.max
	move.l	d0,4(a2)		; maximum
.max:	move.l	(sp)+,dm_t
	movem.l	(sp)+,d0/a2
	rts

; dm_zeit -- "mean X us, max Y us" of the record a2 (sum, max, count in
; steps of 26.04 us = 625/24 us).
dm_zeit:
	TX	dm_t_mittel
	move.l	8(a2),d1		; count
	beq.s	.null
	move.l	(a2),d0
.klein:	cmp.l	#$FFFF,d1		; the count fits a word, the sum
	bls.s	.teilen			; can be large: both smaller
	lsr.l	#1,d1
	lsr.l	#1,d0
	bra.s	.klein
.teilen:
	move.l	d0,d2			; mean * 16 steps, from sum * 16 / count
	lsl.l	#4,d2
	divu	d1,d2
	bvc.s	.ok
	moveq	#-1,d2
.ok:	moveq	#0,d0
	move.w	d2,d0
	mulu	#625,d0			; us = steps * 625 / 24
	divu	#24*16,d0
	and.l	#$FFFF,d0
	bra.s	.mittel
.null:	moveq	#0,d0
.mittel:
	bsr	dm_dez
	TX	dm_t_us_max
	move.l	4(a2),d0
	mulu	#625,d0
	divu	#24,d0
	and.l	#$FFFF,d0
	bsr	dm_dez
	TX	dm_t_us
	rts

; ---------------------------------------------------------------------------
; Text.  a0 is the cursor in dm_text.
; dm_s -- the string a1 to a0.
dm_s:	move.b	(a1)+,(a0)+
	bne.s	dm_s
	subq.l	#1,a0
	rts

; dm_dez -- d0.l unsigned, decimal.  Changes d0-d2, a1.
dm_dez:	lea	dm_ziffern+12,a1
	clr.b	-(a1)
.l:	move.l	d0,d1			; d0 / 10, 32 bit
	clr.w	d1
	swap	d1
	divu	#10,d1
	move.w	d1,d2
	move.w	d0,d1
	divu	#10,d1
	swap	d2
	move.w	d1,d2
	swap	d1
	add.b	#'0',d1
	move.b	d1,-(a1)
	move.l	d2,d0
	bne.s	.l
	bra.s	dm_s

; dm_promille -- d0 in 0.1 % as "12.3".  Changes d0-d2, a1.
dm_promille:
	divu	#10,d0
	move.l	d0,-(sp)
	and.l	#$FFFF,d0
	bsr.s	dm_dez
	move.b	#'.',(a0)+
	move.l	(sp)+,d0
	swap	d0
	add.b	#'0',d0
	move.b	d0,(a0)+
	rts

; dm_hex -- d0.l with d1 digits, "$" in front.  Changes d0-d2.
dm_hex:	move.b	#'$',(a0)+
	move.w	d1,d2
	lsl.w	#2,d2
	ror.l	d2,d0
	subq.w	#1,d1
.l:	rol.l	#4,d0
	move.b	d0,d2
	and.w	#15,d2
	move.b	dm_hexziffern(pc,d2.w),(a0)+
	dbf	d1,.l
	rts
dm_hexziffern:
	dc.b	"0123456789ABCDEF"

; dm_zeigen -- shows the text from dm_gedruckt up to dm_cursor.
dm_zeigen:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	dm_cursor,a0
	clr.b	(a0)
	move.l	dm_gedruckt,-(sp)	; Cconws
	move.w	#9,-(sp)
	Gemdos
	addq.l	#6,sp
	move.l	dm_cursor,dm_gedruckt
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; dm_datei -- appends the whole text to the result file.
dm_datei:
	move.w	#1,-(sp)		; Fopen, write
	pea	dm_dateiname
	move.w	#61,-(sp)
	Gemdos
	addq.l	#8,sp
	tst.l	d0
	bpl.s	.offen
	clr.w	-(sp)			; Fcreate
	pea	dm_dateiname
	move.w	#60,-(sp)
	Gemdos
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.fehler
	bra.s	.schreiben
.offen:	move.w	d0,dm_handle
	move.w	#2,-(sp)		; Fseek to the end
	move.w	d0,-(sp)
	clr.l	-(sp)
	move.w	#66,-(sp)
	Gemdos
	lea	10(sp),sp
	move.w	dm_handle,d0
.schreiben:
	move.w	d0,dm_handle
	move.l	dm_cursor,d1
	sub.l	#dm_text,d1
	pea	dm_text			; Fwrite
	move.l	d1,-(sp)
	move.w	d0,-(sp)
	move.w	#64,-(sp)
	Gemdos
	lea	12(sp),sp
	move.l	d0,-(sp)
	move.w	dm_handle,-(sp)		; Fclose
	move.w	#62,-(sp)
	Gemdos
	addq.l	#4,sp
	move.l	(sp)+,d0
	bmi.s	.fehler
	move.l	dm_cursor,a0
	TX	dm_t_geschrieben_datei
	bra.s	.zeigen
.fehler:
	move.l	dm_cursor,a0
	TX	dm_t_dateifehler
.zeigen:
	move.l	a0,dm_cursor
	move.l	a0,-(sp)		; not into the file, only shown
	bsr	dm_zeigen
	move.l	(sp)+,a0
	rts

; ---------------------------------------------------------------------------
; What Thalion's player writes and reads besides its own data (as
; MUSIK_SUP.S in the engine): the Paula and CIA shadows, an Exec dummy.
Custom		equ	Paula_schatten

	SECTION	Fast_DATA,data
	even
Musik_exec_zeiger:
	dc.l	Musik_exec_basis
	SECTION	Program,code
	even
	REPT	83			; -498 = 83 entries of 6 bytes
	moveq	#0,d0
	rts
	nop
	ENDR
Musik_exec_basis:
	rts

	INCLUDE	"sa_spieler.i"		; Thalion's player (daten.py)
	INCLUDE	"src/HULL/MUSIK_STE.S"	; our measuring mixer

; ---------------------------------------------------------------------------
	SECTION	Fast_DATA,data
	even
dm_modi:
	dc.b	0			; 8 MHz
	dc.b	MSTE_16			; 16 MHz, no cache
	dc.b	MSTE_16+MSTE_CACHE	; 16 MHz, cache
	dc.b	-1
dm_modus_fest:
	dc.b	0,-1
dm_dateiname:
	IFD	DMA_ZAEHL
	dc.b	"DMAZAEHL.TXT",0
	ELSE
	dc.b	"DMAMESS.TXT",0
	ENDC
	even
dm_phasen_namen:
	dc.l	dm_t_p_still,dm_t_p_ym,dm_t_p_6258,dm_t_p_12517
dm_t_titel:
	INCLUDE	"name.i"		; baue.sh: "DMAMESS <commit> <date>"
	dc.b	13,10,0
dm_t_kein_ste:
	dc.b	"No STE DMA sound (cookie _SND bit 1): nothing to measure.",13,10,0
dm_t_taste:
	dc.b	"Press a key.",13,10,0
dm_t_mch:
	dc.b	"Machine: _MCH ",0
dm_t_cpu:
	dc.b	", _CPU ",0
dm_t_snd:
	dc.b	", _SND ",0
dm_t_tos:
	dc.b	", TOS ",0
dm_t_ram:
	dc.b	", ST-RAM ",0
dm_t_kb:
	dc.b	" KB, ",0
dm_t_hz:
	dc.b	" VBL per second",13,10,0
dm_t_mste_vorher:
	dc.b	"Mega STE: $FF8E21 at start ",0
dm_t_zeile:
	dc.b	13,10,0
dm_t_modus:
	dc.b	"Mode ",0
dm_t_8:	dc.b	"8 MHz",0
dm_t_16:
	dc.b	"16 MHz",0
dm_t_ohne_cache:
	dc.b	", no cache",0
dm_t_mit_cache:
	dc.b	", cache",0
dm_t_geschrieben:
	dc.b	" ($FF8E21 written ",0
dm_t_gelesen:
	dc.b	", reads ",0
dm_t_klammer_zu:
	dc.b	")",13,10,0
dm_t_wie_er_laeuft:
	dc.b	"Mode: as the machine runs",13,10,0
dm_t_p_still:
	dc.b	"  silence:    ",0
dm_t_p_ym:
	dc.b	"  YM:         ",0
dm_t_p_6258:
	dc.b	"  DMA 6258:   ",0
dm_t_p_12517:
	dc.b	"  DMA 12517:  ",0
dm_t_leer:
	dc.b	"idle loop ",0
dm_t_anteil:
	dc.b	"music ",0
dm_t_prozent:
	dc.b	" % of the processor",0
dm_t_takte:
	dc.b	", ticks ",0
dm_t_spieler:
	dc.b	", player ",0
dm_t_mischer:
	dc.b	", mixer ",0
dm_t_mittel:
	dc.b	"mean ",0
dm_t_us_max:
	dc.b	" us max ",0
dm_t_us:
	dc.b	" us",0
dm_t_stuecke:
	dc.b	"                pieces ",0
dm_t_ueberholt:
	dc.b	", underruns ",0
dm_t_direkt:
	dc.b	", channel pieces in place ",0
dm_t_kopiert:
	dc.b	", copied ",0
dm_t_stumm:
	dc.b	", silent ",0
dm_t_geschrieben_datei:
	dc.b	"Written to the result file.",13,10,0
dm_t_dateifehler:
	dc.b	"Could not write the result file.",13,10,0
	IFD	DMA_ZAEHL
dm_t_zaehl_kopf:
	dc.b	"Per song: player and mixer per tick at 6258 and 12517 Hz "
	dc.b	"(no sound), then the counts of what the player changes "
	dc.b	"per tick (MUSIK_STE.S, sz_zaehlen).",13,10,0
dm_t_6258:
	dc.b	" 6258 ",0
dm_t_12517:
	dc.b	" 12517",0
dm_f_name:
	dc.b	"DMAFEHL.BIN",0
	even
dm_t_p_falsch:
	dc.b	", check: pieces wrong ",0
dm_t_p_zustand:
	dc.b	", positions wrong ",0
dm_t_z_takte:
	dc.b	"   ticks ",0
dm_t_z_lclen:
	dc.b	", with LC/LEN changed ",0
dm_t_z_welle:
	dc.b	", with a short wave changed ",0
dm_t_z_klassen:
	dc.b	", short blocks <=32/64/128/256/1024 bytes: ",0
dm_t_z_kanal:
	dc.b	"   ch ",0
dm_t_z_an:
	dc.b	": on ",0
dm_t_z_start:
	dc.b	", starts ",0
dm_t_z_lclen2:
	dc.b	", LC/LEN changed ",0
dm_t_z_kurz:
	dc.b	", short ",0
dm_t_z_welle2:
	dc.b	", wave changed ",0
dm_t_z_lang:
	dc.b	", long ",0
	ENDC
	even
Music_flag:
	dc.b	0			; as Thalion's MAIN.S
dm_megaste:
	dc.b	0
dm_mste_vorher:
	dc.b	0
dm_art:	dc.b	0			; VBL: 0 nothing, 1 YM, 2 DMA
dm_conterm:
	dc.b	0
dm_ym_timer_c:
	dc.b	0
	even

	SECTION	Fast_BSS,bss
	even
Paula_schatten:
	ds.b	$200
Cia_b_attrappe:
	ds.b	$F00
Cia_a_filter:
	ds.b	2
	even
dm_alter_ssp:
	ds.l	1
dm_alter_vbl:
	ds.l	1
dm_mch:	ds.l	1
dm_cpu:	ds.l	1
dm_snd:	ds.l	1
dm_cursor:
	ds.l	1
dm_gedruckt:
	ds.l	1
dm_handle:
	ds.w	1
dm_welche:
	ds.w	1
dm_leer:
	ds.l	1
dm_basis:
	ds.l	1
dm_ym_hz:
	ds.l	1
dm_t:	ds.l	1
dm_lied_satz:
	ds.l	1
dm_stat_anfang:
dm_spieler:
	ds.l	3			; sum, max, count
dm_mischer:
	ds.l	3
dm_stat_ende:
dm_stat_kopie:
dm_k_spieler:
	ds.l	2
dm_k_spieler_n:
	ds.l	1
dm_k_mischer:
	ds.l	3
dm_k_zahl:
	ds.l	1
dm_k_direkt:
	ds.l	1
dm_k_kopiert:
	ds.l	1
dm_k_stumm:
	ds.l	1
dm_k_ueberholt:
	ds.l	1
dm_ziffern:
	ds.b	12
	even
	IFD	DMA_ZAEHL
dm_p_falsch:
	ds.l	1
dm_p_zustand:
	ds.l	1
dm_schreib_vorher:
	ds.l	1
dm_vorher:
	ds.b	4*sk_groesse
dm_ref:	ds.b	SD_N_HOECHST*2
	even
dm_fehler:				; the first wrong piece (dm_pruefen)
dm_f_lied:
	ds.w	1
dm_f_rate:
	ds.b	1
dm_f_da:
	ds.b	1
dm_f_ring:
	ds.b	SD_N_HOECHST*2		; then ref, channels before, shadow
	ds.b	SD_N_HOECHST*2+4*sk_groesse+64+4*sw_groesse
	ds.b	4*2*640
	even
dm_fehler_ende:
	ENDC
dm_text:
	ds.b	65536			; DMAZAEHL writes about 40 KB
dm_arbeit:
	ds.b	DM_GROESSTE+4
	even
dm_stapel:
	ds.b	4096
dm_stapel_ende:
