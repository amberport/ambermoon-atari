; ***************************************************************************
; CLOUDS_ST.S -- our clouds before the menu on the ST (K3,
; tools/intro_st_program.py).  No SECTION of its own: it lies in the code
; of INTRO_ST.S.
;
; Thalion's cloud loop ($DD2-$F32) draws per frame two columns of the menu
; picture (Clouds_column) and then four clouds with the blitter ($4E2A):
; the left one (hunk 4 $1BF88) at x and the right one ($1E288) at 208 - x,
; each at y = 0 and y = 128; x goes from 80 to -169, a pixel a frame, at
; least 2 VBL each.  A cloud is 7 words wide and 128 lines high.
;
; For the intros goal 1 may give way at bottlenecks (user, 2026-10-04; for
; the clouds 2026-10-29, faster 2026-12-22).  **Only what changes is
; drawn.**  A screen drawn again holds the clouds two pixels nearer to the
; middle, and most of a cloud is colour 15, as is what lies outside it.
; tools/intro_clouds.py works out at build time which groups of 16 pixels
; change, per cloud, shift and column, as vertical runs, with the pixels in
; the screen's format; what a cloud leaves free comes from the menu picture
; in the same run, so Clouds_column has nothing to copy.  While the clouds
; overlap, and in the first three frames, a list per frame puts right what
; the two lists alone get wrong (Cloud_fixes).  The tool checks every frame
; against the clouds put over the menu picture.  Rows the screen does not
; show get nothing (the ST_LINES of the target; mono: the window's).
;
; DEVIATION (goals 1 and 2) D3: the clouds drawn by our code from lists
; made at build time.
; ***************************************************************************

CL_COLUMNS	equ	9		; columns of 16 pixels in a cloud's lists
CL_LISTS	equ	CL_COLUMNS*CLOUD_PARTS*4	; bytes of Cloud_lists a shift
CL_LOWER	equ	128*ST_LINE	; the lower clouds
CL_START	equ	80		; Thalion's first x
	ifd	ZIEL_MONO
CL_GROUP	equ	4		; bytes of a group: upper dots,
CL_HALF		equ	MO_HALF		; and from it to the lower dots
CL_SOLID	equ	0		; colour 15
CL_MENU		equ	Menu_picture
	else
CL_GROUP	equ	8		; planes 0-1,
CL_HALF		equ	4		; planes 2-3
CL_SOLID	equ	-1
CL_MENU		equ	Menu_st
	endc

; ***************************************************************************
; Clouds_draw -- K3 at $E3A, where Thalion's four cloud blits begin (up to
; $EB2): the four clouds into the target of the drawing screen
; (Intro_h5_18), once the Shifter no longer shows it (mono: Clouds_column
; has waited).  Outside the table Thalion's way.
; Thalion uses no register from here on; a6 = Amiga_register as Thalion's
; blits leave it.  Covered: lea Intro_h4_1BF88,a0.
; ***************************************************************************
Clouds_draw:
	movem.l	d0-d7/a0-a5,-(sp)
	ifd	ZIEL_MONO
	move.l	Intro_h5_18,d0
	bsr	Target_of
	move.l	a1,d6
	else
	move.l	Intro_h5_18,d0
	bsr	Screen_find
	beq	.thalion
	cmp.w	#4,SC_PLANES(a5)
	bne	.thalion
	bsr	Target_free
	moveq	#0,d0			; first: the buffer rows do not hold
	move.w	SC_ROWS(a5),d1
	bsr	Rows_invalid
	move.l	SC_TARGET(a5),d6
	endc
	lea	Cloud_end,a5
	moveq	#CL_SOLID,d7
	move.w	Intro_h5_12140,d0	; x of the left cloud
	lea	Cloud_lists,a6
	moveq	#0,d5			; its first column: that of x
	bsr.b	Cloud_put
	move.w	#208,d0			; the right one
	sub.w	Intro_h5_12140,d0
	lea	Cloud_lists+16*CL_LISTS,a6
	moveq	#-1,d5			; the column before that of x
	bsr.b	Cloud_put
	moveq	#CL_START,d0
	sub.w	Intro_h5_12140,d0	; the frame
	cmp.w	#CLOUD_FIXED,d0
	bhs.b	.done
	add.w	d0,d0
	add.w	d0,d0
	lea	Cloud_fixes,a6
	move.l	0(a6,d0.w),a6
	bra.b	.fixes
.fix:	move.l	d0,a1
	move.l	d0,a4
	add.l	d6,a1
	add.l	#CL_MENU,a4
	move.l	(a6)+,d0
	bsr	Cloud_runs
.fixes:	move.l	(a6)+,d0
	bpl.b	.fix
.done:	movem.l	(sp)+,d0-d7/a0-a5
	lea	Amiga_register,a6
	jmp	Intro_h0_EB2
	ifnd	ZIEL_MONO
.thalion:
	movem.l	(sp)+,d0-d7/a0-a5
	lea	Intro_h4_1BF88,a0
	jmp	Intro_h0_E40
	endc

; Cloud_put -- a cloud, upper and lower: d0.w = x (may lie left of or beyond
; the screen), a6 = its lists, d5.w = 0 or -1: its first column from that of
; x, d6 = line 0 of the screen, d7 and a5 as Cloud_runs wants them.
;   Changes d0-d5/a0-a4/a6.
Cloud_put:
	moveq	#15,d1
	and.w	d0,d1			; shift
	mulu.w	#CL_LISTS,d1
	add.l	d1,a6
	asr.w	#4,d0
	add.w	d0,d5			; column on the screen, may be < 0
	move.w	d5,d0
	muls.w	#CL_GROUP,d0
	move.l	d0,a1
	move.l	d0,a4
	add.l	d6,a1
	add.l	#CL_MENU,a4
	moveq	#CL_COLUMNS-1,d4
.column:
	cmp.w	#AMIGA_ROW/2,d5
	bhs.b	.next			; beside the screen
	ifd	ZIEL_MONO
	move.l	4(a6),d0		; the parts the window shows
	bsr.b	Cloud_runs
	move.l	8(a6),d0
	bsr.b	Cloud_runs
	lea	CL_LOWER(a1),a1
	lea	CL_LOWER(a4),a4
	move.l	(a6),d0
	bsr.b	Cloud_runs
	move.l	4(a6),d0
	bsr.b	Cloud_runs
	else
	move.l	(a6),d0
	bsr.b	Cloud_runs
	move.l	4(a6),d0		; rows 120-127: only the upper cloud
	bsr.b	Cloud_runs
	lea	CL_LOWER(a1),a1
	lea	CL_LOWER(a4),a4
	move.l	(a6),d0
	bsr.b	Cloud_runs
	endc
	lea	-CL_LOWER(a1),a1
	lea	-CL_LOWER(a4),a4
.next:	addq.l	#CL_GROUP,a1
	addq.l	#CL_GROUP,a4
	addq.w	#1,d5
	lea	CLOUD_PARTS*4(a6),a6
	dbf	d4,.column
	rts

; ***************************************************************************
; Cloud_runs -- the runs of the list d0.l (offset in Cloud_data): a1 = the
; group in row 0 on the screen, a4 = the same in the menu picture, a5 =
; Cloud_end, d7.l = CL_SOLID.  A run: a word, the place in the code below
; (0: the end); a word, what its first row's address needs; the data.
; The code of a kind is unrolled for 128 rows and entered so that the run's
; last row is the 128th.  Its size is the tool's (CODE, UNROLLED, CL_BIAS in
; intro_clouds.py); the displacements begin at CL_BIAS, never 0, so that
; every row's code has the same length.
;   Changes d0-d3/a0/a2-a3.
; ***************************************************************************
CL_BIAS		equ	2

Cloud_runs:
	lea	Cloud_data,a0
	add.l	d0,a0
Cloud_next:
	move.w	(a0)+,d0
	move.w	(a0)+,d1
	lea	0(a1,d1.w),a2
	lea	0(a4,d1.w),a3
	jmp	0(a5,d0.w)

Cloud_end:
	rts
Cloud_full:				; two longs a row
CL_AT	set	CL_BIAS
	rept	128
	move.l	(a0)+,CL_AT(a2)
	move.l	(a0)+,CL_AT+CL_HALF(a2)
CL_AT	set	CL_AT+ST_LINE
	endr
	bra.w	Cloud_next
Cloud_edge:				; ~mask, two longs, over the menu picture
CL_AT	set	CL_BIAS
	rept	128
	move.l	(a0)+,d2
	move.l	CL_AT(a3),d3
	and.l	d2,d3
	or.l	(a0)+,d3
	move.l	d3,CL_AT(a2)
	and.l	CL_AT+CL_HALF(a3),d2
	or.l	(a0)+,d2
	move.l	d2,CL_AT+CL_HALF(a2)
CL_AT	set	CL_AT+ST_LINE
	endr
	bra.w	Cloud_next
Cloud_menu:				; the menu picture
CL_AT	set	CL_BIAS
	rept	128
	move.l	CL_AT(a3),CL_AT(a2)
	move.l	CL_AT+CL_HALF(a3),CL_AT+CL_HALF(a2)
CL_AT	set	CL_AT+ST_LINE
	endr
	bra.w	Cloud_next
Cloud_solid:				; colour 15
CL_AT	set	CL_BIAS
	rept	128
	move.l	d7,CL_AT(a2)
	move.l	d7,CL_AT+CL_HALF(a2)
CL_AT	set	CL_AT+ST_LINE
	endr
	bra.w	Cloud_next
Cloud_code_end:
	; the sizes the tool reckons with (its jump())
	ifne	(Cloud_edge-Cloud_full)-(128*8+4)
	fail	"Cloud_full: not the size intro_clouds.py reckons with"
	endc
	ifne	(Cloud_menu-Cloud_edge)-(128*24+4)
	fail	"Cloud_edge: not the size intro_clouds.py reckons with"
	endc
	ifne	(Cloud_solid-Cloud_menu)-(128*12+4)
	fail	"Cloud_menu: not the size intro_clouds.py reckons with"
	endc
	ifne	(Cloud_code_end-Cloud_solid)-(128*8+4)
	fail	"Cloud_solid: not the size intro_clouds.py reckons with"
	endc

	ifnd	ZIEL_MONO
; ***************************************************************************
; Menu_st_convert -- the unpacked menu picture (Intro_h5_12206, Thalion's
; format, 4 planes row by row) into Menu_st in ST format, ST_LINES rows,
; once per clouds scene (Clouds_column; Clouds_begin clears Menu_st_ready).
; Clouds_column then copies whole groups.
;   All registers are preserved.
; ***************************************************************************
Menu_st_convert:
	movem.l	d6-d7/a0-a3,-(sp)
	move.l	Intro_h5_12206,a0
	lea	Menu_st,a1
	move.w	#ST_LINES-1,d7
.row:	move.l	a0,a2
	moveq	#AMIGA_ROW/2-1,d6
.w:	move.w	(a2),(a1)+
	move.w	AMIGA_ROW(a2),(a1)+
	move.w	2*AMIGA_ROW(a2),(a1)+
	move.w	3*AMIGA_ROW(a2),(a1)+
	addq.l	#2,a2
	dbf	d6,.w
	lea	AMIGA_LINE(a0),a0
	dbf	d7,.row
	st	Menu_st_ready
	movem.l	(sp)+,d6-d7/a0-a3
	rts
	endc				; ZIEL_MONO
