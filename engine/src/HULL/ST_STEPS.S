; HULL/ST_STEPS.S -- a late combat step leaves out the next one.
; DEVIATION (goal 1) D17
; Part of ST_LIB.S, colour ST only (STEP_ON, vorspann.i); works on the
; passes of ST_STAGE.S.  NO_STEPSKIP, the way back; STEP_LATE, another limit.

; ***************************************************************************
; Thalion's spell effects count steps (loops over Update_combat_screen), so
; an effect that is drawn slowly also lasts longer.  Here, when drawing a
; step took STEP_LATE ticks (1/50 s) or more, the next one is worked out by
; Thalion's code but not drawn, and the picture before it stays for its
; time.  Never two in a row.  Every step is still counted: Thalion's loops,
; sounds, timers and positions are the same, only pictures are missing.
;
; **How.**  Thalion's Draw_combat_screen (COMBAT/COMOBS.S) runs in the
; screen queue, behind the swap.  For a step left out:
;   - its passes (Draw_all_COMOBs, one per changed area, CA) draw nothing;
;     Step_pass keeps their CAs.  The back screen was brought level with the
;     shown one before (Duplicate_block), so both now hold the same picture;
;   - the swap that follows is an ordinary one.  Thalion's things that are
;     drawn once per screen (portraits, the tactic field) need it;
;   - in the next step nothing is to be duplicated (STEP_DUPLICATE), and the
;     CAs kept go into Thalion's list with Thalion's Add_combat_CA, before it
;     is drawn (Step_claim).  So this step draws what changed in both, and
;     the step after it duplicates all of that.
; Drawn always: a step that redraws the whole window (Update_command), the
; steps of Update_screen (texts and pauses), and everything outside a round
; (Fighting).
;
; STEPCHECK: after every step drawn the whole window is drawn once more and
; compared (skpc_steps, skpc_bad, skpc_longs; skpc_abad: of the bad ones,
; right behind a step left out; with STEP_NEG=1 it must find some).  The
; screen keeps the first picture.
; ***************************************************************************
	IFND	STEP_LATE
STEP_LATE	= 4			; ticks for drawing one step (user, 2026-12-22)
	ENDC
SKP_MAX		= 30			; Thalion's Max_COMOBs, the size of the list

	SECTION	Fast_BSS,bss
	even
skp_cas:	ds.b	SKP_MAX*CA_data_size ; the CAs of the step left out
skp_nr:		ds.w	1		; ... how many
skp_t0:		ds.w	1		; Tick50 when the queue began
skp_time:	ds.w	1		; ticks the last step took
skp_n_steps:	ds.l	1		; steps in a round
skp_n_late:	ds.l	1		; ... that took STEP_LATE or more
skp_n_skipped:	ds.l	1		; ... left out
	IFD	STEPCHECK
skpc_steps:	ds.l	1
skpc_bad:	ds.l	1
skpc_abad:	ds.l	1
skpc_longs:	ds.l	1
skpc_where:	ds.l	1
skpc_passes:	ds.l	1		; stg_n_passes at the last check
skpc_buf:	ds.b	STG_H*SCRROW
skpc_after:	ds.b	1
	ENDC
skp_skip:	ds.b	1		; <> 0: the running step is left out
skp_carry:	ds.b	1		; <> 0: the one before was, CAs are kept
	even
	SECTION	Program,code

; Step_begin -- behind the swap in Switch_screens (macro STEP_BEGIN): is the
; step to come drawn?  All registers stay.
Step_begin:
	move.w	Tick50,skp_t0
	sf	skp_skip
	clr.w	skp_nr_new
	tst.b	Fighting		; Thalion's, COMBAT.S
	beq.b	stb_x
	addq.l	#1,skp_n_steps
	tst.b	skp_carry		; the one before was left out
	bne.b	stb_x
	cmp.w	#STEP_LATE,skp_time
	bcs.b	stb_x
	tst.b	Update_command		; the whole window
	bne.b	stb_x
	st	skp_skip
stb_x:	rts

; Step_end -- behind the screen queue (macro STEP_END).  All registers stay.
Step_end:
	move.l	d0,-(sp)
	move.w	Tick50,d0
	sub.w	skp_t0,d0
	move.w	d0,skp_time
	cmp.w	#STEP_LATE,d0
	bcs.b	ste_1
	addq.l	#1,skp_n_late
ste_1:	tst.b	skp_skip
	beq.b	ste_drawn
	sf	skp_skip
	move.w	skp_nr_new,d0
	beq.b	ste_x			; nothing changed: nothing left out
	move.w	d0,skp_nr
	st	skp_carry
	clr.l	stg_screen		; ST_STAGE.S: the next pass is a new redraw's
	addq.l	#1,skp_n_skipped
	IFD	STEPCHECK
	bra.b	ste_x
ste_drawn:
	bsr	Step_check
	ELSE
ste_drawn:
	ENDC
ste_x:	move.l	(sp)+,d0
	rts

; Step_pass -- from Stage_background: a pass of a step left out begins.
; Takes d0/a0-a2.
Step_pass:
	move.w	skp_nr_new,d0
	cmp.w	#SKP_MAX,d0
	bcc.b	stq_x			; Thalion's list has no more either
	addq.w	#1,skp_nr_new
	mulu.w	#CA_data_size,d0
	lea	skp_cas,a0
	adda.w	d0,a0
	move.l	CA_Sp,a1
	move.l	(a1),a1
	move.w	CA_X1(a1),CA_X1(a0)
	move.w	CA_X2(a1),CA_X2(a0)
	move.w	CA_Y1(a1),CA_Y1(a0)
	move.w	CA_Y2(a1),CA_Y2(a0)
stq_x:	move.b	#3,stg_on
	rts

; Step_claim -- from Claim_pointer while skp_carry (macro STEP_CLAIM).
; Between working out the objects and drawing them Draw_combat_screen
; fetches one block, Combat_zoom_screen_handle: there the kept CAs join its
; list.  IN: d0.b = handle.  All registers stay.
Step_claim:
	cmp.b	Combat_zoom_screen_handle,d0
	bne.b	stc_no
	sf	skp_carry
	IFD	STEPCHECK
	st	skpc_after
	ENDC
	tst.b	Complete_update		; it draws the whole window anyway
	bne.b	stc_no
	movem.l	d0-d4/a0,-(sp)
	lea	skp_cas,a0
	move.w	skp_nr,d4
	IFD	STEP_NEG		; STEPCHECK's own test: the CAs are lost
	moveq	#0,d4
	ENDC
	bra.b	stc_n
stc_l:	cmp.w	#SKP_MAX,Nr_combat_CAs
	bcc.b	stc_all
	move.w	CA_X1(a0),d0
	move.w	CA_Y1(a0),d1
	move.w	CA_X2(a0),d2
	move.w	CA_Y2(a0),d3
	jsr	Add_combat_CA
	lea	CA_data_size(a0),a0
stc_n:	dbf	d4,stc_l
	bra.b	stc_x
stc_all:				; no room in the list: the whole window
	clr.w	Nr_combat_CAs
	moveq	#0,d0
	moveq	#STG_Y,d1
	move.w	#STG_BLOCKS*16-1,d2
	move.w	#STG_Y+STG_H-1,d3
	jsr	Add_combat_CA
stc_x:	movem.l	(sp)+,d0-d4/a0
stc_no:	rts

	SECTION	Fast_BSS,bss
	even
skp_nr_new:	ds.w	1		; CAs of the step that runs
	SECTION	Program,code

	IFD	STEPCHECK
; Step_check -- the window as drawn, then drawn as a whole, compared.  All
; registers stay.
Step_check:
	movem.l	d0-d7/a0-a6,-(sp)
	tst.b	Fighting
	beq	spc_x
	move.l	stg_n_passes,d0		; no pass: not the combat screen's queue
	cmp.l	skpc_passes,d0
	beq	spc_x
	move.l	d0,skpc_passes
	move.l	Off_screen,a0
	lea	STG_Y*SCRROW(a0),a0
	lea	skpc_buf,a1
	move.w	#STG_H*SCRROW/4-1,d0
spc_1:	move.l	(a0)+,(a1)+
	dbf	d0,spc_1
	lea	Combat_CA,a0
	jsr	Push_CA
	st	stg_replay
	jsr	Draw_all_COMOBs
	sf	stg_replay
	jsr	Pop_CA
	moveq	#0,d1
	move.l	Off_screen,a0
	lea	STG_Y*SCRROW(a0),a0
	lea	skpc_buf,a1
	move.w	#STG_H*SCRROW/4-1,d0
spc_2:	move.l	(a1)+,d2
	cmp.l	(a0),d2
	beq.b	spc_3
	addq.l	#1,d1
	move.l	a0,skpc_where
spc_3:	move.l	d2,(a0)+
	dbf	d0,spc_2
	addq.l	#1,skpc_steps
	add.l	d1,skpc_longs
	tst.l	d1
	beq.b	spc_x
	addq.l	#1,skpc_bad
	tst.b	skpc_after
	beq.b	spc_x
	addq.l	#1,skpc_abad
spc_x:	sf	skpc_after
	movem.l	(sp)+,d0-d7/a0-a6
	rts
	ENDC
