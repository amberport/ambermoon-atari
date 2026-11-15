; ***************************************************************************
; D3_FLOOR.S -- the texel loop of floor and ceiling (Draw_floor/Draw_ceiling).
; Unit "bibliothek" (engine.s).
;
; DEVIATION (goal 1), docs/17-deviations.md D9: our loop instead of Thalion's
; texel loop in Draw_floor.  The picture stays the same, point for point
; (FLOORCHECK below proves it frame by frame).
;
; **What stays Thalion's:** Draw_ceiling/Draw_floor from AM2_CPU up to the
; line table: lines, angles, the four corner vectors, per line u and v at the
; left and right edge (Am2cpu_2_00BE4, 16 bytes a line).  The build turns the
; first instruction of the texel loop, "movea.l MPB_ptr,a3", into
; "jmp Floor_texels" (am2cpu_code.py, EINGRIFFE), the same length.  Thalion's
; texel loop (Floor_texels_thalion) stays in the program, for the check and
; as the way back: VASM_EXTRA="-DFLOOR_THALION=1" takes it.
;
; **Why:** floor and ceiling are about 4 of 9 VBL of a 3D frame on the Falcon
; (finding 201).  Thalion's loop writes every texel as a byte into a line of
; 144 bytes, reads it back and turns four texels at a time into planes
; through a table of 64 KB, which the 256 byte data cache of the 68030 cannot
; hold: about 23 bus accesses for 8 points.  Ours steps through the texture
; with the same arithmetic, but gathers the 8 points of a longword in a
; register, through a table of 16 longwords: 8 reads of the texture, 1 write,
; and the table reads where the cache keeps it.
;
; **The same arithmetic** as Thalion's, carry for carry: u and v are 16.16,
; the step is (right - left) / 144 rounded towards zero (Thalion: divs.l; we:
; two divu.w, so the file stays 68000 code), and the steps go through
; add.w/addx.l/addx.w as in Thalion's loop.  That chain also carries an
; overflow of u's integer part into v's fraction; the same chain gives the
; same texels.
;
; **The buffer** (docs/02 A2): 72 bytes a line, for 8 points a longword, one
; byte for each of the planes 0..3, the leftmost point in bit 7.  A texel is
; Thalion's colour 0..15 shifted left by 3 (Convert_floor_graphics), so it
; is the offset into fl_table, whose entries lie 8 bytes apart.
;
; The group loop is unrolled eight times only: the 68030 has a 256 byte
; instruction cache, and the loop has to fit into it.  68000 code, no machine
; switch: on the ST Thalion never draws floors (CPU_68020_plus is clear).
;
; **Hidden groups (E16 step 3, 2026-11-15).**  Thalion's M3_DisUpd draws
; floor and ceiling before Draw_dungeon knows the walls, and the walls then
; paint over a good part of the floor's groups (a fifth to a third in the
; views of the Hatari run, docs/02 A7).  So the surface waits
; in a slot (Floor_defer) until the first drawing call of Draw_faces' pass 2:
; the build turns one instruction near the head of put_dpoly and of
; draw_zoomshape into "jmp Floor_hook_wall"/"jmp Floor_hook_zoom"
; (am2cpu_code.py, EINGRIFFE).  There fl_cover runs put_dpoly's head for each
; opaque wall pass 2 will draw and finds the groups they cover; the surfaces
; are drawn without those, which only step on.  The picture stays the same:
; everything skipped is painted over by a wall afterwards.  A frame whose
; pass 2 draws nothing gets its surfaces at Show_MOVEP_screen (Floor_flush).
; Check: FLOORSKIPCHECK (end of the file).  FLOORCHECK and FLOOR_THALION draw
; at once and whole, as before step 3.
;
; IN (from Draw_floor, via jmp): the 60 bytes of Thalion's movem.l d0-a6 on
;   the stack, then its return.  Am2cpu_9_0E6C0 = first line, Am2cpu_9_0E6C2
;   = last line, Am2cpu_2_00BE4 = line table, Floor_source_gfx = texture
;   (256x256 bytes), MOVEP_ptr = buffer.
; OUT: as Thalion's end: registers back, rts.
; ***************************************************************************

FL_ROW_BYTES	equ	72		; of the 3D buffer (docs/02 A2)
FL_ROWS		equ	144

	SECTION	Fast_DATA,data
; Colour c -> bit 0 of byte p is bit p of c (byte 0 = plane 0).
fl_spread:
	dc.l	$00000000,$01000000,$00010000,$01010000
	dc.l	$00000100,$01000100,$00010100,$01010100
	dc.l	$00000001,$01000001,$00010001,$01010001
	dc.l	$00000101,$01000101,$00010101,$01010101

	SECTION	Fast_BSS,bss
	cnop	0,4
; 16 entries 8 bytes apart, aligned at run time to 16 bytes (cache lines);
; the program itself is only loaded at an even address.
fl_table_space:	ds.b	16*8+16

; Hidden groups (E16 step 3, part of D9).  A slot keeps one surface (floor or
; ceiling) from Draw_floor/Draw_ceiling until the first drawing call of
; Draw_faces' pass 2: its lines, its texture and its line table.
FS_FIRST	equ	0		; .w first line
FS_LAST		equ	2		; .w last line
FS_GFX		equ	4		; .l texture
FS_TABLE	equ	8		; the line table, 16 bytes a line
FS_SIZE		equ	FS_TABLE+FL_ROWS*16
FL_GROUPS	equ	FL_ROW_BYTES/4	; 18 groups of 8 points a line
FL_NONE		equ	30000		; fl_top/fl_bot of a column no wall covers

	SECTION	Fast_BSS,bss
	cnop	0,4
fl_floor_slot:	ds.b	FS_SIZE
fl_ceil_slot:	ds.b	FS_SIZE
fl_t8mid:	ds.l	1		; 8 steps: the middle longword (as d3)
fl_tab:		ds.l	1		; the next line of the line table
fl_keyp:	ds.l	1		; the keys of the surface being drawn
fl_t8lo:	ds.w	1		; 8 steps: u fraction (as a2)
fl_t8hi:	ds.w	1		; 8 steps: v integer (as d5)
fl_ky:		ds.w	1		; the key of the current line
fl_kstep:	ds.w	1		; +1 floor, -1 ceiling
fl_kmax:	ds.w	1		; the largest key of the surface
fl_fkmax:	ds.w	1
fl_ckmax:	ds.w	1
fl_count:	ds.w	1
fl_save:	ds.w	8		; dpoly_koos3d, cx1, cx2 of Thalion's call
fl_top:		ds.w	FL_ROWS		; per column (144): highest covered row
fl_bot:		ds.w	FL_ROWS		; ... and lowest
fl_fkeys:	ds.w	FL_GROUPS	; floor: group hidden if line <= key
fl_ckeys:	ds.w	FL_GROUPS	; ceiling: hidden if -line <= key
fl_pending:	ds.b	1		; bit 0 the floor waits, bit 1 the ceiling
	even

	SECTION	Program,code

; ---------------------------------------------------------------------------
; Floor_texels -- from Thalion's Draw_floor, in place of its texel loop.
; ---------------------------------------------------------------------------
Floor_texels:
	IFD	FLOOR_THALION
	movea.l	MPB_ptr,a3		; Thalion's instruction under the jmp
	jmp	Floor_texels_thalion
	ELSE
	IFD	FLOORCHECK
	bsr	Floor_check		; at once and whole, as before step 3
	ELSE
	bsr.b	Floor_defer
	ENDC
	movem.l	(sp)+,d0-a6		; Thalion's end
	rts
	ENDC

; ---------------------------------------------------------------------------
; Floor_defer -- keep the surface in its slot for later (Floor_hook_wall,
;   Floor_hook_zoom, Floor_flush).  The floor lies below the eye row scry,
;   the ceiling above it.  At once instead: a surface across scry, and the
;   ceiling when Thalion's Draw_horizon follows (it writes the lines above
;   scry, after the ceiling).  Thalion's fills of sky and floor colour in
;   M3_DisUpd come after Draw_floor/Draw_ceiling too, on other lines.
;   All registers change.
; ---------------------------------------------------------------------------
Floor_defer:
	move.w	Am2cpu_9_0E6C0,d0
	move.w	Am2cpu_9_0E6C2,d1
	cmp.w	scry,d0
	blt.s	fd_ceiling
	lea	fl_floor_slot,a1
	moveq	#1,d2
	bra.s	fd_store
fd_ceiling:
	cmp.w	scry,d1
	bge	Floor_lines		; across the eye row: at once
	tst.b	Horizon_flag
	bne	Floor_lines		; the horizon comes behind: at once
	lea	fl_ceil_slot,a1
	moveq	#2,d2
fd_store:
	move.b	fl_pending,d3
	and.b	d2,d3
	beq.s	fd_free
	; This slot still waits, a second surface of the same kind in one frame:
	; what waits now and whole, in Thalion's order, then this one anew.
	moveq	#0,d0
	bsr	fl_draw_waiting
	bra.s	Floor_defer
fd_free:
	or.b	d2,fl_pending
	move.w	d0,FS_FIRST(a1)
	move.w	d1,FS_LAST(a1)
	move.l	Floor_source_gfx,FS_GFX(a1)
	lea	FS_TABLE(a1),a1
	lea	Am2cpu_2_00BE4,a0
	sub.w	d0,d1			; lines - 1
fd_copy:
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbf	d1,fd_copy
	rts

; ---------------------------------------------------------------------------
; Floor_hook_wall -- in Thalion's put_dpoly, behind "move.w #128,$E92C", in
;   place of "move.l a0,Am2cpu_9_0E930" (am2cpu_code.py, EINGRIFFE).  A
;   surface waits: the walls of pass 2 give the cover, then the surfaces are
;   drawn, then put_dpoly goes on as Thalion's, from its head.
; Floor_hook_zoom -- the same in draw_zoomshape, in place of
;   "move.w d1,Am2cpu_9_0E27A".
;
; Thalion's frames on the stack (3D_MAP.S, Draw_faces pass 2): Draw_faces
; pushes d7/a1/a4 (in that order, d7 lowest) and calls put_dpoly; for an
; object it pushes d7/a1 and calls make_3dzoom2, which pushes a4 and calls
; draw_zoomshape.  A return address outside those routines: no cover, the
; surfaces are drawn whole.  All registers are preserved.
; ---------------------------------------------------------------------------
Floor_hook_wall:
	tst.b	fl_pending
	bne.s	fhw_cover
fhw_on:	move.l	a0,Am2cpu_9_0E930	; the instruction under the jmp
	jmp	put_dpoly_head
fhw_cover:
	movem.l	d0-d7/a0-a6,-(sp)
	moveq	#0,d0
	move.l	60(sp),d1		; return into Draw_faces
	cmp.l	#Draw_faces,d1
	blo.s	fhw_draw
	cmp.l	#rotate_y,d1
	bhs.s	fhw_draw
	move.l	64(sp),d7		; Draw_faces' d7, a1, a4
	movea.l	68(sp),a1
	movea.l	72(sp),a4
	moveq	#1,d0			; the current call is a wall
	bsr	fl_cover
	moveq	#1,d0
fhw_draw:
	bsr	fl_draw_waiting
	movem.l	(sp)+,d0-d7/a0-a6
	bra.s	fhw_on

Floor_hook_zoom:
	tst.b	fl_pending
	bne.s	fhz_cover
fhz_on:	move.w	d1,Am2cpu_9_0E27A	; the instruction under the jmp
	jmp	draw_zoomshape_head
fhz_cover:
	movem.l	d0-d7/a0-a6,-(sp)
	moveq	#0,d0
	move.l	60(sp),d1		; return into make_3dzoom2
	cmp.l	#make_3dzoom2,d1
	blo.s	fhz_draw
	cmp.l	#check_vface,d1
	bhs.s	fhz_draw
	move.l	68(sp),d1		; its return into Draw_faces
	cmp.l	#Draw_faces,d1
	blo.s	fhz_draw
	cmp.l	#rotate_y,d1
	bhs.s	fhz_draw
	movea.l	64(sp),a4		; make_3dzoom2's a4
	move.l	72(sp),d7		; Draw_faces' d7, a1
	movea.l	76(sp),a1
	moveq	#0,d0			; the current call is an object
	bsr	fl_cover
	moveq	#1,d0
fhz_draw:
	bsr	fl_draw_waiting
	movem.l	(sp)+,d0-d7/a0-a6
	bra.s	fhz_on

; ---------------------------------------------------------------------------
; Floor_flush -- from Show_MOVEP_screen (D3_SUP.S): a surface still waits
;   (pass 2 drew nothing), so it is drawn now, whole.  All registers are
;   preserved.
; ---------------------------------------------------------------------------
Floor_flush:
	tst.b	fl_pending
	beq.s	ff_out
	movem.l	d0-d7/a0-a6,-(sp)
	moveq	#0,d0
	bsr.s	fl_draw_waiting
	movem.l	(sp)+,d0-d7/a0-a6
ff_out:
	IFD	FLOORSKIPCHECK
	bsr	fsk_count
	ENDC
	rts

; ---------------------------------------------------------------------------
; fl_draw_waiting -- draw the surfaces that wait.  d0.w <> 0: skip the groups
;   fl_cover found hidden; 0: whole.  All registers change.
; ---------------------------------------------------------------------------
fl_draw_waiting:
	move.b	fl_pending,d1
	sf	fl_pending
	move.w	d0,-(sp)
	move.w	d1,-(sp)
	btst	#0,d1
	beq.s	fdw_ceiling
	lea	fl_floor_slot,a1
	lea	fl_fkeys,a2
	move.w	fl_fkmax,d2
	move.w	FS_FIRST(a1),d3		; floor: key = line
	moveq	#1,d4
	bsr.s	fdw_slot
fdw_ceiling:
	move.w	(sp)+,d1
	move.w	(sp)+,d0
	btst	#1,d1
	beq.s	fdw_out
	lea	fl_ceil_slot,a1
	lea	fl_ckeys,a2
	move.w	fl_ckmax,d2
	move.w	FS_FIRST(a1),d3		; ceiling: key = -line
	neg.w	d3
	moveq	#-1,d4
fdw_slot:
	tst.w	d0
	bne.s	fdw_keys
	move.w	#-32768,d2		; whole: no group is hidden
fdw_keys:
	IFD	FLOORSKIPCHECK
	cmp.w	#-32768,d2
	bne	fsk_slot		; both ways, compared
	ENDC
fdw_set:
	move.l	a2,fl_keyp
	move.w	d2,fl_kmax
	move.w	d3,fl_ky
	move.w	d4,fl_kstep
	move.w	FS_FIRST(a1),d6
	move.w	FS_LAST(a1),d7
	movea.l	FS_GFX(a1),a0
	lea	FS_TABLE(a1),a6
	bra	fl_rows
fdw_out:
	rts

; ---------------------------------------------------------------------------
; fl_cover -- which groups the opaque walls of pass 2 will cover.  Walks
;   Draw_faces' pass 2 as Thalion's code does, from the current entry on
;   (none before it was drawn), and for each opaque wall it draws runs
;   put_dpoly's head (near plane, projection, edge list) with the same
;   cx1/cx2 and dpoly_koos3d as Thalion's pass 2 sets.  Opaque as
;   Get_wall_address decides: colour word <= 256.
;
;   Every wall reaches across the eye row, so in each column the covered
;   rows are one stretch: fl_top..fl_bot, the union of the walls that reach
;   from scry-1 to scry+1 there.  A column takes the rows of its left
;   neighbour in the same wall if those are fewer (coarse walls, D10, draw
;   the right column of a pair with the left one's rows).  A group is hidden
;   on a line when all its 8 columns cover it with one row to spare on both
;   sides; floor key = lowest fl_bot - 1, ceiling key = -(highest fl_top + 1).
;
;   IN: d0.w 1 = the current call is a wall (cx1, cx2, color, dpoly_koos3d
;   are its), 0 = an object; d7.w = entries of pass 2 behind the current
;   one; a1 = the current entry of wall_list0; a4 = wall_cliptab, below the
;   current entry's words.  dpoly_koos3d, cx1 and cx2 are as before at the
;   end.  All registers change.
; ---------------------------------------------------------------------------
fl_cover:
	lea	fl_top,a0
	lea	fl_bot,a2
	move.w	#FL_ROWS-1,d1
fc_clear:
	move.w	#FL_NONE,(a0)+
	move.w	#-FL_NONE,(a2)+
	dbf	d1,fc_clear
	move.w	d7,fl_count
	movea.l	a1,a5
	lea	dpoly_koos3d,a0		; Thalion's call, for the end
	lea	fl_save,a2
	move.l	(a0)+,(a2)+
	move.l	(a0)+,(a2)+
	move.l	(a0)+,(a2)+
	move.w	cx1,(a2)+
	move.w	cx2,(a2)+
	tst.w	d0
	beq.s	fc_list
	cmpi.w	#256,color
	bhi.s	fc_list			; see-through
	bsr	fc_wall
fc_list:
	subq.w	#1,fl_count
	bmi	fc_keys
	subq.l	#8,a5
	movea.l	4(a5),a0
	move.w	(a0)+,d0
	cmp.w	#$face,d0
	beq.s	fc_face
	cmp.w	#$abed,d0
	bne.s	fc_list			; neither: Thalion's pass 2 takes no words
	move.w	-(a4),d0		; an object: cx1, then 9 words if drawn
	bmi.s	fc_list
	lea	-9*2(a4),a4
	bra.s	fc_list
fc_face:
	move.w	-(a4),d1		; cx2
	move.w	-(a4),d0		; cx1
	bmi.s	fc_list			; outside
	cmpi.w	#256,(a0)+		; color
	bhi.s	fc_list			; see-through
	move.w	d0,cx1
	move.w	d1,cx2
	lea	dpoly_koos3d,a1		; as Thalion's pass 2
	movem.w	(a0)+,d0-d3		; x1, z1, x2, z2
	move.w	d0,(a1)+
	move.w	d2,(a1)+
	move.w	#-wall_height,d4
	sub.w	head_height,d4
	move.w	d4,(a1)+
	move.w	#wall_height,d4
	sub.w	head_height,d4
	move.w	d4,(a1)+
	move.w	d1,(a1)+
	move.w	d3,(a1)+
	bsr.s	fc_wall
	bra.s	fc_list

; fc_wall -- the covered rows of one wall into fl_top/fl_bot.  Keeps a4, a5;
; all other registers change (Thalion's head saves none).
fc_wall:
	lea	dpoly_koos3d,a0
	jsr	put_dpoly_nearclip
	tst.w	d0
	bmi	fcw_out			; behind the viewer
	lea	dpoly_koos3d,a0
	jsr	put_dpoly_project
	jsr	put_dpoly_edges
	tst.w	d0
	bmi	fcw_out			; no column inside cx1..cx2
	move.w	Am2cpu_9_0E928,d0	; the first column, cut as the edges are
	cmp.w	cx1,d0
	bge.s	fcw_1
	move.w	cx1,d0
fcw_1:	move.w	Am2cpu_9_0E92A,d1
	cmp.w	cx2,d1
	ble.s	fcw_2
	move.w	cx2,d1
fcw_2:	sub.w	d0,d1			; columns - 1
	bmi.s	fcw_out
	lea	Am2cpu_9_0E6E8,a0	; top, bottom per column
	add.w	d0,d0
	lea	fl_top,a1
	adda.w	d0,a1
	lea	fl_bot,a2
	adda.w	d0,a2
	move.w	scry,d6
	move.w	d6,d7
	subq.w	#1,d6			; the top must reach scry-1
	addq.w	#1,d7			; the bottom scry+1
	move.w	(a0),d2			; "the column before" of the first: itself
	move.w	2(a0),d3
fcw_col:
	move.w	(a0)+,d4
	move.w	(a0)+,d5
	exg	d2,d4			; d2/d3 this column, d4/d5 the one before
	exg	d3,d5
	cmp.w	d2,d4			; top: the lower of both
	bge.s	fcw_t
	move.w	d2,d4
fcw_t:	cmp.w	d3,d5			; bottom: the higher of both
	ble.s	fcw_b
	move.w	d3,d5
fcw_b:	cmp.w	d6,d4
	bgt.s	fcw_no
	cmp.w	d7,d5
	blt.s	fcw_no
	cmp.w	(a1),d4
	bge.s	fcw_t2
	move.w	d4,(a1)
fcw_t2:	cmp.w	(a2),d5
	ble.s	fcw_no
	move.w	d5,(a2)
fcw_no:	addq.l	#2,a1
	addq.l	#2,a2
	dbf	d1,fcw_col
fcw_out:
	rts

fc_keys:
	lea	fl_save,a2		; Thalion's call as it was
	lea	dpoly_koos3d,a0
	move.l	(a2)+,(a0)+
	move.l	(a2)+,(a0)+
	move.l	(a2)+,(a0)+
	move.w	(a2)+,cx1
	move.w	(a2)+,cx2
	lea	fl_top,a0
	lea	fl_bot,a1
	lea	fl_fkeys,a2
	lea	fl_ckeys,a3
	move.w	#-32768,d6		; the largest floor key
	move.w	#-32768,d7		; the largest ceiling key
	moveq	#FL_GROUPS-1,d5
fck_group:
	move.w	#32767,d0		; lowest bottom of the group
	move.w	#-32768,d1		; highest top
	moveq	#8-1,d4
fck_column:
	move.w	(a1)+,d2
	cmp.w	d0,d2
	bge.s	fck_1
	move.w	d2,d0
fck_1:	move.w	(a0)+,d2
	cmp.w	d1,d2
	ble.s	fck_2
	move.w	d2,d1
fck_2:	dbf	d4,fck_column
	subq.w	#1,d0			; floor: hidden if line <= bottom - 1
	move.w	d0,(a2)+
	cmp.w	d6,d0
	ble.s	fck_3
	move.w	d0,d6
fck_3:	addq.w	#1,d1			; ceiling: hidden if line >= top + 1
	neg.w	d1
	move.w	d1,(a3)+
	cmp.w	d7,d1
	ble.s	fck_4
	move.w	d1,d7
fck_4:	dbf	d5,fck_group
	move.w	d6,fl_fkmax
	move.w	d7,fl_ckmax
	rts

; ---------------------------------------------------------------------------
; Floor_lines -- the lines Am2cpu_9_0E6C0..Am2cpu_9_0E6C2 of the buffer, now
;   and whole (FLOORCHECK, and surfaces that cannot wait).
; fl_rows -- the lines of a surface.  IN: a0 texture, a6 line table, d6
;   first line, d7 last line; fl_keyp, fl_ky, fl_kstep, fl_kmax.
;   All registers change.
;
; Registers: d0 v fraction (high byte of the high word) : u integer, d1
; texel (high bytes 0), d2 u fraction (low word), d3 the steps as d0, d4 v
; integer (high byte: the texture row), d5 its step, d6 texture offset (high
; word 0), d7 the 8 points; a0 texture, a1 end of the run of groups, a2 u
; fraction step (low word), a3 fl_table, a4 the key of the next group, a5
; buffer, a6 end of the line.  The line counter lies on the stack.
;
; A line whose key is above fl_kmax has no hidden group: one run, as before.
; Otherwise runs of open groups go through the same loop, and a hidden group
; only steps on: 8 steps at once.  The chain add.w/addx.l/addx.w adds one
; 64 bit number (d4.w:d0.l:d2.w plus d5.w:d3.l:a2.w), so 8 steps are one
; addition of 8 times the step, which three doublings give (model of the
; carries: docs/05b, E16 step 3).
; ---------------------------------------------------------------------------
Floor_lines:
	move.w	#-32768,fl_kmax		; no group is hidden
	clr.w	fl_ky
	clr.w	fl_kstep
	movea.l	Floor_source_gfx,a0
	lea	Am2cpu_2_00BE4,a6
	move.w	Am2cpu_9_0E6C0,d6
	move.w	Am2cpu_9_0E6C2,d7
fl_rows:
	lea	fl_table_space+15,a3	; the table, aligned to a cache line
	move.l	a3,d0
	and.w	#$FFF0,d0
	movea.l	d0,a3
	lea	fl_spread,a4
	moveq	#16-1,d0
fll_tabelle:
	move.l	(a4)+,(a3)+
	addq.l	#4,a3
	dbf	d0,fll_tabelle
	lea	-16*8(a3),a3

	movea.l	MOVEP_ptr,a5
	move.l	a6,fl_tab
	sub.w	d6,d7
	move.w	d7,-(sp)		; lines - 1, counted as Thalion's dbf
	mulu.w	#FL_ROW_BYTES,d6
	adda.l	d6,a5

fll_zeile:
	movea.l	fl_tab,a6
	move.l	(a6)+,d2		; u at the left
	move.l	(a6)+,d4		; v at the left
	move.l	(a6)+,d3		; u at the right
	move.l	(a6)+,d5		; v at the right
	move.l	a6,fl_tab
	sub.l	d2,d3
	sub.l	d4,d5
	move.l	d3,d7
	bsr.w	fl_durch_144
	move.l	d7,d3
	move.l	d5,d7
	bsr.w	fl_durch_144
	move.l	d7,d5
	move.l	d2,d0			; from here as Thalion's loop
	movea.l	d3,a2
	move.w	d4,d0
	asl.w	#8,d0
	move.w	d5,d3
	asl.w	#8,d3
	swap	d0
	swap	d3
	asr.l	#8,d4
	asr.l	#8,d5
	lea	FL_ROW_BYTES(a5),a6	; the end of the line
	move.w	fl_ky,d7
	cmp.w	fl_kmax,d7
	bgt.s	fll_whole		; no group of this line is hidden
	move.w	a2,d6			; 8 steps: the step doubled three times
	move.l	d3,d7
	move.w	d5,d1
	REPT	3
	add.w	d6,d6
	addx.l	d7,d7
	addx.w	d1,d1
	ENDR
	move.w	d6,fl_t8lo
	move.l	d7,fl_t8mid
	move.w	d1,fl_t8hi
	moveq	#0,d6
	moveq	#0,d1
	movea.l	fl_keyp,a4
	bra.w	fll_runs
fll_whole:
	moveq	#0,d6
	moveq	#0,d1
	movea.l	a6,a1

fll_gruppe:
	move.w	d4,d6			; point 0: the first of the longword
	move.b	d0,d6
	move.b	0(a0,d6.l),d1
	move.l	0(a3,d1.w),d7
	add.w	a2,d2
	addx.l	d3,d0
	addx.w	d5,d4
	REPT	7			; points 1..7
	move.w	d4,d6
	move.b	d0,d6
	move.b	0(a0,d6.l),d1
	add.l	d7,d7
	or.l	0(a3,d1.w),d7
	add.w	a2,d2
	addx.l	d3,d0
	addx.w	d5,d4
	ENDR
	move.l	d7,(a5)+
	cmpa.l	a1,a5
	bne.w	fll_gruppe
	cmpa.l	a6,a5
	bne.s	fll_hidden		; the run ends before a hidden group

fll_next_line:
	move.w	fl_kstep,d7
	add.w	d7,fl_ky
	subq.w	#1,(sp)
	bcc.w	fll_zeile
	addq.l	#2,sp
	rts

; the open groups from a5 on: up to a1 (a4 then at the key behind them)
fll_runs:
	move.w	fl_ky,d7
	movea.l	a5,a1
fll_open:
	cmp.w	(a4),d7
	ble.s	fll_open_end		; key >= line key: hidden
	addq.l	#2,a4
	addq.l	#4,a1
	cmpa.l	a6,a1
	bne.s	fll_open
fll_open_end:
	cmpa.l	a5,a1
	bne.w	fll_gruppe		; draw them
; the group at a5 is hidden: 8 steps at once (move keeps the X flag)
fll_hidden:
	add.w	fl_t8lo,d2
	move.l	fl_t8mid,d7
	addx.l	d7,d0
	move.w	fl_t8hi,d6
	addx.w	d6,d4
	IFD	FLOORSKIPCHECK
	bsr	fsk_mark
	ENDC
	addq.l	#4,a5
	addq.l	#2,a4
	cmpa.l	a6,a5
	beq.s	fll_next_line
	move.w	fl_ky,d7
	cmp.w	(a4),d7
	ble.s	fll_hidden
	bra.s	fll_runs

; fl_durch_144 -- d7.l = d7.l / 144, rounded towards zero, as divs.l.
;   d1 and d6 change.
fl_durch_144:
	move.l	d7,d6			; the sign
	bpl.b	fld_pos
	neg.l	d7			; $80000000 stays, read unsigned
fld_pos:
	swap	d7
	moveq	#0,d1
	move.w	d7,d1
	divu.w	#144,d1			; rest : high word of the quotient
	move.w	d1,d7
	swap	d7
	move.w	d7,d1
	divu.w	#144,d1			; rest : low word
	move.w	d1,d7
	tst.l	d6
	bpl.b	fld_aus
	neg.l	d7
fld_aus:
	rts

	IFD	FLOORCHECK
; ***************************************************************************
; FLOORCHECK -- all registers stay.  Every call draws the lines both ways and compares the whole
; buffer: first ours, then Thalion's from the same buffer as before.  The
; picture shown is Thalion's.  Before that, FLOORCHECK_RANDOM rounds of
; invented line tables (all 144 lines, u and v anywhere) go through both.
;   fchk_calls   calls of Draw_floor/Draw_ceiling that came here
;   fchk_bad     of them with a difference
;   fchk_longs   differing longwords, all calls
;   fchk_rounds  invented rounds, fchk_rbad of them with a difference
; ***************************************************************************
	IFND	FLOORCHECK_RANDOM
FLOORCHECK_RANDOM	= 2
	ENDC
FCHK_LONGS	equ	FL_ROWS*FL_ROW_BYTES/4

	SECTION	Fast_DATA,data
fchk_seed:	dc.l	$2545F491

	SECTION	Fast_BSS,bss
	cnop	0,4
fchk_calls:	ds.l	1
fchk_bad:	ds.l	1
fchk_longs:	ds.l	1
fchk_rounds:	ds.l	1
fchk_rbad:	ds.l	1
fchk_before:	ds.l	FCHK_LONGS
fchk_ours:	ds.l	FCHK_LONGS
fchk_table:	ds.l	FL_ROWS*4
fchk_first:	ds.w	1
fchk_last:	ds.w	1

	SECTION	Program,code

Floor_check:
	movem.l	d0-d7/a0-a6,-(sp)
	movea.l	MOVEP_ptr,a0		; the buffer as it was
	lea	fchk_before,a1
	bsr	fchk_kopie
	lea	Am2cpu_2_00BE4,a0	; the real line table
	lea	fchk_table,a1
	move.w	#FL_ROWS*4-1,d0
fc_t1:	move.l	(a0)+,(a1)+
	dbf	d0,fc_t1
	move.w	Am2cpu_9_0E6C0,fchk_first
	move.w	Am2cpu_9_0E6C2,fchk_last

	IFNE	FLOORCHECK_RANDOM
	moveq	#FLOORCHECK_RANDOM-1,d7
fc_runde:
	move.w	d7,-(sp)
	lea	Am2cpu_2_00BE4,a0
	move.w	#FL_ROWS*4-1,d6
fc_r1:	bsr	fchk_zufall		; d0 random, shifted right by 0..15
	move.l	d0,(a0)+
	dbf	d6,fc_r1
	clr.w	Am2cpu_9_0E6C0
	move.w	#FL_ROWS-1,Am2cpu_9_0E6C2
	bsr	fchk_beide
	addq.l	#1,fchk_rounds
	tst.l	d0
	beq.b	fc_r2
	addq.l	#1,fchk_rbad
fc_r2:	move.w	(sp)+,d7
	dbf	d7,fc_runde
	lea	fchk_table,a0		; the real lines again
	lea	Am2cpu_2_00BE4,a1
	move.w	#FL_ROWS*4-1,d0
fc_t2:	move.l	(a0)+,(a1)+
	dbf	d0,fc_t2
	move.w	fchk_first,Am2cpu_9_0E6C0
	move.w	fchk_last,Am2cpu_9_0E6C2
	ENDC

	bsr.b	fchk_beide		; the real call
	addq.l	#1,fchk_calls
	tst.l	d0
	beq.b	fc_aus
	addq.l	#1,fchk_bad
fc_aus:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; fchk_beide -- buffer from fchk_before, ours, buffer again, Thalion's,
; compare.  d0.l = differing longwords (also added to fchk_longs).  All
; registers change.
fchk_beide:
	lea	fchk_before,a0
	movea.l	MOVEP_ptr,a1
	bsr.b	fchk_kopie
	bsr	Floor_lines
	movea.l	MOVEP_ptr,a0
	lea	fchk_ours,a1
	bsr.b	fchk_kopie
	lea	fchk_before,a0
	movea.l	MOVEP_ptr,a1
	bsr.b	fchk_kopie
	bsr.b	fchk_thalion
	movea.l	MOVEP_ptr,a0
	lea	fchk_ours,a1
	move.w	#FCHK_LONGS-1,d1
	moveq	#0,d0
fcb_vgl:
	cmpm.l	(a0)+,(a1)+
	beq.b	fcb_gleich
	addq.l	#1,d0
fcb_gleich:
	dbf	d1,fcb_vgl
	add.l	d0,fchk_longs
	rts

; fchk_thalion -- Thalion's texel loop as a subroutine: its end takes 60
; bytes of movem.l d0-a6 and returns, here behind our bsr.
fchk_thalion:
	movem.l	d0-d7/a0-a6,-(sp)
	movea.l	MPB_ptr,a3
	jmp	Floor_texels_thalion

; fchk_kopie -- the whole buffer from a0 to a1.  d0, a0, a1 change.
fchk_kopie:
	move.w	#FCHK_LONGS-1,d0
fck_l:	move.l	(a0)+,(a1)+
	dbf	d0,fck_l
	rts

; fchk_zufall -- d0.l = xorshift32, shifted right (arithmetic) by 0..15
; bits, so that small and large values both come.  d1 changes.
fchk_zufall:
	move.l	fchk_seed,d0
	move.l	d0,d1
	lsl.l	#8,d1
	lsl.l	#5,d1
	eor.l	d1,d0
	move.l	d0,d1
	swap	d1
	lsr.w	#1,d1
	and.l	#$7FFF,d1		; x >> 17
	eor.l	d1,d0
	move.l	d0,d1
	lsl.l	#5,d1
	eor.l	d1,d0
	move.l	d0,fchk_seed
	move.l	d0,d1
	rol.l	#4,d1
	and.w	#15,d1
	asr.l	d1,d0
	rts
	ENDC

	IFD	FLOORSKIPCHECK
; ***************************************************************************
; FLOORSKIPCHECK -- do the walls really cover every group skipped?  Each
; hidden group gets a poison longword (new each frame) and its address goes
; into a list; at Show_MOVEP_screen, after all of pass 2, a group still
; holding the poison was left open: the picture would be wrong there.
;   fsk_frames   frames counted
;   fsk_skipped  groups skipped, all frames
;   fsk_bad      of them not covered (must stay 0)
;   fsk_first    address of the first such group, fsk_first_frame its frame
;   fsk_lost     groups the full list could not take (must stay 0)
; And do the open groups behind a skip get the same texels?  Each surface
; with cover is drawn whole first, then with the skips; every longword of its
; lines but the poisoned ones must be the same:
;   fsk_surfaces surfaces drawn both ways
;   fsk_diff     differing longwords (must stay 0)
; ***************************************************************************
FSK_MAX	equ	FL_ROWS*FL_GROUPS

	SECTION	Fast_DATA,data
fsk_poison:	dc.l	$5A3C96E1
fsk_ptr:	dc.l	fsk_list

	SECTION	Fast_BSS,bss
	cnop	0,4
fsk_frames:	ds.l	1
fsk_skipped:	ds.l	1
fsk_bad:	ds.l	1
fsk_first:	ds.l	1
fsk_first_frame: ds.l	1
fsk_lost:	ds.l	1
fsk_surfaces:	ds.l	1
fsk_diff:	ds.l	1
fsk_whole:	ds.b	FL_ROWS*FL_ROW_BYTES
fsk_list:	ds.l	FSK_MAX
fsk_list_end:

	SECTION	Program,code

; fsk_slot -- from fdw_keys, in place of fdw_set: the surface (a1 slot, a2
; keys, d2 kmax, d3 key of its first line, d4 key step) whole, kept, then
; with the skips, and compared.  All registers change.
fsk_slot:
	movem.l	d2-d4/a1-a2,-(sp)
	move.w	#-32768,d2
	bsr	fdw_set			; whole
	movem.l	(sp),d2-d4/a1-a2
	bsr.s	fsk_lines		; a0 its lines in the buffer, d0 longs - 1
	lea	fsk_whole,a1
fss_keep:
	move.l	(a0)+,(a1)+
	dbf	d0,fss_keep
	movem.l	(sp)+,d2-d4/a1-a2
	move.l	a1,-(sp)
	bsr	fdw_set			; with the skips
	movea.l	(sp)+,a1
	bsr.s	fsk_lines
	lea	fsk_whole,a1
	move.l	fsk_poison,d1
	addq.l	#1,fsk_surfaces
fss_cmp:
	move.l	(a0)+,d2
	cmp.l	(a1)+,d2
	beq.s	fss_same
	cmp.l	d1,d2
	beq.s	fss_same		; hidden, poisoned
	addq.l	#1,fsk_diff
fss_same:
	dbf	d0,fss_cmp
	rts

; fsk_lines -- a0 = the first line of slot a1 in the buffer, d0 = its
; longwords - 1.  d1 changes.
fsk_lines:
	movea.l	MOVEP_ptr,a0
	move.w	FS_FIRST(a1),d1
	mulu.w	#FL_ROW_BYTES,d1
	adda.l	d1,a0
	move.w	FS_LAST(a1),d0
	sub.w	FS_FIRST(a1),d0
	addq.w	#1,d0
	mulu.w	#FL_ROW_BYTES/4,d0
	subq.w	#1,d0
	rts

; fsk_mark -- from fll_hidden: poison the group at a5.  All registers stay.
fsk_mark:
	move.l	a0,-(sp)
	movea.l	fsk_ptr,a0
	cmpa.l	#fsk_list_end,a0
	bhs.s	fsm_full
	move.l	a5,(a0)+
	move.l	a0,fsk_ptr
	move.l	fsk_poison,(a5)
	movea.l	(sp)+,a0
	rts
fsm_full:
	addq.l	#1,fsk_lost
	movea.l	(sp)+,a0
	rts

; fsk_count -- from Floor_flush: count, empty the list, new poison.  All
; registers stay.
fsk_count:
	movem.l	d0-d1/a0-a2,-(sp)
	addq.l	#1,fsk_frames
	lea	fsk_list,a0
	movea.l	fsk_ptr,a1
	move.l	fsk_poison,d1
fsc_next:
	cmpa.l	a1,a0
	bhs.s	fsc_done
	addq.l	#1,fsk_skipped
	movea.l	(a0)+,a2
	cmp.l	(a2),d1
	bne.s	fsc_next
	tst.l	fsk_bad
	bne.s	fsc_more
	move.l	a2,fsk_first
	move.l	fsk_frames,fsk_first_frame
fsc_more:
	addq.l	#1,fsk_bad
	bra.s	fsc_next
fsc_done:
	move.l	#fsk_list,fsk_ptr
	move.l	d1,d0			; xorshift32
	lsl.l	#8,d0
	lsl.l	#5,d0
	eor.l	d0,d1
	move.l	d1,d0
	swap	d0
	lsr.w	#1,d0
	and.l	#$7FFF,d0
	eor.l	d0,d1
	move.l	d1,d0
	lsl.l	#5,d0
	eor.l	d0,d1
	move.l	d1,fsk_poison
	movem.l	(sp)+,d0-d1/a0-a2
	rts
	ENDC
