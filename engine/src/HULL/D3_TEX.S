; ***************************************************************************
; D3_TEX.S -- the renderer's own forms of Thalion's 3D graphics (E33,
; docs/02 part C).  Falcon Tempo's file, unit "bibliothek" (engine.s),
; included by D3_WALLS.S at its end.
;
; **The rule (E33, user 2026-11-18):** who reads the data prepares them.
; Our loops read Thalion's walls and objects, so the renderer keeps its own
; form of each of these blocks where a form pays.  Thalion's block stays as
; loaded; colours are tables, not copies.
;
; **The ST only (E34 1, T86):** the Falcon's library calls no D3_tex_frame,
; so there no frame has forms; on the 68030 they gained nothing and cost
; their making.  The file is in both builds all the same: the memory hooks
; call it, and the loops ask it for a form.
;
; **Stage 2 (2026-11-18): walls.**  A wall's form holds its colour codes
; twice, in the layout E32 measured: W, a word a texel holding
; code << 6, in four quarters of 32 columns; B, a byte a texel holding
; code << 2, in two halves of 64 columns.  Each part keeps Thalion's 64
; bytes a row, so Thalion's steps (zoom_ptrbuff) walk them unchanged.  The
; loops (D3_WALLS.S, "Walls from the renderer's form") read only the form:
; pairs through tex_pairs, single points through tex_points, see-through
; points skip code 0 as Thalion's loop does.  Objects have no form yet
; (stage 3).
;
; **Colours.**  The tables carry the frame's colours: 16 bytes, colour ->
; the value the 3D buffer holds.  On the ST that is ST's set (ST_TAB, ST's),
; and the buffer holds ST registers as with E12's copies; in a frame of the
; old way (St_movep_schirm), the colour itself.
; A new set rebuilds the tables (9 KB), never the forms.
;
; **The store.**  tex_form, one long per handle: its form, or 0.  tex_all:
; every form, each owned by a handle.  A handle's block ends through
; MEM_FREE_HOOK (Free_memory, Kill_memory, Invalidate_memory,
; Kill_all_memory): its form goes back to TOS at once (D3_tex_free), as
; with MEM_KILL_HOOK.  A form is made from memory TOS has beyond the
; reserve the machine names; else making stops until the lists change, and
; the blocks without a form are drawn as before (on the ST from E12's
; copies, which write the same ST registers, so the choice holds per
; block; ST's answer to E33).  A form stays while its block is kept for a
; way back (Mem_halten, MEMORY.S): the kept entry keeps its handle, and
; Mem_zurueck gives the same handle back, so on the return the list check
; finds the form.  It goes when the kept block really goes (Mem_weg calls
; D3_tex_free for it), so the forms go by the age of their blocks (E44).
; Without the copy of the source a form is 30 KB instead of 35.
;
; **The frame (D3_tex_frame), at its start, before Thalion claims the
; walls.**  The machine's library calls it: the ST from E12's frame start
; (St_abschrift_bild, ST's).  Without the call no frame has forms.  It takes the colours, then checks
; Thalion's lists of the map's graphics (Wall_handles with Nr_of_walls,
; Object_handles with Nr_of_objects) against the lists of the last check.
; Changed (a map loaded, back from a 3D combat) or touched (a block in them
; freed or invalidated: Load_3D_map_data invalidates the walls with
; overlays and paints them before the first frame): the lists are taken.
;
; **Making: while the view stands (user 2026-11-18).**  At the end of a
; frame whose view stood (d3_still, D3_FRAME.S; never the first frame of a
; map), D3_tex_end goes through the lists' handles: the first without a
; form gets one, and that frame makes no other.  So entering a map costs
; nothing, and a moving view never waits for a form.  A wall without a form
; is drawn as before (on the ST from E12's copies, at today's speed).  A
; new form costs about 135 ms on the ST (Hatari STE).
;
; **Memory:** each form a TOS block of its own (Tex_alloc, Mxalloc mode 3,
; TT-RAM first), outside Thalion's handle table.  D3_tex_give gives back
; one per call, never inside a frame, where the loops read them: the last
; in tex_all.  MEM_FULL_HOOK calls it, on the ST through
; St_speicher_abgeben, once the revisit items are gone (E44).  The forms are
; a working cache: to make one, the oldest revisit items go first
; (Tex_new_block, Mem_make_room).
;
; **The entries** (each keeps every register except the stated d0):
;   D3_tex_frame   a0 = the frame's colours (16 bytes, colour -> value),
;                  0: the colour itself.  Colours, then the list check
;                  (above).  (d1 is no longer read: the reserve is
;                  MEM_RESERVE, kept by Mem_make_room.)
;   D3_tex_end     the frame end (D3_frame_end): the making (above).
;   D3_tex_owns    d0.b = handle: d0.l <> 0 if the renderer draws this
;                  block from its own form (for E12).  0 in a build where
;                  Thalion's loops read the walls too (TEX_SHARE below), so
;                  that E12 colours them for those loops.
;   D3_tex_free    d0.b = handle: its form goes (MEM_FREE_HOOK).
;   D3_tex_kill    all forms go (MEM_KILL_HOOK).
;   D3_tex_give    d2.l = the length asked for: one form goes back to
;                  TOS; d0.l = 0 if nothing was given back.  It never calls
;                  the memory list.
;   D3_tex_epoch   .w, counts each change of D3_tex_owns' answers.
;   Tex_wall_form  for put_dpoly (D3_WALLS.S): a0 = the form of the wall
;                  being drawn, 0 (Z set) if none; changes d0, d1.
; ***************************************************************************

TEX_HANDLES	equ	256		; a handle is a byte (Thalion gives 1..199)
TEX_FORMS	equ	64		; forms at most
TEX_WALL_BYTES	equ	5120		; Thalion's wall: 80 rows of 64 bytes
TF_OWNER	equ	0		; .w the handle that owns it
TF_W		equ	4		; W: four quarters of 80 rows of 64 bytes
TF_B		equ	TF_W+4*5120	; B: two halves
TF_SIZE		equ	TF_B+2*5120
TEX_B_FROM_W	equ	TF_B-TF_W

; Thalion's loops read the walls in these builds: D3_tex_owns answers 0, so
; E12 keeps colouring them on the ST.
	IFD	D3_WAYS
TEX_SHARE	equ	1
	ENDC

	SECTION	Fast_DATA,data
D3_tex_epoch:	dc.w	0		; changes of D3_tex_owns' answers
tex_nw:		dc.w	-1		; Nr_of_walls at the last check, -1: again
tex_no:		dc.w	-1		; Nr_of_objects at the last check
tex_identity:	dc.b	0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
	even

	SECTION	Fast_BSS,bss
tex_form:	ds.l	TEX_HANDLES	; per handle: its form, 0: none
tex_all:	ds.l	TEX_FORMS	; every form
tex_listed:	ds.b	TEX_HANDLES	; per handle: $FF if in the lists checked
tex_walls:	ds.b	Max_3D_walls	; Wall_handles at the last check
tex_objects:	ds.b	Max_3D_objects	; Object_handles at the last check
tex_colours:	ds.b	16		; the colours the tables carry
	even
	IFD	FRAME_CLOCK		; measuring build: the store's figures,
Tex_stat:				; written by Clock_write (FRAME_CLOCK.S)
tex_s_new:	ds.l	1		; forms made
tex_s_free:	ds.l	1		; gone with their block (MEM_FREE_HOOK)
tex_s_full:	ds.l	1		; makings stopped: no memory
tex_s_given:	ds.l	1		; given back to TOS (MEM_FULL_HOOK)
tex_s_drop:	ds.l	1		; all dropped (MEM_KILL_HOOK)
tex_s_peak:	ds.l	1		; the most forms at one time
tex_s_evict:	ds.l	1		; revisit items pushed out for a full tex_all
	ENDC
tex_made:	ds.l	1		; Tex_wall_take's answer
tex_count:	ds.w	1		; entries in tex_all
tex_done:	ds.b	1		; $FF: inside a frame with forms
tex_stop:	ds.b	1		; $FF: no making until the lists change
tex_coloured:	ds.b	1		; $FF: the tables are built
tex_ready:	ds.b	1		; $FF: tex_woff, tex_bdel built
	even
tc_bdelta:	ds.w	1		; the column of tc_setup: B less W
tex_woff:	ds.w	128		; by u: W of the column, from W
tex_bdel:	ds.w	128		; by u: B of the column less W of it
tex_spread:	ds.l	16		; by colour: its value, bit j in byte j
	cnop	0,4
; tex_pairs: for the left column's bit k (7..1) 256 longs, by
;   L << 6 | R << 2 (W of the left texel or B of the right one): the
;   values of both in all four plane bytes, at bits k and k - 1.
tex_pairs:	ds.b	7*1024
; tex_points: by code << 6 (W) and bit k * 4: the value at bit k.
tex_points:	ds.b	16*64
; tex_points2: the same at bits k and k - 1 (D10, the left of a pair).
tex_points2:	ds.b	16*64

	SECTION	Program,code

; ---------------------------------------------------------------------------
; D3_tex_frame -- the frame start (head).  All registers stay.
; ---------------------------------------------------------------------------
D3_tex_frame:
	movem.l	d0/a0-a1,-(sp)
	st	tex_done
	jsr	Tex_colours		; a0 = the colours, 0: the colour itself
	move.w	Nr_of_walls,d0
	cmp.w	tex_nw,d0
	bne.s	dtf_changed
	lea	Wall_handles,a0
	lea	tex_walls,a1
	jsr	Tex_same
	bne.s	dtf_changed
	move.w	Nr_of_objects,d0
	cmp.w	tex_no,d0
	bne.s	dtf_changed
	lea	Object_handles,a0
	lea	tex_objects,a1
	jsr	Tex_same
	beq.s	dtf_out
dtf_changed:
	jsr	Tex_take_lists		; the making: D3_tex_end
dtf_out:
	movem.l	(sp)+,d0/a0-a1
	rts

; ---------------------------------------------------------------------------
; D3_tex_end -- the frame end, from D3_frame_end: no forms outside a frame;
;   after a frame with forms whose view stood, the making (head).  All
;   registers stay.
; ---------------------------------------------------------------------------
D3_tex_end:
	tst.b	tex_done
	beq.s	dte_out			; the machine gave this frame no forms
	sf	tex_done
	tst.b	d3_still
	beq.s	dte_test
	tst.b	tex_stop
	bne.s	dte_test
	jsr	Tex_make_all		; at most one new form
dte_test:
dte_out:
	rts

; ---------------------------------------------------------------------------
; D3_tex_owns -- d0.b = handle: d0.l = its form, 0 if it has none.  All
;   other registers stay.
; ---------------------------------------------------------------------------
D3_tex_owns:
	IFD	TEX_SHARE
	moveq	#0,d0			; Thalion's loops read the walls too
	rts
	ELSE
	move.l	a0,-(sp)
	and.l	#$FF,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	tex_form,a0
	move.l	0(a0,d0.w),d0
	move.l	(sp)+,a0
	rts
	ENDC

; ---------------------------------------------------------------------------
; D3_tex_free -- MEM_FREE_HOOK, d0.b = handle: its block ends (freed,
;   killed, invalidated).  Its form goes back to TOS; a block of the lists
;   checked last makes the next frame check again.  All registers stay.
; ---------------------------------------------------------------------------
D3_tex_free:
	movem.l	d0/a0,-(sp)
	and.w	#$FF,d0
	lea	tex_listed,a0
	tst.b	0(a0,d0.w)
	beq.s	dtfr_form
	move.w	#-1,tex_nw
dtfr_form:
	lea	tex_form,a0
	add.w	d0,d0
	add.w	d0,d0
	adda.w	d0,a0
	move.l	(a0),d0
	beq.s	dtfr_out
	clr.l	(a0)
	jsr	Tex_place		; a0 = its place in tex_all
	beq.s	dtfr_out
	jsr	Tex_remove		; back to TOS
	IFD	FRAME_CLOCK
	addq.l	#1,tex_s_free
	ENDC
	addq.w	#1,D3_tex_epoch
dtfr_out:
	movem.l	(sp)+,d0/a0
	rts

; ---------------------------------------------------------------------------
; D3_tex_kill -- MEM_KILL_HOOK (Kill_unclaimed_memory, Thalion's way out of
;   a full memory): all forms go.  The lists stay, so the
;   map is drawn without forms until they change (tex_stop).  All
;   registers stay.
; ---------------------------------------------------------------------------
D3_tex_kill:
	st	tex_stop
	IFD	FRAME_CLOCK
	addq.l	#1,tex_s_drop
	ENDC
	jmp	Tex_drop_all

; ---------------------------------------------------------------------------
; D3_tex_give -- d2.l = the length the memory list could not get: one form
;   goes back to TOS, not inside a frame: the last in tex_all.  d0.l = 0: nothing given back.  All other
;   registers stay.  No form is made again before the map's lists change
;   (tex_stop); the block is drawn without one.
; ---------------------------------------------------------------------------
D3_tex_give:
	moveq	#0,d0
	tst.b	tex_done		; inside a frame the loops read them
	bne.s	dtg_rts
	tst.w	tex_count
	bne.s	Tex_give_one
dtg_rts:
	rts

; Tex_give_one -- tex_count > 0: the last form goes; d0.l = 1.  All other
;   registers stay.
Tex_give_one:
	move.l	d1,-(sp)		; (no movem: d0 is the answer)
	move.l	a0,-(sp)
	move.l	a1,-(sp)
	lea	tex_all,a0
	move.w	tex_count,d0
	subq.w	#1,d0
	add.w	d0,d0
	add.w	d0,d0
	adda.w	d0,a0			; the last form
	move.l	(a0),a1
	move.w	TF_OWNER(a1),d0
	lea	tex_form,a1		; its handle loses it
	add.w	d0,d0
	add.w	d0,d0
	clr.l	0(a1,d0.w)
	IFD	FRAME_CLOCK
	addq.l	#1,tex_s_given
	ENDC
	jsr	Tex_remove		; a0's place out of tex_all, back to TOS
	st	tex_stop
	addq.w	#1,D3_tex_epoch
	moveq	#1,d0
	move.l	(sp)+,a1
	move.l	(sp)+,a0
	move.l	(sp)+,d1
	rts

; ---------------------------------------------------------------------------
; Tex_place -- d0.l = a form: a0 = its place in tex_all; Z set, a0 = 0, if
;   it is not there.  All other registers stay.
; ---------------------------------------------------------------------------
Tex_place:
	move.l	d1,-(sp)		; (no movem: a0 is the answer)
	lea	tex_all,a0
	move.w	tex_count,d1
	bra.s	tpl_entry
tpl_loop:
	cmp.l	(a0)+,d0
	beq.s	tpl_found
tpl_entry:
	dbf	d1,tpl_loop
	sub.l	a0,a0			; none
	bra.s	tpl_out
tpl_found:
	subq.l	#4,a0
tpl_out:
	move.l	(sp)+,d1
	cmpa.w	#0,a0			; Z: none
	rts

; ---------------------------------------------------------------------------
; Tex_remove -- a0 = a place in tex_all: its form goes back to TOS, the
;   last entry takes the place.  All registers stay.
; ---------------------------------------------------------------------------
Tex_remove:
	movem.l	d0/a1,-(sp)
	move.l	(a0),d0
	jsr	Tex_release
	subq.w	#1,tex_count
	move.w	tex_count,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	tex_all,a1
	move.l	0(a1,d0.w),(a0)		; the last into the gap (itself if last)
	clr.l	0(a1,d0.w)
	movem.l	(sp)+,d0/a1
	rts

; ---------------------------------------------------------------------------
; Tex_same -- d0.w bytes at a0 and a1: Z set if they are equal.  d0, a0,
;   a1 change.
; ---------------------------------------------------------------------------
Tex_same:
	bra.s	tsm_entry
tsm_loop:
	cmpm.b	(a0)+,(a1)+
	bne.s	tsm_out
tsm_entry:
	dbf	d0,tsm_loop
	moveq	#0,d0			; Z: equal
tsm_out:
	rts

; ---------------------------------------------------------------------------
; Tex_take_lists -- Thalion's lists become the lists checked, and their
;   handles are marked in tex_listed; making may start again.  All
;   registers stay.
; ---------------------------------------------------------------------------
Tex_take_lists:
	movem.l	d0-d1/a0-a2,-(sp)
	sf	tex_stop
	lea	tex_listed,a2
	movea.l	a2,a0
	moveq	#TEX_HANDLES/4-1,d0
ttl_clear:
	clr.l	(a0)+
	dbf	d0,ttl_clear
	lea	Wall_handles,a0
	lea	tex_walls,a1
	move.w	Nr_of_walls,d0
	move.w	d0,tex_nw
	bsr.s	ttl_copy
	lea	Object_handles,a0
	lea	tex_objects,a1
	move.w	Nr_of_objects,d0
	move.w	d0,tex_no
	bsr.s	ttl_copy
	movem.l	(sp)+,d0-d1/a0-a2
	rts
; d0.w handles from a0 to a1, each marked in a2's table; d0/d1/a0/a1 change.
ttl_copy:
	moveq	#0,d1
	bra.s	ttl_entry
ttl_loop:
	move.b	(a0)+,d1
	move.b	d1,(a1)+
	st	0(a2,d1.w)
ttl_entry:
	dbf	d0,ttl_loop
	rts

; ---------------------------------------------------------------------------
; Tex_make_all -- the forms the lists' handles miss, walls then objects:
;   at most one new form (head); no memory sets tex_stop.  All registers stay.
; ---------------------------------------------------------------------------
Tex_make_all:
	IFD	FRAME_CLOCK		; measuring build: section 20 (FRAME_CLOCK.S)
	FC_DIRECT	20,tma_timed
tma_timed:
	ENDC
	movem.l	d0-d3/a0-a2,-(sp)
	moveq	#0,d1			; forms taken
	lea	tex_walls,a2
	move.w	tex_nw,d2
	lea	Tex_make_wall,a1
	bsr.s	tma_list
	bmi.s	tma_made		; a new form, or no memory: the frame's done
	lea	tex_objects,a2
	move.w	tex_no,d2
	lea	Tex_make_object,a1
	bsr.s	tma_list
tma_made:
	tst.w	d1
	beq.s	tma_out
	addq.w	#1,D3_tex_epoch
tma_out:
	movem.l	(sp)+,d0-d3/a0-a2
	rts

; a2 = a list, d2.w its length, a1 = the kind's maker; d1.w counts the forms
; taken.  N set: a new form was made, or there was no memory (tex_stop set).
; d0/d2/d3/a0/a2 change.
tma_list:
	lea	tex_form,a0
	bra.s	tml_entry
tml_loop:
	moveq	#0,d3
	move.b	(a2)+,d3		; the handle
	beq.s	tml_entry
	move.w	d3,d0
	add.w	d0,d0
	add.w	d0,d0
	tst.l	0(a0,d0.w)
	bne.s	tml_entry		; it has its form (a handle twice: one)
	move.w	d3,d0
	jsr	(a1)			; d0.l = the form, 0: none of this kind
	tst.l	d0			; -1: no memory
	bmi.s	tml_full
	beq.s	tml_entry
	add.w	d3,d3
	add.w	d3,d3
	move.l	d0,0(a0,d3.w)
	addq.w	#1,d1
	bra.s	tml_stop		; one new form a frame
tml_entry:
	dbf	d2,tml_loop
	moveq	#0,d0			; N clear: all have their forms
	rts
tml_full:
	st	tex_stop
tml_stop:
	moveq	#-1,d0
	rts

; ---------------------------------------------------------------------------
; Tex_make_wall -- d0.w = handle of one of Thalion's walls: d0.l = its new
;   form; -1 if there was no memory.  All other registers stay.
; Tex_make_object -- objects have no form yet (stage 3): d0.l = 0.
; ---------------------------------------------------------------------------
Tex_make_wall:
	jsr	Tex_wall_take		; tex_made = the answer
	move.l	tex_made,d0
	rts

; Tex_wall_take -- Tex_make_wall's work: d0.w = handle, tex_made = the
;   answer.  All registers stay.
Tex_wall_take:
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	d0,d7			; the handle
	jsr	Mem_address		; d0.l = Thalion's block, 0: none
	tst.l	d0
	beq.s	tmw_out
	move.l	d0,a1
	jsr	Tex_new_block		; a0 = a block, Z: none
	beq.s	tmw_none
	jsr	Tex_wall_codes		; W and B from Thalion's block
	IFD	FRAME_CLOCK
	addq.l	#1,tex_s_new
	ENDC
	move.w	d7,TF_OWNER(a0)
	move.l	a0,d0
tmw_out:
	move.l	d0,tex_made
	movem.l	(sp)+,d0-d7/a0-a6
	rts
tmw_none:
	IFD	FRAME_CLOCK
	addq.l	#1,tex_s_full
	ENDC
	moveq	#-1,d0
	bra.s	tmw_out

Tex_make_object:
	moveq	#0,d0
	rts

; ---------------------------------------------------------------------------
; Tex_new_block -- a form's block: from TOS while it keeps MEM_RESERVE free
;   and tex_all has room.  a0 = the block (in tex_all), Z set and a0 = 0
;   if there is none.  All other registers stay.
;   The forms are a working cache (E44, user 2026-11-19): without room the
;   oldest revisit items go first, kept file blocks and the ST's parks,
;   through main's Mem_make_room (MEMORY.S), the one make-room loop of
;   every cache (ST's wish, 2026-12-05); with TT-RAM it keeps the ST-RAM
;   reserve too.  A revisit item never pushes out a form.  A full tex_all
;   makes room through Mem_alt_weg: a kept block takes its form with it
;   (D3_tex_free).
;   Called at a frame's end (D3_tex_end), outside interrupts; a kept block
;   or a park is no block of the frame in use, so its form is none the
;   frame reads.
; ---------------------------------------------------------------------------
Tex_new_block:
	move.l	d0,-(sp)		; (no movem: a0 is the answer)
	move.l	d1,-(sp)
	move.l	a1,-(sp)
tnb_room:
	cmp.w	#TEX_FORMS,tex_count
	blt.s	tnb_memory
	jsr	Mem_alt_weg		; tex_all full: kept forms go first; Z: none
	beq.s	tnb_none
	IFD	FRAME_CLOCK
	addq.l	#1,tex_s_evict
	ENDC
	bra.s	tnb_room
tnb_memory:
	move.l	#TF_SIZE,d0		; the form beyond the reserve
	moveq	#3,d1			; TT-RAM first, as Tex_alloc asks
	jsr	Mem_make_room		; Z: no room left; all registers stay
	beq.s	tnb_none
	jsr	Tex_alloc
	tst.l	d0
	beq.s	tnb_none
	lea	tex_all,a1
	move.w	tex_count,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	d0,0(a1,d1.w)
	addq.w	#1,tex_count
	move.l	d0,a0
	IFD	FRAME_CLOCK
	moveq	#0,d0
	move.w	tex_count,d0
	cmp.l	tex_s_peak,d0
	bls.s	tnb_out
	move.l	d0,tex_s_peak
	ENDC
	bra.s	tnb_out
tnb_none:
	sub.l	a0,a0
tnb_out:
	move.l	(sp)+,a1
	move.l	(sp)+,d1
	move.l	(sp)+,d0
	cmpa.w	#0,a0			; Z: none
	rts

; ---------------------------------------------------------------------------
; Tex_drop_all -- every form goes back to TOS.  All registers stay.
; ---------------------------------------------------------------------------
Tex_drop_all:
	movem.l	d0-d1/a0,-(sp)
	tst.w	tex_count
	beq.s	tda_out
	lea	tex_form,a0
	move.w	#TEX_HANDLES-1,d1
tda_clear:
	clr.l	(a0)+
	dbf	d1,tda_clear
	lea	tex_all,a0
	move.w	tex_count,d1
	subq.w	#1,d1
tda_loop:
	move.l	(a0),d0
	clr.l	(a0)+
	jsr	Tex_release
	dbf	d1,tda_loop
	clr.w	tex_count
	addq.w	#1,D3_tex_epoch
tda_out:
	movem.l	(sp)+,d0-d1/a0
	rts

; ---------------------------------------------------------------------------
; Tex_wall_form -- for put_dpoly: a0 = the form of the wall being drawn
;   (Am2cpu_9_0E930, the address Thalion claimed into Wall_ptrs), 0 and Z
;   set if it has none or the frame has no forms.  Changes d0, d1.
; ---------------------------------------------------------------------------
Tex_wall_form:
	tst.b	tex_done
	beq.s	twf_none
	tst.w	tex_count
	beq.s	twf_none
	move.l	Am2cpu_9_0E930,d0
	lea	Wall_ptrs,a0
	move.w	Nr_of_walls,d1
	bra.s	twf_entry
twf_loop:
	cmp.l	(a0)+,d0
	beq.s	twf_found
twf_entry:
	dbf	d1,twf_loop
twf_none:
	sub.l	a0,a0
	move.l	a0,d0			; Z
	rts
twf_found:
	suba.l	#Wall_ptrs+4,a0
	move.l	a0,d0
	lsr.w	#2,d0			; its place in the list
	lea	Wall_handles,a0
	moveq	#0,d1
	move.b	0(a0,d0.w),d1
	add.w	d1,d1
	add.w	d1,d1
	lea	tex_form,a0
	move.l	0(a0,d1.w),a0
	move.l	a0,d0			; Z: none
	rts

; ---------------------------------------------------------------------------
; Tex_colours -- a0 = the frame's colours (16 bytes), 0: the colour itself.
;   Equal to the tables' colours: nothing; else the tables are built
;   again.  All registers stay.
; ---------------------------------------------------------------------------
Tex_colours:
	movem.l	d0-d7/a0-a4,-(sp)
	tas	tex_ready
	bne.s	tco_0
	bsr	tex_offsets
tco_0:	move.l	a0,d0
	bne.s	tco_1
	lea	tex_identity,a0
tco_1:	lea	tex_colours,a1
	tst.b	tex_coloured
	beq.s	tco_new
	movem.l	(a0),d0-d3
	cmp.l	(a1),d0
	bne.s	tco_new
	cmp.l	4(a1),d1
	bne.s	tco_new
	cmp.l	8(a1),d2
	bne.s	tco_new
	cmp.l	12(a1),d3
	beq	tco_out
tco_new:
	movem.l	(a0),d0-d3
	movem.l	d0-d3,(a1)
	st	tex_coloured
	; ---- the spread values: bit j of the colour's value in byte j ----
	lea	tex_spread,a2
	moveq	#15,d7
tco_s:	moveq	#0,d1
	move.b	(a1)+,d1
	moveq	#0,d0
	moveq	#3,d2			; byte 3 (bit 3) first
tco_sb:	lsl.l	#8,d0
	btst	d2,d1
	beq.s	tco_s0
	addq.b	#1,d0
tco_s0:	dbf	d2,tco_sb
	; d0 now has bit 3 in byte 0: turn it round, bit j into byte j
	rol.w	#8,d0
	swap	d0
	rol.w	#8,d0
	move.l	d0,(a2)+
	dbf	d7,tco_s
	; ---- tex_points, tex_points2: by code (64 bytes), by bit k (4) ----
	lea	tex_spread,a2
	lea	tex_points,a3
	lea	tex_points2,a4
	moveq	#15,d7
tco_p:	move.l	(a2)+,d0
	moveq	#0,d2			; bit k
tco_pk:	move.l	d0,d1
	lsl.l	d2,d1
	move.l	d1,(a3)+
	move.l	d1,d3
	lsr.l	#1,d3
	or.l	d1,d3
	move.l	d3,(a4)+
	addq.w	#1,d2
	cmp.w	#8,d2
	blt.s	tco_pk
	lea	32(a3),a3		; 16 longs a code, 8 used
	lea	32(a4),a4
	dbf	d7,tco_p
	; ---- tex_pairs: for k 1..7, by L << 4 | R, four bytes each ----
	lea	tex_pairs,a3
	moveq	#1,d6			; bit k of the left column
tco_k:	lea	tex_spread,a2
	moveq	#15,d5			; L
tco_l:	move.l	(a2)+,d4
	lsl.l	d6,d4			; L at bit k
	lea	tex_spread,a1
	moveq	#15,d3			; R
tco_r:	move.l	(a1)+,d0
	move.w	d6,d1
	subq.w	#1,d1
	lsl.l	d1,d0			; R at bit k - 1
	or.l	d4,d0
	move.l	d0,(a3)+
	dbf	d3,tco_r
	dbf	d5,tco_l
	addq.w	#1,d6
	cmp.w	#8,d6
	blt.s	tco_k
tco_out:
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; tex_offsets -- once: tex_woff and tex_bdel by u (0..127).  Changes d0-d3,
; a2-a3.
tex_offsets:
	lea	tex_woff,a2
	lea	tex_bdel,a3
	moveq	#0,d0
tof_u:	move.w	d0,d1			; W: quarter u >> 5, column u & 31
	lsr.w	#5,d1
	mulu.w	#5120,d1
	move.w	d0,d2
	and.w	#31,d2
	add.w	d2,d2
	add.w	d2,d1
	move.w	d1,(a2)+
	move.w	d0,d2			; B: half u >> 6, column u & 63
	lsr.w	#6,d2
	mulu.w	#5120,d2
	move.w	d0,d3
	and.w	#63,d3
	add.w	d3,d2
	add.w	#TEX_B_FROM_W,d2
	sub.w	d1,d2
	move.w	d2,(a3)+
	addq.w	#1,d0
	cmp.w	#128,d0
	blt.s	tof_u
	rts

; ---------------------------------------------------------------------------
; Tex_wall_codes -- a0 = a form, a1 = Thalion's block: W and B.
;   Thalion's texture: 80 rows of 16 groups of 8 texels, four plane bytes a
;   group (plane j in byte j); a texel's code has bit j from plane j.  All
;   registers stay.
; ---------------------------------------------------------------------------
Tex_wall_codes:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a1,a6			; the texture, row by row
	lea	TF_W(a0),a2		; W
	lea	TF_B(a0),a3		; B
	moveq	#0,d7			; row v
twc_v:	moveq	#0,d6			; quarter q
twc_q:	move.w	d6,d0
	mulu.w	#5120,d0
	move.w	d7,d1
	lsl.w	#6,d1
	add.w	d1,d0
	lea	0(a2,d0.l),a4		; W at quarter q, row v
	move.w	d6,d0
	lsr.w	#1,d0
	mulu.w	#5120,d0
	add.w	d1,d0
	lea	0(a3,d0.l),a5		; B at half q / 2, row v
	btst	#0,d6
	beq.s	twc_h
	lea	32(a5),a5		; the second 32 columns of the half
twc_h:	moveq	#3,d5			; four groups of eight texels
twc_g:	move.b	(a6)+,d0		; the four plane bytes
	move.b	(a6)+,d1
	move.b	(a6)+,d2
	move.b	(a6)+,d3
	REPT	8
	moveq	#0,d4
	add.b	d3,d3
	addx.b	d4,d4
	add.b	d2,d2
	addx.b	d4,d4
	add.b	d1,d1
	addx.b	d4,d4
	add.b	d0,d0
	addx.b	d4,d4			; the code: bit j from byte j
	lsl.w	#2,d4
	move.b	d4,(a5)+
	lsl.w	#4,d4
	move.w	d4,(a4)+
	ENDR
	dbf	d5,twc_g
	addq.w	#1,d6
	cmp.w	#4,d6
	blt	twc_q
	addq.w	#1,d7
	cmp.w	#80,d7
	blt	twc_v
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ---------------------------------------------------------------------------
; Tex_alloc -- d0.l bytes from TOS, TT-RAM first: d0.l = the block or 0.
;   All other registers stay.
; Tex_release -- d0.l = such a block: back to TOS.  All registers stay.
; ---------------------------------------------------------------------------
Tex_alloc:
	move.l	d1,-(sp)
	moveq	#3,d1			; Mxalloc mode 3; Malloc on TOS 1.0x
	jsr	Mxalloc_or_Malloc	; d0 = the block or 0
	move.l	(sp)+,d1
	rts

Tex_release:
	movem.l	d0,-(sp)
	move.l	d0,-(sp)
	move.w	#Mfree,-(sp)
	Gemdos				; keeps d1-d2/a0-a2
	addq.l	#6,sp
	movem.l	(sp)+,d0
	rts
