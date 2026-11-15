; ***************************************************************************
; FRAME_CLOCK.S -- a clock for the 3D frame on the real machines (measuring
; build, switch FRAME_CLOCK; both engines, 68000 and 68030).  ST's file.
;
; Wish of the cloud session, docs/handover-st-2026-11-12.md part 2, (a) and
; (b) together (user, 2026-11-12).  Hatari's 68030 does not show the bus,
; and the hardware had only the bar of ZEIGERTAKT, in whole VBL.
;
; The clock: TOS's 200 Hz counter _hz_200 with the counter of MFP Timer C
; that drives it, 192 steps of 26 us each 1/200 s (as mm_uhr in MUSIK_SUP.S,
; which exists only in the Falcon's MUSIKMESS build).
;
; The sections: at the first wall (Wall_columns, after Geo_bind and wc_bind),
; Clock_bind turns the first instruction of each routine in fc_table into
; "jmp" to a wrapper of ours.  The wrapper stamps the clock (fc_in), runs the
; routine's first instructions (copied into fc_tramp_n, then a jmp back
; behind them), stamps again (fc_out) and returns.  The time between two
; stamps goes to the section that was running, so each section's time is
; its own, without the sections called from it (a stack of 16).  What runs
; outside every section (Thalion's main loop, the rest of the game) is
; section 0.  Interrupts count to the section they interrupted.
;
; A routine is bound only if its first words are what the build of
; 2026-11-12 had there (fc_table); otherwise it stays as it is, and the
; header line of the file says which were bound.  A routine bound like this
; must not read its caller's stack: the wrapper's jsr puts 4 bytes between.
;
; (a), work per frame: section 2 is Anzeige_setzen, which waits for the
; switch; a frame is one call of Switch_screens.  Work per frame = (time -
; time waited) / frames, in VBL by the VBL length measured in the same
; window (Timer C steps per VBL).
;
; Windows of FC_WINDOW VBL; at most FC_MAX of them are kept, then the clock
; stops.  A window ends early when the party is on another map or field
; (Map_nr, Map_Xcoord, Map_Ycoord, also by loading a save game), so each
; record has one place; it keeps the place and the view direction at its
; start, and how many of its frames had turned (Y_angle) or moved (Player_X,
; Player_Y) since the frame before.  So a measurement on the hardware says
; itself where it was made, standing or turning (user, 2026-11-12, T115).  Clock_write writes them as text to FRAMECLK.TXT;
; the exit path calls it (a wish to main, MAIN.S).
;
; Frame pacing (wish of main, 2026-11-13, T117): the A500 shows its 3D
; frames very evenly (12 or 13 VBL each, docs/messungen/a500-2026-11-13.md),
; and a mean over 10 s cannot say whether the STE does.  So each frame's
; time in whole VBL (VBL_counter from one Switch_screens to the next, how
; long a picture stays) goes into a histogram of FC_BINS bins (the last one
; for that many and more), and the first FC_SEQ of a window also in order,
; so that patterns like 8, 15, 8, 15 show.
;
; No DEVIATION: a measuring build like WALLCHECK.  Without the switch this
; file is not assembled.
; ***************************************************************************

FC_WINDOW	equ	500		; VBL a window: 10 s at 50 Hz
FC_MAX		equ	180		; windows kept: half an hour
FC_BINS		equ	32		; frame times 0 .. 31 VBL, the last 31 or more
FC_SEQ		equ	40		; frame times kept in order a window
FC_SECTIONS	equ	14
FC_DEPTH	equ	16		; nested sections
FC_TCDR		equ	$FFFFFA23	; MFP Timer C data, counts 192 .. 1
FC_STEPS	equ	192		; Timer C steps each 1/200 s
; HZ_200 ($4BA) is defined in MUSIK_YM.S.

; a window's record
fcr_vbls	equ	0		; word
fcr_frames	equ	2		; word
fcr_time	equ	4		; long, steps
fcr_sums	equ	8		; long each section, steps
fcr_calls	equ	fcr_sums+4*FC_SECTIONS	; word each section
fcr_map		equ	fcr_calls+2*FC_SECTIONS	; word: Map_nr
fcr_x		equ	fcr_map+2	; word: Map_Xcoord
fcr_y		equ	fcr_map+4	; word: Map_Ycoord
fcr_dir		equ	fcr_map+6	; word: View_direction at the start
fcr_turned	equ	fcr_map+8	; word: frames turned
fcr_moved	equ	fcr_map+10	; word: frames moved
fcr_hist	equ	fcr_map+12	; word each bin: frames of that many VBL
fcr_seq		equ	fcr_hist+2*FC_BINS	; byte each: the first frame times
fcr_nseq	equ	fcr_seq+FC_SEQ	; word: how many of them
fcr_size	equ	fcr_nseq+2

	SECTION	Program,code

; ---------------------------------------------------------------------------
; The wrappers.  FC_WRAP n: the routine's first instruction jumps here.
; ---------------------------------------------------------------------------
FC_WRAP	MACRO
fc_wrap_\1:
	bsr	fc_in
	dc.w	\1
	jsr	fc_tramp_\1
	bsr	fc_out
	rts
fc_tramp_\1:
	ds.w	8		; up to 10 bytes copied, then jmp abs.l
	ENDM

	FC_WRAP	1
	FC_WRAP	2
	FC_WRAP	3
	FC_WRAP	4
	FC_WRAP	5
	FC_WRAP	6
	FC_WRAP	7
	FC_WRAP	8
	FC_WRAP	9
	FC_WRAP	10
	FC_WRAP	11
	FC_WRAP	12
	FC_WRAP	13

; ---------------------------------------------------------------------------
; The table: routine, section, bytes to copy, the word at +0 and one more
; word (offset, value; offset 0: none).  Bytes with bit 15 set: a bsr.w
; follows the copied bytes and is turned into jsr abs.l.  Two entries for
; one section: the first that fits is bound.  Words: the build of
; 2026-11-12 (0.8.5, 1d2364c).
; ---------------------------------------------------------------------------
fc_table:
	dc.l	Switch_screens
	dc.w	1,10,$48E7,4,$4BF9	; movem.l, lea abs.l,a5
	dc.l	Anzeige_setzen
	dc.w	2,8,$3F00,2,$3039	; move.w d0,-(sp); move.w abs.l,d0
	dc.l	M3_DisUpd
	dc.w	3,10,$48E7,4,$42B9	; movem.l; clr.l abs.l
	dc.l	Rotate_points
	dc.w	4,8,$C07C,4,$C27C	; and.w #,d0; and.w #,d1
	dc.l	Get_faces
	dc.w	5,10,$2F00,2,$7000	; move.l d0,-(sp); moveq; move.b abs.l,d0
	dc.l	Quicksort
	dc.w	6,6,$4EF9,0,0		; bound by Geo_bind: jmp Sort_faces
	dc.l	Quicksort
	dc.w	6,6,$2248,4,$5340	; Thalion's: move.l a0,a1; move.w d7,d0; subq
	dc.l	Draw_faces
	dc.w	7,8,$33FC,2,$0000	; move.w #0,abs.l (68000 build)
	dc.l	Draw_faces
	dc.w	7,6,$4279,0,0		; clr.w abs.l (vasm's choice for the 68030)
	dc.l	put_dpoly
	dc.w	8,8,$33FC,2,$0080	; move.w #128,abs.l
	dc.l	draw_zoomshape
	dc.w	9,6,$33C0,0,0		; move.w d0,abs.l
	dc.l	Show_MOVEP_screen
	dc.w	10,10,$48E7,4,$2279	; movem.l; move.l abs.l,a1
	dc.l	Display_spells
	dc.w	11,10,$48E7,4,$43F9	; movem.l; lea abs.l,a1
	dc.l	NPC_manager_3D
	dc.w	12,$8004,$48E7,4,$6100	; movem.l; bsr.w Get_CD_value
	dc.l	Insert_NPCs
	dc.w	13,10,$48E7,4,$2279	; movem.l; move.l abs.l,a1
	dc.l	0

fc_wraps:
	dc.l	0,fc_wrap_1,fc_wrap_2,fc_wrap_3,fc_wrap_4,fc_wrap_5,fc_wrap_6
	dc.l	fc_wrap_7,fc_wrap_8,fc_wrap_9,fc_wrap_10,fc_wrap_11,fc_wrap_12
	dc.l	fc_wrap_13
fc_tramps:
	dc.l	0,fc_tramp_1,fc_tramp_2,fc_tramp_3,fc_tramp_4,fc_tramp_5
	dc.l	fc_tramp_6,fc_tramp_7,fc_tramp_8,fc_tramp_9,fc_tramp_10
	dc.l	fc_tramp_11,fc_tramp_12,fc_tramp_13

; ---------------------------------------------------------------------------
; Clock_bind -- once, at the first wall (Wall_columns): bind the routines of
;   fc_table and start the clock.  Supervisor.  All registers are preserved.
; ---------------------------------------------------------------------------
Clock_bind:
	st	fc_bound
	movem.l	d0-d4/a0-a3,-(sp)
	lea	fc_table,a2
cb_next:
	move.l	(a2),d0
	beq	cb_done
	move.l	d0,a0			; the routine
	move.w	4(a2),d1		; section
	move.w	fc_mask,d2
	btst	d1,d2
	bne	cb_skip			; bound already (Quicksort's two)
	move.w	8(a2),d2
	cmp.w	(a0),d2
	bne	cb_skip
	move.w	10(a2),d2		; one more word?
	beq.s	cb_ok
	move.w	12(a2),d3
	cmp.w	(a0,d2.w),d3
	bne	cb_skip
cb_ok:	move.w	d1,d2
	lsl.w	#2,d2
	lea	fc_tramps,a1
	move.l	(a1,d2.w),a1		; the trampoline
	lea	fc_wraps,a3
	move.l	(a3,d2.w),a3		; the wrapper
	move.w	6(a2),d3		; bytes
	move.w	d3,d4
	and.w	#$7FFF,d3
	move.w	d3,d2
	subq.w	#1,d2
cb_copy:
	move.b	(a0)+,(a1)+
	dbra	d2,cb_copy
	move.l	(a2),d0			; behind the copied bytes
	add.w	d3,d0
	tst.w	d4
	bpl.s	cb_back
	move.l	d0,a0			; bsr.w disp: jsr abs.l to its target
	move.w	2(a0),d2
	ext.l	d2
	addq.l	#2,d0
	add.l	d2,d0
	move.w	#$4EB9,(a1)+		; jsr abs.l
	move.l	d0,(a1)+
	move.l	a0,d0
	addq.l	#4,d0
cb_back:
	move.w	#$4EF9,(a1)+		; jmp abs.l back behind them
	move.l	d0,(a1)+
	move.l	(a2),a0
	move.l	a3,2(a0)
	move.w	#$4EF9,(a0)		; the routine now jumps to the wrapper
	move.w	4(a2),d1
	move.w	fc_mask,d2
	bset	d1,d2
	move.w	d2,fc_mask
cb_skip:
	lea	14(a2),a2
	bra	cb_next
cb_done:
	jsr	Code_changed		; caches (D3_SUP.S)
	bsr	fc_clock
	move.l	d0,fc_last
	move.l	d0,fc_wtime
	move.w	VBL_counter,fc_wvbl
	move.w	VBL_counter,fc_prevvbl
	bsr	fc_place
	clr.w	fc_cur
	clr.w	fc_sp
	movem.l	(sp)+,d0-d4/a0-a3
	rts

; ---------------------------------------------------------------------------
; fc_clock -- d0 = time in Timer C steps (26 us).  Reads _hz_200 before and
;   after the counter until both are equal.  Changes d0, d1.
; ---------------------------------------------------------------------------
fc_clock:
	move.l	HZ_200.w,d1
	moveq	#0,d0
	move.b	FC_TCDR.w,d0
	cmp.l	HZ_200.w,d1
	bne.s	fc_clock
	neg.w	d0
	add.w	#FC_STEPS,d0		; 0 .. 191 since the last tick
	lsl.l	#6,d1			; * 192 = * 64 + * 128
	add.l	d1,d0
	add.l	d1,d1
	add.l	d1,d0
	rts

; ---------------------------------------------------------------------------
; fc_account -- the time since the last stamp to the running section.
;   d0 = now.  Changes d1, a0.  Interrupts off.
; ---------------------------------------------------------------------------
fc_account:
	move.l	d0,d1
	sub.l	fc_last,d1
	move.l	d0,fc_last
	tst.b	fc_full
	bne.s	fca_x
	move.w	fc_cur,d0
	lsl.w	#2,d0
	lea	fc_sums,a0
	add.l	d1,(a0,d0.w)
fca_x:	rts

; ---------------------------------------------------------------------------
; fc_in -- from a wrapper, "bsr fc_in", then the section's word.  Returns
;   behind the word.  All registers and the flags are preserved.
; ---------------------------------------------------------------------------
fc_in:
	move.w	sr,-(sp)
	movem.l	d0-d2/a0,-(sp)
	move.l	18(sp),a0		; the return address: the section's word
	move.w	(a0)+,d2
	move.l	a0,18(sp)
	bsr	fc_clock
	move.w	#$2700,sr
	bsr	fc_account
	move.w	fc_sp,d0
	cmp.w	#2*FC_DEPTH,d0
	bhs.s	fci_deep
	lea	fc_stack,a0
	move.w	fc_cur,(a0,d0.w)
	addq.w	#2,fc_sp
	move.w	d2,fc_cur
	add.w	d2,d2
	lea	fc_calls,a0
	addq.w	#1,(a0,d2.w)
	bra.s	fci_x
fci_deep:
	st	fc_deep			; too deep: the section is not counted
fci_x:	movem.l	(sp)+,d0-d2/a0
	move.w	(sp)+,sr
	rts

; ---------------------------------------------------------------------------
; fc_out -- from a wrapper, after the routine.  Back to the section that
;   called it; after Switch_screens (section 1) a frame, and at the end of a
;   window its record.  All registers and the flags are preserved.
; ---------------------------------------------------------------------------
fc_out:
	move.w	sr,-(sp)
	movem.l	d0-d3/a0-a1,-(sp)
	bsr	fc_clock
	move.w	#$2700,sr
	bsr	fc_account
	move.w	fc_sp,d1
	beq	fco_x			; nothing to leave (the bind's own frame)
	subq.w	#2,d1
	move.w	d1,fc_sp
	move.w	fc_cur,d2		; the section left
	lea	fc_stack,a0
	move.w	(a0,d1.w),fc_cur
	cmp.w	#1,d2
	bne	fco_x
	addq.w	#1,fc_frames		; a frame
	move.w	VBL_counter,d1		; its time in VBL, since the frame before
	move.w	d1,d2
	sub.w	fc_prevvbl,d1
	move.w	d2,fc_prevvbl
	move.w	fc_nseq,d2		; in order, the first FC_SEQ
	cmp.w	#FC_SEQ,d2
	bhs.s	fco_h
	move.w	d1,d3
	cmp.w	#255,d3
	bls.s	fco_q
	move.w	#255,d3
fco_q:	lea	fc_seq,a0
	move.b	d3,(a0,d2.w)
	addq.w	#1,fc_nseq
fco_h:	cmp.w	#FC_BINS-1,d1		; the histogram
	bls.s	fco_b
	moveq	#FC_BINS-1,d1
fco_b:	add.w	d1,d1
	lea	fc_hist,a0
	addq.w	#1,(a0,d1.w)
	move.l	Y_angle,d1		; turned since the frame before?
	cmp.l	fc_angle,d1
	beq.s	fco_t
	move.l	d1,fc_angle
	addq.w	#1,fc_turned
fco_t:	move.l	Player_X,d1		; moved?
	move.l	Player_Y,d2
	cmp.l	fc_px,d1
	bne.s	fco_m
	cmp.l	fc_py,d2
	beq.s	fco_p
fco_m:	move.l	d1,fc_px
	move.l	d2,fc_py
	addq.w	#1,fc_moved
fco_p:	move.w	VBL_counter,d1
	sub.w	fc_wvbl,d1
	move.w	Map_nr,d2		; another place: the window ends now
	cmp.w	fc_wmap,d2
	bne.s	fco_w
	move.w	Map_Xcoord,d2
	cmp.w	fc_wx,d2
	bne.s	fco_w
	move.w	Map_Ycoord,d2
	cmp.w	fc_wy,d2
	bne.s	fco_w
	cmp.w	#FC_WINDOW,d1
	blo	fco_x
fco_w:	tst.b	fc_full			; the window's record
	bne	fco_x
	move.w	fc_count,d3
	cmp.w	#FC_MAX,d3
	blo.s	fco_rec
	st	fc_full			; half an hour: the clock stops
	bra	fco_x
fco_rec:
	mulu	#fcr_size,d3
	lea	fc_records,a1
	add.l	d3,a1
	move.w	d1,fcr_vbls(a1)
	move.w	fc_frames,fcr_frames(a1)
	move.l	fc_last,d3
	sub.l	fc_wtime,d3
	move.l	d3,fcr_time(a1)
	lea	fc_sums,a0
	lea	fcr_sums(a1),a1		; the sums, then the calls behind them
	moveq	#FC_SECTIONS-1,d3
fco_s:	move.l	(a0),(a1)+
	clr.l	(a0)+
	dbra	d3,fco_s
	lea	fc_calls,a0
	moveq	#FC_SECTIONS-1,d3
fco_c:	move.w	(a0),(a1)+
	clr.w	(a0)+
	dbra	d3,fco_c
	move.w	fc_wmap,(a1)+		; fcr_map .. fcr_moved
	move.w	fc_wx,(a1)+
	move.w	fc_wy,(a1)+
	move.w	fc_wdir,(a1)+
	move.w	fc_turned,(a1)+
	move.w	fc_moved,(a1)+
	lea	fc_hist,a0		; fcr_hist, fcr_seq, fcr_nseq
	moveq	#FC_BINS-1,d3
fco_hc:	move.w	(a0),(a1)+
	clr.w	(a0)+
	dbra	d3,fco_hc
	lea	fc_seq,a0
	moveq	#FC_SEQ-1,d3
fco_qc:	move.b	(a0)+,(a1)+
	dbra	d3,fco_qc
	move.w	fc_nseq,(a1)+
	clr.w	fc_nseq
	addq.w	#1,fc_count
	clr.w	fc_frames
	move.l	fc_last,fc_wtime
	add.w	d1,fc_wvbl
	bsr	fc_place
fco_x:	movem.l	(sp)+,d0-d3/a0-a1
	move.w	(sp)+,sr
	rts

; ---------------------------------------------------------------------------
; fc_place -- a new window's place: map, field, view direction, and the turn
;   and move counts from 0.  Changes nothing else.
; ---------------------------------------------------------------------------
fc_place:
	move.w	Map_nr,fc_wmap
	move.w	Map_Xcoord,fc_wx
	move.w	Map_Ycoord,fc_wy
	move.w	View_direction,fc_wdir
	move.l	Y_angle,fc_angle
	move.l	Player_X,fc_px
	move.l	Player_Y,fc_py
	clr.w	fc_turned
	clr.w	fc_moved
	rts

; ---------------------------------------------------------------------------
; Clock_write -- the windows as text to FRAMECLK.TXT.  From the exit path
;   (MAIN.S), before the screens and the vectors are given back.  Once.
;   Supervisor.  All registers are preserved.
; ---------------------------------------------------------------------------
Clock_write:
	tst.b	fc_written
	bne	cw_out
	st	fc_written
	st	fc_full			; no more records
	movem.l	d0-d7/a0-a6,-(sp)
	lea	fc_text,a1
	lea	fc_t_head,a0
	bsr	fc_copy
	moveq	#0,d0
	move.w	fc_mask,d0
	moveq	#6,d1
	bsr	fc_num
	lea	fc_t_cols,a0
	bsr	fc_copy
	lea	fc_records,a2
	moveq	#0,d7
cw_rec:	cmp.w	fc_count,d7
	bhs	cw_file
	moveq	#0,d0			; number
	move.w	d7,d0
	addq.w	#1,d0
	moveq	#4,d1
	bsr	fc_num
	lea	fcr_map(a2),a3		; map, x, y, dir, turned, moved
	moveq	#5,d5
cw_pl:	moveq	#0,d0
	move.w	(a3)+,d0
	moveq	#4,d1
	cmp.w	#1,d5			; turned and moved: 5 places
	bhi.s	cw_pl1
	moveq	#5,d1
cw_pl1:	bsr	fc_num
	dbra	d5,cw_pl
	moveq	#0,d0
	move.w	fcr_vbls(a2),d0
	moveq	#5,d1
	bsr	fc_num
	moveq	#0,d0
	move.w	fcr_frames(a2),d0
	moveq	#6,d1
	bsr	fc_num
	move.l	fcr_time(a2),d0
	moveq	#9,d1
	bsr	fc_num
	; VBL a frame * 100 = vbls * 100 / frames
	moveq	#0,d0
	move.w	fcr_vbls(a2),d0
	mulu	#100,d0
	move.w	fcr_frames(a2),d1
	bsr	fc_div
	moveq	#7,d1
	bsr	fc_num
	; work a frame * 100 in VBL = (time - waited) / frames * 100 / (time / vbls)
	move.l	fcr_time(a2),d0
	move.w	fcr_vbls(a2),d1
	bsr	fc_div
	move.l	d0,d6			; steps a VBL
	move.l	fcr_time(a2),d0
	sub.l	fcr_sums+2*4(a2),d0	; minus section 2, waiting
	move.w	fcr_frames(a2),d1
	bsr	fc_div
	moveq	#100,d1
	bsr	fc_mul
	move.w	d6,d1
	bsr	fc_div
	moveq	#8,d1
	bsr	fc_num
	lea	fcr_sums(a2),a3		; each section a frame, in steps
	moveq	#FC_SECTIONS-1,d5
cw_sec:	move.l	(a3)+,d0
	move.w	fcr_frames(a2),d1
	bsr	fc_div
	moveq	#7,d1
	bsr	fc_num
	dbra	d5,cw_sec
	lea	fcr_calls+8*2(a2),a3	; calls of put_dpoly and draw_zoomshape
	moveq	#1,d5
cw_cal:	moveq	#0,d0
	move.w	(a3)+,d0
	move.w	fcr_frames(a2),d1
	bsr	fc_div
	moveq	#5,d1
	bsr	fc_num
	dbra	d5,cw_cal
	bsr	cw_pace
	move.b	#13,(a1)+
	move.b	#10,(a1)+
	lea	fcr_size(a2),a2
	addq.w	#1,d7
	bra	cw_rec
cw_file:
	move.l	a1,d6
	sub.l	#fc_text,d6		; length
	clr.w	-(sp)			; Fcreate(name, 0)
	pea	fc_name
	move.w	#60,-(sp)
	Gemdos
	addq.l	#8,sp
	tst.w	d0
	bmi.s	cw_end
	move.w	d0,d5
	pea	fc_text			; Fwrite(handle, length, text)
	move.l	d6,-(sp)
	move.w	d5,-(sp)
	move.w	#64,-(sp)
	Gemdos
	lea	12(sp),sp
	move.w	d5,-(sp)		; Fclose(handle)
	move.w	#62,-(sp)
	Gemdos
	addq.l	#4,sp
cw_end:	movem.l	(sp)+,d0-d7/a0-a6
cw_out:	rts

; cw_pace -- the frame times of window a2 as a second line to a1: min,
;   max, the bins used (vbl:frames), the first ones in order.  Changes
;   d0-d6, a0, a3, a4.
cw_pace:
	move.b	#13,(a1)+
	move.b	#10,(a1)+
	lea	fc_t_min,a0
	bsr	fc_copy
	lea	fcr_hist(a2),a3
	moveq	#0,d5			; min: the first bin used
cwp_mn:	tst.w	(a3)+
	bne.s	cwp_mn1
	addq.w	#1,d5
	cmp.w	#FC_BINS,d5
	blo.s	cwp_mn
	moveq	#0,d5			; no frame
cwp_mn1:
	moveq	#0,d0
	move.w	d5,d0
	moveq	#3,d1
	bsr	fc_num
	lea	fc_t_max,a0
	bsr	fc_copy
	lea	fcr_hist+2*FC_BINS(a2),a3
	moveq	#FC_BINS,d5		; max: the last bin used
cwp_mx:	subq.w	#1,d5
	bmi.s	cwp_mx0
	tst.w	-(a3)
	beq.s	cwp_mx
	bra.s	cwp_mx1
cwp_mx0:
	moveq	#0,d5
cwp_mx1:
	moveq	#0,d0
	move.w	d5,d0
	moveq	#3,d1
	bsr	fc_num
	lea	fc_t_hist,a0
	bsr	fc_copy
	lea	fcr_hist(a2),a3
	moveq	#0,d5
cwp_h:	moveq	#0,d0
	move.w	(a3)+,d0
	beq.s	cwp_h1
	move.l	d0,d6			; frames
	moveq	#0,d0
	move.w	d5,d0			; VBL
	moveq	#1,d1
	bsr	fc_num
	move.l	a1,a4
	move.l	d6,d0
	moveq	#1,d1
	bsr	fc_num
	move.b	#':',(a4)		; " 12 31" becomes " 12:31"
cwp_h1:	addq.w	#1,d5
	cmp.w	#FC_BINS,d5
	blo.s	cwp_h
	lea	fc_t_seq,a0
	bsr	fc_copy
	lea	fcr_seq(a2),a3
	move.w	fcr_nseq(a2),d5
	bra.s	cwp_q1
cwp_q:	moveq	#0,d0
	move.b	(a3)+,d0
	moveq	#2,d1
	bsr	fc_num
cwp_q1:	dbra	d5,cwp_q
	rts

; fc_copy -- the text at a0 (ends with 0) to a1.
fc_copy:
	move.b	(a0)+,(a1)+
	bne.s	fc_copy
	subq.l	#1,a1
	rts

; fc_div -- d0.l = d0.l / d1.w (unsigned, 32 bits of quotient; 0 if d1 is
;   0).  Changes d0, d2, d3.
fc_div:
	tst.w	d1
	bne.s	fcd_1
	moveq	#0,d0
	rts
fcd_1:	moveq	#0,d3
	move.l	d0,d2
	clr.w	d2
	swap	d2			; the high word
	divu	d1,d2			; remainder : quotient high
	move.w	d2,d3			; quotient high
	move.w	d0,d2			; remainder : low word
	divu	d1,d2
	swap	d3
	move.w	d2,d3			; quotient high : low
	move.l	d3,d0
	rts

; fc_mul -- d0.l = d0.l * d1.w (d1 < 32768, the product < 2^32).  Changes
;   d0, d2, d3.
fc_mul:
	move.l	d0,d2
	swap	d2
	mulu	d1,d2			; high word * d1
	swap	d2
	clr.w	d2
	mulu	d1,d0			; low word * d1
	add.l	d2,d0
	rts

; fc_num -- d0.l in decimal to a1, right-aligned in d1 places (a space
;   first).  Changes d0-d4, a0.
fc_num:
	lea	fc_digits+12,a0
	moveq	#0,d4
	move.w	d1,-(sp)
fcn_d:	bsr.s	fc_div10
	add.b	#'0',d2
	move.b	d2,-(a0)
	addq.w	#1,d4
	tst.l	d0
	bne.s	fcn_d
	move.w	(sp)+,d1
	move.b	#' ',(a1)+
	sub.w	d4,d1			; places left
	ble.s	fcn_c
	subq.w	#1,d1
fcn_p:	move.b	#' ',(a1)+
	dbra	d1,fcn_p
fcn_c:	subq.w	#1,d4
fcn_k:	move.b	(a0)+,(a1)+
	dbra	d4,fcn_k
	rts

; fc_div10 -- d0.l = d0.l / 10, d2.w = the remainder.  Changes d3.
fc_div10:
	move.l	d0,d2
	clr.w	d2
	swap	d2
	divu	#10,d2
	move.w	d2,d3			; quotient high
	move.w	d0,d2
	divu	#10,d2			; remainder : quotient low
	swap	d3
	move.w	d2,d3
	move.l	d3,d0
	swap	d2			; the remainder
	rts

fc_name:	dc.b	'FRAMECLK.TXT',0
fc_t_min:	dc.b	'      frame VBL: min',0
fc_t_max:	dc.b	' max',0
fc_t_hist:	dc.b	'  hist',0
fc_t_seq:	dc.b	'  first',0
fc_t_head:	dc.b	'Frame clock (FRAME_CLOCK, FRAME_CLOCK.S), Timer C steps of 26 us.',13,10
		dc.b	'Bound sections (bit n = section n):',0
fc_t_cols:	dc.b	13,10
		dc.b	'Sections a frame, in steps: 0 rest, 1 Switch_screens, 2 waiting'
		dc.b	' (Anzeige_setzen), 3 M3_DisUpd, 4 Rotate_points, 5 Get_faces,',13,10
		dc.b	'6 sort, 7 Draw_faces, 8 put_dpoly, 9 draw_zoomshape,'
		dc.b	' 10 Show_MOVEP_screen, 11 Display_spells, 12 NPC_manager_3D,'
		dc.b	' 13 Insert_NPCs; then calls a frame of put_dpoly and draw_zoomshape.',13,10
		dc.b	'Each window has one place (map, x, y; dir 0 N 1 E 2 S 3 W at its'
		dc.b	' start); trn, mov = frames turned, moved.',13,10
		dc.b	'Under each window its frame times in VBL (VBL_counter from one'
		dc.b	' Switch_screens to the next): min, max, hist = vbl:frames'
		dc.b	' (31 = 31 or more), first = its first 40 frames in order.',13,10
		dc.b	'   nr  map    x    y  dir   trn   mov  vbls frames     steps vbl*100 work*100'
		dc.b	'       0       1       2       3       4       5       6'
		dc.b	'       7       8       9      10      11      12      13    dp    zs',13,10,0
	even

	SECTION	Fast_BSS,bss
fc_bound:	ds.b	1		; Clock_bind ran
fc_full:	ds.b	1		; the records are full or written
fc_deep:	ds.b	1		; a section went deeper than FC_DEPTH
fc_written:	ds.b	1
	even
fc_mask:	ds.w	1		; bit n: section n bound
fc_cur:		ds.w	1		; the running section
fc_sp:		ds.w	1		; bytes on fc_stack
fc_stack:	ds.w	FC_DEPTH
fc_last:	ds.l	1		; the last stamp
fc_wtime:	ds.l	1		; the window's start, steps
fc_wvbl:	ds.w	1		; the window's start, VBL_counter
fc_frames:	ds.w	1
fc_count:	ds.w	1		; records
fc_wmap:	ds.w	1		; the window's place
fc_wx:		ds.w	1
fc_wy:		ds.w	1
fc_wdir:	ds.w	1
fc_turned:	ds.w	1		; frames turned, moved in the window
fc_moved:	ds.w	1
fc_angle:	ds.l	1		; the frame before: Y_angle, Player_X, _Y
fc_px:		ds.l	1
fc_py:		ds.l	1
fc_prevvbl:	ds.w	1		; VBL_counter at the frame before
fc_nseq:	ds.w	1
fc_hist:	ds.w	FC_BINS
fc_seq:		ds.b	FC_SEQ
fc_sums:	ds.l	FC_SECTIONS
fc_calls:	ds.w	FC_SECTIONS
fc_records:	ds.b	fcr_size*FC_MAX
fc_digits:	ds.b	12
fc_text:	ds.b	FC_MAX*700+1000
	even
	SECTION	Program,code
