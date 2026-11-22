; ***************************************************************************
; D3_FRAME.S -- the 3D frame as a whole.  Falcon Tempo's file (E31,
; 2026-11-16).  Unit "bibliothek" (engine.s), included first by D3_SUP.S,
; so that every file of the renderer has its switches and macros.
;
; The rules of the renderer (E31 phase 2, user 2026-11-18):
; - Where we touch one of Thalion's routines, ours replaces it whole; no
;   hook inside a routine.
; - A routine of Thalion's AM2_CPU is replaced by name: ours carries
;   Thalion's name, Thalion's piece is <name>_thalion (am2cpu_3d.py).  A
;   routine of Thalion's source (3D_MAP.S) cannot be renamed, it is
;   assembled unchanged: its first instruction becomes "jmp <ours>", from
;   the table d3_binds, once at the start (D3_bind, from D3_einrichten).
; - Ours uses Thalion's pieces only at named entries.
; - Each routine of ours begins with D3_ENTRY (the frame start, below), then
;   asks D3_thalion (the way back).
; - A frame ends in Show_MOVEP_screen (D3_frame_end) and begins with the
;   first call into our renderer after it (D3_begin).
;
; **D3_thalion:** while it is set, each of our places takes Thalion's way.
; VASM_EXTRA="-DD3_THALION=1" sets it for good: the way back for the whole
; renderer at once, and the other half of a measurement with FRAME_CLOCK.
; D3CHECK sets it for its inner run.
;
; **The frame start (D3_begin):** d3_moving says whether the view moved
; since the frame before (Player_X, Player_Y, Y_angle, head_height).  Not
; on the first frame of a 3D map (entered, loaded, back from a menu):
; Thalion's M3_DisInit draws it with NPCs_off set, the only place that sets
; it in 3D, and d3_view still holds the view of the map before; that frame
; only takes the view.  D10 (Coarse_walls) draws the walls of a moving
; frame coarse.  d3_still is the other side: the view as in the frame
; before, and not that first frame; at the end of such a frame the renderer
; makes its next form (D3_tex_end, E33).
;
; **D3CHECK:** every 3D frame is drawn twice, ours and Thalion's way, and
; the two buffers are compared byte for byte.  Test build only:
; VASM_EXTRA="-DD3CHECK=1".  Our picture is the one shown.
;
; **How.**  Thalion's M3_DisUpd (3D_MAP.S) fills the 3D buffer between its
; Claim_pointer on MOVEP_handle and its call of Show_MOVEP_screen, our
; library routine and the only caller.  There D3_frame_end, behind Floor_flush,
; calls D3_check: it copies our finished buffer aside, sets D3_thalion and calls
; M3_DisUpd once more.  That run draws the same frame: the same view, the
; same animation state (Thalion moves it on behind the show), the buffer
; still holding our picture where nothing is drawn.  While D3_thalion is
; set, each of our routines takes Thalion's way at once: put_dpoly
; (put_dpoly_thalion, D8), draw_zoomshape (draw_zoomshape_thalion, D12),
; Draw_floor and Draw_ceiling (their _thalion pieces, no waiting, D9),
; Rotate_grid and Sort_faces (rg_thalion, sf_thalion, D13); nothing of
; Thalion's own code then runs through ours.  The inner run's Show_MOVEP_screen
; comes back here, compares and shows nothing; then the outer one puts our
; buffer back and shows it.
;
; What the inner run does besides: it resets Timer and moves the animation
; on once more, draws the stars and an "OUCH" on the screen before the outer
; show; the game runs a little differently, the frame does not.  D10
; (Coarse_walls) is not pixel exact by design: AMBER.INF COARSE_WALLS=NO.
;
; **Counters** (read them in the debugger or from Hatari, d3c_*): frames
; compared, frames that differed, longwords that differed (all frames); the
; first difference (frame number, offset in the buffer, Thalion's long,
; ours), the last one likewise; d3c_bad_theirs and d3c_bad_ours hold both
; buffers of the first frame that differed.  d3c_ways counts the calls
; that took Thalion's way in the inner runs: walls, objects, floor and
; ceiling, rotations, sorts; so a zero says the place was not reached.
;
; **Counter-check:** VASM_EXTRA="-DD3CHECK=1 -DD3CHECK_PROBE=n" flips one
; bit of our buffer in frame n, after the copy: then d3c_bad must be 1.

; ---------------------------------------------------------------------------
; Switches.  D3_WAYS: our places ask D3_thalion and take Thalion's way while
; it is set: always with D3_THALION, in the inner run with D3CHECK.
; ---------------------------------------------------------------------------
	IFD	D3CHECK
	IFD	D3_THALION
	FAIL	"D3CHECK and D3_THALION together compare Thalion with Thalion"
	ENDC
D3_WAYS	equ	1
	ENDC
	IFD	D3_THALION
D3_WAYS	equ	1
	ENDC

; ---------------------------------------------------------------------------
; D3_ENTRY -- the first thing each routine of ours does: the frame start
;   at the first call after a show.  All registers stay; the flags change.
; ---------------------------------------------------------------------------
D3_ENTRY	MACRO
	tst.b	d3_begun
	bne.s	d3en\@
	jsr	D3_begin
d3en\@:
	ENDM

; FC_DIRECT n,body: in the measuring build FRAME_CLOCK, run the routine
; body as section n of the clock (FRAME_CLOCK.S); all registers stay.
	IFD	FRAME_CLOCK
	IFD	FC_LIGHT		; the light build stamps none of these
FC_DIRECT	MACRO
	ENDM
	ELSE
FC_DIRECT	MACRO
	tst.b	fc_bound
	beq	\2
	jsr	fc_in
	dc.w	\1
	jsr	\2
	jsr	fc_out
	rts
	ENDM
	ENDC
	ENDC

	IFD	D3_WAYS
	SECTION	Fast_DATA,data
D3_thalion:			; $FF: Thalion's way
	IFD	D3_THALION
	dc.b	$FF
	ELSE
	dc.b	0
	ENDC
	even
	ENDC

	SECTION	Fast_DATA,data
; d3_binds -- the routines of Thalion's source that become ours: Thalion's
;   routine, ours, the number of checks, then per check the offset (word),
;   the long expected there and its mask.  A routine is bound only if every
;   check fits (d3_hooked says which were: bit n for row n); otherwise it
;   stays Thalion's.  The jmp covers the first six bytes; where ours hands
;   back to Thalion's it does them itself (rg_thalion, sf_thalion).
d3_binds:
	; D13: rotate_y, "subq.w #1,d7", "bmi.s .Exit", "lea Sinus_table,a2"
	dc.l	rotate_y,Rotate_grid
	dc.w	3
	dc.w	0
	dc.l	$53476B00,$FFFFFF00
	dc.w	4
	dc.l	$45F90000,$FFFF0000
	dc.w	6
	dc.l	Sinus_table,$FFFFFFFF
	; D13: Quicksort, "move.l a0,a1", "move.w d7,d0", "subq.w #1,d0"
	dc.l	Quicksort,Sort_faces
	dc.w	2
	dc.w	0
	dc.l	$22483007,$FFFFFFFF
	dc.w	4
	dc.l	$53400000,$FFFF0000
	dc.l	0

	SECTION	Fast_BSS,bss
d3_hooked:	ds.b	1		; bit n: row n of d3_binds bound
d3_begun:	ds.b	1		; $FF: the frame has begun (D3_begin)
d3_moving:	ds.b	1		; $FF: the view moved since the frame before
d3_still:	ds.b	1		; $FF: it stood, not the first frame of a map
	even
d3_view:	ds.b	14		; the view of the frame before
	even

	SECTION	Program,code

; ---------------------------------------------------------------------------
; D3_bind -- from D3_einrichten, once, supervisor, the caches set: the rows
;   of d3_binds, then in the measuring build the clock (Clock_bind,
;   FRAME_CLOCK.S).  Code_changed (D3_SUP.S) makes the caches see the new
;   code (68030/040/060; at once back on the ST).  All registers stay.
; ---------------------------------------------------------------------------
D3_bind:
	movem.l	d0-d4/a0-a2,-(sp)
	lea	d3_binds,a2
	moveq	#0,d4			; the row's bit in d3_hooked
d3bd_row:
	move.l	(a2)+,d0
	beq.s	d3bd_done
	movea.l	d0,a0			; Thalion's routine
	move.l	(a2)+,d2		; ours
	move.w	(a2)+,d1		; checks
	moveq	#0,d3			; 0: all fit so far
d3bd_check:
	move.w	(a2)+,d0		; offset
	move.l	0(a0,d0.w),d0
	and.l	4(a2),d0
	cmp.l	(a2),d0
	beq.s	d3bd_fits
	moveq	#-1,d3
d3bd_fits:
	addq.l	#8,a2
	subq.w	#1,d1
	bne.s	d3bd_check
	tst.l	d3
	bne.s	d3bd_next
	move.l	d2,2(a0)
	move.w	#$4EF9,(a0)		; jmp abs.l to ours
	bset	d4,d3_hooked
d3bd_next:
	addq.w	#1,d4
	bra.s	d3bd_row
d3bd_done:
	jsr	Code_changed		; caches (D3_SUP.S), registers kept
	IFD	FRAME_CLOCK
	jsr	Clock_bind		; after the rows: it copies their jmp
	ENDC
	movem.l	(sp)+,d0-d4/a0-a2
	rts

; ---------------------------------------------------------------------------
; D3_begin -- the frame start, from D3_ENTRY: d3_moving, d3_still and
;   d3_view (see the head).  The renderer's frame start (D3_tex_frame, E33)
;   is the ST's: E12's frame start calls it, before Thalion claims the
;   walls.  All registers stay.
; ---------------------------------------------------------------------------
D3_begin:
	st	d3_begun
	movem.l	d0-d1/a0,-(sp)
	sf	d3_moving
	sf	d3_still
	lea	d3_view,a0
	move.l	Player_X,d0
	cmp.l	(a0),d0
	bne.s	d3b_moved
	move.l	Player_Y,d0
	cmp.l	4(a0),d0
	bne.s	d3b_moved
	move.l	Y_angle,d0
	cmp.l	8(a0),d0
	bne.s	d3b_moved
	move.w	head_height,d0
	cmp.w	12(a0),d0
	bne.s	d3b_moved
	tst.b	NPCs_off		; the first frame of a map never stood
	bne.s	d3b_out
	st	d3_still
	bra.s	d3b_out
d3b_moved:
	tst.b	NPCs_off		; first frame of the map: only the view
	bne.s	d3b_view
	st	d3_moving
d3b_view:
	move.l	Player_X,(a0)+
	move.l	Player_Y,(a0)+
	move.l	Y_angle,(a0)+
	move.w	head_height,(a0)
d3b_out:
	movem.l	(sp)+,d0-d1/a0
	rts

; ---------------------------------------------------------------------------
; D3_frame_end -- from Show_MOVEP_screen, the buffer finished: a floor or
;   ceiling still waiting (pass 2 drew nothing; Floor_flush, D3_FLOOR.S),
;   then D3CHECK's second run (D3_check).  The next call into our renderer
;   begins the next frame.  All registers stay.
; ---------------------------------------------------------------------------
D3_frame_end:
	jsr	Floor_flush		; all registers stay
	IFD	D3CHECK
	bsr	D3_check		; all registers stay
	ENDC
	jsr	D3_tex_end		; all registers stay
	sf	d3_still
	sf	d3_begun
	rts

	IFD	D3CHECK

D3C_BYTES	equ	144*144/2	; the 3D buffer (docs/02 A2)

	SECTION	Fast_BSS,bss
d3c_frames:	ds.l	1		; frames compared
d3c_bad:	ds.l	1		; ... of them that differed
d3c_longs:	ds.l	1		; longwords that differed, all frames
d3c_first:	ds.l	4		; frame, offset, Thalion's, ours
d3c_last:	ds.l	4		; the same for the last difference
d3c_ways:	ds.l	5		; Thalion's way: walls, objects, floors, rot., sorts
d3c_ours:	ds.b	D3C_BYTES	; our buffer of this frame
d3c_bad_theirs:	ds.b	D3C_BYTES	; the first frame that differed
d3c_bad_ours:	ds.b	D3C_BYTES

	SECTION	Program,code

; ---------------------------------------------------------------------------
; D3_check -- from Show_MOVEP_screen, our buffer finished.  All registers
;   stay.  Afterwards D3_thalion set: the inner run, show nothing.
; ---------------------------------------------------------------------------
D3_check:
	movem.l	d0-d7/a0-a6,-(sp)
	tst.b	D3_thalion
	bne.s	d3c_compare
	movea.l	MOVEP_ptr,a0		; ours aside
	lea	d3c_ours,a1
	bsr	d3c_copy
	IFD	D3CHECK_PROBE
	cmp.l	#D3CHECK_PROBE-1,d3c_frames
	bne.s	d3c_p1
	eor.b	#$10,d3c_ours+72*100+21	; row 100, one point
d3c_p1:
	ENDC
	st	D3_thalion
	jsr	M3_DisUpd		; the same frame, Thalion's way
	sf	D3_thalion
	lea	d3c_ours,a0		; ours back, to be shown
	movea.l	MOVEP_ptr,a1
	bsr	d3c_copy
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Thalion's buffer against ours.
d3c_compare:
	addq.l	#1,d3c_frames
	movea.l	MOVEP_ptr,a0
	lea	d3c_ours,a1
	move.w	#D3C_BYTES/4-1,d7
	moveq	#0,d6			; longs that differ in this frame
d3c_loop:
	move.l	(a0)+,d0
	move.l	(a1)+,d1
	cmp.l	d0,d1
	bne.s	d3c_diff
d3c_next:
	dbf	d7,d3c_loop
	tst.l	d6
	beq.s	d3c_out
	add.l	d6,d3c_longs
	addq.l	#1,d3c_bad
	cmp.l	#1,d3c_bad
	bne.s	d3c_out
	movea.l	MOVEP_ptr,a0		; the first frame that differed: keep both
	lea	d3c_bad_theirs,a1
	bsr	d3c_copy
	lea	d3c_ours,a0
	lea	d3c_bad_ours,a1
	bsr	d3c_copy
d3c_out:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

d3c_diff:
	lea	d3c_last,a2
	tst.l	d3c_bad
	bne.s	d3c_d1
	tst.l	d6
	bne.s	d3c_d1
	lea	d3c_first,a2		; the very first difference
	bsr	d3c_note
	lea	d3c_last,a2
d3c_d1:	bsr	d3c_note
	addq.l	#1,d6
	bra.s	d3c_next

; d3c_note -- a2: where; d0 Thalion's long, d1 ours, a0 behind it.
d3c_note:
	move.l	d3c_frames,(a2)+
	move.l	a0,d2
	subq.l	#4,d2
	sub.l	MOVEP_ptr,d2
	move.l	d2,(a2)+
	move.l	d0,(a2)+
	move.l	d1,(a2)
	rts

; d3c_copy -- the buffer from a0 to a1; d0, a0, a1 change.
d3c_copy:
	move.w	#D3C_BYTES/16-1,d0
d3c_c1:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbf	d0,d3c_c1
	rts

	ENDC

	SECTION	Program,code
