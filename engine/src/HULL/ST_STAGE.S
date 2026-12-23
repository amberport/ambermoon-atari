; HULL/ST_STAGE.S -- the combat window's standing picture (E49, docs/05c).
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the colour ST build (STAGE_ON, vorspann.i).

; ***************************************************************************
; Thalion's Draw_all_COMOBs (COMBAT/COMOBS.S) draws, per changed area (CA),
; the background and then every object from back to front, though most of
; them are the same calls as in the frame before; the effect in front of
; them is what changed.  Here these calls are recorded, and the standing
; part comes out of a finished picture (stg_pic) as one copy.  Thalion's
; code makes every call as before.
;
; **A pass** is one Draw_all_COMOBs: from the background's call
; (STAGE_BACKGROUND in Put_unmasked_block) to the CA's Pop_CA (STAGE_END).
; Between them STAGE_CALL hands every drawing call to Stage_call:
;   stg_on = 1  the call is only recorded, as long as it is the next one in
;               the picture's list; at the first other one (or at Stage_end)
;               stg_finish copies the CA's area out of the picture, and
;   stg_on = 2  from there on every call is drawn as always.
;   stg_on = 3  no call is drawn (a step left out, ST_STEPS.S).
; Calls whose box misses the CA draw nothing and count neither way.
; Nothing is allocated within a pass, so the recorded sources hold.
;
; **The picture**: the window's rows in screen format; its list of calls
; (stg_plist); per column of 16 points the rows that hold them (stg_vt,
; stg_vb).  Only what a CA asks for is drawn into it, with a margin
; (stg_fill), by the same routines with Work_screen **and**
; Off_screen bent to it: every row keeps its number and so its line set
; (Work_screen alone would mean a dummy screen, st_hilfs_flag).
;
; **Its list** grows by a call that was there in the redraw before too
; (STG_AGE; the call is then drawn onto the picture, inside the CA only).
; If the picture holds an object the CA's calls do not have, it starts anew
; with the calls in front that have that age.
;
; **When it holds:** as long as Data_change_count (loading, unpacking, new
; memory, Get_block) and st_zs_ver (palettes, the sets of the lines) stand.
; The sources are **not compared**: this relaxes finding 271 for the combat
; objects and the combat background (user, 2026-12-22, E49).  They lie in
; blocks loaded from files, or in Recolour_a_monster's copies, and Thalion
; changes them only in Recolour_monsters, before the first picture.
;
; Not in a pass: while a palette is still to come (st_nr_zustand: the calls
; are kept to be drawn again, ST_BLOCKS.S), and into any screen but the
; back one.
;
; Switches: NO_STAGE, the way back.  STG_AGE, STG_MARGIN: other values;
; STG_PAD: bytes of BSS more (which spells the imps' fight brings depends
; on where memory lies; two builds are compared in the same fight).
; STAGECHECK: at the end of every pass the area is set aside, all its calls
; are drawn as always, and the two are compared (stgc_passes, stgc_bad,
; stgc_longs, read in the debugger); the screen keeps the calls' picture.
; Counters in every build: stg_n_* below.
; ***************************************************************************
STG_Y		= 37			; Thalion's Combat_Y ...
STG_H		= 95			; ... Combat_height
STG_BLOCKS	= 20			; ... Combat_width / 16
	IFND	STG_MARGIN
STG_MARGIN	= 8			; rows filled beyond the CA (stg_fill)
	ENDC
	IFND	STG_AGE
STG_AGE		= 1			; redraws a call must have been the same
	ENDC
STG_MAX		= 40			; calls (Thalion's Max_COMOBs is 30)

SR_TYPE		= 0			; .w place in stg_tab
SR_SRC		= 2			; .l a0
SR_REGS		= 6			; .w d0..d7
SR_AGE		= 22			; .w redraws it was the same before this one
SR_SIZE		= 24
SR_KEY		= 22			; bytes compared

	SECTION	Fast_BSS,bss
	even
stg_pic:	ds.b	STG_H*SCRROW	; the picture
stg_plist:	ds.b	STG_MAX*SR_SIZE	; its calls
stg_lists:	ds.b	2*STG_MAX*SR_SIZE ; this redraw's calls, the last one's
stg_pend:	ds.l	1		; behind the picture's last call
stg_cur:	ds.l	1		; this redraw's list,
stg_cp:		ds.l	1		; ... behind its last call
stg_prev:	ds.l	1		; the redraw before: its list,
stg_vend:	ds.l	1		; ... behind its last call
stg_vp:		ds.l	1		; ... behind the call found last
stg_pp:		ds.l	1		; the picture's next call
stg_screen:	ds.l	1		; the back screen of this redraw
stg_dcc:	ds.w	1		; the picture holds for: Data_change_count
stg_zsv:	ds.l	1		; ... st_zs_ver
stg_vt:		ds.w	STG_BLOCKS	; per column the first row that is filled
stg_vb:		ds.w	STG_BLOCKS	; ... the last one; first > last: none
stg_x0:		ds.w	1		; the CA inside the window: columns of 16,
stg_x1:		ds.w	1
stg_y0:		ds.w	1		; ... rows
stg_y1:		ds.w	1
stg_px0:	ds.w	1		; ... points
stg_px1:	ds.w	1
stg_ca:		ds.w	4		; a clip area of ours
stg_mrows:	ds.w	1		; stg_fill: margin, rows
stg_mcols:	ds.w	1		; ... columns of 16
stg_step:	ds.w	1		; ... its fills of this picture (0..3)
stg_type:	ds.w	1		; the call's SR_TYPE
stg_n_passes:	ds.l	1		; passes
stg_n_ready:	ds.l	1		; ... with nothing to fill
stg_n_fills:	ds.l	1		; fills
stg_n_grown:	ds.l	1		; calls drawn onto the picture
stg_n_new:	ds.l	1		; pictures begun because the list did not fit
stg_n_stale:	ds.l	1		; ... because data or line sets changed
stg_n_plain:	ds.l	1		; passes drawn without the picture
	IFD	STG_PAD			; measuring only (above)
	ds.b	STG_PAD
	ENDC
	IFD	STAGECHECK
stgc_passes:	ds.l	1		; passes compared
stgc_bad:	ds.l	1		; ... that differed
stgc_longs:	ds.l	1		; longs that differed
stgc_where:	ds.l	1		; the last one's address on the screen
stgc_buf:	ds.b	STG_H*SCRROW
	ENDC
stg_on:		ds.b	1		; 0: no pass, 1: recording, 2: drawing, 3: left out
stg_replay:	ds.b	1		; <> 0: the calls are ours
	even
	SECTION	Program,code

; Stage_background -- from Put_unmasked_block, height STG_H (macro
; STAGE_BACKGROUND).
;   OUT: Z set: recorded, nothing to draw.  Z clear: draw.  Registers stay.
Stage_background:
	movem.l	d0-d7/a0-a6,-(sp)
	tst.b	stg_replay
	bne	sgb_no
	cmp.w	#STG_Y,d1
	bne	sgb_no
	cmp.w	#STG_BLOCKS,d6
	bne	sgb_no
	cmp.w	#Data_depth,d5
	bne	sgb_no
	tst.w	d0
	bne	sgb_no
	IFD	STEP_ON
	tst.b	skp_skip		; this step is left out (ST_STEPS.S)
	beq.b	sgb_step
	bsr	Step_pass
	movem.l	(sp)+,d0-d7/a0-a6
	cmp.w	d0,d0			; Z set: nothing to draw
	rts
sgb_step:
	ENDC
	move.l	Work_screen,d0
	cmp.l	Off_screen,d0
	bne	sgb_no
	tst.w	st_nr_zustand		; a palette is still to come
	bne	sgb_no
	; ---- the CA inside the window, whole columns ----
	move.l	CA_Sp,a1
	move.l	(a1),a1
	move.w	CA_X1(a1),d0
	bpl.b	sgb_x1
	moveq	#0,d0
sgb_x1:	move.w	CA_X2(a1),d1
	cmp.w	#STG_BLOCKS*16-1,d1
	ble.b	sgb_x2
	move.w	#STG_BLOCKS*16-1,d1
sgb_x2:	cmp.w	d1,d0
	bgt	sgb_no
	moveq	#15,d2
	and.w	d0,d2
	bne	sgb_no
	moveq	#15,d2
	and.w	d1,d2
	cmp.w	#15,d2
	bne	sgb_no
	move.w	CA_Y1(a1),d2
	cmp.w	#STG_Y,d2
	bge.b	sgb_y1
	moveq	#STG_Y,d2
sgb_y1:	move.w	CA_Y2(a1),d3
	cmp.w	#STG_Y+STG_H-1,d3
	ble.b	sgb_y2
	move.w	#STG_Y+STG_H-1,d3
sgb_y2:	cmp.w	d3,d2
	bgt	sgb_no
	move.w	d0,stg_px0
	move.w	d1,stg_px1
	lsr.w	#4,d0
	lsr.w	#4,d1
	move.w	d0,stg_x0
	move.w	d1,stg_x1
	move.w	d2,stg_y0
	move.w	d3,stg_y1
	; ---- does the picture still hold? ----
	jsr	St_zeilen_pruefen
	move.w	Data_change_count,d0
	cmp.w	stg_dcc,d0
	bne.b	sgb_stale
	move.l	st_zs_ver,d1
	cmp.l	stg_zsv,d1
	bne.b	sgb_stale
	tst.l	stg_pend		; the very first pass
	bne.b	sgb_holds
sgb_stale:
	addq.l	#1,stg_n_stale
	bsr	stg_empty
	move.w	Data_change_count,stg_dcc
	move.l	st_zs_ver,stg_zsv
sgb_holds:
	; ---- a new redraw: its list becomes the one before.  A second CA of
	; the same redraw begins the same list again ----
	tst.l	stg_cur
	bne.b	sgb_lists
	move.l	#stg_lists,stg_cur
	move.l	#stg_lists,stg_cp
	move.l	#stg_lists+STG_MAX*SR_SIZE,stg_prev
	move.l	#stg_lists+STG_MAX*SR_SIZE,stg_vend
sgb_lists:
	move.l	Off_screen,d0
	cmp.l	stg_screen,d0
	beq.b	sgb_same
	move.l	d0,stg_screen
	move.l	stg_cur,d0
	move.l	stg_prev,stg_cur
	move.l	d0,stg_prev
	move.l	stg_cp,stg_vend
sgb_same:
	move.l	stg_cur,stg_cp
	move.l	stg_prev,stg_vp
	move.l	#stg_plist,stg_pp
	addq.l	#1,stg_n_passes
	move.b	#1,stg_on
	movem.l	(sp)+,d0-d7/a0-a6
	clr.w	stg_type
	bra.b	Stage_call
sgb_no:	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#0,ccr			; Z clear: draw
	rts

; Stage_masked, _silhouette, _zoom, _zoom_silhouette -- a drawing call
; within a pass (macro STAGE_CALL, only while stg_on).
;   OUT: Z set: recorded, nothing to draw.  Z clear: draw.  Registers stay.
Stage_masked:
	move.w	#1*4,stg_type
	bra.b	Stage_call
Stage_silhouette:
	move.w	#2*4,stg_type
	bra.b	Stage_call
Stage_zoom:
	move.w	#3*4,stg_type
	bra.b	Stage_call
Stage_zoom_silhouette:
	move.w	#4*4,stg_type
Stage_call:
	IFD	STEP_ON
	cmp.b	#3,stg_on		; a pass of a step left out
	bne.b	sgc_step
	rts				; Z set: nothing to draw
sgc_step:
	ENDC
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	stg_cp,a1		; room for it?
	move.l	stg_cur,a2
	lea	STG_MAX*SR_SIZE(a2),a3
	cmpa.l	a3,a1
	bcc	sgc_differs		; no: draw from here on
	; ---- the record, and how long it has been the same ----
	move.w	stg_type,(a1)
	move.l	a0,SR_SRC(a1)
	movem.w	d0-d7,SR_REGS(a1)
	; It is looked for behind the last one found: objects come and go in
	; front of it, but the order stays.
	moveq	#0,d1
	move.l	stg_vp,a3
	move.l	stg_vend,a2
sgc_seek:
	cmpa.l	a2,a3
	bcc.b	sgc_age			; not in the redraw before
	cmp.l	SR_SRC(a3),a0
	bne.b	sgc_s1
	bsr	stg_equal
	beq.b	sgc_found
sgc_s1:	lea	SR_SIZE(a3),a3
	bra.b	sgc_seek
sgc_found:
	lea	SR_SIZE(a3),a2
	move.l	a2,stg_vp
	move.w	SR_AGE(a3),d1
	cmp.w	#1000,d1
	bcc.b	sgc_age
	addq.w	#1,d1
sgc_age:
	move.w	d1,SR_AGE(a1)
	lea	SR_SIZE(a1),a2
	move.l	a2,stg_cp
	cmp.b	#1,stg_on
	bne	sgc_draw
	; ---- recording: does it touch the CA, and is it the picture's next? ----
	move.l	a1,a3
	bsr	stg_touches
	bcs	sgc_skip		; it would draw nothing
	move.l	stg_pp,a3
sgc_next:
	cmpa.l	stg_pend,a3
	bcc.b	sgc_grow		; the picture has no more here
	bsr	stg_touches
	bcc.b	sgc_cmp
	lea	SR_SIZE(a3),a3
	bra.b	sgc_next
sgc_cmp:
	bsr	stg_equal
	bne.b	sgc_other
	lea	SR_SIZE(a3),a3
	move.l	a3,stg_pp
	bra.b	sgc_skip
	; ---- one more than the picture has: old enough to join it? ----
sgc_grow:
	cmp.w	#STG_AGE,SR_AGE(a1)
	bcs.b	sgc_other
	cmpa.l	#stg_plist+STG_MAX*SR_SIZE,a3
	bcc.b	sgc_other
	; Drawn onto the picture only inside the CA; what the picture holds
	; beside it lacks the call and is given up.
	bsr	stg_filled
	beq.b	sgc_join		; nothing filled yet: stg_fill draws it
	addq.l	#1,stg_n_grown
	move.l	a1,-(sp)
	moveq	#0,d0			; first the calls it has, no margin
	bsr	stg_fill
	bsr	stg_only_ca
	move.l	(sp),a1
	lea	SR_SIZE(a1),a2
	lea	stg_ca,a0
	move.w	stg_px0,CA_X1(a0)
	move.w	stg_px1,CA_X2(a0)
	move.w	stg_y0,CA_Y1(a0)
	move.w	stg_y1,CA_Y2(a0)
	bsr	stg_into_picture
	move.l	(sp)+,a1
sgc_join:
	bsr	stg_append
	move.l	stg_pend,stg_pp
sgc_skip:
	movem.l	(sp)+,d0-d7/a0-a6
	cmp.w	d0,d0			; Z set: nothing to draw
	rts
sgc_other:
	move.l	a3,stg_pp
	move.l	a1,a4			; the calls before this one
	bsr	stg_finish
	move.b	#2,stg_on
sgc_draw:
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#0,ccr			; Z clear: draw
	rts
sgc_differs:
	cmp.b	#1,stg_on
	bne.b	sgc_draw
	move.l	stg_pp,a3
	bra.b	sgc_other

; Stage_end -- from Pop_CA while stg_on (macro STAGE_END): the pass is over.
;   All registers are preserved.
Stage_end:
	movem.l	d0-d7/a0-a6,-(sp)
	cmp.b	#1,stg_on
	bne.b	sge_done
	move.l	stg_cp,a4
	bsr	stg_finish
sge_done:
	IFD	STAGECHECK
	cmp.b	#3,stg_on
	beq.b	sge_x
	sf	stg_on
	bsr	stg_check
sge_x:
	ENDC
	sf	stg_on
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; stg_finish -- the picture's part of the CA onto the screen, then the
; calls up to a4 that are not in it.
;   IN : a4 = behind the last call to be on the screen afterwards.
;   Takes all registers.
stg_finish:
	sf	stg_on
	; ---- has the picture an object here that the calls have not? ----
	move.l	stg_pp,a3
sgf_l:	cmpa.l	stg_pend,a3
	bcc.b	sgf_fits
	bsr	stg_touches
	bcc.b	sgf_new
	lea	SR_SIZE(a3),a3
	bra.b	sgf_l
sgf_new:
	addq.l	#1,stg_n_new
	bsr	stg_empty
	move.l	stg_cur,a1
sgf_n:	cmpa.l	a4,a1
	bcc.b	sgf_picture
	cmp.w	#STG_AGE,SR_AGE(a1)
	bcs.b	sgf_picture
	bsr	stg_append
	lea	SR_SIZE(a1),a1
	bra.b	sgf_n
sgf_fits:
	move.l	a4,a1
sgf_picture:
	cmpi.l	#stg_plist,stg_pend
	bne.b	sgf_copy
	addq.l	#1,stg_n_plain		; no picture yet: every call
	move.l	stg_cur,a1
	bra.b	sgf_rest
sgf_copy:
	movem.l	a1/a4,-(sp)
	moveq	#1,d0
	bsr	stg_fill
	bsr	stg_copy
	movem.l	(sp)+,a1/a4
sgf_rest:
	move.l	a4,a2
	bra	stg_run

; stg_empty -- the picture holds nothing.  Takes d0/a0.
stg_empty:
	clr.w	stg_step
	move.l	#stg_plist,stg_pend
	move.l	#stg_plist,stg_pp
	lea	stg_vt,a0
	moveq	#STG_BLOCKS-1,d0
sgy_l:	move.w	#1,(a0)			; first 1 > last 0
	clr.w	stg_vb-stg_vt(a0)
	addq.l	#2,a0
	dbf	d0,sgy_l
	rts

; stg_only_ca -- the picture holds the CA's area and nothing else.  Takes
; d0/a0.
stg_only_ca:
	lea	stg_vt,a0
	moveq	#0,d0
sgo_l:	move.w	#1,(a0)			; none
	clr.w	stg_vb-stg_vt(a0)
	cmp.w	stg_x0,d0
	blt.b	sgo_n
	cmp.w	stg_x1,d0
	bgt.b	sgo_n
	move.w	stg_y0,(a0)
	move.w	stg_y1,stg_vb-stg_vt(a0)
sgo_n:	addq.l	#2,a0
	addq.w	#1,d0
	cmp.w	#STG_BLOCKS,d0
	bcs.b	sgo_l
	rts

; stg_filled -- Z clear: some column is filled.  Takes d0/d1/a0.
stg_filled:
	lea	stg_vb,a0
	moveq	#STG_BLOCKS-1,d0
sgd_l:	tst.w	(a0)+
	dbne	d0,sgd_l
	rts

; stg_append -- the call a1 behind the picture's list.  Takes d0/a0/a2.
stg_append:
	move.l	stg_pend,a0
	move.l	a1,a2
	moveq	#SR_SIZE/4-1,d0
sga_l:	move.l	(a2)+,(a0)+
	dbf	d0,sga_l
	move.l	a0,stg_pend
	rts

; stg_equal -- Z set: the records a1 and a3 are the same call.  All
; registers stay.
stg_equal:
	movem.l	a1/a3,-(sp)
	REPT	SR_KEY/4
	cmpm.l	(a1)+,(a3)+
	bne.b	sgq_x
	ENDR
	cmpm.w	(a1)+,(a3)+
sgq_x:	movem.l	(sp)+,a1/a3
	rts

; stg_touches -- C clear: the call a3 has points in the CA (by its box).
; Takes d0/d1.
stg_touches:
	move.w	SR_REGS+2*6(a3),d1	; width: blocks, or points in a zoom
	cmp.w	#3*4,SR_TYPE(a3)
	bcc.b	sgt_w
	lsl.w	#4,d1
sgt_w:	tst.w	d1
	ble.b	sgt_no
	move.w	SR_REGS(a3),d0
	cmp.w	stg_px1,d0
	bgt.b	sgt_no
	add.w	d1,d0
	cmp.w	stg_px0,d0
	ble.b	sgt_no
	move.w	SR_REGS+2*7(a3),d1	; height
	ble.b	sgt_no
	move.w	SR_REGS+2*1(a3),d0
	cmp.w	stg_y1,d0
	bgt.b	sgt_no
	add.w	d1,d0
	cmp.w	stg_y0,d0
	ble.b	sgt_no
	move.w	#0,ccr
	rts
sgt_no:	move.w	#1,ccr
	rts

; stg_fill -- what the CA needs of the picture and it does not hold yet,
; drawn from the picture's list.  Takes all registers.
;   Not one box around all of it but strips: the columns that hold nothing
; at the CA's left and right, and above and below the others.  An effect
; that grows asks for a thin frame, mostly background; the objects in the
; middle are not drawn again.
;   d0.w <> 0: with a margin to the outside, STG_MARGIN rows and, from the
; second fill of the same picture on, twice as many each time, with 1, 2, 4
; columns: a ring that grows would else ask every other frame.
stg_fill:
	moveq	#0,d1
	moveq	#0,d2
	tst.w	d0
	beq.b	sgl_more
	move.w	stg_step,d0
	moveq	#STG_MARGIN,d1
	lsl.w	d0,d1			; rows
	moveq	#1,d2
	lsl.w	d0,d2
	lsr.w	#1,d2			; columns
sgl_more:
	move.w	d1,stg_mrows
	move.w	d2,stg_mcols
	; ---- the columns that hold a part of the CA: first d4 .. last d5;
	; the rows all of them hold: d6..d7 ----
	moveq	#-1,d4
	moveq	#-1,d5
	move.w	stg_y0,d6
	move.w	stg_y1,d7
	move.w	stg_x0,d0
sgl_col:
	bsr	stg_column		; d1..d2 what column d0 holds of the CA
	bcs.b	sgl_none
	tst.w	d4
	bmi.b	sgl_first
	move.w	d5,d3
	addq.w	#1,d3
	cmp.w	d3,d0
	bne.b	sgl_whole		; a hole between them: all of it
	bra.b	sgl_held
sgl_first:
	move.w	d0,d4
sgl_held:
	move.w	d0,d5
	cmp.w	d1,d6
	bge.b	sgl_h1
	move.w	d1,d6
sgl_h1:	cmp.w	d2,d7
	ble.b	sgl_none
	move.w	d2,d7
sgl_none:
	addq.w	#1,d0
	cmp.w	stg_x1,d0
	ble.b	sgl_col
	tst.w	d4
	bmi.b	sgl_whole		; it holds nothing
	cmp.w	d6,d7
	blt.b	sgl_whole		; no row common to all
	cmp.w	stg_x0,d4
	bne.b	sgl_strips
	cmp.w	stg_x1,d5
	bne.b	sgl_strips
	cmp.w	stg_y0,d6
	bne.b	sgl_strips
	cmp.w	stg_y1,d7
	bne.b	sgl_strips
	addq.l	#1,stg_n_ready
	rts
sgl_whole:
	bsr	sgl_count
	move.w	stg_x0,d4
	move.w	stg_x1,d5
	move.w	stg_y0,d6
	move.w	stg_y1,d7
	sub.w	stg_mcols,d4
	add.w	stg_mcols,d5
	sub.w	stg_mrows,d6
	add.w	stg_mrows,d7
	bra	stg_box
sgl_strips:
	bsr	sgl_count
	movem.w	d4-d7,-(sp)		; the part in the middle
	; ---- above and below it ----
	cmp.w	stg_y0,d6
	beq.b	sgl_s1
	move.w	d6,d7
	subq.w	#1,d7
	move.w	stg_y0,d6
	sub.w	stg_mrows,d6
	bsr	stg_box
sgl_s1:	movem.w	(sp),d4-d7
	cmp.w	stg_y1,d7
	beq.b	sgl_s2
	move.w	d7,d6
	addq.w	#1,d6
	move.w	stg_y1,d7
	add.w	stg_mrows,d7
	bsr	stg_box
	; ---- left and right of it, the corners too ----
sgl_s2:	movem.w	(sp),d4-d7
	cmp.w	stg_x0,d4
	beq.b	sgl_s3
	move.w	d4,d5
	subq.w	#1,d5
	move.w	stg_x0,d4
	sub.w	stg_mcols,d4
	bsr	stg_rows
sgl_s3:	movem.w	(sp)+,d4-d7
	cmp.w	stg_x1,d5
	beq.b	sgl_x
	move.w	d5,d4
	addq.w	#1,d4
	move.w	stg_x1,d5
	add.w	stg_mcols,d5
	bra	stg_rows
sgl_count:
	addq.l	#1,stg_n_fills
	tst.w	stg_mrows
	beq.b	sgl_x
	cmp.w	#3,stg_step
	bcc.b	sgl_x
	addq.w	#1,stg_step
sgl_x:	rts

; stg_column -- what column d0 of the picture holds of the CA's rows:
; d1..d2, C clear; C set: nothing.  Takes a0.
stg_column:
	move.w	d0,a0
	adda.w	a0,a0
	adda.l	#stg_vt,a0
	move.w	(a0),d1
	move.w	stg_vb-stg_vt(a0),d2
	cmp.w	stg_y0,d1
	bge.b	sgu_1
	move.w	stg_y0,d1
sgu_1:	cmp.w	stg_y1,d2
	ble.b	sgu_2
	move.w	stg_y1,d2
sgu_2:	cmp.w	d1,d2
	blt.b	sgu_no
	move.w	#0,ccr
	rts
sgu_no:	move.w	#1,ccr
	rts

; stg_rows -- stg_box with the CA's rows and the margin.
stg_rows:
	move.w	stg_y0,d6
	move.w	stg_y1,d7
	sub.w	stg_mrows,d6
	add.w	stg_mrows,d7
	; falls into stg_box

; stg_box -- the columns d4..d5, rows d6..d7 (cut to the window) of the
; picture drawn from its list; the columns hold them now, with what they
; had beside it.  Takes all registers.
stg_box:
	tst.w	d4
	bpl.b	sgl_l
	moveq	#0,d4
sgl_l:	cmp.w	#STG_BLOCKS-1,d5
	ble.b	sgl_r
	moveq	#STG_BLOCKS-1,d5
sgl_r:	cmp.w	#STG_Y,d6
	bge.b	sgl_t
	moveq	#STG_Y,d6
sgl_t:	cmp.w	#STG_Y+STG_H-1,d7
	ble.b	sgl_b
	move.w	#STG_Y+STG_H-1,d7
sgl_b:	move.w	d4,d0
sgl_v:	move.w	d0,a0
	adda.w	a0,a0
	adda.l	#stg_vt,a0
	move.w	(a0),d1
	move.w	stg_vb-stg_vt(a0),d2
	cmp.w	d1,d2
	blt.b	sgl_vnew
	move.w	d2,d3
	addq.w	#1,d3
	cmp.w	d6,d3
	blt.b	sgl_vnew		; a gap between them: only the box
	move.w	d1,d3
	subq.w	#1,d3
	cmp.w	d7,d3
	bgt.b	sgl_vnew
	cmp.w	d6,d1
	ble.b	sgl_v1
	move.w	d6,d1
sgl_v1:	cmp.w	d7,d2
	bge.b	sgl_vset
	move.w	d7,d2
	bra.b	sgl_vset
sgl_vnew:
	move.w	d6,d1
	move.w	d7,d2
sgl_vset:
	move.w	d1,(a0)
	move.w	d2,stg_vb-stg_vt(a0)
	addq.w	#1,d0
	cmp.w	d5,d0
	ble.b	sgl_v
	lea	stg_ca,a0
	lsl.w	#4,d4
	lsl.w	#4,d5
	add.w	#15,d5
	move.w	d4,CA_X1(a0)
	move.w	d5,CA_X2(a0)
	move.w	d6,CA_Y1(a0)
	move.w	d7,CA_Y2(a0)
	lea	stg_plist,a1
	move.l	stg_pend,a2
	; falls into stg_into_picture

; stg_into_picture -- the calls a1..a2 into the picture, cut against the
; clip area a0.  Takes all registers.
stg_into_picture:
	jsr	Push_CA
	addq.b	#1,zeiger_sperre	; the VBL keeps its pointer out of it
	move.b	st_nr_aktiv,-(sp)
	st	st_nr_aktiv		; not calls to be kept for a palette
	move.b	stg_on,-(sp)
	sf	stg_on
	move.l	Work_screen,-(sp)
	move.l	Off_screen,-(sp)
	move.l	#stg_pic-STG_Y*SCRROW,d0
	move.l	d0,Work_screen
	move.l	d0,Off_screen
	bsr.b	stg_run
	jsr	Pop_CA			; before stg_on comes back: ours, not the pass's
	move.l	(sp)+,Off_screen
	move.l	(sp)+,Work_screen
	move.b	(sp)+,stg_on
	move.b	(sp)+,st_nr_aktiv
	subq.b	#1,zeiger_sperre
	rts

; stg_run -- the calls a1 up to a2 (not itself), drawn as always.  Takes
; all registers but a5/a6.
stg_run:
	st	stg_replay
sgr_l:	cmpa.l	a2,a1
	bcc.b	sgr_x
	movem.w	SR_REGS(a1),d0-d7
	move.l	SR_SRC(a1),a0
	lea	stg_tab(pc),a3
	adda.w	SR_TYPE(a1),a3
	move.l	(a3),a3
	movem.l	a1-a2,-(sp)
	jsr	(a3)
	movem.l	(sp)+,a1-a2
	lea	SR_SIZE(a1),a1
	bra.b	sgr_l
sgr_x:	sf	stg_replay
	rts
stg_tab:
	dc.l	Put_unmasked_block
	dc.l	Put_masked_block
	dc.l	Put_masked_silhouette
	dc.l	Draw_zoom_shape
	dc.l	Draw_zoom_silhouette

; stg_area -- the CA's area: a0 = in the window's buffer a0, a1 = on the
; back screen, d6 = longs a row, d7 = rows - 1.  Takes d0/d1.
stg_area:
	move.w	stg_x0,d0
	lsl.w	#3,d0			; bytes to the first column
	move.w	stg_y0,d1
	mulu.w	#SCRROW,d1
	move.l	Work_screen,a1
	adda.l	d1,a1
	adda.w	d0,a1
	sub.l	#STG_Y*SCRROW,d1
	adda.l	d1,a0
	adda.w	d0,a0
	move.w	stg_x1,d6
	sub.w	stg_x0,d6
	addq.w	#1,d6
	add.w	d6,d6
	move.w	stg_y1,d7
	sub.w	stg_y0,d7
	rts

; stg_copy -- the CA's area out of the picture onto the back screen.  Takes
; d0/d1/d5-d7/a0-a4.
stg_copy:
	lea	stg_pic,a0
	bsr.b	stg_area
stg_blit:				; (also stg_check's way back)
	moveq	#2*STG_BLOCKS,d5
	sub.w	d6,d5
	add.w	d5,d5			; two bytes a move
	lea	sgk_moves(pc,d5.w),a4
	add.w	d6,d6
	add.w	d6,d6			; bytes a row
	move.w	#SCRROW,d5
	sub.w	d6,d5			; to the next one
sgk_row:
	jmp	(a4)
sgk_moves:
	REPT	2*STG_BLOCKS
	move.l	(a0)+,(a1)+
	ENDR
	adda.w	d5,a0
	adda.w	d5,a1
	dbf	d7,sgk_row
	rts

	IFD	STAGECHECK
; stg_check -- the pass's area set aside, its calls drawn as always, both
; compared.  Takes all registers.
stg_check:
	lea	stgc_buf,a0
	bsr	stg_area
	exg	a0,a1			; the screen's area into the buffer
	bsr	stg_blit
	move.l	stg_cur,a1
	move.l	stg_cp,a2
	bsr	stg_run
	addq.l	#1,stgc_passes
	lea	stgc_buf,a0
	bsr	stg_area
	move.w	d6,d5
	add.w	d5,d5
	add.w	d5,d5
	neg.w	d5
	add.w	#SCRROW,d5
	moveq	#0,d3			; longs that differ
sgx_row:
	move.w	d6,d4
	subq.w	#1,d4
sgx_l:	cmpm.l	(a0)+,(a1)+
	beq.b	sgx_same
	addq.l	#1,d3
	move.l	a1,stgc_where
sgx_same:
	dbf	d4,sgx_l
	adda.w	d5,a0
	adda.w	d5,a1
	dbf	d7,sgx_row
	add.l	d3,stgc_longs
	tst.l	d3
	beq.b	sgx_x
	addq.l	#1,stgc_bad
sgx_x:	rts
	ENDC
