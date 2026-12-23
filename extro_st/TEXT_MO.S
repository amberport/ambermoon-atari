; ***************************************************************************
; TEXT_MO.S -- the mono extro (EXTROMO.TOS, ZIEL_MONO): the scroll text over
; the hatched picture, and the fades.  Included by TEXT_ST.S in place of the
; colour ST's mixing; no SECTION of its own for the code.
;
; **The screen.**  ST high, 640x400: an Amiga pixel is 2x2 dots, an Amiga
; row two dot rows, so a "line" keeps the colour ST's 160 bytes (the upper
; 80, then the lower 80).  Register 0's bit 0 is clear: a set bit is white.
;
; **The text.**  Thalion brightens the picture under the letters; between
; five levels of hatching that would not be read.  So the letters are solid
; white with a black rim (Falcon Tempo's order, 2026-12-21), two dots wide,
; an Amiga pixel; with one dot the picture still ran into the letters:
;
;       screen = (picture and not rim) or letters
;
; The mask only scrolls, so each of its rows is spread and rimmed once, when
; it comes to the last line (Row_spread), into Big: per 16 points a long of
; the letters' dots and one of the dots the picture keeps, the same for both
; dot rows.  Big is a ring of ST_LINES rows held twice, at n and n+ST_LINES, so
; the 200 rows on screen always lie in one piece and nothing is moved.
;
; **The fades.**  Thalion's $5B2 steps 32 colours, one level each three VBL
; (up to 15 steps); a monochrome screen has none.  Fade_mono replaces the
; whole routine: 16 steps of three of Thalion's VBL, each showing the dots
; of Fade_masks (cells of 2x2 dots, tools/mono_hatch.py).  To black in
; place, each mask lies within the one before; from black out of the picture.
;
; DEVIATION (goals 1 and 2) D3: our mixing and fades instead of Thalion's.
; ***************************************************************************
BIG_GROUP	equ	8
BIG_ROW		equ	20*BIG_GROUP
MO_HALF		equ	80		; a line's lower dot row

; ***************************************************************************
; Text_scroll -- K3 at $450, as the colour ST's: the next screen drawn, the
; mask a row up, on at $526.  All registers stay.
; ***************************************************************************
; MIX_GROUP -- 16 points: a2 Big, a0 the picture, a1 the screen.
MIX_GROUP	macro
	movem.l	(a2)+,d1-d2
	move.l	MO_HALF(a0),d3
	and.l	d2,d3
	or.l	d1,d3
	move.l	d3,MO_HALF(a1)
	and.l	(a0)+,d2
	or.l	d1,d2
	move.l	d2,(a1)+
	endm

Text_scroll:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	Row_spread		; the row now at the last line
	move.w	Drawn,d0		; the next screen (EXTRO_ST.S)
	addq.w	#1,d0
	cmp.w	#ST_SCREENS,d0
	bcs.b	.next
	moveq	#0,d0
.next:	move.w	d0,Drawn
	bsr	Screen_of		; a0 = screen, a1 = its row flags
	move.l	a1,a4
	move.l	a0,a1
	move.l	Current_picture,a5
	move.l	SP_A(a5),a0
	; the row spread last lies at Big_pos and Big_pos+ST_LINES: the
	; window is Big_pos+1 .. Big_pos+ST_LINES
	move.w	Big_pos,d0
	addq.w	#1,d0
	lea	Big_flags,a6
	add.w	d0,a6
	move.w	d0,d1
	mulu.w	#BIG_ROW,d1
	lea	Big,a2
	add.l	d1,a2
	cmp.w	#ST_LINES,d0
	bcs.b	.pos
	moveq	#0,d0
.pos:	move.w	d0,Big_pos
	move.w	#ST_LINES-1,d7
.line:
	tst.b	(a6)+			; any letter or rim in this row?
	beq	.empty
	st	(a4)+
	rept	20
	MIX_GROUP
	endr
	lea	MO_HALF(a0),a0
	lea	MO_HALF(a1),a1
	dbf	d7,.line
	bra	.mixed
.empty:
	lea	BIG_ROW(a2),a2
	tst.b	(a4)
	bne.b	.restore
	addq.l	#1,a4			; nothing to do
	lea	ST_LINE(a0),a0
	lea	ST_LINE(a1),a1
	dbf	d7,.line
	bra.b	.mixed
.restore:
	sf	(a4)+			; text was here: the picture again
	movem.l	(a0)+,d0-d6/a5		; 32 bytes at a time
	movem.l	d0-d6/a5,(a1)
	movem.l	(a0)+,d0-d6/a5
	movem.l	d0-d6/a5,32(a1)
	movem.l	(a0)+,d0-d6/a5
	movem.l	d0-d6/a5,64(a1)
	movem.l	(a0)+,d0-d6/a5
	movem.l	d0-d6/a5,96(a1)
	movem.l	(a0)+,d0-d6/a5
	movem.l	d0-d6/a5,128(a1)
	lea	ST_LINE(a1),a1
	dbf	d7,.line
.mixed:
	bsr	Ring_up
	movem.l	(sp)+,d0-d7/a0-a6
	jmp	Extro_h1_526

; Row_spread -- the mask row that comes to the last line now, spread and
; rimmed into Big at Big_pos and Big_pos+ST_LINES, and their Big_flags.
; The rows above and below it are final too (the writer is at row 256).
; Changes d0-d7/a0-a4.
Row_spread:
	move.l	Ring_top,a2
	lea	(ST_FIRST+ST_LINES-1)*MASK_ROW(a2),a2
	lea	MASK_ROW-2(a2),a0	; the last group
	move.w	Big_pos,d0
	lea	Big_flags,a4
	add.w	d0,a4
	mulu.w	#BIG_ROW,d0
	lea	Big,a3
	add.l	d0,a3
	lea	Double_table,a1
	moveq	#0,d5			; anything in the row
	moveq	#0,d6			; the three rows' points left of the group
	move.w	(a2),d7			; and of the group
	or.w	-MASK_ROW(a2),d7
	or.w	MASK_ROW(a2),d7
.g:	move.w	(a2),d0			; the letters
	bsr.b	.twice
	moveq	#0,d4			; the points to the right
	cmpa.l	a0,a2
	beq.b	.last
	move.w	2(a2),d4
	or.w	2-MASK_ROW(a2),d4
	or.w	2+MASK_ROW(a2),d4
.last:	or.w	d7,d5
	move.w	d7,d0			; the rim: a point wider on each side
	add.w	d0,d0
	tst.w	d4
	bpl.b	.r1
	addq.w	#1,d0
	st	d5			; (a rim alone counts too)
.r1:	or.w	d7,d0
	move.w	d7,d1
	lsr.w	#1,d1
	btst	#0,d6
	beq.b	.r2
	bset	#15,d1
	st	d5
.r2:	or.w	d1,d0
	not.w	d0			; what the picture keeps
	bsr.b	.twice
	move.w	d7,d6
	move.w	d4,d7
	addq.l	#2,a2
	cmpa.l	a0,a2
	bls.b	.g
	tst.w	d5
	sne	(a4)
	sne	ST_LINES(a4)
	lea	-BIG_ROW(a3),a0		; the second copy
	add.l	#(ST_LINES-1)*BIG_ROW,a3
	moveq	#BIG_ROW/4-1,d0
.two:	move.l	(a0)+,(a3)+
	dbf	d0,.two
	rts
; the points d0.w, each twice, into Big.  Changes d1/d2.
.twice:	moveq	#0,d2
	move.w	d0,d2
	lsr.w	#8,d2
	add.w	d2,d2
	move.w	0(a1,d2.w),d1
	swap	d1
	moveq	#0,d2
	move.b	d0,d2
	add.w	d2,d2
	move.w	0(a1,d2.w),d1
	move.l	d1,(a3)+
	rts

; ***************************************************************************
; Fade_mono -- K3 at $5B2, the whole of Thalion's fade: a4 = the colours to
; go to.  All black: out, else in, with Current_picture into the screen
; shown.  Back to Thalion's caller.  All registers stay.
; ***************************************************************************
FADE_VBL	equ	3		; Thalion's VBL a step
Fade_mono:
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	Drawn,d0
	bsr	Screen_of
	move.l	a0,a3			; the screen shown
	moveq	#0,d0
	moveq	#32/2-1,d1
.b:	or.l	(a4)+,d0
	dbf	d1,.b
	and.l	#$0FFF0FFF,d0
	bne	.in
	tst.b	Fade_up
	beq	.out			; black already
	sf	Fade_up
	moveq	#15,d6
.down:	bsr	.step
	move.l	a3,a1
	moveq	#ST_LINES/4-1,d7
.dr:	movem.l	(a2),d1-d4
	rept	4
	rept	ST_LINE/4
	and.l	d1,(a1)+
	endr
	exg	d1,d2
	exg	d2,d3
	exg	d3,d4
	endr
	dbf	d7,.dr
	dbf	d6,.down
	bra.b	.out
.in:
	st	Fade_up
	moveq	#1,d6
.up:	bsr	.step
	move.l	Current_picture,a0
	move.l	SP_A(a0),a0
	move.l	a3,a1
	moveq	#ST_LINES/4-1,d7
.ur:	movem.l	(a2),d1-d4
	bsr	.row
	move.l	d2,d1
	bsr	.row
	move.l	d3,d1
	bsr	.row
	move.l	d4,d1
	bsr	.row
	dbf	d7,.ur
	addq.w	#1,d6
	cmp.w	#16,d6
	bls.b	.up
.out:	movem.l	(sp)+,d0-d7/a0-a6
	rts
; a line of the picture a0 through the mask d1 to a1
.row:	rept	ST_LINE/4
	move.l	(a0)+,d0
	and.l	d1,d0
	move.l	d0,(a1)+
	endr
	rts
; wait for the step's turn; a2 = the masks of level d6
.step:	move.l	H5_COUNT,d0
	cmp.l	Fade_next,d0
	bmi.b	.step
	addq.l	#FADE_VBL,d0
	move.l	d0,Fade_next
	move.w	d6,d0
	lsl.w	#4,d0
	lea	Fade_masks,a2
	add.w	d0,a2
	rts

	SECTION	Extro_bss,bss
Fade_next:		ds.l	1	; Thalion's VBL counter: the next step
Big_pos:		ds.w	1	; where the next row goes (0..ST_LINES-1)
Fade_up:		ds.b	1	; a picture shows
	even
Big_flags:		ds.b	2*ST_LINES
Big:			ds.b	2*ST_LINES*BIG_ROW
	SECTION	Extro_code,code
