; ***************************************************************************
; ZOOM_MO.S -- the zoom of ZOOM_ST.S in black and white dots (INTROMO.TOS,
; docs/12a 11.4); included there in place of Zoom_st, the folds and the puts.
; Zoom_columns, Zoom_source and Zoom_convert are the same.
;
; First the colour, then the dots: a source pixel is its colour number, the
; dots of a destination pixel follow from the colour and its place on the
; screen (4x4 Bayer, tools/intro_mo_data.py), so the pattern stands still
; while the picture grows.  Zoom_dots_*: per pixel of a half group (its
; shift, as Zoom_shifted) and colour a long, high word the upper dots, low
; word the lower ones; one set for even screen rows, one for odd.  Per row
; the generated code (Zoom_code, T151) collects two halves of 8 pixels, as
; for the planes; only the store differs.  When a source row fills several
; rows, it is folded once for the even and once for the odd ones.
;
; The mask is a span: a row covers what lies behind it from its first to its
; last pixel that is not 0, a pixel more on each side (a black rim).  All
; the pictures zoomed with mask are round bodies; black dots of dark colours
; cover too, which dots alone could not tell.
; ***************************************************************************

ZM_LOWER	equ	4*ZM_MAXGROUPS	; Zoom_lines: from upper to lower dots
ZM_CODE_GROUP	equ	2*(2+8*8)+4*4+2*2	; bytes of code a group at most
ZD_SET		equ	8*16*4		; a set of Zoom_dots_* (even, odd rows)

; Zoom_st -- K3 at $1C98 (replaces move.w Intro_h5_11CF8,d0).  Ends with
; rts for Thalion's rts at $205E.  Zoom_dots names the colours of the scene;
; the logos have their own.
Zoom_st:
	lea	ZM_BASE,a6
	tst.w	ZM_ROWS(a6)
	ble	.out
	tst.w	ZM_COLS(a6)
	ble	.out
	cmp.w	#ZM_MAXWIDTH,ZM_SWIDTH(a6)
	bhi	.out			; none in the intro
	bsr	Zoom_source		; a5 = colour numbers, row by row
	beq	.out
	bsr	Zoom_columns		; Zoom_map
	bsr	Zoom_edges_set
	move.l	a5,-(sp)
	bsr	Zoom_generate
	bsr	Icache_clear		; 68020+: the new code, not the cached
	move.l	(sp)+,a5
	; the spans of the source rows, behind the picture
	move.w	ZM_SWIDTH(a6),d4	; bytes a converted row
	move.w	d4,d0
	mulu	ZM_SHEIGHT(a6),d0
	addq.l	#1,d0
	add.l	a5,d0
	and.l	#-2,d0
	move.l	d0,a4
	; first destination row and group
	move.l	ZM_SCREEN,d0
	bsr	Target_of		; SCENES_MO.S: a1
	move.w	ZM_Y(a6),d3		; d3 = the screen row
	move.w	d3,d0
	mulu	#ST_LINE,d0
	add.l	d0,a1
	move.w	ZM_X(a6),d0
	lsr.w	#4,d0
	lsl.w	#2,d0
	add.w	d0,a1
	; the colours' dots
	move.l	Zoom_dots,a3
	move.l	ZM_SOURCE(a6),d0
	cmp.l	#Intro_h4,d0
	bne.b	.logo2
	lea	Zoom_dots_thalion,a3
.logo2:	cmp.l	#Intro_h4_1480,d0
	bne.b	.dots
	lea	Zoom_dots_ambermoon,a3
.dots:	; first source row
	move.w	ZM_SROW(a6),d0
	move.w	d0,d1
	lsl.w	#2,d1
	add.w	d1,a4
	mulu	d4,d0
	add.l	d0,a5
	clr.l	Zoom_held
	clr.l	Zoom_held+4
	lea	ZM_ROWTAB(a6),a2
	move.w	ZM_ROWS(a6),d7
	subq.w	#1,d7
.row:	; what the row shows
	move.l	Zoom_rect,d0
	tst.w	ZM_MASK(a6)
	beq.b	.span			; without mask the whole rectangle
	move.w	(a4),d1			; first pixel, or -1: an empty row
	bmi	.next
	lea	Zoom_edges,a0
	add.w	d1,d1
	move.w	0(a0,d1.w),d1
	move.w	2(a4),d2
	add.w	d2,d2
	move.w	2(a0,d2.w),d2
	cmp.w	d1,d2
	beq	.next			; between two columns
	subq.w	#1,d1			; the rim
	cmp.w	Zoom_rect,d1
	bge.b	.l
	move.w	Zoom_rect,d1
.l:	addq.w	#1,d2
	cmp.w	Zoom_rect+2,d2
	ble.b	.r
	move.w	Zoom_rect+2,d2
.r:	move.w	d1,d0
	swap	d0
	move.w	d2,d0
.span:	move.l	d0,Zoom_span
	; its dots, for an even or an odd row
	lea	Zoom_lines,a0
	lea	Zoom_held,a6
	move.l	a3,d0
	btst	#0,d3
	beq.b	.even
	lea	2*ZM_LOWER(a0),a0
	addq.l	#4,a6
	add.l	#ZD_SET,d0
.even:	cmp.l	(a6),a5			; the same source row: put only
	beq.b	.put
	move.l	a5,(a6)
	movem.l	d4/a0-a1/a3-a4,-(sp)
	move.l	a0,a1
	lea	-1(a5),a0		; offset 0 = the pad pixel left of the row
	move.l	d0,a3
	lea	3*ZD_SET/4(a3),a4	; shifts 4-7
	lea	ZD_SET/4(a3),a3		; shifts 0-3
	moveq	#0,d4
	jsr	Zoom_code
	movem.l	(sp)+,d4/a0-a1/a3-a4
.put:	bsr.b	Zoom_put
	lea	ZM_BASE,a6
.next:	lea	ST_LINE(a1),a1
	addq.w	#1,d3
	move.w	(a2)+,d0		; Thalion's row step
	move.w	d0,d1
	lsl.w	#2,d1
	add.w	d1,a4
	mulu	d4,d0
	add.l	d0,a5
	dbf	d7,.row
.out:	rts

; Zoom_put -- the line a0 (upper dots, ZM_LOWER on the lower ones) in
; Zoom_span into the screen line at a1 (its first group).
;   Changes d0-d2/d5-d6/a0/a6.
Zoom_put:
	movem.l	d3-d4/a1-a2,-(sp)
	move.w	Zoom_span,d0
	move.w	Zoom_span+2,d1
	subq.w	#1,d1			; the last pixel
	moveq	#-1,d3			; the first long's dots
	moveq	#15,d2
	and.w	d0,d2
	add.w	d2,d2
	lsr.l	d2,d3
	moveq	#-1,d4			; the last one's
	moveq	#15,d2
	and.w	d1,d2
	add.w	d2,d2
	moveq	#30,d5
	sub.w	d2,d5
	lsl.l	d5,d4
	lsr.w	#4,d0
	lsr.w	#4,d1
	sub.w	d0,d1			; longs - 1
	lsl.w	#2,d0
	add.w	d0,a0
	add.w	d0,a1
	lea	ZM_LOWER(a0),a2
	lea	MO_HALF(a1),a6
	tst.w	d1
	bne.b	.more
	and.l	d4,d3			; one long
	move.l	d3,d4
	not.l	d4
	move.l	(a0),d0
	and.l	d3,d0
	and.l	d4,(a1)
	or.l	d0,(a1)
	and.l	(a2),d3
	and.l	d4,(a6)
	or.l	d3,(a6)
	bra.b	.done
.more:	move.l	d3,d5
	not.l	d5
	move.l	(a0)+,d0
	and.l	d3,d0
	and.l	d5,(a1)
	or.l	d0,(a1)+
	and.l	(a2)+,d3
	and.l	d5,(a6)
	or.l	d3,(a6)+
	subq.w	#2,d1
	bmi.b	.last
.whole:	move.l	(a0)+,(a1)+
	move.l	(a2)+,(a6)+
	dbf	d1,.whole
.last:	move.l	d4,d5
	not.l	d5
	move.l	(a0),d0
	and.l	d4,d0
	and.l	d5,(a1)
	or.l	d0,(a1)
	and.l	(a2),d4
	and.l	d5,(a6)
	or.l	d4,(a6)
.done:	movem.l	(sp)+,d3-d4/a1-a2
	rts

; Zoom_generate -- the fold of this call as code (Zoom_code), as T151's in
; ZOOM_ST.S: per destination pixel move.b off(a0),d4 and or.l k(aN,d4.w),dH
; (32 cycles), from the same source column only the or.l; pad pixels nothing.
; Per group the two halves (d0, d1: upper dots high, lower dots low), then
; the upper dots into Zoom_lines, ZM_LOWER on the lower ones.  The code
; needs a0 = source row - 1, a1 = its line, a3/a4 = the dots for shifts 0-3
; and 4-7, d4 = 0; it changes d0-d1/d4.
;   Changes d0-d5/d7/a0-a1/a3.
Zoom_generate:
	lea	Zoom_map,a0
	lea	Zoom_code,a1
	moveq	#-1,d5			; the offset in d4 at run time: none
	moveq	#0,d7			; the group's long
	move.w	Zoom_groups,d3
	subq.w	#1,d3
.group:	moveq	#0,d2			; pixels 0-7 into d0
	bsr.b	.half
	move.w	#$0200,d2		; pixels 8-15 into d1
	bsr.b	.half
	move.w	d7,d0
	add.w	#ZM_LOWER,d0
	move.w	#$3340,(a1)+		; move.w d0,ZM_LOWER+d7(a1)
	move.w	d0,(a1)+
	addq.w	#2,d0
	move.w	#$3341,(a1)+		; move.w d1,ZM_LOWER+d7+2(a1)
	move.w	d0,(a1)+
	move.l	#$48404841,(a1)+	; swap d0; swap d1
	move.w	#$3340,(a1)+		; move.w d0,d7(a1)
	move.w	d7,(a1)+
	addq.w	#2,d7
	move.w	#$3341,(a1)+		; move.w d1,d7+2(a1)
	move.w	d7,(a1)+
	addq.w	#2,d7
	dbf	d3,.group
	move.w	#$4E75,(a1)+		; rts
	rts
; .half -- eight pixels of Zoom_map (a0) into code for d0 (d2 = 0) or d1
; (d2 = $0200, the register field of moveq and or).
.half:	move.w	#$7000,d0		; moveq #0,dH
	or.w	d2,d0
	move.w	d0,(a1)+
	lea	Zoom_or_ops,a3
	moveq	#8-1,d4
.px:	move.w	(a0)+,d0
	beq.b	.skip			; pad: black
	cmp.w	d5,d0
	beq.b	.same
	move.w	d0,d5
	move.w	#$1828,(a1)+		; move.b off(a0),d4
	move.w	d0,(a1)+
.same:	move.w	(a3),d0			; or.l k(aN,d4.w),dH
	or.w	d2,d0
	move.w	d0,(a1)+
	move.w	2(a3),(a1)+
.skip:	addq.l	#4,a3
	dbf	d4,.px
	rts

; Zoom_edges_set -- Zoom_rect: the clipped rectangle's first pixel and the one
; behind it, from the first group's start; Zoom_edges: per source column the
; first pixel that shows it or a later one.  a6 = ZM_BASE.
;   Changes d0-d3/a0-a1.
Zoom_edges_set:
	moveq	#15,d0
	and.w	ZM_X(a6),d0
	move.w	d0,Zoom_rect
	move.w	d0,d1
	add.w	ZM_COLS(a6),d1
	move.w	d1,Zoom_rect+2
	lea	Zoom_map,a0
	add.w	d0,a0
	add.w	d0,a0
	lea	Zoom_edges,a1
	moveq	#0,d2			; source columns done
.px:	move.w	(a0)+,d3		; its source column + 1
	sub.w	d2,d3
	bra.b	.n
.c:	move.w	d0,(a1)+
	addq.w	#1,d2
.n:	dbf	d3,.c
	addq.w	#1,d0
	cmp.w	d1,d0
	blo.b	.px
	move.w	ZM_SWIDTH(a6),d3	; columns right of the last pixel
	addq.w	#1,d3
	sub.w	d2,d3
	bra.b	.m
.e:	move.w	d1,(a1)+
.m:	dbf	d3,.e
	rts

; Zoom_spans -- behind a picture just converted (a5, d0-d7 free): per source
; row its first and last pixel that is not 0, -1 for an empty row.  From
; Zoom_source.  OUT: Z clear.  Changes d0-d5/a0-a1.
Zoom_spans:
	move.w	ZM_SWIDTH(a6),d3
	move.w	ZM_SHEIGHT(a6),d4
	move.w	d3,d0
	mulu	d4,d0
	addq.l	#1,d0
	add.l	a5,d0
	and.l	#-2,d0
	move.l	d0,a1
	move.l	a5,a0
	subq.w	#1,d4
.row:	moveq	#-1,d1
	moveq	#-1,d2
	moveq	#0,d5
.px:	tst.b	(a0)+
	beq.b	.n
	move.w	d5,d2
	tst.w	d1
	bpl.b	.n
	move.w	d5,d1
.n:	addq.w	#1,d5
	cmp.w	d3,d5
	blo.b	.px
	move.w	d1,(a1)+
	move.w	d2,(a1)+
	dbf	d4,.row
	moveq	#1,d0
	rts
