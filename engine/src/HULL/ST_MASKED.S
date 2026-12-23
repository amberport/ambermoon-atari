; HULL/ST_MASKED.S -- Put_masked_block2: Pm2_schnell, st_maskiert_16, Pm2_direct.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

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
	IFD	ZIEL_MONO
	lsl.w	#2,d0			; * the group's bytes on the mono screen
	ELSE
	lsl.w	#3,d0			; * TROW
	ENDC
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
	IFD	ZIEL_MONO
; mono: the masks are longs (two bits a point, St_kachel), the lower row's
; long ST_HALB behind the upper's.
SMI_ZEILE	MACRO
	move.l	(a1)+,d6
	beq.b	smv\@			; opaque
	cmp.l	#-1,d6
	beq.b	sml\@			; transparent
	move.l	\1*SCRROW(a4),d0
	and.l	d6,d0
	or.l	(a3)+,d0
	move.l	d0,\1*SCRROW(a4)
	move.l	\1*SCRROW+ST_HALB(a4),d0
	and.l	d6,d0
	or.l	(a3)+,d0
	move.l	d0,\1*SCRROW+ST_HALB(a4)
	bra.b	smn\@
smv\@:
	move.l	(a3)+,\1*SCRROW(a4)
	move.l	(a3)+,\1*SCRROW+ST_HALB(a4)
	bra.b	smn\@
sml\@:
	addq.l	#8,a3
smn\@:
	ENDM
	ELSE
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
	ENDC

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
; The way back: NO_PM2DIRECT (the generic path as before).  Checked
; 2026-12-06 by drawing both ways (Hatari STE, imps' combat): 0
; differences in 1487 calls.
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
	IFD	ZIEL_MONO
	jmp	Mono_pm2_direct		; layout M (MONO_DRAW.S)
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
spd_aus:
	movem.l	(sp)+,d0-d7/a0-a6
	andi.b	#$FE,ccr		; C clear: drawn
	rts
spd_nein:
	movem.l	(sp)+,d0-d7/a0-a6
	bra	spm_nein
	ENDC	; ZIEL_MONO
	ENDC	; NO_BLOCKCACHE
	ENDC	; NO_PM2DIRECT


