; ***************************************************************************
; VBASE.S -- T179VB.TOS (test T179, tools/vbase_build.sh, docs/05b): can the
; Falcon's video base tear?  (main's wish of 2026-12-06, "torn video base":
; LIBRARY.S Base_on_swap, the hook BASE_WRITE_OK in vorspann.i.)
;
; The library writes the base as high, middle, low byte.  If the Videl loads
; the base into its counter between the high and the middle byte, one frame
; shows the new high byte with the old middle byte.  This program asks the
; hardware two things, in the game's screen mode (8 planes, 40 columns, the
; time base inherited from the desktop, at VGA our 200 lines in the middle
; of the 240, as FALCON.S Open_screen):
;
;   1. Where does the video counter ($FF8205/07/09) stand when the Videl
;      reloads it, and how far is that from the last shown line and from the
;      VBL interrupt?  The counter is read in a tight loop over three frames
;      (IPL 3, our own VBL vector notes the loop count).  Lines are counted
;      in screen lines (320 bytes), from the loop count per shown line.
;   2. Does a base written only in its high byte show?  Right after a
;      reload the high byte of screen B is written alone; after the next
;      reload the counter says which memory the frame shows: screen A, B,
;      or the torn place (B's high byte, A's middle and low byte).  Then the
;      middle and low byte, then A again (IPL 7, nothing in between).
;
;   Second run (after the first on the Falcon, 2026-12-06): the counter is
;   read until its high and middle byte agree (a carry between the byte
;   reads gave false reloads, 64 KB off), and the Videl's line counter VFC
;   ($FF82A0, half-lines) is noted with every reload, every growth edge and
;   every VBL, with VFT/VBB/VBE/VDB/VDE/VSS of the mode.  It decides whether
;   the library can tell from VFC how far the next reload is
;   (Falcon_base_write_ok, way B).
;
; The screen is black meanwhile, under a second.  Result on the screen and
; in VBASE_R.TXT (RGB) or VBASE_V.TXT (VGA), in the program's folder; run it
; once at RGB and once at VGA.  A Falcon program (Videl), any CPU from the
; 68030 (no 64-bit mul/div, so the 060 runs it too).
; ***************************************************************************

Cconws		equ	9
Crawcin		equ	7
Super		equ	$20
Pterm0		equ	0
Fcreate		equ	$3C
Fclose		equ	$3E
Fwrite		equ	$40
Mxalloc		equ	$44
Mfree		equ	$49
Physbase	equ	2
Logbase		equ	3
Setscreen	equ	5
Vsync		equ	37
VsetMode	equ	88

BPS8		equ	3		; as in engine/src/FALCON_OFF.S
COL40		equ	0
MD_VGA		equ	$010
MD_PAL		equ	$020
MD_VERTFLAG	equ	$100
SCREENPT	equ	$45E		; TOS: base for the next VBL, 0 = none

VB_H		equ	$FFFF8201	; video base, high, middle, low byte
VB_M		equ	$FFFF8203
VB_L		equ	$FFFF820D
VC_H		equ	$FFFF8205	; video counter, high, middle, low byte
VC_M		equ	$FFFF8207
VC_L		equ	$FFFF8209
VIDEL_VFC	equ	$FFFF82A0	; vertical frequency counter (the half-line now)
VIDEL_VFT	equ	$FFFF82A2	; half-lines per frame
VIDEL_VBB	equ	$FFFF82A4	; vertical blank begin
VIDEL_VBE	equ	$FFFF82A6	; vertical blank end
VIDEL_VDB	equ	$FFFF82A8	; vertical display begin, half-lines
VIDEL_VDE	equ	$FFFF82AA	; vertical display end
VIDEL_VSS	equ	$FFFF82AC	; vertical sync start

ROW		equ	320		; bytes per screen line, 8 planes
LINES		equ	200
B_OFFSET	equ	$11000		; screen B behind A: 69632 bytes, as in the game
CLEAR_BYTES	equ	B_OFFSET+$11000	; A, B and the torn place
JUMP		equ	4096		; a counter step this large is a reload
RELOADS		equ	4		; three frames between them
VBLS		equ	8
LIMIT		equ	4000000		; loop passes before giving up

; one entry per reload
R_ITER		equ	0		; loop pass of the reload
R_END		equ	4		; counter before it (end of the frame)
R_NEW		equ	8		; counter after it (the base taken)
R_LASTINC	equ	12		; pass when the counter last grew before it
R_FIRSTINC	equ	16		; pass when it first grew after it
R_SIZE		equ	20

; per reload, in vfc_tab (8 bytes each): VFC ...
V_BEFORE	equ	0		; at the last read before the reload
V_AFTER		equ	2		; at the first read after it
V_LAST		equ	4		; when the counter last grew before it
V_FIRST		equ	6		; when it first grew after it
V_SIZE		equ	8

; READC -- the counter into \1 (long), high byte first; \2 is changed.
; Read again until the high and the middle byte agree with a second read:
; the counter runs meanwhile, and a carry between the byte reads would put
; it 256 bytes or 64 KB off (first run: false reloads at VGA).
READC	macro
.rc\@:	moveq	#0,\1
	move.b	VC_H.w,\1
	lsl.w	#8,\1
	move.b	VC_M.w,\1
	lsl.l	#8,\1
	move.b	VC_L.w,\1
	moveq	#0,\2
	move.b	VC_H.w,\2
	lsl.w	#8,\2
	move.b	VC_M.w,\2
	lsl.l	#8,\2
	eor.l	\1,\2
	and.l	#$FFFF00,\2
	bne.b	.rc\@
	endm

	SECTION	Vb_code,code
start:
	move.l	4(sp),a0		; give back what the program does not use
	move.l	$C(a0),d0
	add.l	$14(a0),d0
	add.l	$1C(a0),d0
	add.l	#$100,d0
	lea	stack_top,sp
	move.l	d0,-(sp)
	move.l	a0,-(sp)
	clr.w	-(sp)
	move.w	#$4A,-(sp)		; Mshrink
	trap	#1
	lea	12(sp),sp

	clr.l	-(sp)
	move.w	#Super,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,old_ssp

	clr.w	-(sp)			; ST-RAM: the Videl shows only that
	move.l	#CLEAR_BYTES+256,-(sp)
	move.w	#Mxalloc,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	beq	no_memory
	move.l	d0,screen_block
	add.l	#255,d0
	clr.b	d0
	move.l	d0,screen_a
	move.l	d0,a0
	move.l	#CLEAR_BYTES/4-1,d1
.clear:	clr.l	(a0)+
	subq.l	#1,d1
	bpl.b	.clear
	add.l	#B_OFFSET,d0
	move.l	d0,screen_b

	bsr	Screen_on
	bsr	Measure_reload
	bsr	Measure_tear
	bsr	Screen_off
	bsr	Report
	lea	text,a0
	bra.b	Show_and_end

no_memory:
	lea	text_memory,a0
Show_and_end:
	move.l	a0,-(sp)
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	move.w	#Crawcin,-(sp)
	trap	#1
	addq.l	#2,sp
	move.l	old_ssp,-(sp)
	move.w	#Super,-(sp)
	trap	#1
	addq.l	#6,sp
	move.w	#Pterm0,-(sp)
	trap	#1

; ---------------------------------------------------------------------------
; Screen_on -- the game's mode (FALCON.S Open_screen), screen A shown, TOS's
; VBL no longer sets the base.
Screen_on:
	move.w	#Physbase,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	d0,old_phys
	move.w	#Logbase,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	d0,old_log
	move.w	#-1,-(sp)
	move.w	#VsetMode,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	d0,old_mode
	and.w	#MD_VGA,d0		; only the time base from the desktop
	or.w	#BPS8+COL40,d0
	btst	#4,d0
	bne.b	.vga
	or.w	#MD_PAL,d0
	bra.b	.mode
.vga:	or.w	#MD_VERTFLAG,d0
.mode:	move.w	d0,-(sp)
	move.w	#VsetMode,-(sp)
	trap	#14
	addq.l	#4,sp
	btst	#4,old_mode+1
	beq.b	.window
	move.w	#Vsync,-(sp)
	trap	#14
	addq.l	#2,sp
	bsr	Vga_200_lines
.window:
	move.w	#-1,-(sp)
	move.l	screen_a,-(sp)
	move.l	screen_a,-(sp)
	move.w	#Setscreen,-(sp)
	trap	#14
	lea	12(sp),sp
	move.w	#Vsync,-(sp)
	trap	#14
	addq.l	#2,sp
	clr.l	SCREENPT.w
	move.w	#Vsync,-(sp)		; one more frame in the mode
	trap	#14
	addq.l	#2,sp
	rts

; Vga_200_lines -- as FALCON.S: 200 lines in the middle of the 240.
Vga_200_lines:
	moveq	#0,d1
	move.w	VIDEL_VDE.w,d1
	sub.w	VIDEL_VDB.w,d1
	bls.b	.out
	divu.w	#240,d1
	move.l	d1,d0
	swap	d0
	tst.w	d0
	bne.b	.out
	mulu.w	#(240-LINES)/2,d1
	add.w	d1,VIDEL_VDB.w
	sub.w	d1,VIDEL_VDE.w
.out:	rts

Screen_off:
	move.w	#-1,-(sp)
	move.l	old_phys,-(sp)
	move.l	old_log,-(sp)
	move.w	#Setscreen,-(sp)
	trap	#14
	lea	12(sp),sp
	move.w	old_mode,-(sp)
	move.w	#VsetMode,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	#Vsync,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	screen_block,-(sp)
	move.w	#Mfree,-(sp)
	trap	#1
	addq.l	#6,sp
	rts

; ---------------------------------------------------------------------------
; Measure_reload -- part 1.  The counter in a tight loop until RELOADS
; reloads are seen; d7 counts the passes, our VBL vector notes d7.
;   d7 pass, d6 counter before, d5 counter now, d4 pass of the last growth,
;   d3 pass of the first growth after a reload (0 = still to note),
;   d2 reloads, a3 reload table, a4 VBL table (written by the vector).
Measure_reload:
	move.w	sr,old_sr
	move.w	#$2700,sr
	dc.w	$4E7A,$0801		; movec vbr,d0
	move.l	d0,a0
	move.l	$70(a0),old_vbl
	move.l	#Vbl_note,$70(a0)
	lea	videl_regs,a0		; the mode's vertical registers
	move.w	VIDEL_VFT.w,(a0)+
	move.w	VIDEL_VBB.w,(a0)+
	move.w	VIDEL_VBE.w,(a0)+
	move.w	VIDEL_VDB.w,(a0)+
	move.w	VIDEL_VDE.w,(a0)+
	move.w	VIDEL_VSS.w,(a0)+
	lea	reload_tab,a3
	lea	vbl_tab,a4
	lea	vfc_tab,a5
	moveq	#0,d7
	moveq	#0,d4
	moveq	#-1,d3			; nothing to note before the first reload
	moveq	#0,d2
	move.w	#$FFFF,vfc_min
	clr.w	vfc_max
	clr.l	vfc_back
	READC	d6,d0
	move.w	VIDEL_VFC.w,prev_vfc
	move.w	#$2300,sr		; the VBL comes, MFP too
mr_loop:
	addq.l	#1,d7
	cmp.l	#LIMIT,d7
	bhi	mr_out
	READC	d5,d0
	move.w	VIDEL_VFC.w,d1
	cmp.w	vfc_max,d1
	bls.b	.nmax
	move.w	d1,vfc_max
.nmax:	cmp.w	vfc_min,d1
	bhs.b	.nmin
	move.w	d1,vfc_min
.nmin:	move.w	prev_vfc,d0		; a small step back: VFC not reliable
	sub.w	d1,d0
	bls.b	.nback
	cmp.w	#16,d0
	bhi.b	.nback			; a large one is the frame's wrap
	addq.l	#1,vfc_back
.nback:	move.l	d6,d0
	sub.l	d5,d0			; before - now
	bpl.b	mr_down
	neg.l	d0
mr_down:
	cmp.l	#JUMP,d0
	bhi.b	mr_reload
	cmp.l	d6,d5
	bls.b	mr_same			; no growth
	move.l	d7,d4
	move.w	d1,last_vfc
	tst.l	d3
	bne.b	mr_same
	move.l	d7,d3
	move.l	d7,R_FIRSTINC-R_SIZE(a3)
	move.w	d1,V_FIRST-V_SIZE(a5)
mr_same:
	move.l	d5,d6
	move.w	d1,prev_vfc
	bra	mr_loop
mr_reload:
	move.l	d7,(a3)+		; R_ITER
	move.l	d6,(a3)+		; R_END
	move.l	d5,(a3)+		; R_NEW
	move.l	d4,(a3)+		; R_LASTINC
	clr.l	(a3)+			; R_FIRSTINC
	move.w	prev_vfc,(a5)+		; V_BEFORE
	move.w	d1,(a5)+		; V_AFTER
	move.w	last_vfc,(a5)+		; V_LAST
	clr.w	(a5)+			; V_FIRST
	moveq	#0,d3
	move.l	d5,d6
	move.w	d1,prev_vfc
	addq.w	#1,d2
	cmp.w	#RELOADS,d2
	blo	mr_loop
mr_out:
	move.w	#$2700,sr
	dc.w	$4E7A,$0801		; movec vbr,d0
	move.l	d0,a0
	move.l	old_vbl,$70(a0)
	move.w	d2,reloads_seen
	move.l	a4,vbl_end
	move.w	old_sr,sr
	rts

; Vbl_note -- our VBL vector during part 1: notes the loop pass, and VFC
; in vbl_vfc (the long beside it, low word).
Vbl_note:
	cmp.l	#vbl_tab+4*VBLS,a4
	bhs.b	.full
	move.l	d7,(a4)+
	move.w	VIDEL_VFC.w,4*VBLS-2(a4)
.full:	rte

; ---------------------------------------------------------------------------
; Measure_tear -- part 2, at IPL 7.
Measure_tear:
	move.w	sr,old_sr
	move.w	#$2700,sr
	READC	d6,d0
	bsr	Wait_jump		; right after a reload: A is shown
	move.l	screen_b,d0
	swap	d0
	move.b	d0,VB_H.w		; B's high byte alone
	bsr	Read_base
	move.l	d0,tear_regs
	bsr	Wait_jump
	move.l	d5,tear_shown
	move.l	screen_b,d0
	lsr.w	#8,d0
	move.b	d0,VB_M.w		; then the middle and the low byte
	move.l	screen_b,d0
	move.b	d0,VB_L.w
	bsr	Read_base
	move.l	d0,b_regs
	bsr	Wait_jump
	move.l	d5,b_shown
	move.l	screen_a,d0		; A again, all three
	swap	d0
	move.b	d0,VB_H.w
	move.l	screen_a,d0
	lsr.w	#8,d0
	move.b	d0,VB_M.w
	move.l	screen_a,d0
	move.b	d0,VB_L.w
	bsr	Read_base
	move.l	d0,a_regs
	bsr	Wait_jump
	move.l	d5,a_shown
	move.w	old_sr,sr
	rts

; Wait_jump -- until the counter jumps (a reload); d5 = the counter right
; after it, d6 the same.  Gives up after LIMIT passes (d5 = 0).
Wait_jump:
	move.l	#LIMIT,d7
.loop:	READC	d5,d0
	move.l	d6,d0
	sub.l	d5,d0
	bpl.b	.pos
	neg.l	d0
.pos:	move.l	d5,d6
	cmp.l	#JUMP,d0
	bhi.b	.out
	subq.l	#1,d7
	bne.b	.loop
	moveq	#0,d5
.out:	rts

; Read_base -- d0.l = the base registers read back.
Read_base:
	moveq	#0,d0
	move.b	VB_H.w,d0
	lsl.w	#8,d0
	move.b	VB_M.w,d0
	lsl.l	#8,d0
	move.b	VB_L.w,d0
	rts

; ---------------------------------------------------------------------------
; Report -- into `text` and into VBASE_R.TXT or VBASE_V.TXT.
Report:
	lea	text,a1
	lea	text_head,a0
	bsr	Append
	lea	text_rgb,a0
	btst	#4,old_mode+1
	beq.b	.tb
	lea	text_vga,a0
	move.b	#'V',file_name+6
.tb:	bsr	Append
	move.l	screen_a,d0
	bsr	Hex
	bsr	Newline

	; part 1, raw
	lea	text_raw,a0
	bsr	Append
	lea	reload_tab,a2
	move.w	reloads_seen,d5
	beq	.no_reload
	subq.w	#1,d5
.raw:	moveq	#R_SIZE/4-1,d4
.rawl:	move.l	(a2)+,d0
	bsr	Number
	move.b	#' ',(a1)+
	dbf	d4,.rawl
	bsr	Newline
	dbf	d5,.raw
	lea	text_vbl,a0
	bsr	Append
	lea	vbl_tab,a2
.vbl:	cmp.l	vbl_end,a2
	bhs.b	.vbl_end
	move.l	(a2)+,d0
	bsr	Number
	move.b	#' ',(a1)+
	bra.b	.vbl
.vbl_end:
	bsr	Newline
	bsr	Report_vfc

	; part 1, per frame
	lea	reload_tab,a2
	move.w	reloads_seen,d5
	subq.w	#2,d5
	bmi	.part2
.frame:	lea	text_frame,a0
	bsr	Append
	move.l	R_END+R_SIZE(a2),d0	; shown bytes
	sub.l	R_NEW(a2),d0
	move.l	d0,d3
	bsr	Number
	lea	text_bytes,a0
	bsr	Append
	move.l	R_NEW(a2),d0		; base taken - base register of A
	sub.l	screen_a,d0
	bsr	Signed
	bsr	Newline
	cmp.l	#ROW*1000,d3		; nonsense (or negative): no lines
	bhi	.next
	divu.w	#ROW,d3			; shown lines (d3.w)
	and.l	#$FFFF,d3
	beq	.next
	move.l	d3,cur_lines
	move.l	R_LASTINC+R_SIZE(a2),d0	; passes of the shown lines
	sub.l	R_FIRSTINC(a2),d0
	ble	.next
	move.l	d0,cur_passes
	lea	text_ppl,a0
	bsr	Append
	divu.l	d3,d0
	bsr	Number
	lea	text_top,a0		; reload to the first line
	bsr	Append
	move.l	R_FIRSTINC(a2),d0
	sub.l	R_ITER(a2),d0
	bsr	Tenths
	lea	text_bottom,a0		; last line to the next reload
	bsr	Append
	move.l	R_ITER+R_SIZE(a2),d0
	sub.l	R_LASTINC+R_SIZE(a2),d0
	bsr	Tenths
	lea	text_whole,a0
	bsr	Append
	move.l	R_ITER+R_SIZE(a2),d0
	sub.l	R_ITER(a2),d0
	bsr	Tenths
	; the VBL nearest the next reload
	move.l	R_ITER+R_SIZE(a2),d1
	lea	vbl_tab,a0
	move.l	#$7FFFFFFF,d4		; best distance
	moveq	#0,d6			; its signed value
.near:	cmp.l	vbl_end,a0
	bhs.b	.near_end
	move.l	(a0)+,d0
	sub.l	d1,d0
	move.l	d0,d7
	bpl.b	.npos
	neg.l	d7
.npos:	cmp.l	d4,d7
	bhs.b	.near
	move.l	d7,d4
	move.l	d0,d6
	bra.b	.near
.near_end:
	cmp.l	#$7FFFFFFF,d4
	beq.b	.nl
	lea	text_vblat,a0
	bsr	Append
	move.l	d6,d0
	bsr	Tenths
.nl:	bsr	Newline
.next:	lea	R_SIZE(a2),a2
	dbf	d5,.frame
	bra.b	.part2
.no_reload:
	lea	text_noreload,a0
	bsr	Append

	; part 2
.part2:	lea	text_tear,a0
	bsr	Append
	move.l	screen_b,d0
	sub.l	screen_a,d0
	bsr	Hex
	lea	text_torn_at,a0
	bsr	Append
	move.l	screen_b,d0		; B's high byte, A's middle and low
	and.l	#$FF0000,d0
	move.l	screen_a,d1
	and.l	#$FFFF,d1
	or.l	d1,d0
	move.l	d0,torn_base
	sub.l	screen_a,d0
	bsr	Hex
	bsr	Newline
	lea	text_h_alone,a0
	move.l	tear_regs,d0
	move.l	tear_shown,d1
	bsr	Tear_line
	lea	text_m_l,a0
	move.l	b_regs,d0
	move.l	b_shown,d1
	bsr	Tear_line
	lea	text_a_again,a0
	move.l	a_regs,d0
	move.l	a_shown,d1
	bsr	Tear_line
	clr.b	(a1)

	move.l	a1,a3			; length
	sub.l	#text,a3
	clr.w	-(sp)
	pea	file_name
	move.w	#Fcreate,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,d3
	bmi.b	.out
	pea	text
	move.l	a3,-(sp)
	move.w	d3,-(sp)
	move.w	#Fwrite,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d3,-(sp)
	move.w	#Fclose,-(sp)
	trap	#1
	addq.l	#4,sp
.out:	rts

; Report_vfc -- the Videl's registers and VFC at the reloads and VBLs.
; Changes d0-d5, a0, a2.
Report_vfc:
	lea	text_regs,a0
	bsr	Append
	lea	videl_regs,a2
	moveq	#6-1,d5
.reg:	moveq	#0,d0
	move.w	(a2)+,d0
	bsr	Number
	move.b	#' ',(a1)+
	dbf	d5,.reg
	bsr	Newline
	lea	text_vfc_range,a0
	bsr	Append
	moveq	#0,d0
	move.w	vfc_min,d0
	bsr	Number
	move.b	#' ',(a1)+
	moveq	#0,d0
	move.w	vfc_max,d0
	bsr	Number
	lea	text_vfc_back,a0
	bsr	Append
	move.l	vfc_back,d0
	bsr	Number
	bsr	Newline
	lea	text_vfc_rel,a0
	bsr	Append
	lea	vfc_tab,a2
	move.w	reloads_seen,d5
	beq.b	.rel_end
	subq.w	#1,d5
.rel:	moveq	#V_SIZE/2-1,d4
.rell:	moveq	#0,d0
	move.w	(a2)+,d0
	bsr	Number
	move.b	#' ',(a1)+
	dbf	d4,.rell
	bsr	Newline
	dbf	d5,.rel
.rel_end:
	lea	text_vfc_vbl,a0
	bsr	Append
	lea	vbl_tab,a2
.vbl:	cmp.l	vbl_end,a2
	bhs.b	.vbl_end
	moveq	#0,d0
	move.w	4*VBLS+2(a2),d0
	addq.l	#4,a2
	bsr	Number
	move.b	#' ',(a1)+
	bra.b	.vbl
.vbl_end:
	bra	Newline

; Tenths -- d0.l passes as screen lines with a tenth, signed, from
; cur_passes passes for cur_lines shown lines.  Changes d0-d2.
Tenths:
	move.l	d0,-(sp)
	bpl.b	.pos
	neg.l	d0
	move.b	#'-',(a1)+
.pos:	mulu.l	cur_lines,d0
	mulu.l	#10,d0
	divu.l	cur_passes,d0
	divul.l	#10,d1:d0		; d0 lines, d1 tenths
	move.l	d1,-(sp)
	bsr	Number
	move.b	#'.',(a1)+
	move.l	(sp)+,d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	move.l	(sp)+,d0
	rts

; Tear_line -- a0 = text, d0 = base registers read back, d1 = the counter
; after the next reload.  "regs $.., shown A+$.. = A|B|torn|other".
Tear_line:
	move.l	d1,-(sp)
	move.l	d0,-(sp)
	bsr	Append
	move.l	(sp)+,d0
	bsr	Hex
	lea	text_shown,a0
	bsr	Append
	move.l	(sp),d0
	sub.l	screen_a,d0
	bsr	Hex
	move.l	(sp)+,d1
	lea	text_is_a,a0
	cmp.l	screen_a,d1
	beq.b	.say
	lea	text_is_b,a0
	cmp.l	screen_b,d1
	beq.b	.say
	lea	text_is_torn,a0
	cmp.l	torn_base,d1
	beq.b	.say
	lea	text_is_other,a0
.say:	bsr	Append
	bra	Newline

Append:
	move.b	(a0)+,(a1)+
	bne.b	Append
	subq.l	#1,a1
	rts

Newline:
	move.b	#13,(a1)+
	move.b	#10,(a1)+
	rts

; Signed -- d0.l in decimal with its sign.  Changes d0-d2.
Signed:
	tst.l	d0
	bpl.b	Number
	move.b	#'-',(a1)+
	neg.l	d0
; Number -- d0.l in decimal to a1.  Changes d0-d2.
Number:
	moveq	#0,d2
.div:	moveq	#0,d1
	divul.l	#10,d1:d0
	move.w	d1,-(sp)
	addq.w	#1,d2
	tst.l	d0
	bne.b	.div
	subq.w	#1,d2
.put:	move.w	(sp)+,d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	dbf	d2,.put
	rts

; Hex -- d0.l as $ and six hex digits.  Changes d0-d2.
Hex:
	move.b	#'$',(a1)+
	moveq	#6-1,d2
	lsl.l	#8,d0
.dig:	rol.l	#4,d0
	moveq	#$F,d1
	and.b	d0,d1
	move.b	hex_digits(pc,d1.w),(a1)+
	dbf	d2,.dig
	rts
hex_digits:	dc.b	"0123456789ABCDEF"

	SECTION	Vb_data,data
file_name:	dc.b	"VBASE_R.TXT",0
text_head:	dc.b	13,10,"T179 video base (run 2: VFC), 8 planes, 40 columns, ",0
text_rgb:	dc.b	"RGB (PAL), screen A at ",0
text_vga:	dc.b	"VGA (200 of 240 lines), screen A at ",0
text_raw:	dc.b	"reloads (pass, counter before, after, last growth, first growth):",13,10,0
text_vbl:	dc.b	"VBL at passes: ",0
text_noreload:	dc.b	"no reload seen",13,10,0
text_frame:	dc.b	"frame: shown bytes ",0
text_bytes:	dc.b	", base taken - A: ",0
text_ppl:	dc.b	"  passes/line ",0
text_top:	dc.b	", reload to 1st line ",0
text_bottom:	dc.b	", last line to reload ",0
text_whole:	dc.b	", frame ",0
text_vblat:	dc.b	", VBL after reload ",0
text_regs:	dc.b	"Videl VFT VBB VBE VDB VDE VSS: ",0
text_vfc_range:	dc.b	"VFC min max: ",0
text_vfc_back:	dc.b	", small steps back: ",0
text_vfc_rel:	dc.b	"VFC per reload (before, after, last growth, first growth):",13,10,0
text_vfc_vbl:	dc.b	"VFC at the VBLs: ",0
text_tear:	dc.b	"B = A+",0
text_torn_at:	dc.b	", torn = A+",0
text_h_alone:	dc.b	"high byte alone: regs ",0
text_m_l:	dc.b	"middle+low:      regs ",0
text_a_again:	dc.b	"A again:         regs ",0
text_shown:	dc.b	", next frame A+",0
text_is_a:	dc.b	" = A",0
text_is_b:	dc.b	" = B",0
text_is_torn:	dc.b	" = TORN",0
text_is_other:	dc.b	" = other",0
text_memory:	dc.b	"No ST-RAM for the screens.",13,10,0
	even

	SECTION	Vb_bss,bss
old_ssp:	ds.l	1
old_phys:	ds.l	1
old_log:	ds.l	1
old_vbl:	ds.l	1
old_mode:	ds.w	1
old_sr:		ds.w	1
reloads_seen:	ds.w	1
screen_block:	ds.l	1
screen_a:	ds.l	1
screen_b:	ds.l	1
torn_base:	ds.l	1
tear_regs:	ds.l	1
tear_shown:	ds.l	1
b_regs:		ds.l	1
b_shown:	ds.l	1
a_regs:		ds.l	1
a_shown:	ds.l	1
vbl_end:	ds.l	1
cur_passes:	ds.l	1
cur_lines:	ds.l	1
reload_tab:	ds.b	R_SIZE*RELOADS
vbl_tab:	ds.l	VBLS
vbl_vfc:	ds.l	VBLS		; right behind vbl_tab (Vbl_note)
vfc_tab:	ds.b	V_SIZE*RELOADS
videl_regs:	ds.w	6
vfc_min:	ds.w	1
vfc_max:	ds.w	1
prev_vfc:	ds.w	1
last_vfc:	ds.w	1
vfc_back:	ds.l	1
text:		ds.b	4096
		ds.l	256
stack_top:	ds.l	1
