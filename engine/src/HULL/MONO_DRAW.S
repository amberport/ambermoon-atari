; HULL/MONO_DRAW.S -- the SM124's drawing helpers: masks and fills in layout M, rows onto the screen.
; Part of ST_LIB.S, only in ENGINEMO.TOS (ZIEL_MONO, E48, docs/12a section 10);
; ST's file.  The layout M: ST_LIB.S, "The screen layout".
; ***************************************************************************

; Mono_pm2_direct's record and macros (below); here at the top so that
; register_pruefen.py does not count the macros to the routine before.
MPD_CU		= 0			; .l the carries: upper row
MPD_CL		= 4			; .l lower row
MPD_CM		= 8			; .l mask
MPD_CSTEP	= 12			; .l cache line to line
MPD_QSTEP	= 16			; .l source line to line
MPD_REST	= 20			; .w lines left - 1
MPD_N		= 22			; .w source blocks
MPD_EBENEN	= 24			; .w planes
MPD_ANZ		= 26			; .w source blocks drawn - 1 (-1: the spill only)
MPD_L		= 28			; .w the first visible block
MPD_SPILL	= 30			; .b set: the group behind the last block too
MPD_GR		= 32
; MPD_STROM src,carry -- the next long of a stream, rotated: d5 = its left
; part with the carry, the carry = its rest.  Changes d5, d6.
; MONO_FUELL -- the two fills of the pattern d1.b (MONO_LEAVES.S): a3 = the
; upper row's long, a4 = the lower's, every point in the pattern.  Changes
; d0.
MONO_FUELL	MACRO
	moveq	#0,d0
	btst	#0,d1
	beq.b	mfl_0\@
	move.l	#$AAAAAAAA,d0		; top left
mfl_0\@:
	btst	#1,d1
	beq.b	mfl_1\@
	or.l	#$55555555,d0		; top right
mfl_1\@:
	move.l	d0,a3
	moveq	#0,d0
	btst	#2,d1
	beq.b	mfl_2\@
	move.l	#$AAAAAAAA,d0		; bottom left
mfl_2\@:
	btst	#3,d1
	beq.b	mfl_3\@
	or.l	#$55555555,d0		; bottom right
mfl_3\@:
	move.l	d0,a4
	ENDM
MPD_STROM	MACRO
	move.l	\1,d5
	ror.l	d4,d5
	move.l	d5,d6
	and.l	d3,d5			; the left part
	eor.l	d5,d6			; the rest, for the next group
	or.l	\2(a6),d5
	move.l	d6,\2(a6)
	ENDM
; MPD_SETZEN -- one group: d0 = its mask (1 = set), d1 = the upper row,
; d5 = the lower; a2 to the next group.  Changes d0.
MPD_SETZEN	MACRO
	tst.l	d0
	beq.b	mst\@			; transparent
	cmp.l	#-1,d0
	beq.b	mso\@			; opaque
	not.l	d0			; 1 = keep the screen
	and.l	d0,(a2)
	or.l	d1,(a2)
	and.l	d0,ST_HALB(a2)
	or.l	d5,ST_HALB(a2)
	bra.b	mst\@
mso\@:	move.l	d1,(a2)
	move.l	d5,ST_HALB(a2)
mst\@:	addq.l	#ST_SCHRITT,a2
	ENDM

; Mono_init -- once from Open_screen (ST.S): the tables.  Keeps all
; registers.
Mono_init:
	movem.l	d0-d3/a0-a3,-(sp)
	lea	mono_doppel,a0		; byte -> each bit k at bits 2k, 2k+1
	moveq	#0,d0
mi_b:	moveq	#0,d1
	moveq	#7,d2
mi_bit:	lsl.w	#2,d1
	btst	d2,d0
	beq.b	mi_0
	addq.w	#3,d1
mi_0:	dbf	d2,mi_bit
	move.w	d1,(a0)+
	addq.w	#1,d0
	cmp.w	#256,d0
	bcs.b	mi_b
	lea	mono_halb,a0		; byte -> its even bits (top left, high
	moveq	#0,d0			; byte) and odd bits (top right), 4 each
mi_h:	moveq	#0,d1
	moveq	#0,d3
	moveq	#7,d2
mi_hp:	add.w	d1,d1
	btst	d2,d0
	beq.b	mi_e
	addq.w	#1,d1
mi_e:	subq.w	#1,d2
	add.w	d3,d3
	btst	d2,d0
	beq.b	mi_o
	addq.w	#1,d3
mi_o:	subq.w	#1,d2
	bpl.b	mi_hp
	lsl.w	#8,d1
	or.w	d3,d1
	move.w	d1,(a0)+
	addq.w	#1,d0
	cmp.w	#256,d0
	bcs.b	mi_h
	lea	mono_doppel,a0		; the spread tables of the 3D output
	move.w	#256-1,d0
	moveq	#0,d1
mi_s:	move.w	(a0)+,d2
	move.w	d2,d3
	and.w	#$AAAA,d2
	and.w	#$5555,d3
	move.w	d2,mono_spa-mono_doppel-2(a0)
	move.w	d3,mono_spb-mono_doppel-2(a0)
	dbf	d0,mi_s
	lea	mono_paar,a1		; two plane bytes -> a word of layout M
	lea	mono_paar_o,a3		; the same, a right point only beside a left
	lea	mono_spa,a0
	move.w	#256-1,d0
mi_p:	move.w	(a0)+,d2		; the first byte: the left points
	lea	mono_spb,a2
	move.w	#256-1,d1
mi_pq:	move.w	(a2)+,d3		; the second: the right points
	or.w	d2,d3
	move.w	d3,(a1)+
	move.w	d3,-(sp)
	lsr.w	#1,d3			; the left points over their right ones
	or.w	#$AAAA,d3
	and.w	(sp)+,d3
	move.w	d3,(a3)+
	dbf	d1,mi_pq
	dbf	d0,mi_p
	movem.l	(sp)+,d0-d3/a0-a3
	rts

; mono_maske -- a mask of sixteen points (bit 15-i = point i) to layout M:
; point i's bit at bits 31-2i and 30-2i.
;   IN : d0.w.  OUT: d0.l.  All other registers stay.
mono_maske:
	movem.l	d1/a0,-(sp)
	lea	mono_doppel,a0
	moveq	#0,d1
	move.b	d0,d1
	add.w	d1,d1
	move.w	0(a0,d1.w),d1		; points 8..15
	lsr.w	#8,d0
	add.w	d0,d0
	move.w	0(a0,d0.w),d0		; points 0..7
	swap	d0
	move.w	d1,d0
	movem.l	(sp)+,d1/a0
	rts

; Mono_fuellung -- a 2x2 pattern as the fill of sixteen points.
;   IN : d1.w = pattern (bit 0 top left, 1 top right, 2 bottom left,
;        3 bottom right).  OUT: d4.l = the upper mono row, d5.l = the lower.
;        All other registers stay.
Mono_fuellung:
	moveq	#0,d4
	btst	#0,d1
	beq.b	mfu_1
	move.l	#$AAAAAAAA,d4
mfu_1:	btst	#1,d1
	beq.b	mfu_2
	or.l	#$55555555,d4
mfu_2:	moveq	#0,d5
	btst	#2,d1
	beq.b	mfu_3
	move.l	#$AAAAAAAA,d5
mfu_3:	btst	#3,d1
	beq.b	mfu_4
	or.l	#$55555555,d5
mfu_4:	rts

; Mono_zeile_amiga -- St_zeile_amiga with the screen as the target: the
; groups are built side by side in a row buffer (two longs each, as in
; the caches) and then set, the upper long at (a1), the lower ST_HALB
; behind it.  IN and OUT as St_zeile_amiga (ST_DRAW.S), a1 = the screen
; at the first group, d3.w = groups (at most a screen line's).
Mono_zeile_amiga:
	movem.l	d3/a1/a3-a4,-(sp)
	cmp.w	#SCRW/16+1,d3
	bls.b	mza_n
	move.w	#SCRW/16+1,d3
mza_n:	move.l	a1,a4
	lea	mono_zpuffer,a1
	jsr	St_zeile_amiga
	lea	mono_zpuffer,a3
	bra.b	mza_t
mza_g:	move.l	(a3)+,(a4)+
	move.l	(a3)+,ST_HALB-4(a4)
mza_t:	dbf	d3,mza_g
	movem.l	(sp)+,d3/a1/a3-a4
	rts

; ***************************************************************************
; Mono_pm2_direct -- Pm2_direct (ST_MASKED.S) in layout M: Put_masked_block2
; for Thalion's data (1..5 planes) of any width and any X, straight from
; the central cache.  IN, OUT as Pm2_direct (C clear = drawn, C set = too
; big for the cache, the generic path follows); all registers stay.
;
; The cache keeps a group as the upper and the lower row's long.  The mask
; cannot come from there: a dark colour shows pattern 0 and is opaque.  It
; comes from the source, as in St_kachel: a point is transparent where all
; its planes are 0 (St_zeile_amiga keeps 0 at 0 and sets the offset bits
; only where the source is not 0, so that is exactly colour 0).  Per line
; the masks of the source blocks go doubled into mpd_mbuf.  X on a group
; boundary: longs as they are.  Otherwise each long (mask, upper, lower) is
; rotated right by twice the shift; its left part (d3) goes to this group,
; the rest carries to the next (mpd_v).  As Pm2_direct: transparent groups
; are skipped, opaque ones written, the cache's limits hold (20 blocks,
; 199 lines).
; ***************************************************************************
Mono_pm2_direct:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	mpd_v,a6
	; ---- the cache entry, as Pm2_direct finds it ----
	moveq	#-1,d0			; offset bits: from d5 to the Amiga depth
	lsl.w	d5,d0
	and.w	#(1<<Data_depth)-1,d0
	and.w	d0,d4
	move.w	d6,d3			; all blocks
	subq.w	#1,d7
	bmi	mpd_aus			; no lines
	jsr	St_zeilen_pruefen
	move.w	d1,a2			; first line
	swap	d7
	move.w	d4,d7
	swap	d7			; offset bits<<16 + lines-1
	IFD	CCMESS
	move.w	#24,ccm_wer
	ENDC
	jsr	sbc_slot		; a3 = first line; destroys d0-d2, a1, a4
	bne	mpd_nein		; too big for the cache
	; ---- strides ----
	move.w	d6,d0
	lsl.w	#3,d0
	add.w	sbc_skip,d0
	ext.l	d0
	move.l	d0,MPD_CSTEP(a6)
	move.w	d5,d0
	mulu.w	d6,d0
	add.l	d0,d0
	move.l	d0,MPD_QSTEP(a6)
	move.w	d7,MPD_REST(a6)
	move.w	d6,MPD_N(a6)
	move.w	d5,MPD_EBENEN(a6)
	; ---- target and shift ----
	move.l	Work_screen,a1
	move.w	6(sp),d1		; Y, as passed
	mulu.w	#SCRROW,d1
	add.l	d1,a1
	move.w	2(sp),d0		; X, as passed
	move.w	d0,d4
	and.w	#15,d4			; the shift
	asr.w	#4,d0
	ext.l	d0
	lsl.l	#2,d0			; * 4, X may lie left of the screen
	add.l	d0,a1			; target group 0 of the first line
	; ---- visible target groups L..R, as Pm2_direct ----
	move.w	bl_links,d0
	bpl.b	mpd_l
	moveq	#0,d0			; L
mpd_l:	move.w	d6,d1
	subq.w	#1,d1			; n-1, the last source block
	move.w	d1,d2
	tst.w	d4
	beq.b	mpd_r0
	addq.w	#1,d2			; n: the right part of the last
mpd_r0:	cmp.w	bl_rechts,d2
	ble.b	mpd_r
	move.w	bl_rechts,d2		; R
mpd_r:	cmp.w	d2,d0
	bgt	mpd_aus			; nothing visible
	sf	MPD_SPILL(a6)
	cmp.w	d1,d2
	ble.b	mpd_ohne
	st	MPD_SPILL(a6)		; R = n: the spill
	move.w	d1,d2
mpd_ohne:
	sub.w	d0,d2
	move.w	d2,MPD_ANZ(a6)
	move.w	d0,MPD_L(a6)
	lsl.w	#2,d0
	add.w	d0,a1			; target group L
	add.w	d0,d0
	add.w	d0,a3			; cache block L
	add.w	d4,d4			; twice the shift: bits of the longs
	moveq	#-1,d3
	lsr.l	d4,d3			; the left part's bits
	move.w	d6,d2
	add.w	d2,d2			; source: plane line to plane line (d2: MPD_STROM
					; changes d6)
	; ---- the lines: a0 source, a1 target, a3 cache ----
mpd_zeile:
	move.l	a0,a2			; the masks of this line
	lea	mpd_mbuf,a4
	move.w	MPD_N(a6),d7
	subq.w	#1,d7
mpd_mb:
	moveq	#0,d0
	move.l	a2,a5
	move.w	MPD_EBENEN(a6),d1
	subq.w	#1,d1
mpd_mbe:
	or.w	(a5),d0
	add.w	d2,a5
	dbf	d1,mpd_mbe
	bsr	mono_maske		; d0.l: 1 = set
	move.l	d0,(a4)+
	addq.l	#2,a2
	dbf	d7,mpd_mb
	move.w	MPD_L(a6),d0
	lsl.w	#2,d0
	lea	mpd_mbuf,a5
	add.w	d0,a5			; the mask of block L
	move.l	a3,a4			; the cache at block L
	move.l	a1,a2			; the target at group L
	move.w	MPD_ANZ(a6),d7
	tst.w	d4
	beq	mpd_gerade
	; ---- off the group boundary: the carries of block L-1 first ----
	clr.l	MPD_CU(a6)
	clr.l	MPD_CL(a6)
	clr.l	MPD_CM(a6)
	tst.w	MPD_L(a6)
	beq.b	mpd_c0
	subq.l	#4,a5
	subq.l	#8,a4
	MPD_STROM (a5)+,MPD_CM
	MPD_STROM (a4)+,MPD_CU
	MPD_STROM (a4)+,MPD_CL
mpd_c0:	tst.w	d7
	bmi.b	mpd_spill
mpd_block:
	MPD_STROM (a5)+,MPD_CM
	move.l	d5,d0
	MPD_STROM (a4)+,MPD_CU
	move.l	d5,d1
	MPD_STROM (a4)+,MPD_CL
	MPD_SETZEN
	dbf	d7,mpd_block
mpd_spill:
	tst.b	MPD_SPILL(a6)
	beq.b	mpd_weiter
	move.l	MPD_CM(a6),d0
	move.l	MPD_CU(a6),d1
	move.l	MPD_CL(a6),d5
	MPD_SETZEN
	bra	mpd_weiter
	; ---- on the group boundary: longs as they are ----
mpd_gerade:
	move.l	(a5)+,d0
	move.l	(a4)+,d1
	move.l	(a4)+,d5
	MPD_SETZEN
	dbf	d7,mpd_gerade
mpd_weiter:
	lea	SCRROW(a1),a1
	add.l	MPD_CSTEP(a6),a3
	add.l	MPD_QSTEP(a6),a0
	subq.w	#1,MPD_REST(a6)
	bpl	mpd_zeile
mpd_aus:
	movem.l	(sp)+,d0-d7/a0-a6
	andi.b	#$FE,ccr		; C clear: drawn
	rts
mpd_nein:
	movem.l	(sp)+,d0-d7/a0-a6
	ori.b	#1,ccr			; C set: the generic path
	rts

; ***************************************************************************
; mono_entflechten -- Get_block_orig's line (ST_BLOCKS.S) in layout M as the
; colour ST's blocks: per group four words, bit 15-i of word k = pattern
; bit k of point i (k = 0 top left, 1 top right, 2 bottom left, 3 bottom
; right), so r = P0+2P1+4P2+8P3 is the point's pattern.
;   IN : a1 = the first group, d0.w = groups (at most a screen line's and
;        one).  OUT: mono_gbuf.  All registers stay.
; ***************************************************************************
mono_entflechten:
	movem.l	d0-d6/a0/a2-a3,-(sp)
	cmp.w	#SCRW/16+1,d0
	bls.b	men_n
	move.w	#SCRW/16+1,d0
men_n:	lea	mono_halb,a0
	lea	mono_gbuf,a2
	move.l	a1,a3
	bra.b	men_t
men_g:	move.l	(a3),d1			; the upper row: P0, P1
	bsr.b	men_long
	move.w	d2,(a2)+
	move.w	d3,(a2)+
	move.l	ST_HALB(a3),d1		; the lower row: P2, P3
	bsr.b	men_long
	move.w	d2,(a2)+
	move.w	d3,(a2)+
	addq.l	#ST_SCHRITT,a3
men_t:	dbf	d0,men_g
	movem.l	(sp)+,d0-d6/a0/a2-a3
	rts
; men_long -- d1.l (a mono row's long) -> d2.w its even bits (left of each
; pair), d3.w its odd bits.  Changes d1, d4-d6.
men_long:
	rol.l	#8,d1			; points 0..3
	moveq	#0,d4
	move.b	d1,d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d5
	lsl.w	#4,d5
	rol.l	#8,d1			; points 4..7
	moveq	#0,d4
	move.b	d1,d4
	add.w	d4,d4
	or.w	0(a0,d4.w),d5		; even 0..7 : odd 0..7
	rol.l	#8,d1			; points 8..11
	moveq	#0,d4
	move.b	d1,d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d6
	lsl.w	#4,d6
	rol.l	#8,d1			; points 12..15
	moveq	#0,d4
	move.b	d1,d4
	add.w	d4,d4
	or.w	0(a0,d4.w),d6		; even 8..15 : odd 8..15
	move.w	d6,d4
	lsr.w	#8,d4
	move.w	d5,d2
	clr.b	d2
	or.w	d4,d2			; the even bits of all sixteen
	move.w	d5,d3
	lsl.w	#8,d3
	move.b	d6,d3			; the odd bits
	rts

	SECTION	Fast_BSS,bss
mono_doppel:	ds.w	256		; Mono_init: byte -> two bits a point
mono_zpuffer:	ds.b	(SCRW/16+1)*8	; Mono_zeile_amiga: one row's groups
mono_halb:	ds.w	256		; Mono_init: byte -> even bits<<8 + odd bits
mono_gbuf:	ds.b	(SCRW/16+1)*8	; mono_entflechten: a line as four words a group
mono_mv_ebenen:	ds.b	1		; st_mv_bauen: set = the copies' form, clear = M
mono_mv_modus:	ds.b	1		; the form st_mv_t was built in
mono_d3tab:	ds.b	16		; a 3D frame with copies: colour -> its pattern
mono_spa:	ds.w	256		; byte -> bit 7-j at bit 15-2j (top or bottom left)
mono_spb:	ds.w	256		; byte -> bit 7-j at bit 14-2j (top or bottom right)
mono_paar:	ds.w	65536		; 128 KB: (plane 2k byte<<8 + plane 2k+1 byte) ->
					; mono_spa | mono_spb (St_abschrift_zeigen)
mono_paar_o:	ds.w	65536		; 128 KB: the same for the 3D view's upper rows, a
					; right point only beside a left one (sab_mono_karte)
	even
mpd_v:		ds.b	MPD_GR		; Mono_pm2_direct's carries and counts
mpd_mbuf:	ds.l	SCRROW/8	; Mono_pm2_direct: a line's masks, per source block
	SECTION	Program,code
