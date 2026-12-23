; HULL/MONO.S -- ENGINEMO.TOS, the SM124 in ST high: the ST's hardware part
;
; engine.s takes this file in place of ST.S under ZIEL_MONO (main f25f047;
; E48, docs/12a section 10).  The mono target is the ST build with another
; screen layout (layout M, ST_LIB.S), so the hardware part is ST.S itself;
; its mono blocks (IFD ZIEL_MONO) keep ST high and leave the colour
; registers alone.  What is the mono target's alone stands here and in
; MONO_LIB.S.
; ***************************************************************************

	IFD	MONO_POC
	FAIL	"ZIEL_MONO and MONO_POC exclude each other"
	ENDC

; The blitter stays off in mono (ST.S, os_st_setscreen), so St_blit_box
; (ST_BLITTER.S) has no mono form and is left out; it gets one only if a
; measurement on a Mega STE shows it worth it.  The other drawing paths
; (tile pairs, block cache, Pm2_direct, St_cpu_box) have their mono forms.
NO_BLITFILL	= 1

; ZS_GROUP_WRITE -- the combat zoom's silhouette leaf (COMBAT_SUP.S,
; zs_schreiben; Falcon Tempo's contract, falcon-tempo 898392b): one group of
; 16 points in the silhouette's pattern.  Defined here because COMBAT_SUP.S
; comes before MONO_LIB.S.
;   In:  d3.w = the mask (not 0), a1 = the group (Work_screen + row*SCRROW
;        + group*SCREEN_GROUP, layout M: the upper row's long),
;        zm_sfarbe.w = the value (ST_TAB), a6 = the row's set (zm_zeile
;        sets it, nothing in the row changes it).
;   May change d0-d2/d4/a2; keeps d3 and a1.  Expanded once only.
ZS_GROUP_WRITE	MACRO
	move.l	a1,a2
	move.w	zm_sfarbe,d0
	add.w	#ST_MUSTER,d0
	move.b	0(a6,d0.w),d1		; the value's pattern
	move.w	d3,d0
	jsr	mono_maske		; d0.l: the mask, two bits a point
	moveq	#0,d2			; the upper row's fill
	btst	#0,d1
	beq.b	mzs_0
	move.l	#$AAAAAAAA,d2
mzs_0:	btst	#1,d1
	beq.b	mzs_1
	or.l	#$55555555,d2
mzs_1:	move.l	(a2),d4
	eor.l	d2,d4
	and.l	d0,d4
	eor.l	d4,(a2)
	moveq	#0,d2			; the lower row's fill
	btst	#2,d1
	beq.b	mzs_2
	move.l	#$AAAAAAAA,d2
mzs_2:	btst	#3,d1
	beq.b	mzs_3
	or.l	#$55555555,d2
mzs_3:	move.l	ST_HALB(a2),d4
	eor.l	d2,d4
	and.l	d0,d4
	eor.l	d4,ST_HALB(a2)
	ENDM

	INCLUDE	"src/HULL/ST.S"
