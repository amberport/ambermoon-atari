; HULL/ST_BLITTER.S -- the STE's blitter: St_blit_box and the measuring build ST_BLIT.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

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
	IFD	ZIEL_MONO
	move.l	(a2)+,d6		; 1 = transparent, two bits a point
	ELSE
	move.w	(a2)+,d6
	move.w	d6,d0
	swap	d6
	move.w	d0,d6			; 1 = transparent, in both words
	ENDC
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
	move.l	(a3)+,ZN*SCRROW+ST_HALB(a4)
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

