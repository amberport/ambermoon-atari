; ***************************************************************************
; SCENES_MO.S -- INTROMO.TOS: what Thalion's intro draws and shows on the
; SM124 (docs/12a 11.4).  In place of SHOW_ST.S, TARGET_ST.S and BLIT_ST.S;
; no SECTION of its own: it lies in the code of INTRO_ST.S.
;
; **Dots, not planes.**  Two screens of ours (Target_a, Target_b) stand for
; Thalion's two; every place where Thalion writes into its screens goes
; through K3 (tools/intro_st_program.py, HOOKS_MONO) to a routine here that
; writes black and white dots, a set bit white.  No picture is converted from
; planes; Thalion's own screens (hunk 6) stay as its CPU leaves
; them, and no blit is left (K2_unknown counts any).
;
; **Layout.**  A line of 320 pixels is 160 bytes, as on the colour ST: the
; upper dot row (80 bytes), then the lower one (MO_HALF on); 16 pixels are a
; long of each.  So lines, windows and bases are the colour ST's.
;
; **Fades.**  Thalion steps its colours (5:$121C6); the brightest channel
; is the level, 0 to 15 (Level_of).  A picture below its full level shows as
; a copy with cells of 2x2 dots left out (Fade_screen, Fade_masks); black is
; that screen empty (Dark_on).  The logo fades where it stands, its stars go
; on; the end of the space scene and the flash of an impact lie in the next
; picture before it shows (Intro_switch).
;
; DEVIATION (goals 1 and 2) D3: black and white, the writers ours.
; ***************************************************************************

MO_HALF		equ	80		; from a line's upper to its lower dots
FADE_LINES	equ	200		; the SM124's lines
MO_SCREEN	equ	(2*TARGET_MARGIN+ST_LINES)*ST_LINE
FULL		equ	15		; the level of a picture not faded
STARS_MAX	equ	200*AMIGA_ROW/2	; as INTRO_ST.S
MS_ADDRESS	equ	0		; a star of the logo phase (Stars_a, _b):
MS_DOTS		equ	4		; its long, its dots there,
MS_OFFSET	equ	8		; Thalion's offset of its word, its bit
MS_BIT		equ	10
MS_SIZE		equ	12

; ***************************************************************************
; Mono_setup -- the screens on 256 bytes (the ST has no low base byte), the
; black one shown.  They lie in the BSS, so they are black.
;   Changes d0-d1/d6-d7/a0.
; ***************************************************************************
Mono_setup:
	move.l	#Screens_memory+255,d0
	clr.b	d0
	move.l	d0,Fade_screen
	add.l	#FADE_LINES*ST_LINE+TARGET_MARGIN*ST_LINE,d0
	move.l	d0,Target_a
	move.l	d0,Base_now
	add.l	#MO_SCREEN,d0
	move.l	d0,Target_b
	st	Fade_shown
	move.l	#-1,Switch_vbl
	; Star_offsets: per word of Thalion's logo screen (200 bytes a row) its
	; long in ours
	lea	Star_offsets,a0
	moveq	#0,d0
	move.w	#200-1,d7
.r:	moveq	#AMIGA_ROW/2-1,d6
	move.w	d0,d1
.w:	move.w	d1,(a0)+
	addq.w	#4,d1
	dbf	d6,.w
	lea	200-AMIGA_ROW(a0),a0
	add.w	#ST_LINE,d0
	dbf	d7,.r
	rts

; ***************************************************************************
; Target_of -- a1 = our screen (line 0) for Thalion's screen d0.  Thalion's
; first one always lies at 6:$C0, the other somewhere behind it; the scratch
; screen of the logo stages is its own.
; ***************************************************************************
Target_of:
	move.l	Target_a,a1
	cmp.l	#Intro_h6_C0,d0
	beq.b	.out
	move.l	Target_b,a1
	cmp.l	#Logo_scratch,d0
	bne.b	.out
	move.l	d0,a1
.out:	rts

; ***************************************************************************
; Base_set -- d0 = the picture's line 0, shown from the next frame on in the
; window (Window_offset); while Fade_shown, Fade_screen instead.  A window
; Window_next left pending is taken with a new picture.
;   All registers are preserved.
; ***************************************************************************
Base_set:
	movem.l	d0-d1,-(sp)
	move.w	sr,-(sp)
	or.w	#$0700,sr		; the VBL calls it too: no mixed base
	move.w	Window_pending,d1
	bmi.b	.window
	cmp.l	Base_now,d0
	beq.b	.window
	move.w	d1,Window_top
	mulu	#ST_LINE,d1
	move.l	d1,Window_offset
	move.w	#-1,Window_pending
.window:
	move.l	d0,Base_now
	add.l	Window_offset,d0	; DEVIATION (goal 1) D14
	tst.b	Fade_shown
	beq.b	.write
	move.l	Fade_screen,d0
.write:	move.l	d0,d1
	swap	d1
	move.b	d1,VBASE_HIGH.w
	move.w	d0,d1
	lsr.w	#8,d1
	move.b	d1,VBASE_MID.w
	tst.b	Is_ste
	beq.b	.st
	move.b	d0,VBASE_LOW.w
.st:	move.w	(sp)+,sr
	movem.l	(sp)+,d0-d1
	rts

; ***************************************************************************
; Dark_on -- black, whatever is drawn, until a level above 0.
; Picture_on -- the picture itself again.
;   All registers are preserved.
; ***************************************************************************
Dark_on:
	movem.l	d0-d1/a1,-(sp)
	tst.b	Fade_shown
	beq.b	.clear
	tst.w	Fade_level
	beq.b	.out
.clear:	move.l	Fade_screen,a1
	move.w	#FADE_LINES,d1
	bsr	Rows_black
	clr.w	Fade_level
	st	Fade_shown
	move.l	Base_now,d0
	bsr	Base_set
.out:	movem.l	(sp)+,d0-d1/a1
	rts

Picture_on:
	tst.b	Fade_shown
	beq.b	.out
	move.l	d0,-(sp)
	sf	Fade_shown
	move.l	Base_now,d0
	bsr	Base_set
	move.l	(sp)+,d0
.out:	rts

; ***************************************************************************
; Level_of -- the brightest channel of the 16 colours at a0, 0 to 15, in d0.
; Level_some -- the same of d1+1 colours.  Changes d0-d3/a0.
; ***************************************************************************
Level_of:
	moveq	#16-1,d1
Level_some:
	moveq	#0,d0
.c:	move.w	(a0)+,d2
	moveq	#3-1,d3
.k:	swap	d3
	move.w	d2,d3
	and.w	#15,d3
	cmp.w	d0,d3
	bls.b	.n
	move.w	d3,d0
.n:	swap	d3
	lsr.w	#4,d2
	dbf	d3,.k
	dbf	d1,.c
	rts

; ***************************************************************************
; Intro_switch -- K3 at Thalion's $24BE, the end of $2452 (a new copper
; list): the covered move.l d0,Intro_h5_8 and the next instruction, then the
; picture drawn (Intro_h5_20) shown from the next frame on.  Before that,
; in the picture: the credits, the fade at the end of the space scene
; (5:$12136), the flash of an impact (5:$12146).  Twinlake's shaking window
; (DIWSTRT) moves the base, on a plain ST in steps of 8 lines.
; ***************************************************************************
Intro_switch:
	move.l	d0,Intro_h5_8
	move.l	d0,Amiga_register+AR_COP1LC
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	Intro_h5_20,d0
	bsr	Target_of
	move.l	a1,a5
	tst.b	Space_scene
	beq.b	.level
	bsr	Credits_draw
.level:	lea	Intro_h5_121C6,a0
	bsr	Level_of
	move.w	d0,d7
	tst.b	Logo_phase		; its colours are not the stars'
	bne.b	.lit
	tst.w	d7
	beq.b	.dark
	tst.w	Intro_h5_12136
	beq.b	.flash
	cmp.w	#FULL,d7
	bhs.b	.flash
	move.w	d7,d0
	bsr	Window_rows		; a0
	bsr	Rows_mask
.flash:	tst.w	Intro_h5_12146
	beq.b	.lit
	lea	Intro_h5_121C6,a0	; colour 0 comes down from white
	moveq	#0,d1
	bsr	Level_some
	tst.w	d0
	beq.b	.lit
	bsr	Window_rows
	bsr	Rows_light
.lit:	sf	Fade_shown
	bra.b	.base
.dark:	bsr	Dark_on
.base:	moveq	#0,d1
	move.b	Amiga_register+AR_DIWSTRT,d1
	sub.w	#RASTER_TOP,d1
	tst.b	Is_ste
	bne.b	.shake
	addq.w	#4,d1
	and.w	#-8,d1
.shake:	muls	#ST_LINE,d1
	move.l	a5,d0
	sub.l	d1,d0
	bsr	Base_set
	move.l	Vbl_count,Switch_vbl
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Window_rows -- a0 = the window's first line in the picture a5.
Window_rows:
	move.l	a5,a0
	add.l	Window_offset,a0
	rts

; Switch_wait -- before writing the hidden screen: until the frame after the
; last switch, when the Shifter shows the new one (Thalion's frames never
; last longer than its waits; ours can).  All registers are preserved.
Switch_wait:
	move.l	d0,-(sp)
	move.l	Switch_vbl,d0
.w:	cmp.l	Vbl_count,d0
	beq.b	.w
	move.l	(sp)+,d0
	rts

; ***************************************************************************
; Fade_step_16, Fade_step_32 -- K3 at $1634 and $1658, behind each step of
; Thalion's fades to the colours a4 ($1616 with 16 colours, $163A with 32).
; Covered: tst.w d0; bne to the start; rts.
; ***************************************************************************
Fade_step_16:
	bsr.b	Fade_step
	tst.w	d0
	beq.b	.out
	jmp	Intro_h0_1616
.out:	rts
Fade_step_32:
	bsr.b	Fade_step
	tst.w	d0
	beq.b	.out
	jmp	Intro_h0_163A
.out:	rts

; Fade_step -- the picture at the level Thalion's colours have now.  To
; other than black it is full at the level of the colours it goes to.
;   All registers are preserved.
Fade_step:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a4,a0
	bsr	Level_of
	move.w	d0,d7			; where it goes
	lea	Intro_h5_121C6,a0
	bsr	Level_of
	tst.b	Logo_phase
	bne.b	.logo
	tst.w	d7
	beq.b	.part
	cmp.w	d7,d0
	bhs.b	.full
.part:	tst.w	d0
	beq.b	.dark
	tst.b	Fade_shown
	beq.b	.draw
	cmp.w	Fade_level,d0
	beq.b	.out
.draw:	move.w	d0,Fade_level
	bsr.b	Fade_draw
	st	Fade_shown
	move.l	Base_now,d0
	bsr	Base_set
	bra.b	.out
.full:	bsr	Picture_on
	bra.b	.out
.dark:	bsr	Dark_on
	bra.b	.out
; the logo goes, its stars stay: cells out of the picture shown, more each
; step; the stars are set again each VBL
.logo:	cmp.w	Logo_level,d0
	bhs.b	.out
	move.w	d0,Logo_level
	move.w	d0,d7
	move.l	Intro_h5_20,d0
	bsr	Target_of
	move.l	a1,a0
	move.w	d7,d0
	bsr	Rows_mask
.out:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Fade_draw -- the window of the picture shown into Fade_screen, with the
; cells of level d0 only.  Changes d0-d7/a0-a4.
Fade_draw:
	move.l	Base_now,a0
	add.l	Window_offset,a0
	move.l	Fade_screen,a1
	lsl.w	#4,d0
	lea	Fade_masks,a2
	add.w	d0,a2
	move.w	#FADE_LINES/4-1,d5
.four:	moveq	#4-1,d6
	move.l	a2,a3
.line:	move.l	(a3)+,d7
OFF	set	0
	rept	8
	movem.l	(a0)+,d0-d4
	and.l	d7,d0
	and.l	d7,d1
	and.l	d7,d2
	and.l	d7,d3
	and.l	d7,d4
	movem.l	d0-d4,OFF(a1)
OFF	set	OFF+20
	endr
	lea	ST_LINE(a1),a1
	dbf	d6,.line
	dbf	d5,.four
	rts

; Rows_mask -- FADE_LINES lines from a0 on: only the cells of level d0 stay.
; Rows_light -- the cells of level d0 white.  Changes d0/d5-d7/a0/a2-a3.
Rows_mask:
	bsr.b	.masks
.four:	moveq	#4-1,d6
	move.l	a2,a3
.line:	move.l	(a3)+,d7
	rept	ST_LINE/4
	and.l	d7,(a0)+
	endr
	dbf	d6,.line
	dbf	d5,.four
	rts
.masks:	lsl.w	#4,d0
	lea	Fade_masks,a2
	add.w	d0,a2
	move.w	#FADE_LINES/4-1,d5
	rts
Rows_light:
	lsl.w	#4,d0
	lea	Fade_masks,a2
	add.w	d0,a2
	move.w	#FADE_LINES/4-1,d5
.lfour:	moveq	#4-1,d6
	move.l	a2,a3
.lline:	move.l	(a3)+,d7
	rept	ST_LINE/4
	or.l	d7,(a0)+
	endr
	dbf	d6,.lline
	dbf	d5,.lfour
	rts

; ***************************************************************************
; Rows_black -- d1 lines from a1 on black.  Rows_copy -- d1 lines from a0 to
; a1.  All registers are preserved.
; ***************************************************************************
Rows_black:
	movem.l	d0-d7/a1-a4,-(sp)
	move.w	d1,d0
	mulu	#ST_LINE,d0
	add.l	d0,a1			; from the end down
	moveq	#0,d0
	moveq	#0,d2
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
	move.l	d0,a2
	move.l	d0,a3
	move.l	d0,a4
	subq.w	#1,d1
.l:	rept	ST_LINE/40
	movem.l	d0/d2-d7/a2-a4,-(a1)
	endr
	dbf	d1,.l
	movem.l	(sp)+,d0-d7/a1-a4
	rts

Rows_copy:
	movem.l	d0-d7/a0-a5,-(sp)
	move.w	d1,a5
	subq.w	#1,a5
.l:	movem.l	(a0)+,d0-d7/a2-a3
	movem.l	d0-d7/a2-a3,(a1)
	movem.l	(a0)+,d0-d7/a2-a3
	movem.l	d0-d7/a2-a3,40(a1)
	movem.l	(a0)+,d0-d7/a2-a3
	movem.l	d0-d7/a2-a3,80(a1)
	movem.l	(a0)+,d0-d7/a2-a3
	movem.l	d0-d7/a2-a3,120(a1)
	lea	ST_LINE(a1),a1
	move.w	a5,d0
	subq.w	#1,a5
	tst.w	d0
	bne.b	.l
	movem.l	(sp)+,d0-d7/a0-a5
	rts

; Both_black -- both screens black, margins too.  Both_picture -- the
; ST_LINES lines at a0 into both.  All registers are preserved.
Both_black:
	movem.l	d1/a1,-(sp)
	move.w	#2*(2*TARGET_MARGIN+ST_LINES),d1
	move.l	Target_a,a1
	lea	-TARGET_MARGIN*ST_LINE(a1),a1
	bsr	Rows_black
	movem.l	(sp)+,d1/a1
	rts
Both_picture:
	movem.l	d1/a1,-(sp)
	move.w	#ST_LINES,d1
	move.l	Target_a,a1
	bsr	Rows_copy
	move.l	Target_b,a1
	bsr	Rows_copy
	movem.l	(sp)+,d1/a1
	rts

; ***************************************************************************
; The logo phase
;
; Logo_begin -- K3 at $1E0 (start, and VIEW INTRO in the menu): black, no
; star set.  Covered: addi.l #880,d0.
; ***************************************************************************
Logo_begin:
	SCENE	1
	add.l	#880,d0
	addq.w	#1,Shown_busy
	bsr	Dark_on
	bsr	Both_black
	clr.w	Stars_a
	clr.w	Stars_b
	clr.w	Logo_level
	st	Logo_phase
	sf	Space_scene
	sf	Menu_scene
	sf	Pointer_on_screen
	bsr	Window_none
	subq.w	#1,Shown_busy
	jmp	Intro_h0_1E6

; Logo_clear -- K3 at $21E: Thalion clears both screens; ours are black.
Logo_clear:
	moveq	#0,d0			; as Thalion's loop leaves them
	moveq	#-1,d7
	jmp	Intro_h0_23C

; Zoom_clear -- K3 at $137E, the whole routine (before each logo zoom and
; after the last): both screens black, their stars drawn again.  The VBL
; only walks the stars meanwhile (Shown_busy).
Zoom_clear:
	movem.l	a5-a6,-(sp)
	addq.w	#1,Shown_busy
	move.l	Target_a,a1
	lea	Stars_a,a3
	bsr.b	.one
	move.l	Target_b,a1
	lea	Stars_b,a3
	bsr.b	.one
	move.w	#FULL,Logo_level
	subq.w	#1,Shown_busy
	movem.l	(sp)+,a5-a6
	rts
.one:	move.w	#200,d1
	bsr	Rows_black
	move.w	(a3)+,d2
	bra.b	.n
.s:	move.l	(a3),a0
	move.l	MS_DOTS(a3),d0
	or.l	d0,(a0)
	or.l	d0,MO_HALF(a0)
	lea	MS_SIZE(a3),a3
.n:	dbf	d2,.s
	rts

; Stars_of -- a3 = the star list of our screen a1.
Stars_of:
	lea	Stars_a,a3
	cmp.l	Target_a,a1
	beq.b	.out
	lea	Stars_b,a3
.out:	rts

; Stars_out -- the stars of the list a3 off its screen, the list empty.
;   Changes d0-d1/a0/a3.
Stars_out:
	move.w	(a3),d1
	clr.w	(a3)+
	bra.b	.n
.s:	move.l	(a3)+,a0
	move.l	(a3)+,d0
	addq.l	#4,a3
	not.l	d0
	and.l	d0,(a0)
	and.l	d0,MO_HALF(a0)
.n:	dbf	d1,.s
	rts

; Logo_stars -- K3 at $2646 in Thalion's VBL, while the stars run (5:$2A):
; the shown screen's stars of last time out, then Thalion's walk ($1AF2: its
; track pointers at 5:$2C advance as there); a star where nothing is drawn
; becomes 2x2 dots and goes into the screen's list (behind the logo it stays
; hidden, as on the Amiga; where the logo is black it shows).  Thalion saved
; all registers ($2528).  Covered: move.l Intro_h5_18,-(sp).
Logo_stars:
	lea	Intro_h5_2C,a4
	move.w	#LOGO_STARS-1,d7
	tst.w	Shown_busy
	bne	.walk
	move.l	Intro_h5_20,d0
	bsr	Target_of
	move.l	a1,a6
	bsr	Stars_of
	move.l	a3,d3
	bsr	Stars_out
	move.l	d3,a3
	addq.l	#2,a3			; the new list
	moveq	#0,d6
	lea	Star_dots,a2
	lea	Star_offsets,a5
.s:	move.l	(a4),a0
	move.w	(a0)+,d0		; bit in the byte
	bpl.b	.da
	move.l	(a0)+,a0		; end of the track: from its start
	move.w	(a0)+,d0
.da:	moveq	#0,d1
	move.w	(a0)+,d1		; row * 200 + byte of plane 0
	move.l	a0,(a4)+
	btst	#0,d1
	bne.b	.lo
	addq.w	#8,d0			; even byte: the high byte of the word
.lo:	move.w	d0,d2
	add.w	d2,d2
	add.w	d2,d2
	move.l	0(a2,d2.w),d4		; the two dots
	and.w	#-2,d1
	move.w	0(a5,d1.l),d5
	lea	0(a6,d5.w),a1
	move.l	(a1),d5
	or.l	MO_HALF(a1),d5
	and.l	d4,d5
	bne.b	.next			; behind the logo, or a star there already
	or.l	d4,(a1)
	or.l	d4,MO_HALF(a1)
	move.l	a1,(a3)+
	move.l	d4,(a3)+
	move.w	d1,(a3)+
	move.w	d0,(a3)+
	addq.w	#1,d6
.next:	dbf	d7,.s
	move.l	d3,a0
	move.w	d6,(a0)
	jmp	Intro_h0_2664
.walk:	move.l	(a4),a0
	tst.w	(a0)+
	bpl.b	.w2
	move.l	(a0)+,a0
	addq.l	#2,a0
.w2:	addq.l	#2,a0
	move.l	a0,(a4)+
	dbf	d7,.walk
	jmp	Intro_h0_2664

; Logo_stages -- K3 at $14E6: Thalion precomputes the stages of the logo's
; zoom: into the drawing screen ($1BAE), then read back ($1560).  On a
; scratch screen of ours.  Covered: bsr $2940, the first word of movea.l
; Intro_h5_12206,a1.
Logo_stages:
	move.l	Intro_h5_18,-(sp)
	move.l	#Logo_scratch,Intro_h5_18
	jsr	Intro_h0_2940
	move.l	Intro_h5_12206,a1
	jsr	Intro_h0_14F0		; the rest of Thalion's routine
	move.l	(sp)+,Intro_h5_18
	rts

; Stage_read -- K3 at $1560, the whole routine: the picture at d0/d1,
; d6 x d7 pixels, of the screen a0 behind a1: x (on 16), y, longs, rows, then
; per row the upper and the lower dots.  Thalion's four planes take the same
; room.  OUT: a1 behind it.  Changes d0-d2/d5-d7/a0/a2.
Stage_read:
	moveq	#15,d2
	and.w	d0,d2
	and.w	#-16,d0
	move.w	d0,(a1)+
	move.w	d1,(a1)+
	add.w	d2,d6
	add.w	#15,d6
	lsr.w	#4,d6
	move.w	d6,(a1)+
	move.w	d7,(a1)+
	mulu	#ST_LINE,d1
	lsr.w	#2,d0
	add.w	d0,d1
	add.l	d1,a0
	subq.w	#1,d6
	subq.w	#1,d7
.row:	move.l	a0,a2
	move.w	d6,d5
.u:	move.l	(a2)+,(a1)+
	dbf	d5,.u
	lea	MO_HALF(a0),a2
	move.w	d6,d5
.l:	move.l	(a2)+,(a1)+
	dbf	d5,.l
	lea	ST_LINE(a0),a0
	dbf	d7,.row
	rts

; Stage_put -- K3 at $13D0, the whole routine: the next stage (5:$1217E)
; into the drawing screen, that screen's stars out first; the flag at $11D6
; when it was the last.  Covered: movea.l Intro_h5_1217E,a0.
Stage_put:
	bsr	Switch_wait
	move.l	Intro_h5_18,d0
	bsr	Target_of
	bsr	Stars_of
	bsr	Stars_out
	move.l	Intro_h5_1217E,a0
	move.w	(a0)+,d0
	move.w	(a0)+,d1
	mulu	#ST_LINE,d1
	lsr.w	#2,d0
	add.w	d0,d1
	add.l	d1,a1
	move.w	(a0)+,d6
	move.w	(a0)+,d7
	subq.w	#1,d6
	subq.w	#1,d7
.row:	move.l	a1,a2
	move.w	d6,d5
.u:	move.l	(a0)+,(a2)+
	dbf	d5,.u
	lea	MO_HALF(a1),a2
	move.w	d6,d5
.l:	move.l	(a0)+,(a2)+
	dbf	d5,.l
	lea	ST_LINE(a1),a1
	dbf	d7,.row
	tst.w	(a0)
	smi	Intro_h0_11D6
	bmi.b	.out
	move.l	a0,Intro_h5_1217E
.out:	rts

; Presents_row -- K3 at $310, a row of Thalion's PRESENTS wipe ($2FC-$324):
; 40 bytes (a0) for a row of the shown screen (a1), white.  A star under it
; leaves the list: the row is written whole.  Covered: moveq #9,d0; move.l
; (a0)+,(a1)+; the first word of dbf d0.
Presents_row:
	movem.l	d1-d5/a2-a3,-(sp)
	move.l	Intro_h5_20,d0
	move.l	a1,d1
	sub.l	d0,d1
	divu	#200,d1			; the row
	move.l	a1,-(sp)
	bsr	Target_of
	bsr	Stars_of
	mulu	#ST_LINE,d1
	add.l	d1,a1
	move.l	a1,d2
	move.l	a1,d3
	add.l	#MO_HALF,d3
	move.w	sr,-(sp)
	or.w	#$0400,sr		; Logo_stars works on the same list
	move.w	(a3)+,d4
	bra.b	.sn
.s:	move.l	(a3),d5
	cmp.l	d2,d5
	blo.b	.keep
	cmp.l	d3,d5
	bhs.b	.keep
	clr.l	MS_DOTS(a3)		; no dots any more
.keep:	lea	MS_SIZE(a3),a3
.sn:	dbf	d4,.s
	lea	Double_table,a2
	moveq	#AMIGA_ROW-1,d4
.b:	moveq	#0,d5
	move.b	(a0)+,d5
	add.w	d5,d5
	move.w	0(a2,d5.w),d5
	move.w	d5,MO_HALF(a1)
	move.w	d5,(a1)+
	dbf	d4,.b
	move.w	(sp)+,sr
	move.l	(sp)+,a1
	lea	AMIGA_ROW(a1),a1
	movem.l	(sp)+,d1-d5/a2-a3
	move.l	#$FFFF,d0		; as Thalion's dbf leaves it
	jmp	Intro_h0_318

; Logo_end -- K3 at $3C0: the stars stand still ($3B6), and Thalion makes the
; space scene's first picture of the shown one ($3C0-$4BC: plane 4, the
; stars, becomes plane 0) and its star list of that.  So Thalion's shown
; screen gets the stars, nothing else, and both of ours the same picture.
; Covered: movea.l Intro_h5_20,a0.
Logo_end:
	SCENE	2
	movem.l	d0-d2/a1-a3,-(sp)
	move.l	Intro_h5_20,a2
	move.l	a2,a0
	move.w	#10000-1,d1
.c:	clr.l	(a0)+
	dbf	d1,.c
	move.l	a2,d0
	bsr	Target_of
	bsr	Stars_of
	move.w	(a3)+,d2
	bra.b	.n
.s:	moveq	#0,d1
	move.w	MS_OFFSET(a3),d1
	add.l	#4*AMIGA_ROW,d1
	move.w	MS_BIT(a3),d0
	tst.l	MS_DOTS(a3)
	beq.b	.next
	lea	0(a2,d1.l),a0
	move.w	(a0),d1
	bset	d0,d1
	move.w	d1,(a0)
.next:	lea	MS_SIZE(a3),a3
.n:	dbf	d2,.s
	move.l	a1,a0
	move.l	Target_a,a1
	cmp.l	a0,a1
	bne.b	.copy
	move.l	Target_b,a1
.copy:	bsr	Switch_wait
	move.w	#200,d1
	bsr	Rows_copy
	movem.l	(sp)+,d0-d2/a1-a3
	move.l	Intro_h5_20,a0
	jmp	Intro_h0_3C6

; ***************************************************************************
; The space scene
;
; Space_begin -- K3 at $4F4: Thalion has built the star list (5:$3B0: count,
; then per star the distance to the last one in bytes and the word for plane
; 0, 160 bytes a row): per word our place and its dots (Mono_stars).
; Covered: move.w d2,(a2); moveq #20,d7; the first word of bsr $1250.
; ***************************************************************************
Space_begin:
	SCENE	3
	move.w	d2,(a2)
	movem.l	d0-d3/d7/a0-a2,-(sp)
	lea	Intro_h5_3B0,a0
	lea	Mono_stars,a1
	lea	Double_table,a2
	move.w	(a0)+,d7
	cmp.w	#STARS_MAX,d7
	bls.b	.count
	move.w	#STARS_MAX,d7
.count:	move.w	d7,(a1)+
	moveq	#0,d1			; Thalion's offset
	bra.b	.n
.s:	add.w	(a0)+,d1
	moveq	#0,d0
	move.w	d1,d0
	divu	#AMIGA_LINE,d0		; row : byte in the row
	move.w	d0,d2
	mulu	#ST_LINE,d2
	swap	d0
	add.w	d0,d0			; 4 bytes for its 2
	add.w	d0,d2
	move.w	d2,(a1)+
	move.w	(a0)+,d0
	bsr	Word_double
	move.l	d3,(a1)+
.n:	dbf	d7,.s
	move.l	#Zoom_dots_space,Zoom_dots
	move.l	#-1,Credits_level
	clr.w	Credits_new
	movem.l	(sp)+,d0-d3/d7/a0-a2
	sf	Logo_phase
	st	Space_scene
	bsr	Window_glide		; the credits below line 200
	moveq	#20,d7
	jsr	Intro_h0_1250		; its flags hold at $4FC
	jmp	Intro_h0_4FC

; Word_double -- d3.l = the word d0 with every bit twice; a2 = Double_table.
;   Changes d3.
Word_double:
	move.l	d0,-(sp)
	moveq	#0,d3
	move.b	d0,d3
	add.w	d3,d3
	move.w	0(a2,d3.w),d3
	swap	d3
	lsr.w	#8,d0
	add.w	d0,d0
	move.w	0(a2,d0.w),d3
	swap	d3
	move.l	(sp)+,d0
	rts

; Space_clear -- K3 at $294E in Thalion's $2940: rows 0-199 of the drawing
; screen black.  Covered: the first 6 bytes of move.l Intro_h5_18,$54(a6).
Space_clear:
	movem.l	d0-d1/a1,-(sp)
	bsr	Switch_wait
	move.l	Intro_h5_18,d0
	bsr	Target_of
	move.w	#200,d1
	bsr	Rows_black
	movem.l	(sp)+,d0-d1/a1
	rts

; Stars_set -- K3 at $1A42, the whole routine: the stars into the drawing
; screen, just cleared.  Covered: movea.l Intro_h5_18,a1.
Stars_set:
	move.l	Intro_h5_18,d0
	bsr	Target_of
	lea	Mono_stars,a0
	move.w	(a0)+,d7
	bra.b	.n
.s:	move.w	(a0)+,d0
	move.l	(a0)+,d1
	move.l	d1,0(a1,d0.w)
	move.l	d1,MO_HALF(a1,d0.w)
.n:	dbf	d7,.s
	rts

; Credits_new_text -- K3 at $8A6 to $914: Thalion copies the text it wrote
; (5:$1220A, 36 rows of 40 bytes) below the picture (row 200) with a blit.
; Kept here; Credits_draw puts it into both screens.
Credits_new_text:
	movem.l	d0/a0-a1,-(sp)
	move.l	Intro_h5_1220A,a0
	lea	Credits_text,a1
	move.w	#CREDITS_ROWS*AMIGA_ROW/4-1,d0
.k:	move.l	(a0)+,(a1)+
	dbf	d0,.k
	move.w	#-1,Credits_new
	movem.l	(sp)+,d0/a0-a1
	jmp	Intro_h0_914

CREDITS_ROWS	equ	36

; Credits_draw -- the credits into the picture a5, from row 200 on, when the
; text or its level changed: Thalion fades its colour (5:$12158, colour 1
; below line 200 in the copper list) in and out.  Changes d0-d7/a0-a4.
Credits_draw:
	lea	Intro_h5_12158,a0
	moveq	#0,d1
	bsr	Level_some
	cmp.w	#12,d0			; Thalion's text colours: $E92, $CCC
	blo.b	.level
	moveq	#16,d0
.level:	lea	Credits_new,a3
	lea	Credits_level,a4
	cmp.l	Target_a,a5
	beq.b	.which
	addq.l	#1,a3
	addq.l	#2,a4
.which:	tst.b	(a3)
	bne.b	.draw
	cmp.w	(a4),d0
	beq.b	.out
.draw:	sf	(a3)
	move.w	d0,(a4)
	lea	200*ST_LINE(a5),a1
	lsl.w	#4,d0
	bne.b	.text
	moveq	#CREDITS_ROWS,d1
	bra	Rows_black
.text:	lea	Fade_masks,a3
	add.w	d0,a3
	lea	Credits_text,a0
	lea	Double_table,a2
	moveq	#0,d6
.row:	moveq	#3,d0
	and.w	d6,d0
	lsl.w	#2,d0
	move.l	0(a3,d0.w),d7		; the cells of this row
	moveq	#AMIGA_ROW/2-1,d5
.w:	moveq	#0,d3
	move.w	(a0)+,d0
	beq.b	.put
	bsr	Word_double
	and.l	d7,d3
.put:	move.l	d3,(a1)
	move.l	d3,MO_HALF(a1)
	addq.l	#4,a1
	dbf	d5,.w
	lea	MO_HALF(a1),a1
	addq.w	#1,d6
	cmp.w	#CREDITS_ROWS,d6
	blo.b	.row
.out:	rts

; City_space / City_meteor -- K3 at $776 and $B40: the city picture (a0, in
; hunk 2, black and white since the build: 128 rows of 40 bytes upper and 40
; lower dots) at Thalion's place, row 36, x 80.  Covered: movea.l
; Intro_h5_18,a1.
City_space:
	bsr.b	City_put
	jmp	Intro_h0_796
City_meteor:
	bsr.b	City_put
	jmp	Intro_h0_B72
City_put:
	move.l	Intro_h5_18,d0
	bsr	Target_of
	lea	36*ST_LINE+20(a1),a1
	moveq	#128-1,d7
.row:	movem.l	(a0)+,d0-d6/a2-a4
	movem.l	d0-d6/a2-a4,(a1)
	movem.l	(a0)+,d0-d6/a2-a4
	movem.l	d0-d6/a2-a4,MO_HALF(a1)
	lea	ST_LINE(a1),a1
	dbf	d7,.row
	rts

; City_text -- K3 at $7BA: Thalion's text (big font, $2ADA) into the city
; picture, once a city.  Covered: bsr $2ADA, the first word of bsr $240E.
City_text:
	move.l	d0,-(sp)
	moveq	#WINDOW_CITY,d0		; a hard cut, the city whole
	bsr	Window_next
	move.l	Intro_h5_18,d0
	bsr	Target_of
	move.l	(sp)+,d0
	bsr	Text_into
	jsr	Intro_h0_240E
	jmp	Intro_h0_7C2

; Picture_fetch -- K3 at $6EE: Thalion takes a piece of the screen back as
; mask and planes ($15A6: a1 = where to, d0/d1 = 80/152, d6/d7 = 160/48), to
; put it over each later picture ($1464).  Ours: x, y, words, rows, then per
; row the mask (from the first to the last pixel that is not black), upper
; dots, lower dots.  Covered: bsr $15A6; move.w #-1,(a1)+.
Picture_fetch:
	move.w	d0,d2
	move.l	Intro_h5_18,d0
	move.l	a1,a3
	bsr	Target_of
	exg	a1,a3			; a3 = our screen, a1 = where to
	lsr.w	#4,d6
	move.w	d2,(a1)+
	move.w	d1,(a1)+
	move.w	d6,(a1)+
	move.w	d7,(a1)+
	mulu	#ST_LINE,d1
	lsr.w	#2,d2
	add.w	d2,d1
	add.l	d1,a3
	subq.w	#1,d6
	subq.w	#1,d7
.row:	move.l	a1,a2			; the mask words: which pixels show
	move.l	a3,a0
	move.w	d6,d5
.m:	move.l	(a0)+,d0
	or.l	MO_HALF-4(a0),d0
	moveq	#16-1,d4
.p:	add.l	d0,d0			; two dots a pixel
	scs	d2
	add.l	d0,d0
	scs	d3
	or.b	d2,d3
	add.b	d3,d3			; X: one of them set
	addx.w	d1,d1
	dbf	d4,.p
	move.w	d1,(a1)+
	dbf	d5,.m
	move.l	a2,a0			; everything right of the first one
	moveq	#0,d3
	move.w	d6,d5
.right:	move.w	(a0),d0
	tst.w	d3
	bne.b	.r1
	bsr.b	.smear_right
	move.w	d0,d3
	bra.b	.r2
.r1:	moveq	#-1,d0
.r2:	move.w	d0,-(sp)
	addq.l	#2,a0
	dbf	d5,.right
	moveq	#0,d3			; and left of the last one
	move.w	d6,d5
.left:	move.w	-(a0),d0
	tst.w	d3
	bne.b	.l1
	bsr.b	.smear_left
	move.w	d0,d3
	bra.b	.l2
.l1:	moveq	#-1,d0
.l2:	and.w	(sp)+,d0
	move.w	d0,(a0)
	dbf	d5,.left
	move.l	a3,a0
	move.w	d6,d5
.u:	move.l	(a0)+,(a1)+
	dbf	d5,.u
	lea	MO_HALF(a3),a0
	move.w	d6,d5
.l:	move.l	(a0)+,(a1)+
	dbf	d5,.l
	lea	ST_LINE(a3),a3
	dbf	d7,.row
	move.w	#-1,(a1)+
	jmp	Intro_h0_6F6
; all bits right (left) of the highest (lowest) set one.  Changes d0-d2.
.smear_right:
	moveq	#1,d2
.sr:	move.w	d0,d1
	lsr.w	d2,d1
	or.w	d1,d0
	add.w	d2,d2
	cmp.w	#16,d2
	blo.b	.sr
	rts
.smear_left:
	moveq	#1,d2
.sl:	move.w	d0,d1
	lsl.w	d2,d1
	or.w	d1,d0
	add.w	d2,d2
	cmp.w	#16,d2
	blo.b	.sl
	rts

; Object_put -- K3 at $1472 (also from $1464): the picture with mask a0 at
; d0/d1, d6 words wide, d7 rows, into the drawing screen.  Per row its mask
; words, upper dots, lower dots; the flames (hunk 4) are that since the
; build.  Covered: mulu #160,d1; lsr.w #3,d0.
Object_put:
	move.l	a0,a3
	mulu	#ST_LINE,d1
	lsr.w	#4,d0
	lsl.w	#2,d0
	add.w	d0,d1
	move.l	Intro_h5_18,d0
	bsr	Target_of
	add.l	d1,a1
	lea	Double_table,a2
	move.w	d6,d5
	add.w	d5,d5			; bytes of the mask
	subq.w	#1,d6
	subq.w	#1,d7
.row:	lea	0(a3,d5.w),a4		; upper dots
	lea	0(a4,d5.w),a5
	add.w	d5,a5			; lower dots
	move.l	a1,a0
	move.w	d6,d4
.g:	move.w	(a3)+,d0
	beq.b	.free
	cmp.w	#-1,d0
	beq.b	.full
	bsr	Word_double
	not.l	d3
	move.l	(a0),d1
	and.l	d3,d1
	or.l	(a4)+,d1
	and.l	MO_HALF(a0),d3
	or.l	(a5)+,d3
	move.l	d3,MO_HALF(a0)
	move.l	d1,(a0)+
	dbf	d4,.g
	bra.b	.next
.full:	move.l	(a5)+,MO_HALF(a0)
	move.l	(a4)+,(a0)+
	dbf	d4,.g
	bra.b	.next
.free:	addq.l	#4,a4
	addq.l	#4,a5
	addq.l	#4,a0
	dbf	d4,.g
.next:	move.l	a5,a3
	lea	ST_LINE(a1),a1
	dbf	d7,.row
	rts

; ***************************************************************************
; Twinlake
;
; Twinlake_begin -- K3 at $972 to $A24: Thalion unpacks the frame, copies it
; into both screens and writes the name (big font, 90/203).  It is dark
; here.  Covered: lea Intro_h2,a0.
; ***************************************************************************
Twinlake_begin:
	sf	Space_scene
	moveq	#WINDOW_TWINLAKE,d0	; its name whole, more of the picture
	bsr	Window_next
	bsr	Both_black
	move.l	Target_a,a1
	bsr.b	.one
	move.l	Target_b,a1
	bsr.b	.one
	jmp	Intro_h0_A24
.one:	lea	Twinlake_picture,a0
	move.w	#200,d1
	bsr	Rows_copy
	move.l	Intro_h0_9EC+2,a0	; the name, as Thalion's lea at $9EC has it
	move.w	#90,d0
	move.w	#203,d1
	bra	Text_into

; Anim_eor -- K3 at $169C in Thalion's $165E: the unpacked frame (5:$12206)
; EOR into the drawing screen, rows 7-183, x 32-287.  Per row 32 bits, one
; per 8 pixels; a set bit takes a long, upper dots and lower dots
; (tools/intro_mo_data.py).  Covered: movea.l Intro_h5_12206,a0.
Anim_eor:
	bsr	Switch_wait
	move.l	Intro_h5_18,d0
	bsr	Target_of
	lea	7*ST_LINE+8(a1),a1
	move.l	Intro_h5_12206,a0
	move.w	#177-1,d7
.row:	move.l	(a0)+,d0
	beq.b	.next
	move.l	a1,a2
.byte:	add.l	d0,d0
	bcc.b	.n
	move.w	(a0)+,d1
	eor.w	d1,(a2)
	move.w	(a0)+,d1
	eor.w	d1,MO_HALF(a2)
.n:	addq.l	#2,a2
	tst.l	d0
	bne.b	.byte			; the rest of the row is unchanged
.next:	lea	ST_LINE(a1),a1
	dbf	d7,.row
	rts

; Copy_shown_hidden -- K3 at $12C0, the whole routine: the same rows and
; columns from the shown screen into the hidden one.  Covered: movea.l
; Intro_h5_20,a0.
Copy_shown_hidden:
	movem.l	a5-a6,-(sp)
	move.l	Intro_h5_1C,d0
	bsr	Target_of
	move.l	a1,a0
	move.l	Intro_h5_20,d0
	bsr	Target_of
	exg	a0,a1
	lea	7*ST_LINE+8(a0),a0
	lea	7*ST_LINE+8(a1),a1
	bsr	Switch_wait
	move.w	#177-1,d7
.row:	movem.l	(a0)+,d0-d6/a2		; 2 x 32 bytes upper dots
	movem.l	d0-d6/a2,(a1)
	movem.l	(a0)+,d0-d6/a2
	movem.l	d0-d6/a2,32(a1)
	lea	MO_HALF-64(a0),a0
	movem.l	(a0)+,d0-d6/a2		; lower dots
	movem.l	d0-d6/a2,MO_HALF(a1)
	movem.l	(a0)+,d0-d6/a2
	movem.l	d0-d6/a2,MO_HALF+32(a1)
	lea	MO_HALF-64(a0),a0
	lea	ST_LINE(a1),a1
	dbf	d7,.row
	movem.l	(sp)+,a5-a6
	rts

; ***************************************************************************
; Meteor_begin -- K3 at $AD4: the meteors and the cities, 200 rows.  Dark
; here.  Covered: move.w #200,d0; moveq #4,d1.
; ***************************************************************************
Meteor_begin:
	SCENE	4
	bsr	Both_black
	bsr	Window_none
	move.l	#Zoom_dots_meteor,Zoom_dots
	move.w	#200,d0
	moveq	#4,d1
	jmp	Intro_h0_ADA

; ***************************************************************************
; The clouds
;
; Clouds_begin -- K3 at $D00, where every way to the clouds and the menu
; passes (also the click: any scene can be on): dark.  Covered: move.w
; #256,d0; moveq #4,d1.
; ***************************************************************************
Clouds_begin:
	SCENE	5
	sf	Logo_phase
	sf	Space_scene
	sf	Menu_scene
	bsr	Dark_on
	bsr	Window_menu		; the island and the menu text
	move.w	#256,d0
	moveq	#4,d1
	jmp	Intro_h0_D06

; Menu_picture_skip -- K3 at $D4A to $D6C: Thalion unpacks the menu picture;
; ours is ready.  Covered: lea Intro_h2_1954,a0.
Menu_picture_skip:
	jmp	Intro_h0_D6C

; Clouds_background -- K3 at $D74 to $D94 (the click, or a save game: no
; clouds): the menu picture into both screens.
Clouds_background:
	lea	Menu_picture,a0
	bsr	Both_picture
	jmp	Intro_h0_D94

; Clouds_fill -- K3 at $DA2 to $DBC: both screens in colour 15, black.
Clouds_fill:
	bsr	Both_black
	jmp	Intro_h0_DBC

; Clouds_column -- K3 at $1270, the whole routine: Clouds_draw takes what the
; clouds leave free of the menu picture itself (CLOUDS_ST.S), so here only
; the wait until the drawing screen is no longer shown.  All registers but a6
; are preserved.  Covered: movea.l Intro_h5_12206,a0.
Clouds_column:
	bsr	Switch_wait
	lea	Amiga_register,a6
	rts

; ***************************************************************************
; The menu
;
; Menu_hold -- K3 at $F4E: the clouds are open.  The menu picture into both
; screens (the shown one holds it already).  Covered: move.l
; #Intro_h6_C8C0,d0.
; Menu_begin -- K3 at $FB2 to $FC8: Thalion copies its screens.
; ***************************************************************************
Menu_hold:
	SCENE	6
	bsr	Switch_wait
	lea	Menu_picture,a0
	bsr	Both_picture
	bsr	Window_menu
	st	Menu_scene
	move.l	#Intro_h6_C8C0,d0
	jmp	Intro_h0_F54
Menu_begin:
	SCENE	7
	jmp	Intro_h0_FC8

; Text_blit -- K3 at $29FC, the whole routine: the text a0 at d0/d1 in colour
; d2 into the drawing screen: the lines before the clouds (1), white; in the
; menu an entry (31), grey, or the highlighted one (30), which pulses on the
; picture darkened (Menu_pulse).  Covered: movem.w d0-d2,-(sp); the first
; word of movea.l Intro_h5_1220A,a1.
Text_blit:
	movem.l	d0-d7/a0-a6,-(sp)
	addq.w	#1,Shown_busy
	bsr	Pointer_remove
	tst.b	Menu_scene
	beq.b	.put
	sf	Pulse_on		; 31 is also the end of the last highlight
	move.w	#GREY_TEXT,Text_level
	cmp.w	#30,d2
	bne.b	.put
	bsr	Pulse_want
	move.w	d2,Text_level
	move.w	d2,Pulse_level
	st	Text_hot
.put:	move.l	d0,-(sp)
	move.l	Intro_h5_18,d0
	bsr	Target_of
	move.l	(sp)+,d0
	bsr.b	Text_into
	move.b	Text_hot,Pulse_on
	sf	Text_hot
	move.w	#16,Text_level
	subq.w	#1,Shown_busy
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ***************************************************************************
; Text_into -- the text a0 in Thalion's big font ($2ADA: 22 rows) at d0/d1
; into our screen a1: the letters in the grey Text_level (16 = white) with a
; black rim of two pixels; with Text_hot (the highlighted entry) the picture
; round it darkened (Text_dim).  In the menu over the menu picture, not over
; what stood there (Menu_scene), TX_BAND rows more above and below.
; The rows are put together on the side (Text_rows), then copied, so nothing
; flickers.  Text_plane: one bit a pixel, TX_LINE bytes a row, its row 1 is
; three rows above the text, rows 0 and TX_ROWS+1 stay empty.  Pulse_ink:
; the letters as dots, for Menu_pulse.
;   All registers are preserved.
; ***************************************************************************
TX_LINE		equ	44		; 20 words, room for the font's last long
TX_ROWS		equ	28		; rows put together: 3 above, 22, 3 below
TX_BAND		equ	3		; more in the menu; its entries are 30 apart
TX_ALL		equ	TX_ROWS+2*TX_BAND
GREY_TEXT	equ	11		; dots of 16 white: an entry, the pulse's low

Text_into:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a1,a6
	move.w	d1,d7
	move.w	d1,Text_line
	subq.w	#3,d7
	mulu	#ST_LINE,d7
	add.l	d7,a6			; the first row in the screen
	lea	Text_plane,a1
	move.w	#(TX_ROWS+2)*TX_LINE/4-1,d2
.c:	clr.l	(a1)+
	dbf	d2,.c
	movem.l	d0/d7/a6,-(sp)
	lea	Text_plane+4*TX_LINE,a1
	moveq	#0,d1
	move.w	#TX_LINE,d4
	jsr	Intro_h0_2ADA		; d6 = x behind the text
	movem.l	(sp)+,d0/d7/a6
	; what lies under the text
	move.l	a6,a0
	lea	Text_rows+TX_BAND*ST_LINE,a1
	move.w	#TX_ROWS,d1
	tst.b	Menu_scene
	beq.b	.under
	lea	Menu_picture-TX_BAND*ST_LINE,a0
	add.l	d7,a0
	lea	Text_rows,a1
	move.w	#TX_ALL,d1
.under:	bsr	Rows_copy
	tst.b	Text_hot
	beq.b	.ink
	bsr	Text_dim
	lsr.w	#4,d0			; the longs with letters, for the pulse
	add.w	#15,d6
	lsr.w	#4,d6
	cmp.w	#MO_HALF/4-1,d6
	bls.b	.last
	moveq	#MO_HALF/4-1,d6
.last:	sub.w	d0,d6
	move.w	d6,Pulse_longs
	lsl.w	#2,d0
	move.w	d0,Pulse_first
	; twice black round what is set, a pixel each time
.ink:	lea	Text_plane+TX_LINE,a0
	lea	Text_wide+TX_LINE,a1
	move.w	#TX_ROWS-1,d7
.wide:	moveq	#0,d4
	bsr	.near
	move.w	d0,d4
	moveq	#AMIGA_ROW/2-1,d6
.ww:	bsr	.rim
	move.w	d2,(a1)+
	dbf	d6,.ww
	lea	TX_LINE-AMIGA_ROW(a0),a0
	lea	TX_LINE-AMIGA_ROW(a1),a1
	dbf	d7,.wide
	; then each row: black there, the grey's dots in what is set
	lea	Text_wide+TX_LINE,a0
	lea	Text_plane+TX_LINE,a3
	lea	Text_rows+TX_BAND*ST_LINE,a1
	lea	Pulse_ink,a4
	lea	Double_table,a2
	move.w	#TX_ROWS-1,d7
.row:	move.w	Text_line,d0		; the row on the screen: Text_line - 3
	add.w	d7,d0			; + 27 - d7, odd as Text_line + d7
	and.w	#1,d0
	move.w	Text_level,d1
	add.w	d1,d1
	add.w	d1,d0
	lsl.w	#3,d0
	lea	Grey_dots,a5
	add.w	d0,a5
	move.l	(a5)+,d5		; upper dots of the grey
	move.l	(a5),a5			; lower dots
	moveq	#0,d4
	bsr	.near
	move.w	d0,d4
	moveq	#AMIGA_ROW/2-1,d6
.w:	bsr	.rim
	moveq	#0,d3
	move.w	d2,d0
	beq.b	.none
	bsr	Word_double
	not.l	d3
	and.l	d3,(a1)
	and.l	d3,MO_HALF(a1)
	move.w	(a3),d0
	bsr	Word_double
	move.l	d3,d0
	and.l	d5,d0
	or.l	d0,(a1)
	move.l	a5,d0
	and.l	d3,d0
	or.l	d0,MO_HALF(a1)
.none:	move.l	d3,(a4)+
	addq.l	#2,a3
	addq.l	#4,a1
	dbf	d6,.w
	lea	TX_LINE-AMIGA_ROW(a0),a0
	lea	TX_LINE-AMIGA_ROW(a3),a3
	lea	MO_HALF(a1),a1
	dbf	d7,.row
	lea	3*ST_LINE(a6),a1
	move.l	a1,Pulse_place		; the text's first row
	lea	Text_rows+TX_BAND*ST_LINE,a0
	move.l	a6,a1
	move.w	#TX_ROWS,d1
	tst.b	Menu_scene
	beq.b	.show
	lea	Text_rows,a0
	lea	-TX_BAND*ST_LINE(a1),a1
	move.w	#TX_ALL,d1
.show:	bsr	Rows_copy
	movem.l	(sp)+,d0-d7/a0-a6
	rts
; .near -- d0 = the word a0 with the rows above and below.
.near:	move.w	-TX_LINE(a0),d0
	or.w	(a0),d0
	or.w	TX_LINE(a0),d0
	rts
; .rim -- d2 = the word a0 with its eight neighbours, a0 on to the next;
; d4 = .near of the word before (high) and of this one (low), moved on too.
; Changes d0-d1.
.rim:	addq.l	#2,a0
	bsr	.near			; the next word
	move.l	d4,d1
	lsr.l	#1,d1			; from the left
	move.l	d4,d2
	swap	d2
	move.w	d0,d2
	add.l	d2,d2			; from the right
	swap	d2
	or.w	d1,d2
	or.w	d4,d2
	swap	d4
	move.w	d0,d4
	rts

; ***************************************************************************
; Text_dim -- the TX_ALL rows in Text_rows darker round the text from x d0 to
; d6: TX_DIMS boxes, each a row smaller above and below and four pixels left
; and right, with fewer of 16 dots left.  Dim_masks: per box four dot rows
; (the rows & 3 of Grey_dots), the boxes outside it in; before the first one
; a set of ones.
;   All registers are preserved.
; ***************************************************************************
TX_DIMS		equ	5
DIM_SIDE	equ	26		; pixels of the first box beside the text
DIM_SET		equ	4*MO_HALF

Text_dim:
	movem.l	d0-d7/a0-a3,-(sp)
	lea	Dim_masks,a1
	moveq	#-1,d2
	moveq	#DIM_SET/4-1,d1
.ones:	move.l	d2,(a1)+
	dbf	d1,.ones
	add.w	d0,d0
	sub.w	#2*DIM_SIDE,d0		; first dot of the box
	add.w	d6,d6
	add.w	#2*DIM_SIDE,d6		; behind its last one
	lea	Dim_levels,a2
	moveq	#TX_DIMS-1,d7
.box:	move.l	(a2)+,a3		; the grey's four dot rows
	moveq	#0,d1			; dot of the long
	moveq	#MO_HALF/4-1,d5
.long:	moveq	#-1,d3			; the box in this long
	move.w	d0,d2
	sub.w	d1,d2
	ble.b	.right
	cmp.w	#32,d2
	bhs.b	.none
	lsr.l	d2,d3
.right:	move.w	d6,d2
	sub.w	d1,d2
	ble.b	.none
	cmp.w	#32,d2
	bhs.b	.set
	moveq	#-1,d4
	lsr.l	d2,d4
	not.l	d4
	and.l	d4,d3
	bra.b	.set
.none:	moveq	#0,d3
.set:	not.l	d3
OFF	set	0
	rept	4
	move.l	OFF(a3),d2
	or.l	d3,d2
	and.l	OFF*MO_HALF/4-DIM_SET(a1),d2
	move.l	d2,OFF*MO_HALF/4(a1)
OFF	set	OFF+4
	endr
	addq.l	#4,a1
	add.w	#32,d1
	dbf	d5,.long
	lea	DIM_SET-MO_HALF(a1),a1
	addq.w	#2*4,d0
	subq.w	#2*4,d6
	dbf	d7,.box
	; each row through the innermost box it lies in
	lea	Text_rows,a1
	moveq	#0,d5
.row:	moveq	#TX_ALL-1,d0
	sub.w	d5,d0
	cmp.w	d5,d0
	bls.b	.near
	move.w	d5,d0
.near:	cmp.w	#TX_DIMS-1,d0
	bls.b	.in
	moveq	#TX_DIMS-1,d0
.in:	mulu	#DIM_SET,d0
	lea	Dim_masks+DIM_SET,a0
	add.w	d0,a0
	move.w	Text_line,d0		; six rows below this one's
	add.w	d5,d0
	and.w	#1,d0
	beq.b	.even
	lea	2*MO_HALF(a0),a0
.even:	moveq	#ST_LINE/4-1,d7
.w:	move.l	(a0)+,d0
	and.l	d0,(a1)+
	dbf	d7,.w
	addq.w	#1,d5
	cmp.w	#TX_ALL,d5
	blo.b	.row
	movem.l	(sp)+,d0-d7/a0-a3
	rts

; ***************************************************************************
; Menu_pulse -- the highlighted entry pulses with Thalion's colour 30, which
; Thalion's VBL steps through its table ($2780, every 4 VBL): only the dots of
; the letters that change with the grey.  From Vbl_end_hook, the pointer off.
; Pulse_want -- d2 = the grey for that colour, GREY_TEXT to 16: its light, 3 x
; red + 6 x green + blue, is 15 to 139 in Thalion's table, 25 a step.
; Menu_pulse changes d0-d7/a0-a1, Pulse_want d2 only.
; ***************************************************************************
Menu_pulse:
	tst.b	Pulse_on
	beq.b	.out
	tst.l	Intro_h5_12174		; a click ended it, the fade comes
	beq.b	.out
	bsr	Pulse_want
	move.w	Pulse_level,d1
	cmp.w	d1,d2
	beq.b	.out
	move.w	d2,Pulse_level
	lea	Grey_dots,a0
	lsl.w	#4,d1
	movem.l	0(a0,d1.w),d4-d7
	lsl.w	#4,d2
	add.w	d2,a0
	move.l	(a0)+,d0
	eor.l	d0,d4
	move.l	(a0)+,d0
	eor.l	d0,d5
	move.l	(a0)+,d0
	eor.l	d0,d6
	move.l	(a0)+,d0
	eor.l	d0,d7
	btst	#0,Text_line+1
	beq.b	.even
	exg	d4,d6
	exg	d5,d7
.even:	lea	Pulse_ink+3*MO_HALF,a0
	move.l	Pulse_place,a1
	add.w	Pulse_first,a0
	add.w	Pulse_first,a1
	moveq	#22-1,d3
.row:	move.l	d4,d0
	bsr.b	.dots
	move.l	d5,d0
	bsr.b	.dots
	lea	MO_HALF(a0),a0
	exg	d4,d6
	exg	d5,d7
	dbf	d3,.row
.out:	rts
; .dots -- the dots d0 of the letters' row a0 changed in the dot row a1; a1 on.
; Changes d1-d2.
.dots:	beq.b	.same
	movem.l	a0-a1,-(sp)
	move.w	Pulse_longs,d2
.w:	move.l	(a0)+,d1
	beq.b	.gap
	and.l	d0,d1
	eor.l	d1,(a1)
.gap:	addq.l	#4,a1
	dbf	d2,.w
	movem.l	(sp)+,a0-a1
.same:	lea	MO_HALF(a1),a1
	rts

Pulse_want:
	movem.l	d0-d1,-(sp)
	move.w	Intro_h5_12202,d0
	moveq	#15,d2
	and.w	d0,d2			; blue
	lsr.w	#4,d0
	moveq	#15,d1
	and.w	d0,d1			; green
	mulu	#6,d1
	add.w	d1,d2
	lsr.w	#4,d0
	and.w	#15,d0			; red
	mulu	#3,d0
	add.w	d2,d0
	moveq	#GREY_TEXT,d2
.step:	sub.w	#25,d0
	cmp.w	#3,d0
	blt.b	.out
	addq.w	#1,d2
	cmp.w	#16,d2
	blo.b	.step
.out:	movem.l	(sp)+,d0-d1
	rts

; ***************************************************************************
; Vbl_end_hook -- K3 at $2824, the end of Thalion's VBL: the pointer of the
; menu, under it the pulse.  Thalion saved all registers; then the replaced
; tst.w Intro_h5_12148.
; ***************************************************************************
Vbl_end_hook:
	tst.w	Intro_h5_12170		; Thalion's pointer runs
	beq.b	.out
	tst.b	Menu_scene
	beq.b	.out
	tst.w	Shown_busy
	bne.b	.out
	bsr	Pointer_remove
	bsr	Menu_pulse
	bsr.b	Pointer_draw
.out:	tst.w	Intro_h5_12148
	jmp	Intro_h0_282A

; Pointer_draw -- Thalion's sword (tools/intro_mo_data.py: a mask with a rim,
; its dots) at 5:$12168/$1216A into the screen shown, what lay there kept.
; Pointer_remove -- that back.  32 dot rows of two longs.  The VBL is held
; off, both change the same.
;   Pointer_draw changes d0-d7/a0-a3; Pointer_remove nothing.
PT_ROWS		equ	32
Pointer_draw:
	move.w	Intro_h5_1216A,d1
	move.w	d1,Pointer_line		; Mouse_vector keeps it in the window
	move.l	Intro_h5_20,d0
	bsr	Target_of
	mulu	#ST_LINE,d1
	add.l	d1,a1
	move.w	Intro_h5_12168,d0
	moveq	#15,d6
	and.w	d0,d6
	add.w	d6,d6			; dots to the right
	moveq	#32,d5
	sub.w	d6,d5
	lsr.w	#4,d0
	lsl.w	#2,d0
	add.w	d0,a1
	move.l	a1,Pointer_place
	lea	Pointer_dots,a0
	lea	Pointer_saved,a3
	moveq	#PT_ROWS-1,d7
.row:	move.l	(a1),(a3)+
	move.l	4(a1),(a3)+
	move.l	(a0)+,d0		; the mask
	move.l	(a0)+,d2		; the dots
	move.l	d0,d1
	lsr.l	d6,d0
	lsl.l	d5,d1
	not.l	d0
	not.l	d1
	move.l	d2,d3
	lsr.l	d6,d2
	lsl.l	d5,d3
	and.l	(a1),d0
	or.l	d2,d0
	move.l	d0,(a1)
	and.l	4(a1),d1
	or.l	d3,d1
	move.l	d1,4(a1)
	lea	MO_HALF(a1),a1
	dbf	d7,.row
	st	Pointer_on_screen
	rts

Pointer_remove:
	movem.l	d7/a0-a1,-(sp)
	move.w	sr,-(sp)
	or.w	#$0400,sr
	tst.b	Pointer_on_screen
	beq.b	.out
	sf	Pointer_on_screen
	lea	Pointer_saved,a0
	move.l	Pointer_place,a1
	moveq	#PT_ROWS-1,d7
.row:	move.l	(a0)+,(a1)
	move.l	(a0)+,4(a1)
	lea	MO_HALF(a1),a1
	dbf	d7,.row
.out:	move.w	(sp)+,sr
	movem.l	(sp)+,d7/a0-a1
	rts

	SECTION	Intro_data,data
; Star_dots -- pixel n from the right of 16: its two dots
Star_dots:
DOTS	set	3
	rept	16
	dc.l	DOTS
DOTS	set	DOTS<<2
	endr
Zoom_dots:		dc.l	Zoom_dots_space	; ZOOM_MO.S: this scene's
Dim_levels:		dc.l	Grey_dots+13*16,Grey_dots+10*16,Grey_dots+7*16
			dc.l	Grey_dots+4*16,Grey_dots+2*16
Text_level:		dc.w	16	; Text_into: dots of 16 white in the letters

	SECTION	Intro_bss,bss
	cnop	0,4
Fade_screen:		ds.l	1	; the picture faded, or black
Target_a:		ds.l	1	; our screen for Thalion's at 6:$C0
Target_b:		ds.l	1	; and for the other one
Base_now:		ds.l	1	; line 0 of the picture shown
Switch_vbl:		ds.l	1	; Vbl_count at the last Intro_switch
Pointer_place:		ds.l	1
Pointer_saved:		ds.l	2*PT_ROWS
Fade_level:		ds.w	1	; what Fade_screen holds
Logo_level:		ds.w	1	; what is left of the logo
Shown_busy:		ds.w	1	; the main flow writes the screen shown
Credits_new:		ds.b	2	; per screen: the text is not in it yet
Credits_level:		ds.w	2	; per screen: the level it shows
Credits_text:		ds.b	CREDITS_ROWS*AMIGA_ROW
Fade_shown:		ds.b	1
Logo_phase:		ds.b	1
Space_scene:		ds.b	1
Menu_scene:		ds.b	1
Text_hot:		ds.b	1	; Text_into: the highlighted entry
Pulse_on:		ds.b	1	; it stands, Menu_pulse may
Pointer_on_screen:	ds.b	1
	even
Stars_a:		ds.w	1	; count, the stars
			ds.b	LOGO_STARS*MS_SIZE
Stars_b:		ds.w	1
			ds.b	LOGO_STARS*MS_SIZE
Star_offsets:		ds.w	200*100
Mono_stars:		ds.w	1+3*STARS_MAX	; count; place, long of dots
Text_plane:		ds.b	(TX_ROWS+2)*TX_LINE
Text_wide:		ds.b	(TX_ROWS+2)*TX_LINE	; with its first rim
	cnop	0,4
Text_rows:		ds.b	TX_ALL*ST_LINE
Pulse_ink:		ds.b	TX_ROWS*MO_HALF	; the letters, a dot row a row
Dim_masks:		ds.b	(1+TX_DIMS)*DIM_SET
Pulse_place:		ds.l	1	; the letters' first row on the screen
Pulse_level:		ds.w	1	; the grey they have there
Pulse_first:		ds.w	1	; from this byte of a dot row on,
Pulse_longs:		ds.w	1	; so many longs - 1
Text_line:		ds.w	1	; Text_into: d1
Screens_memory:		ds.b	(FADE_LINES+TARGET_MARGIN)*ST_LINE+2*MO_SCREEN+256
	SECTION	Intro_code,code
