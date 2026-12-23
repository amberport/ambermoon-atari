; ***************************************************************************
; FRAME_CLOCK.S -- a clock for the frame, 3D and 2D, on the real machines (measuring
; build, switch FRAME_CLOCK; both engines, 68000 and 68030).  Falcon Tempo's file (E31, 2026-11-16).
;
; Wish of the cloud session, docs/archiv/handover-st-2026-11-12.md part 2, (a) and
; (b) together (user, 2026-11-12).  Hatari's 68030 does not show the bus,
; and the hardware had only the bar of ZEIGERTAKT, in whole VBL.
;
; The clock: TOS's 200 Hz counter _hz_200 with the counter of MFP Timer C
; that drives it, 192 steps of 26 us each 1/200 s (as mm_uhr in MUSIK_SUP.S,
; which exists only in the Falcon's MUSIKMESS build).
;
; The sections: once at the start (D3_bind, D3_FRAME.S, behind its own rows),
; Clock_bind turns the first instruction of each routine in fc_table into
; "jmp" to a wrapper of ours.  The wrapper stamps the clock (fc_in), runs the
; routine's first instructions (copied into fc_tramp_n, then a jmp back
; behind them), stamps again (fc_out) and returns.  The time between two
; stamps goes to the section that was running, so each section's time is
; its own, without the sections called from it (a stack of 16).  What runs
; outside every section (Thalion's main loop, the rest of the game) is
; section 0.  Interrupts count to the section they interrupted, except the
; VBL, which is a section of its own since 2026-11-19 (21, below).
;
; The items of the frame one by one (E31 phase 1, 2026-11-17): Draw_horizon
; is bound as above (16).  Since E31 phase 2 (2026-11-18) put_dpoly (8),
; draw_zoomshape (9), Draw_floor (14) and Draw_ceiling (15) are ours and
; stamp themselves through FC_DIRECT (D3_FRAME.S), as do floor and ceiling
; drawn later (17, D9 step 3), the column loops of walls (18, Wall_columns)
; and of enlarged objects (19, Zoom_columns); since E33 stage 2 (2026-11-19) the
; making of the renderer's forms (20, Tex_make_all, D3_TEX.S).  With D3_THALION the four whole
; routines are Thalion's pieces (<name>_thalion): their sections 8, 9, 14,
; 15 then stay empty, and 17-19 too; the measurement of Thalion's side by
; item is that of phase 1 (T82).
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
; itself where it was made, standing or turning (user, 2026-11-12, T115).  Clock_write writes them as text to a file named after the program (fc_name);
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
; 2D and load peaks (wish of main, 2026-11-19, user "los"): the clock binds
; at the start (D3_einrichten -> D3_bind -> Clock_bind, before the start
; menu), so a run in 2D is measured from its beginning.  On a 2D map
; (Current_map_type below Map_3D) a window ends only on another map, not on
; another field: each 2D step changes Map_Xcoord/Map_Ycoord.  Sections of 2D:
; Thalion's map build Display_2D_map (22), the library's Put_unmasked_icon
; (23), Put_masked_icon (24), Put_masked_block2 (25), the tile fetch (26:
; Kachel_holen on the Falcon, hit and miss together: the miss path lies
; inside the routine, where nothing can be bound), and Thalion's wait
; My_vsync (27), which counts as waiting like Anzeige_setzen.  On the ST
; since T159 (ST's E46, ST_KACHEL_FAST) Unmasked_icon and Masked_icon take
; the tile hit inline, so there 26 (St_kachel, its entry unchanged and still
; bound) holds only the misses and Pm2_schnell's calls; the hits count to
; 23 and 24.  And on the ST a full build draws the 2D map without E46's
; tile pairs: the wrappers of 23 and 24 put 4 bytes on the stack, so the
; return addresses the pairs look for do not match.  The light build
; (FC_LIGHT) binds neither and keeps the pairs (T159 is measured with it).
; The VBL (Raster_vbl: raster, pointer, music, Thalion's VblQ; RASTER.S) is
; section 21 and no longer counts to the section it interrupted; work in it
; is work.  A stamp raises the interrupt level to 5 (the VBL is 4, the MFP
; with Timer C 6), so the VBL cannot come between reading the clock and
; booking it.
;
; The VBL in its parts (2026-11-20, user "dann los": the Falcon's VBL is 13 %
; of the machine on the hardware against 7-8 % in Hatari, so its cause is
; measured there): inside 21 the raster part (28: Raster_start, St_raster_vbl
; on the ST; RASTER.S stamps it), the pointer drawn into the visible screen
; (29: Zeiger_nachfuehren, LIBRARY.S, bound), Thalion's VblQ (30:
; VblQ_handler, MODULE_C.S, bound) and the music (31: Musik_vbl, MUSIK_SUP.S
; stamps it: mixer hand-over to the DSP and Thalion's tick, or the YM
; player).  What stays in 21: the counters, Basis_setzen, Maus_vbl and the
; colours of Drugged_FX.  In the light build too: four pairs a VBL more.
;
; Per frame the pure work (frame time minus the waiting of sections 2 and
; 27) goes into a second histogram, in tenths of a VBL, with its maximum per
; window: a 4 VBL frame that works 3.1 VBL has reserve, one that works 3.9
; has none.  The length of a VBL in Timer C steps is measured once at the
; bind (_frclock, 8 VBL) and written into the file's head, with what a pair
; of stamps costs (the clock's own share, in hundredths of a step; a section
; called n times a frame carries about n pairs).
;
; The TT (main's wish, 2026-12-03): Anzeige_setzen begins with a call of
; Tt_new_front there (SHOW_NEW_FRONT, vorspann.i), which doubles the new
; screen's lines into the shown picture.  That copy is work, so on the TT
; Tt_new_front is section 28 (in the light build too), and the VBL's raster
; part, empty on the TT, is not stamped.
;
; The light build FC_LIGHT (suggestion of main, 2026-11-19): only the frame
; (1), the waiting (2, 27) and the VBL (21) are stamped, a few pairs a frame,
; so its frame times are those of play; the full build gives the sections.
;
; No DEVIATION: a measuring build like D3CHECK.  Without the switch this
; file is not assembled.
; ***************************************************************************

FC_WINDOW	equ	500		; VBL a window: 10 s at 50 Hz
FC_MAX		equ	180		; windows kept: half an hour
FC_BINS		equ	32		; frame times 0 .. 31 VBL, the last 31 or more
FC_SEQ		equ	40		; frame times kept in order a window
FC_SECTIONS	equ	32
FC_WBINS	equ	200		; work a frame in tenths of a VBL: 0 .. 19.9, the last more
FC_PAIRS	equ	100		; stamp pairs timed at the bind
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
fcr_wmax	equ	fcr_nseq+2	; word: the most work a frame, tenths of a VBL
fcr_whist	equ	fcr_wmax+2	; word each bin: frames of that much work
fcr_size	equ	fcr_whist+2*FC_WBINS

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
	FC_WRAP	14
	FC_WRAP	15
	FC_WRAP	16
	FC_WRAP	22
	FC_WRAP	23
	FC_WRAP	24
	FC_WRAP	25
	FC_WRAP	26
	FC_WRAP	27
	IFD	ZIEL_TT
	FC_WRAP	28		; the TT: the doubling copy (Tt_new_front)
	ENDC
	FC_WRAP	29
	FC_WRAP	30

; ---------------------------------------------------------------------------
; The table: routine, section, bytes to copy, the word at +0 and one more
; word (offset, value; offset 0: none).  Bytes with bit 15 set: a bsr.w
; follows the copied bytes and is turned into jsr abs.l.  Bytes $4000: the
; routine is a bare bra.w (4 bytes, other code right behind it), so it is
; not overwritten: its displacement is pointed at the section's landing
; place in fc_pads (RASTER.S, within its reach), and the trampoline jumps to
; the bra's old target.  Two entries for
; one section: the first that fits is bound.  Words: the build of
; 2026-11-12 (0.8.5, 1d2364c).
; ---------------------------------------------------------------------------
fc_table:
	dc.l	Switch_screens
	dc.w	1,10,$48E7,4,$4BF9	; movem.l, lea abs.l,a5
	dc.l	Anzeige_setzen
	IFD	ZIEL_TT
	dc.w	2,$8002,$3F00,2,$6100	; move.w d0,-(sp); bsr.w Tt_new_front (SHOW_NEW_FRONT,
				; a jsr vasm shortens)
	; the TT: the doubling copy into the shown picture is work, not waiting
	; (28; RASTER.S does not stamp its raster part there, which is empty)
	dc.l	Tt_new_front
	dc.w	28,6,$4AB9,0,0		; tst.l abs.l; then beq.b, back behind the copy
	ELSE
	dc.w	2,8,$3F00,2,$3039	; move.w d0,-(sp); move.w abs.l,d0
	ENDC
	IFND	FC_LIGHT		; the light build: only 1, 2, 21, 27 (below)
	dc.l	M3_DisUpd
	dc.w	3,10,$48E7,4,$42B9	; movem.l; clr.l abs.l
	dc.l	Rotate_points
	dc.w	4,8,$C07C,4,$C27C	; and.w #,d0; and.w #,d1
	dc.l	Get_faces
	dc.w	5,10,$2F00,2,$7000	; move.l d0,-(sp); moveq; move.b abs.l,d0
	dc.l	Quicksort
	dc.w	6,6,$4EF9,0,0		; bound by D3_bind: jmp Sort_faces
	dc.l	Quicksort
	dc.w	6,6,$2248,4,$5340	; Thalion's: move.l a0,a1; move.w d7,d0; subq
	dc.l	Draw_faces
	dc.w	7,8,$33FC,2,$0000	; move.w #0,abs.l (68000 build)
	dc.l	Draw_faces
	dc.w	7,6,$4279,0,0		; clr.w abs.l (vasm's choice for the 68030)
	; 8 put_dpoly and 9 draw_zoomshape are ours and stamp themselves
	dc.l	Show_MOVEP_screen
	dc.w	10,10,$48E7,4,$2279	; movem.l; move.l abs.l,a1
	dc.l	Display_spells
	dc.w	11,10,$48E7,4,$43F9	; movem.l; lea abs.l,a1
	dc.l	NPC_manager_3D
	dc.w	12,$8004,$48E7,4,$6100	; movem.l; bsr.w Get_CD_value
	dc.l	Insert_NPCs
	dc.w	13,10,$48E7,4,$2279	; movem.l; move.l abs.l,a1
	; E31 phase 1 (2026-11-17): the items of M3_DisUpd one by one; 14
	; Draw_floor and 15 Draw_ceiling are ours and stamp themselves
	dc.l	Draw_horizon
	dc.w	16,10,$48E7,4,$3039	; movem.l; move.w abs.l,d0
	; 2D (2026-11-19); 21 the VBL stamps itself (Raster_vbl, RASTER.S)
	dc.l	Display_2D_map
	dc.w	22,10,$48E7,4,$41F9	; movem.l; lea abs.l,a0
	dc.l	Put_unmasked_icon
	dc.w	23,$4000,$6000,0,0	; bra.w Unmasked_icon (vasm's choice in reach)
	dc.l	Put_unmasked_icon
	dc.w	23,6,$4EF9,0,0		; jmp Unmasked_icon (LIBRARY.S since main 5669d75)
	dc.l	Put_masked_icon
	dc.w	24,$4000,$6000,0,0	; bra.w Masked_icon
	dc.l	Put_masked_block2
	dc.w	25,$8004,$48E7,4,$6100	; movem.l; bsr.w Block_beschneiden
	IFEQ	Schirm_ebenen-4		; the ST (vorspann.i)
	dc.l	St_kachel
	dc.w	26,10,$2F00,6,$C07C	; move.l d0,-(sp); move.l a0,d0; lsr.l; and.w #
	ELSE
	dc.l	Kachel_holen
	dc.w	26,8,$48E7,4,$2008	; movem.l; move.l a0,d0; lsr.l
	ENDC
	ENDC				; FC_LIGHT
	dc.l	My_vsync
	dc.w	27,8,$48E7,4,$3F3C	; movem.l; move.w #Vsync,-(sp)
	; the VBL's parts (2026-11-20); 28 and 31 stamp themselves
	dc.l	Zeiger_nachfuehren
	dc.w	29,10,$48E7,2,$FFF0	; movem.l d0-d7/a0-a3; tst.l abs.l
	dc.l	VblQ_handler
	dc.w	30,10,$48E7,2,$FFFE	; movem.l d0-d7/a0-a6; tst.b abs.l
	dc.l	0

fc_wraps:
	dc.l	0,fc_wrap_1,fc_wrap_2,fc_wrap_3,fc_wrap_4,fc_wrap_5,fc_wrap_6
	dc.l	fc_wrap_7,fc_wrap_8,fc_wrap_9,fc_wrap_10,fc_wrap_11,fc_wrap_12
	dc.l	fc_wrap_13,fc_wrap_14,fc_wrap_15,fc_wrap_16
	dc.l	0,0,0,0,0		; 17-21 stamp themselves
	dc.l	fc_wrap_22,fc_wrap_23,fc_wrap_24,fc_wrap_25,fc_wrap_26,fc_wrap_27
	IFD	ZIEL_TT
	dc.l	fc_wrap_28,fc_wrap_29,fc_wrap_30,0	; 31 stamps itself
	ELSE
	dc.l	0,fc_wrap_29,fc_wrap_30,0	; 28 and 31 stamp themselves
	ENDC
fc_tramps:
	dc.l	0,fc_tramp_1,fc_tramp_2,fc_tramp_3,fc_tramp_4,fc_tramp_5
	dc.l	fc_tramp_6,fc_tramp_7,fc_tramp_8,fc_tramp_9,fc_tramp_10
	dc.l	fc_tramp_11,fc_tramp_12,fc_tramp_13,fc_tramp_14,fc_tramp_15
	dc.l	fc_tramp_16
	dc.l	0,0,0,0,0
	dc.l	fc_tramp_22,fc_tramp_23,fc_tramp_24,fc_tramp_25,fc_tramp_26
	dc.l	fc_tramp_27
	IFD	ZIEL_TT
	dc.l	fc_tramp_28,fc_tramp_29,fc_tramp_30,0
	ELSE
	dc.l	0,fc_tramp_29,fc_tramp_30,0
	ENDC
fc_pads:			; the landing places of bra.w entries (RASTER.S)
	dcb.l	23,0
	dc.l	fc_pad_23,fc_pad_24
	dcb.l	FC_SECTIONS-25,0

; ---------------------------------------------------------------------------
; Clock_bind -- once, from D3_bind at the start: bind the routines of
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
	move.l	fc_mask,d2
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
	cmp.w	#$4000,d3
	beq	cb_bra
	move.w	d3,d4
	and.w	#$7FFF,d3
	move.w	d3,d2
	bra.s	cb_c1
cb_copy:
	move.b	(a0)+,(a1)+
cb_c1:	dbra	d2,cb_copy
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
cb_mask:
	move.w	4(a2),d1
	move.l	fc_mask,d2
	bset	d1,d2
	move.l	d2,fc_mask
	bra.s	cb_skip
cb_bra:	; a bare bra.w: the trampoline jumps to its target, and the bra itself
	; to the section's landing place (fc_pads), which jumps to the wrapper
	lea	fc_pads,a3
	move.l	(a3,d2.w),d3		; the landing place
	beq.s	cb_skip
	move.w	2(a0),d2		; the bra's displacement
	ext.l	d2
	lea	2(a0,d2.l),a3		; its target
	sub.l	a0,d3
	subq.l	#2,d3			; the displacement to the landing place
	move.w	d3,d2
	ext.l	d2
	cmp.l	d3,d2
	bne.s	cb_skip			; out of reach: not bound
	move.w	#$4EF9,(a1)+		; jmp abs.l to the old target
	move.l	a3,(a1)+
	move.w	d3,2(a0)
	bra.s	cb_mask
cb_skip:
	lea	14(a2),a2
	bra	cb_next
cb_done:
	jsr	Code_changed		; caches (D3_SUP.S)
	; The length of a VBL in steps: 8 VBL of TOS's _frclock; if it does not
	; count (half a second of _hz_200), 50 Hz.
	move.w	#4*FC_STEPS,fc_vblsteps
	move.l	HZ_200.w,d4
	add.l	#100,d4
	move.l	FRCLOCK.w,d1
cb_v0:	cmp.l	HZ_200.w,d4
	blo.s	cb_v9
	cmp.l	FRCLOCK.w,d1
	beq.s	cb_v0
	bsr	fc_clock
	move.l	d0,d3
	move.l	FRCLOCK.w,d1
	addq.l	#8,d1
cb_v1:	cmp.l	HZ_200.w,d4
	blo.s	cb_v9
	cmp.l	FRCLOCK.w,d1
	bhi.s	cb_v1
	bsr	fc_clock
	sub.l	d3,d0
	lsr.l	#3,d0
	move.w	d0,fc_vblsteps
cb_v9:
	; What a pair of stamps costs: FC_PAIRS pairs, nothing booked
	st	fc_full
	bsr	fc_clock
	move.l	d0,d3
	moveq	#FC_PAIRS-1,d4
cb_p:	bsr	fc_in
	dc.w	0
	bsr	fc_out
	dbra	d4,cb_p
	bsr	fc_clock
	sub.l	d3,d0
	move.l	d0,fc_paircost		; steps for 100 pairs: hundredths a pair
	sf	fc_full
	clr.w	fc_calls
	clr.w	fc_fpairs
	bsr	fc_clock
	move.l	d0,fc_last
	move.l	d0,fc_fstart
	clr.l	fc_fwait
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
;   after the counter until both are equal.  The counter is reloaded the
;   moment it runs out, _hz_200 counts only when the interrupt is served,
;   a little later: read in between, the time went back by one tick (191
;   steps; 2026-12-03, Hatari TT: 148 times in 2000 frames, and in a section
;   of little time a sum below zero; Timer C's pending bit was not yet set
;   either).  So the clock never goes back: a time below the last is that
;   tick, due and not yet counted.  Changes d0, d1.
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
	cmp.l	fc_clast,d0
	bhs.s	fcc_x
	add.l	#FC_STEPS,d0		; the tick that is due
fcc_x:	move.l	d0,fc_clast
	rts

; ---------------------------------------------------------------------------
; fc_account -- the time since the last stamp to the running section.
;   d0 = now.  Changes d0, d1, a0.  Interrupt level 5 or more.
; ---------------------------------------------------------------------------
fc_account:
	move.l	d0,d1
	sub.l	fc_last,d1
	move.l	d0,fc_last
	tst.l	d1			; the clock went back (fc_clock): count it
	bpl.s	fca_bk9
	addq.w	#1,fc_backs
	move.w	fc_cur,fc_backsec
	neg.l	d1
	cmp.l	fc_backmax,d1
	bls.s	fca_bk
	move.l	d1,fc_backmax
fca_bk:	neg.l	d1
fca_bk9:
	tst.b	fc_full
	bne.s	fca_x
	move.w	fc_cur,d0
	cmp.w	#2,d0			; waiting: Anzeige_setzen, My_vsync
	beq.s	fca_w
	cmp.w	#27,d0
	bne.s	fca_s
fca_w:	add.l	d1,fc_fwait
fca_s:	lsl.w	#2,d0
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
	move.w	sr,d0			; level 5: no VBL between clock and booking
	and.w	#$0700,d0
	cmp.w	#$0500,d0
	bhs.s	fci_l
	move.w	#$2500,sr
fci_l:	addq.w	#1,fc_fpairs		; the clock's own share, below
	move.l	18(sp),a0		; the return address: the section's word
	move.w	(a0)+,d2
	move.l	a0,18(sp)
	bsr	fc_clock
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
	move.w	sr,d0			; level 5, as fc_in
	and.w	#$0700,d0
	cmp.w	#$0500,d0
	bhs.s	fco_l
	move.w	#$2500,sr
fco_l:	bsr	fc_clock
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
	move.l	fc_last,d1		; its pure work: time minus waiting
	move.l	d1,d0
	sub.l	fc_fstart,d1
	move.l	d0,fc_fstart
	sub.l	fc_fwait,d1
	move.w	fc_fpairs,d0		; minus the clock's own stamps
	clr.w	fc_fpairs
	mulu	fc_paircost+2,d0	; steps for 100 pairs (below 65536)
	divu	#100,d0
	bvc.s	fco_kq
	moveq	#-1,d0			; more than 65535 steps: the frame is capped anyway
fco_kq:	and.l	#$FFFF,d0
	sub.l	d0,d1
	bpl.s	fco_k0
	moveq	#0,d1
fco_k0:	clr.l	fc_fwait
	moveq	#0,d0
	move.w	fc_vblsteps,d0
	beq.s	fco_kx
	mulu	#FC_WBINS/10,d0
	cmp.l	d0,d1
	blo.s	fco_k1
	move.w	#FC_WBINS-1,d1		; 19.9 VBL or more
	bra.s	fco_k2
fco_k1:	mulu	#10,d1			; tenths of a VBL
	divu	fc_vblsteps,d1
fco_k2:	cmp.w	fc_wmaxt,d1
	bls.s	fco_k3
	move.w	d1,fc_wmaxt
fco_k3:	add.w	d1,d1
	lea	fc_whist,a0
	addq.w	#1,(a0,d1.w)
fco_kx:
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
fco_t:	move.l	Player_X,d1		; moved? (3D: Player_X/Y; 2D: the field)
	move.l	Player_Y,d2
	move.w	Map_Xcoord,d0
	swap	d0
	move.w	Map_Ycoord,d0
	cmp.l	fc_px,d1
	bne.s	fco_m
	cmp.l	fc_py,d2
	bne.s	fco_m
	cmp.l	fc_pf,d0
	beq.s	fco_p
fco_m:	move.l	d1,fc_px
	move.l	d2,fc_py
	move.l	d0,fc_pf
	addq.w	#1,fc_moved
fco_p:	move.w	VBL_counter,d1
	sub.w	fc_wvbl,d1
	move.w	Map_nr,d2		; another place: the window ends now
	cmp.w	fc_wmap,d2
	bne.s	fco_w
	cmp.b	#Map_3D,Current_map_type	; 2D: only another map ends it
	blo.s	fco_2d
	move.w	Map_Xcoord,d2
	cmp.w	fc_wx,d2
	bne.s	fco_w
	move.w	Map_Ycoord,d2
	cmp.w	fc_wy,d2
	bne.s	fco_w
fco_2d:	cmp.w	#FC_WINDOW,d1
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
	cmp.w	#50,d1			; the VBL length for the next window's bins
	blo.s	fco_r1
	move.l	d0,-(sp)
	move.l	d3,d0
	divu	d1,d0
	bvs.s	fco_r0
	move.w	d0,fc_vblsteps
fco_r0:	move.l	(sp)+,d0
fco_r1:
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
	move.w	fc_wmaxt,(a1)+		; fcr_wmax, fcr_whist
	clr.w	fc_wmaxt
	lea	fc_whist,a0
	move.w	#FC_WBINS-1,d3
fco_wc:	move.w	(a0),(a1)+
	clr.w	(a0)+
	dbra	d3,fco_wc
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
	move.w	Map_Xcoord,fc_pf
	move.w	Map_Ycoord,fc_pf+2
	clr.w	fc_turned
	clr.w	fc_moved
	rts

; ---------------------------------------------------------------------------
; Clock_write -- the windows as text to the file fc_name.  From the exit path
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
	move.l	fc_mask,d0
	moveq	#9,d1
	bsr	fc_num
	lea	fc_t_vbl,a0
	bsr	fc_copy
	moveq	#0,d0
	move.w	fc_vblsteps,d0
	moveq	#4,d1
	bsr	fc_num
	lea	fc_t_pair,a0
	bsr	fc_copy
	move.l	fc_paircost,d0
	moveq	#5,d1
	bsr	fc_num
	lea	fc_t_back,a0		; should be 0 (fc_clock)
	bsr	fc_copy
	moveq	#0,d0
	move.w	fc_backs,d0
	moveq	#5,d1
	bsr	fc_num
	lea	fc_t_back2,a0
	bsr	fc_copy
	move.l	fc_backmax,d0
	moveq	#4,d1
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
	sub.l	fcr_sums+2*4(a2),d0	; minus waiting: sections 2 and 27
	sub.l	fcr_sums+27*4(a2),d0
	move.w	fcr_frames(a2),d1
	bsr	fc_div
	moveq	#100,d1
	bsr	fc_mul
	move.w	d6,d1
	bsr	fc_div
	moveq	#8,d1
	bsr	fc_num
	; net work * 100: the same minus the clock's own stamps (all calls of
	; the window times the cost of a pair)
	lea	fcr_calls(a2),a3
	moveq	#0,d4
	moveq	#FC_SECTIONS-1,d5
cw_np:	moveq	#0,d0
	move.w	(a3)+,d0
	add.l	d0,d4
	dbra	d5,cw_np
	move.l	d4,d0
	move.l	fc_paircost,d1		; steps for 100 pairs
	bsr	fc_mul
	moveq	#100,d1
	bsr	fc_div
	move.l	d0,d4			; the stamps' steps
	move.l	fcr_time(a2),d0
	sub.l	fcr_sums+2*4(a2),d0
	sub.l	fcr_sums+27*4(a2),d0
	sub.l	d4,d0
	bpl.s	cw_np1
	moveq	#0,d0
cw_np1:	move.w	fcr_frames(a2),d1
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
	lea	fcr_calls+21*2(a2),a3	; calls of 21-31 (21: VBL a frame)
	moveq	#10,d5
cw_cal2:
	moveq	#0,d0
	move.w	(a3)+,d0
	move.w	fcr_frames(a2),d1
	bsr	fc_div
	moveq	#5,d1
	bsr	fc_num
	dbra	d5,cw_cal2
	bsr	cw_pace
	bsr	cw_work
	move.b	#13,(a1)+
	move.b	#10,(a1)+
	lea	fcr_size(a2),a2
	addq.w	#1,d7
	bra	cw_rec
cw_file:
	lea	fc_t_tex,a0		; the store of the renderer's forms (D3_TEX.S)
	bsr	fc_copy
	lea	Tex_stat,a3
	lea	fc_t_texn,a4
	moveq	#6,d5
cw_tex:	move.l	a4,a0			; its name, then its figure
	bsr	fc_copy
	move.l	a0,a4			; the next name (fc_copy left a0 behind the zero)
	move.l	(a3)+,d0
	moveq	#1,d1
	bsr	fc_num
	dbra	d5,cw_tex
	move.b	#13,(a1)+
	move.b	#10,(a1)+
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

; cw_work -- the pure work a frame of window a2 as a third line to a1:
;   max and the bins used (tenths of a VBL:frames).  Changes d0-d6, a0, a3,
;   a4.
cw_work:
	move.b	#13,(a1)+
	move.b	#10,(a1)+
	lea	fc_t_work,a0
	bsr	fc_copy
	moveq	#0,d0
	move.w	fcr_wmax(a2),d0
	moveq	#3,d1
	bsr	fc_num
	lea	fc_t_hist,a0
	bsr	fc_copy
	lea	fcr_whist(a2),a3
	moveq	#0,d5
cww_h:	moveq	#0,d0
	move.w	(a3)+,d0
	beq.s	cww_h1
	move.l	d0,d6			; frames
	moveq	#0,d0
	move.w	d5,d0			; tenths
	moveq	#1,d1
	bsr	fc_num
	move.l	a1,a4
	move.l	d6,d0
	moveq	#1,d1
	bsr	fc_num
	move.b	#':',(a4)
cww_h1:	addq.w	#1,d5
	cmp.w	#FC_WBINS,d5
	blo.s	cww_h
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

; The file is named after the program that writes it (user, 2026-11-19:
; with the test number, so that a file says which program wrote it and none
; overwrites another).  tools/frameclock_build.sh writes the name, e.g.
; dc.b 'T86FWT.TXT',0, into fc_name.i in the build's own folder and puts
; that folder on the include path (-I, FC_NAMED).  Without it: FRAMECLK.TXT.
fc_name:
	IFD	FC_NAMED
	include	'fc_name.i'
	ELSE
	dc.b	'FRAMECLK.TXT',0
	ENDC
fc_t_min:	dc.b	'      frame VBL: min',0
fc_t_max:	dc.b	' max',0
fc_t_hist:	dc.b	'  hist',0
fc_t_seq:	dc.b	'  first',0
fc_t_work:	dc.b	'      work a frame, 0.1 VBL (time minus waiting and the stamps): max',0
fc_t_vbl:	dc.b	13,10,'Steps a VBL (8 VBL of _frclock at the bind):',0
fc_t_pair:	dc.b	'; a pair of stamps, 1/100 steps:',0
fc_t_back:	dc.b	'; the clock went back',0
fc_t_back2:	dc.b	' times, at most',0
fc_t_tex:	dc.b	'Forms of the renderer (D3_TEX.S), the whole run:',0
fc_t_texn:	dc.b	' made',0,', gone with their block',0,', makings stopped (no memory)',0
		dc.b	', given back',0,', all dropped',0,', most at once',0
		dc.b	', revisit items pushed out',0
fc_t_head:	dc.b	'Frame clock (FRAME_CLOCK, FRAME_CLOCK.S), Timer C steps of 26 us.',13,10
		dc.b	'Bound sections (bit n = section n):',0
fc_t_cols:	dc.b	13,10
		dc.b	'Sections a frame, in steps: 0 rest, 1 Switch_screens, 2 waiting'
		dc.b	' (Anzeige_setzen), 3 M3_DisUpd, 4 Rotate_points, 5 Get_faces,',13,10
		dc.b	'6 sort, 7 Draw_faces, 8 put_dpoly, 9 draw_zoomshape,'
		dc.b	' 10 Show_MOVEP_screen, 11 Display_spells, 12 NPC_manager_3D,'
		dc.b	' 13 Insert_NPCs, 14 Draw_floor, 15 Draw_ceiling, 16 Draw_horizon,',13,10
		dc.b	'17 floor and ceiling drawn later (D9 step 3), 18 column loops of'
		dc.b	' walls (D8 or Thalion), 19 column loops of enlarged objects'
		dc.b	' (D12 or Thalion), 20 making the renderer''s forms (E33),',13,10
		dc.b	'21 VBL (Raster_vbl: raster, pointer, music, VblQ), 22 Display_2D_map,'
		dc.b	' 23 Put_unmasked_icon, 24 Put_masked_icon, 25 Put_masked_block2,',13,10
		dc.b	'26 tile fetch (Kachel_holen: hit and miss; St_kachel: the misses'
		dc.b	' and Pm2_schnell, the hits are in 23 and 24, and a full build'
		dc.b	' draws',13,10
		dc.b	'the ST''s 2D map without the tile pairs), 27 waiting'
		dc.b	' (My_vsync), the VBL''s parts: 28 raster (Raster_start or'
		dc.b	' St_raster_vbl;',13,10
		dc.b	'on the TT 28 is the doubling copy instead, Tt_new_front in 2,'
		dc.b	' work; the copy in the VBL stays in 21),',13,10
		dc.b	'29 pointer (Zeiger_nachfuehren), 30 Thalion''s VblQ (VblQ_handler),'
		dc.b	' 31 music (Musik_vbl); then calls a frame of put_dpoly,',13,10
		dc.b	'draw_zoomshape and of 21-31.  Sections 14-20 are parts of 3, 8, 9,'
		dc.b	' 10 or 1, 26 of 23-25, 28-31 of 21 (TT: 28 of 2), taken out of'
		dc.b	' them.',13,10
		dc.b	'2D windows end only on another map.',13,10
		dc.b	'work = time minus waiting (2, 27); net = work minus the clock''s own'
		dc.b	' stamps (all calls times a pair); the sections still carry them.',13,10
		dc.b	'Each window has one place (map, x, y; dir 0 N 1 E 2 S 3 W at its'
		dc.b	' start); trn, mov = frames turned, moved.',13,10
		dc.b	'Under each window its frame times in VBL (VBL_counter from one'
		dc.b	' Switch_screens to the next): min, max, hist = vbl:frames'
		dc.b	' (31 = 31 or more), first = its first 40 frames in order.',13,10
		dc.b	'   nr  map    x    y  dir   trn   mov  vbls frames     steps vbl*100 work*100  net*100'
		dc.b	'       0       1       2       3       4       5       6'
		dc.b	'       7       8       9      10      11      12      13'
		dc.b	'      14      15      16      17      18      19      20'
		dc.b	'      21      22      23      24      25      26      27'
		dc.b	'      28      29      30      31'
		dc.b	'    dp    zs   vbl   d2m   pui   pmi   pm2  tile vsync'
		dc.b	'   ras   ptr  vblq   mus',13,10,0
	even

	SECTION	Fast_BSS,bss
fc_bound:	ds.b	1		; Clock_bind ran
fc_full:	ds.b	1		; the records are full or written
fc_deep:	ds.b	1		; a section went deeper than FC_DEPTH
fc_written:	ds.b	1
	even
fc_mask:	ds.l	1		; bit n: section n bound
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
fc_pf:		ds.l	1		; the frame before: Map_Xcoord, Map_Ycoord
fc_fstart:	ds.l	1		; the frame's start, steps
fc_clast:	ds.l	1		; the last time fc_clock read
fc_backs:	ds.w	1		; times the clock went back
fc_backsec:	ds.w	1		; the section of the last
fc_backmax:	ds.l	1		; the most steps back
fc_fwait:	ds.l	1		; the frame's waiting so far, steps
fc_paircost:	ds.l	1		; FC_PAIRS stamp pairs, steps
fc_vblsteps:	ds.w	1		; steps a VBL: at the bind, then of the window before
fc_fpairs:	ds.w	1		; stamp pairs in the frame so far
fc_wmaxt:	ds.w	1		; the window's most work a frame, tenths
fc_whist:	ds.w	FC_WBINS
fc_prevvbl:	ds.w	1		; VBL_counter at the frame before
fc_nseq:	ds.w	1
fc_hist:	ds.w	FC_BINS
fc_seq:		ds.b	FC_SEQ
fc_sums:	ds.l	FC_SECTIONS
fc_calls:	ds.w	FC_SECTIONS
fc_records:	ds.b	fcr_size*FC_MAX
fc_digits:	ds.b	12
fc_text:	ds.b	FC_MAX*1600+2000
	even
	SECTION	Program,code
