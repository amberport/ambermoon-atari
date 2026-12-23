; ***************************************************************************
; MUSIK_STE.S -- MEASURING BUILDS ONLY: Thalion's music on the STE's DMA
; sound, mixed by the processor.  Not for delivery; the question is what it
; costs on an STE or Mega STE (docs/05c, main's DMA concept in docs/05).
;
; Used twice:
; - the engine measuring build, switch STE_DMA (VASM_EXTRA "-DSTE_DMA=1" for
;   6258 Hz, 2 for 12517 Hz): included at the end of MUSIK_YM.S; ym_install,
;   ym_vbl and ym_remove branch here, ym_bereit stays clear, so
;   Music_routine leads to Thalion's player (Sa_spieler from AM2_CPU) as on
;   the Falcon, and Set_music fills the Paula shadow (MUSIK_SUP.S);
; - the standalone measuring program tools/dmamess/DMAMESS.S (switch
;   DMAMESS), which sets sd_wahl before each ste_install and times each
;   piece through the macro SD_UHR.
; Switch STE_ZAEHL: after each tick, count what Thalion's player changed
; (sz_zaehlen, below).
;
; The mixer follows the old measuring build of 2026-11-27 (the Paula shadow,
; DMACON, LC/LEN reload at a block's end, period and volume per piece, one
; piece = one tick = 1/50 s of sound), made faster:
; (a) per piece and channel the bytes it reads are found first: inside the
;     current block the loop reads the sample in place; across a block's end
;     they are copied out linearly (the rest of the block, then the reload
;     block from the shadow as often as needed), so the inner loop never
;     checks a block's end;
; (b) the position is one register, fraction in the high word, byte offset
;     in the low word: add.l step, then addx.w of a zero register carries
;     the fraction into the offset; volume through a table (sd_lautst,
;     65 volumes x 256 sample bytes) whose base per channel holds the volume;
; (c) stereo as the Amiga: channels 0 and 3 left, 1 and 2 right; each value
;     is scaled to -64..63, so the two of a side add up in a signed byte
;     without clipping, one write per output byte;
; (d) a channel at volume 0 is not mixed (its position still advances); a
;     side without a channel is written with zeros.
; The inner loops are unrolled SD_GRUPPE times.
;
; STE sound: $FF8901 control (bit 0 play, bit 1 repeat), frame start
; $FF8903/05/07, frame end $FF890F/11/13, frame counter $FF8909/0B/0D,
; mode $FF8921 (bits 0-1 rate, bit 7 mono; stereo: byte pairs left, right).
; The ring is in the program's BSS: on the STE all of memory is ST-RAM.
; Without bit 1 in the cookie _SND (a plain ST) it stays silent.  The
; microwire (LMC1992) is left as TOS set it.
; ***************************************************************************

	IFND	DMAMESS
	IFND	ZIEL_ST
	fail	"STE_DMA is for the ST build"
	ENDC
	ENDC

SD_STUECKE	equ	8		; ring size in pieces
SD_VORAUS	equ	3		; pieces ahead of playback
SD_N_HOECHST	equ	250		; samples per piece, at 12517 Hz
SD_RING_HOECHST	equ	SD_STUECKE*SD_N_HOECHST*2
SD_GRUPPE	equ	25		; samples per unrolled group (125, 250)
SD_PER_MIN	equ	113		; smallest Paula period (DMA)
SD_PUFFER	equ	768		; linear copy per channel: at most
					; 250 * 283.4/113 + 3 = 631 bytes

SD_CTRL		equ	$FFFF8901
SD_START	equ	$FFFF8903	; hi, mid at +2, lo at +4
SD_ZAEHLER	equ	$FFFF8909
SD_ENDE		equ	$FFFF890F
SD_MODE		equ	$FFFF8921

; State per channel, as mk_* in MISCHER.S
sk_an		equ	0		; byte: DMA on
sk_zeiger	equ	2		; block start (the Paula: internal LC)
sk_laenge	equ	6		; block length in bytes
sk_pos		equ	10		; position in block, bytes
sk_bruch	equ	14		; position, fraction (word)
sk_periode	equ	16		; the period the two below are for
sk_schritt	equ	18		; step: fraction.w, bytes.w
sk_nschritt	equ	22		; n * step, 16.16
sk_groesse	equ	26

; Work per channel and piece (sd_vorbereiten)
sw_quelle	equ	0		; first byte the piece reads
sw_schritt	equ	4		; step: fraction.w, bytes.w
sw_tab		equ	8		; volume table of this channel
sw_vor		equ	12		; fraction + n * step, 16.16
sw_puffer	equ	16		; the channel's linear copy
sw_bruch	equ	20		; fraction at the start (word)
sw_aktiv	equ	22		; byte: mix it
sw_groesse	equ	24

; SD_UHR n -- in DMAMESS a clock reading at point n of sd_stueck.
SD_UHR		MACRO
	IFD	DMAMESS
	bsr	dm_uhr_\1
	ENDC
	ENDM

; ---------------------------------------------------------------------------
; ste_install -- supervisor.  sd_wahl: 1 = 6258 Hz, 2 = 12517 Hz.  All
; registers stay.
ste_install:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	sd_snd
	btst	#1,d0			; 8-bit DMA sound?
	beq	.raus
	bsr	ste_rate
	lea	sd_ring,a0
	move.w	#SD_RING_HOECHST/4-1,d0
.r:	clr.l	(a0)+
	dbf	d0,.r
	clr.l	sd_schreib
	clr.b	SD_CTRL.w
	move.l	#sd_ring,d0
	move.l	d0,d1
	add.l	sd_ring_b,d1
	move.b	d0,SD_START+4.w
	move.b	d1,SD_ENDE+4.w
	lsr.l	#8,d0
	lsr.l	#8,d1
	move.b	d0,SD_START+2.w
	move.b	d1,SD_ENDE+2.w
	lsr.l	#8,d0
	lsr.l	#8,d1
	move.b	d0,SD_START.w
	move.b	d1,SD_ENDE.w
	move.b	sd_modus,SD_MODE.w
	move.b	#3,SD_CTRL.w		; play, repeat
	st	sd_bereit
.raus:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ste_rate -- everything but the DMA: the volume table (once), the values of
; the rate sd_wahl, the channels stopped, the linear copies.  DMAZAEHL calls
; it alone, to mix without sound.  All registers stay.
ste_rate:
	movem.l	d0-d2/a0-a1,-(sp)
	tst.b	sd_tabelle
	bne.s	.tab_da
	lea	sd_lautst,a0		; table[v][b] = b * v / 128
	moveq	#0,d1
.vol:	moveq	#0,d2
.byte:	move.b	d2,d0
	ext.w	d0
	muls	d1,d0
	asr.w	#7,d0
	move.b	d0,(a0)+
	addq.w	#1,d2
	cmp.w	#256,d2
	blo.s	.byte
	addq.w	#1,d1
	cmp.w	#65,d1
	blo.s	.vol
	st	sd_tabelle
.tab_da:
	cmp.b	#2,sd_wahl
	beq.s	.r2
	move.w	#125,sd_n		; 6258 Hz stereo
	move.l	#(566<<16)+50969,sd_k	; 3 546 895 * 65536 / 6258, 16.16
	move.b	#$00,sd_modus
	bra.s	.rate
.r2:	move.w	#250,sd_n		; 12517 Hz stereo
	move.l	#(283<<16)+24001,sd_k
	move.b	#$01,sd_modus
.rate:	move.w	sd_n,d0
	add.w	d0,d0
	move.w	d0,sd_stueck_b		; bytes per piece
	ext.l	d0
	move.l	d0,d1
	mulu	#SD_VORAUS,d1
	move.l	d1,sd_voraus_b
	add.l	d0,d1
	add.l	d0,d1
	move.l	d1,sd_grenze_b
	mulu	#SD_STUECKE,d0
	move.l	d0,sd_ring_b
	move.w	sd_n,d0
	divu	#SD_GRUPPE,d0
	subq.w	#1,d0
	move.w	d0,sd_gruppen		; dbf count
	lea	sd_kanaele,a0
	moveq	#4*sk_groesse/2-1,d0
.k:	clr.w	(a0)+
	dbf	d0,.k
	lea	sd_arbeit,a0		; the linear copies
	lea	sd_puffer,a1
	moveq	#3,d0
.p:	move.l	a1,sw_puffer(a0)
	lea	sw_groesse(a0),a0
	lea	SD_PUFFER(a1),a1
	dbf	d0,.p
	clr.l	sd_schreib
	movem.l	(sp)+,d0-d2/a0-a1
	rts

; sd_snd -- d0 = cookie _SND, 0 without cookie jar or cookie.
sd_snd:
	move.l	a0,-(sp)
	moveq	#0,d0
	move.l	$5A0.w,a0		; _p_cookies
	cmp.w	#0,a0
	beq.s	.raus
.such:	tst.l	(a0)
	beq.s	.raus
	cmp.l	#'_SND',(a0)
	beq.s	.da
	addq.l	#8,a0
	bra.s	.such
.da:	move.l	4(a0),d0
.raus:	move.l	(sp)+,a0
	rts

; ---------------------------------------------------------------------------
; ste_remove -- sound off.  All registers stay.
ste_remove:
	tst.b	sd_bereit
	beq.s	.raus
	clr.b	SD_CTRL.w
	sf	sd_bereit
.raus:	rts

; ---------------------------------------------------------------------------
; ste_vbl -- every VBL.  Fills the ring up to SD_VORAUS pieces ahead of
; playback; if playback has overtaken, starts again one piece behind it (as
; Mischer_vbl).  All registers stay.
ste_vbl:
	tst.b	sd_bereit
	beq.s	.raus
	movem.l	d0-d7/a0-a6,-(sp)
.wieder:
	bsr	sd_spielstand		; d0 = playback offset
	move.l	sd_schreib,d1
	sub.l	d0,d1			; lead
	bpl.s	.pos
	add.l	sd_ring_b,d1
.pos:	cmp.l	sd_grenze_b,d1
	bls.s	.im_takt
	divu	sd_stueck_b,d0		; overtaken
	addq.w	#1,d0
	mulu	sd_stueck_b,d0
	cmp.l	sd_ring_b,d0
	blo.s	.neu
	moveq	#0,d0
.neu:	move.l	d0,sd_schreib
	addq.l	#1,sd_ueberholt
	bra.s	.wieder
.im_takt:
	cmp.l	sd_voraus_b,d1
	bhs.s	.fertig
	bsr	sd_stueck
	bra.s	.wieder
.fertig:
	movem.l	(sp)+,d0-d7/a0-a6
.raus:	rts

; sd_spielstand -- d0 = playback position in the ring (bytes).
sd_spielstand:
	move.l	d1,-(sp)
.lesen:	bsr.s	.zaehler
	move.l	d0,d1
	bsr.s	.zaehler
	cmp.l	d0,d1
	bne.s	.lesen
	sub.l	#sd_ring,d0
	bmi.s	.null
	cmp.l	sd_ring_b,d0
	blo.s	.gut
.null:	moveq	#0,d0
.gut:	move.l	(sp)+,d1
	rts
.zaehler:
	moveq	#0,d0
	move.b	SD_ZAEHLER.w,d0
	lsl.l	#8,d0
	move.b	SD_ZAEHLER+2.w,d0
	lsl.l	#8,d0
	move.b	SD_ZAEHLER+4.w,d0
	rts

; ---------------------------------------------------------------------------
; sd_stueck -- one piece: DMACON, the tick (while Music_flag), DMACON, then
; the four channels into the ring.
sd_stueck:
	SD_UHR	0
	addq.l	#1,sd_zahl
	lea	Paula_schatten,a6
	bsr	sd_dmacon		; what Set_music wrote in between
	tst.b	Music_flag		; Thalion's MAIN.S
	beq.s	.ohne
	jsr	Sa_spieler+24		; saves d0-a6 itself
	bsr	sd_dmacon
	IFD	STE_ZAEHL
	bsr	sz_zaehlen
	ENDC
.ohne:	SD_UHR	1
	lea	$A0(a6),a3		; prepare the four channels
	lea	sd_kanaele,a4
	lea	sd_arbeit,a1
	moveq	#3,d7
.vorb:	bsr	sd_vorbereiten
	lea	16(a3),a3
	lea	sk_groesse(a4),a4
	lea	sw_groesse(a1),a1
	dbf	d7,.vorb
	move.l	#sd_ring,a5		; left: channels 0 and 3
	add.l	sd_schreib,a5
	lea	sd_arbeit,a3
	lea	sd_arbeit+3*sw_groesse,a4
	bsr	sd_seite
	move.l	#sd_ring+1,a5		; right: channels 1 and 2
	add.l	sd_schreib,a5
	lea	sd_arbeit+1*sw_groesse,a3
	lea	sd_arbeit+2*sw_groesse,a4
	bsr	sd_seite
	lea	$A0(a6),a3		; the positions after the piece
	lea	sd_kanaele,a4
	lea	sd_arbeit,a1
	moveq	#3,d7
.weiter:
	bsr	sd_weiter
	lea	16(a3),a3
	lea	sk_groesse(a4),a4
	lea	sw_groesse(a1),a1
	dbf	d7,.weiter
	move.l	sd_schreib,d0
	add.w	sd_stueck_b,d0
	cmp.l	sd_ring_b,d0
	blo.s	.ring
	moveq	#0,d0
.ring:	move.l	d0,sd_schreib
	SD_UHR	2
	rts

; sd_dmacon -- DMACON from the shadow (a6), then cleared (as mk_dmacon).
sd_dmacon:
	move.w	$96(a6),d6
	beq.s	.raus
	clr.w	$96(a6)
	lea	$A0(a6),a3
	lea	sd_kanaele,a4
	moveq	#0,d5			; channel bit
.kanal:	btst	d5,d6
	beq.s	.naechster
	tst.w	d6
	bmi.s	.start
	sf	sk_an(a4)		; off
	bra.s	.naechster
.start:	bsr	sd_holen		; on: restart from LC/LEN
	move.l	a0,sk_zeiger(a4)
	move.l	d2,sk_laenge(a4)
	clr.l	sk_pos(a4)
	clr.w	sk_bruch(a4)
	st	sk_an(a4)
	IFD	STE_ZAEHL
	move.w	d5,d0
	lsl.w	#2,d0
	lea	sz_starts,a0
	addq.l	#1,(a0,d0.w)
	ENDC
.naechster:
	lea	16(a3),a3
	lea	sk_groesse(a4),a4
	addq.w	#1,d5
	cmp.w	#4,d5
	blo.s	.kanal
.raus:	rts

; sd_holen -- a0 = AUDxLC, d2 = AUDxLEN in bytes (0 = 65536 words), from
; the shadow channel a3.  A block not wholly below phystop: the silence.
; Changes d1.
sd_holen:
	move.l	(a3),d1
	and.w	#$FFFE,d1
	move.l	d1,a0
	moveq	#0,d2
	move.w	4(a3),d2
	bne.s	.len
	move.l	#$10000,d2
.len:	add.l	d2,d2
	add.l	d2,d1			; end
	bcs.s	.stille
	cmp.l	($42E).w,d1		; phystop
	bls.s	.gut
.stille:
	lea	sd_stille,a0
	moveq	#2,d2
.gut:	rts

; ---------------------------------------------------------------------------
; sd_vorbereiten -- the work record a1 of channel a4 (shadow a3) for this
; piece: step, the advance over the piece, volume table, and where the
; piece reads (in place, or a linear copy across the block's end).
; Changes d0-d6, a0, a2.
sd_vorbereiten:
	sf	sw_aktiv(a1)
	clr.l	sw_vor(a1)
	tst.b	sk_an(a4)
	beq	.raus			; DMA off: the Paula stands
	move.w	6(a3),d0		; AUDxPER
	cmp.w	#SD_PER_MIN,d0
	bhs.s	.per
	move.w	#SD_PER_MIN,d0
.per:	cmp.w	sk_periode(a4),d0	; step and n * step only for a new
	beq.s	.schritt_da		; period
	move.w	d0,sk_periode(a4)
	moveq	#0,d3			; step = K / period, 16.16
	move.w	sd_k,d3
	divu	d0,d3			; d3.w = bytes, high word the remainder
	move.l	d3,d4
	move.w	sd_k+2,d4
	divu	d0,d4			; d4.w = fraction
	move.w	d4,d0
	swap	d0
	move.w	d3,d0
	move.l	d0,sk_schritt(a4)	; fraction.w, bytes.w
	moveq	#0,d1			; n * step
	move.w	d4,d1
	mulu	sd_n,d1
	moveq	#0,d0
	move.w	d3,d0
	mulu	sd_n,d0
	swap	d0
	add.l	d0,d1
	move.l	d1,sk_nschritt(a4)
.schritt_da:
	move.l	sk_schritt(a4),sw_schritt(a1)
	moveq	#0,d1			; fraction + n * step
	move.w	sk_bruch(a4),d1
	move.w	d1,sw_bruch(a1)
	add.l	sk_nschritt(a4),d1
	move.l	d1,sw_vor(a1)
	moveq	#0,d0			; AUDxVOL, above 64 = 64
	move.w	8(a3),d0
	and.w	#$7F,d0
	beq	.stumm
	cmp.w	#64,d0
	bls.s	.vol
	moveq	#64,d0
.vol:	lsl.w	#8,d0
	add.l	#sd_lautst,d0
	move.l	d0,sw_tab(a1)
	move.l	d1,d4			; bytes the piece reads: whole + 1
	swap	d4
	ext.l	d4
	addq.l	#1,d4
	move.l	sk_pos(a4),d6
	move.l	sk_laenge(a4),d5
	move.l	d6,d0
	add.l	d4,d0
	cmp.l	d5,d0
	bhi.s	.kopie
	move.l	sk_zeiger(a4),a0	; inside the block: in place
	add.l	d6,a0
	move.l	a0,sw_quelle(a1)
	addq.l	#1,sd_direkt
	st	sw_aktiv(a1)
	rts
.kopie:	addq.l	#1,sd_kopiert		; across the end: a linear copy
	move.l	sw_puffer(a1),a2
	moveq	#1,d0
	and.l	d6,d0			; odd start: copy from the word before
	lea	(a2,d0.w),a0
	move.l	a0,sw_quelle(a1)
	add.l	d0,d4			; bytes from the even start
	sub.l	d0,d6
	move.l	sk_zeiger(a4),a0
	add.l	d6,a0
	addq.l	#1,d4			; bytes to copy, even
	and.w	#$FFFE,d4
	move.l	d5,d2
	sub.l	d6,d2			; the rest of the block (even)
	cmp.l	d4,d2
	bhs.s	.letztes		; (not after the check above)
	sub.l	d2,d4
	bsr.s	sd_kopieren
	bsr	sd_holen		; then the reload block, once
	cmp.l	d4,d2
	bhs.s	.letztes
	sub.l	d2,d4
	cmp.w	#2,d2
	beq.s	.wort
	bsr.s	sd_kopieren		; once whole, the rest from the copy
	move.l	a2,a0			; itself, d2 bytes behind: each long
	sub.l	d2,a0			; it reads is written already (d2 >= 4)
.letztes:
	move.l	d4,d2
	bsr.s	sd_kopieren
.fertig:
	st	sw_aktiv(a1)
	rts
.wort:	move.w	(a0),d0			; a block of one word: repeated,
	lsr.w	#1,d4			; d4 / 2 + 1 times (it is not
.w:	move.w	d0,(a2)+		; copied yet)
	dbf	d4,.w
	bra.s	.fertig
.stumm:	addq.l	#1,sd_stumm
.raus:	rts

; sd_kopieren -- d2 bytes (even, 2 .. SD_PUFFER) from a0 to a2, both even;
; a0, a2 behind.  Changes d0.
sd_kopieren:
	move.w	d2,d0
	lsr.w	#4,d0
	beq.s	.rest
	subq.w	#1,d0
.l16:	move.l	(a0)+,(a2)+
	move.l	(a0)+,(a2)+
	move.l	(a0)+,(a2)+
	move.l	(a0)+,(a2)+
	dbf	d0,.l16
.rest:	move.w	d2,d0
	and.w	#14,d0
	lsr.w	#1,d0
	bra.s	.w_in
.w:	move.w	(a0)+,(a2)+
.w_in:	dbf	d0,.w
	rts

; sd_weiter -- channel a4 (shadow a3) after the piece: fraction and bytes
; from sw_vor (a1); across the block's end like the Paula, LC/LEN again from
; the shadow, as the copy in sd_vorbereiten read it.  Changes d0-d2, a0.
sd_weiter:
	tst.b	sk_an(a4)
	beq.s	.raus
	move.l	sw_vor(a1),d0
	move.w	d0,sk_bruch(a4)
	clr.w	d0
	swap	d0
	add.l	sk_pos(a4),d0
	move.l	sk_laenge(a4),d2
	cmp.l	d2,d0
	blo.s	.drin
	sub.l	d2,d0
	bsr	sd_holen
	move.l	a0,sk_zeiger(a4)
	move.l	d2,sk_laenge(a4)
	cmp.l	d2,d0
	blo.s	.drin
	divu	d2,d0			; d0 < 1300, so d2 < 65536 too
	clr.w	d0
	swap	d0
.drin:	move.l	d0,sk_pos(a4)
.raus:	rts

; ---------------------------------------------------------------------------
; sd_seite -- one side of the piece: work records a3 and a4 (two channels)
; into every second byte from a5.  Changes d0-d7, a0-a5.
sd_seite:
	tst.b	sw_aktiv(a3)
	bne.s	.a
	tst.b	sw_aktiv(a4)
	bne	.nur_b
	moveq	#0,d2			; no channel: zeros
	move.w	sd_gruppen,d1
.null:
	REPT	SD_GRUPPE
	move.b	d2,REPTN*2(a5)
	ENDR
	lea	SD_GRUPPE*2(a5),a5
	dbf	d1,.null
	rts
.a:	tst.b	sw_aktiv(a4)
	beq	.nur_a
	move.l	sw_quelle(a3),a0	; two channels
	move.l	sw_tab(a3),a1
	move.l	sw_schritt(a3),d3
	moveq	#0,d6
	move.w	sw_bruch(a3),d6
	swap	d6
	move.l	sw_quelle(a4),a2
	move.l	sw_schritt(a4),d4
	moveq	#0,d5
	move.w	sw_bruch(a4),d5
	swap	d5
	move.l	sw_tab(a4),a3
	moveq	#0,d0
	moveq	#0,d2
	move.w	sd_gruppen,d1
.paar:
	REPT	SD_GRUPPE
	move.b	(a0,d6.w),d0
	move.b	(a1,d0.w),d7
	move.b	(a2,d5.w),d0
	add.b	(a3,d0.w),d7
	move.b	d7,REPTN*2(a5)
	add.l	d3,d6
	addx.w	d2,d6
	add.l	d4,d5
	addx.w	d2,d5
	ENDR
	lea	SD_GRUPPE*2(a5),a5
	dbf	d1,.paar
	rts
.nur_b:	move.l	a4,a3
.nur_a:	move.l	sw_quelle(a3),a0	; one channel
	move.l	sw_tab(a3),a1
	move.l	sw_schritt(a3),d3
	moveq	#0,d6
	move.w	sw_bruch(a3),d6
	swap	d6
	moveq	#0,d0
	moveq	#0,d2
	move.w	sd_gruppen,d1
.eins:
	REPT	SD_GRUPPE
	move.b	(a0,d6.w),d0
	move.b	(a1,d0.w),REPTN*2(a5)
	add.l	d3,d6
	addx.w	d2,d6
	ENDR
	lea	SD_GRUPPE*2(a5),a5
	dbf	d1,.eins
	rts

	IFD	STE_ZAEHL
; ***************************************************************************
; sz_zaehlen -- after a tick (a6 = Paula shadow): what Thalion's player
; changed, per channel that plays.  Main's question (docs/05, DMA concept):
; can the short synth waves be prepared at load time, or does the player
; rewrite them, or LC/LEN, every tick?
;   sz_an     ticks the channel played (DMA on)
;   sz_lclen  ticks with another AUDxLC or AUDxLEN than the tick before
;   sz_kurz   ticks with a short reload block (at most 1024 bytes)
;   sz_welle  of these, ticks where LC/LEN stayed but the block's content
;             changed (a checksum over the block)
;   sz_lang   ticks with a longer reload block (not checked)
; sz_klassen: short blocks by length, up to 32, 64, 128, 256, 1024 bytes.
; sz_starts (sd_dmacon): DMACON restarts per channel.
; Changes nothing.
; ***************************************************************************
sz_an		equ	0
sz_lclen	equ	4
sz_kurz		equ	8
sz_welle	equ	12
sz_lang		equ	16
sz_lc		equ	20
sz_len		equ	24
sz_summe	equ	26
sz_neu		equ	28
sz_groesse	equ	30

sz_zaehlen:
	movem.l	d0-d7/a0-a4,-(sp)
	addq.l	#1,sz_takte
	sf	sz_tick_lclen
	sf	sz_tick_welle
	lea	$A0(a6),a3
	lea	sd_kanaele,a4
	lea	sz_kanal,a2
	moveq	#3,d7
.k:	tst.b	sk_an(a4)
	beq	.naechster
	addq.l	#1,sz_an(a2)
	move.l	(a3),d0
	move.w	4(a3),d1
	cmp.l	sz_lc(a2),d0
	bne.s	.neu
	cmp.w	sz_len(a2),d1
	beq.s	.gleich
.neu:	addq.l	#1,sz_lclen(a2)
	st	sz_tick_lclen
	move.l	d0,sz_lc(a2)
	move.w	d1,sz_len(a2)
	st	sz_neu(a2)		; no checksum to compare with
.gleich:
	moveq	#0,d2
	move.w	d1,d2
	beq.s	.lang			; 0 = 65536 words
	cmp.w	#512,d2
	bhi.s	.lang
	and.w	#$FFFE,d0
	move.l	d2,d4			; not wholly below phystop: not read
	add.l	d4,d4
	add.l	d0,d4
	cmp.l	($42E).w,d4
	bhi.s	.lang
	addq.l	#1,sz_kurz(a2)
	lea	sz_klassen,a0		; length class
	cmp.w	#16,d2
	bls.s	.klasse
	addq.l	#4,a0
	cmp.w	#32,d2
	bls.s	.klasse
	addq.l	#4,a0
	cmp.w	#64,d2
	bls.s	.klasse
	addq.l	#4,a0
	cmp.w	#128,d2
	bls.s	.klasse
	addq.l	#4,a0
.klasse:
	addq.l	#1,(a0)
	move.l	d0,a0
	moveq	#0,d3
	subq.w	#1,d2
.summe:	add.w	(a0)+,d3
	rol.w	#1,d3
	dbf	d2,.summe
	tst.b	sz_neu(a2)
	bne.s	.merken
	cmp.w	sz_summe(a2),d3
	beq.s	.merken
	addq.l	#1,sz_welle(a2)
	st	sz_tick_welle
.merken:
	move.w	d3,sz_summe(a2)
	sf	sz_neu(a2)
	bra.s	.naechster
.lang:	addq.l	#1,sz_lang(a2)
	st	sz_neu(a2)
.naechster:
	lea	16(a3),a3
	lea	sk_groesse(a4),a4
	lea	sz_groesse(a2),a2
	dbf	d7,.k
	tst.b	sz_tick_lclen
	beq.s	.w
	addq.l	#1,sz_takte_lclen
.w:	tst.b	sz_tick_welle
	beq.s	.raus
	addq.l	#1,sz_takte_welle
.raus:	movem.l	(sp)+,d0-d7/a0-a4
	rts

; sz_loeschen -- all counters to zero; the next tick compares with nothing.
sz_loeschen:
	movem.l	d0/a0,-(sp)
	lea	sz_anfang,a0
	move.w	#(sz_ende-sz_anfang)/2-1,d0
.l:	clr.w	(a0)+
	dbf	d0,.l
	lea	sz_kanal+sz_neu,a0
	moveq	#3,d0
.n:	st	(a0)
	lea	sz_groesse(a0),a0
	dbf	d0,.n
	movem.l	(sp)+,d0/a0
	rts

	SECTION	Fast_BSS,bss
	even
sz_anfang:
sz_takte:
	ds.l	1
sz_takte_lclen:
	ds.l	1			; ticks where some channel's LC/LEN changed
sz_takte_welle:
	ds.l	1			; ticks where some short wave changed
sz_starts:
	ds.l	4
sz_klassen:
	ds.l	5
sz_kanal:
	ds.b	4*sz_groesse
	even
sz_ende:
sz_tick_lclen:
	ds.b	1
sz_tick_welle:
	ds.b	1
	even

	SECTION	Program,code
	ENDC				; STE_ZAEHL

	SECTION	Fast_DATA,data
	even
sd_stille:
	dc.w	0
sd_bereit:
	dc.b	0			; ste_install has set up the sound
sd_tabelle:
	dc.b	0			; sd_lautst is filled
sd_wahl:
	IFD	STE_DMA
	dc.b	STE_DMA			; 1 = 6258 Hz, 2 = 12517 Hz
	ELSE
	dc.b	1			; DMAMESS sets it
	ENDC
sd_modus:
	dc.b	0			; $FF8921
	even

	SECTION	Fast_BSS,bss
	even
sd_n:
	ds.w	1			; samples per piece
sd_stueck_b:
	ds.w	1			; bytes per piece (stereo)
sd_gruppen:
	ds.w	1			; groups per piece - 1
sd_k:
	ds.l	1			; 3 546 895 / rate, 16.16
sd_ring_b:
	ds.l	1
sd_voraus_b:
	ds.l	1
sd_grenze_b:
	ds.l	1
sd_schreib:
	ds.l	1			; write position in the ring (bytes)
sd_zahl:
	ds.l	1			; pieces mixed (for the measurement)
sd_direkt:
	ds.l	1			; channel pieces read in place
sd_kopiert:
	ds.l	1			; channel pieces copied out linearly
sd_stumm:
	ds.l	1			; channel pieces at volume 0
sd_ueberholt:
	ds.l	1			; playback overtook the mixer
sd_kanaele:
	ds.b	4*sk_groesse
sd_arbeit:
	ds.b	4*sw_groesse
sd_ring:
	ds.b	SD_RING_HOECHST
	even
sd_puffer:
	ds.b	4*SD_PUFFER
sd_lautst:
	ds.b	65*256

	SECTION	Program,code
