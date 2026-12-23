; ***************************************************************************
; COMBAT_ST.S -- the ST's part of the combat zoom under Thalion's COMBAT/
; (ST's file since 2026-12-17; split off COMBAT_SUP.S, which includes it
; once, ST build only).  The contract, the shared code and the Falcon's and
; TT's paths stay in COMBAT_SUP.S; the labels here are called from there
; and jump back there.
;
;   zk_invalid, zk_rowkeys, zk_cap, zs_capture, ZKR_EDGE, zkr_st
;                         the shape cache's ST pieces (ZK_ON): St_cache_take's
;                         rooms, the rows' sets in the key, capturing the
;                         groups, the replay with longs (zkr_st, from
;                         zk_replay)
;   zst_punkt ...         the ST's point loop (zm_zeile), the way back
;                         COMBAT_ZOOM_OLD
;   zr_row ... Zoom_rows_*  each source row converted once to one byte a
;                         point, the run-time slots (not COMBAT_ZOOM_OLD);
;                         COMBAT_ZOOM_CHECK compares every row with zst_punkt
;
; **Mono (ZIEL_MONO, E48, docs/12a 10.6).**  The loops stay; where the
; colour ST takes a colour's register (ST_TAB) as four plane bits, the mono
; build takes the 2x2 pattern of that value (ST_MUSTER): plane 0 the top
; left point, 1 top right, 2 bottom left, 3 bottom right.  The mask stays
; Thalion's colour 0, so a colour with the black pattern is still opaque.
; A finished group goes through mono_zoom_group into layout M; the steps
; from group to group are SCREEN_GROUP (8 on the colour ST, as TROW).  The
; shape cache keeps the pattern planes and replays them the same way
; (zkr_mono, zkr_silh's mono form).
; ***************************************************************************


	; ---- ST: Farbnummer aus den fuenf Ebenen, ueber ST_TAB auf ein
	; Register, dessen vier Bits nach d3..d6; d7 die Maske ----
zst_punkt:
	move.w	(a3)+,d0
	bmi.b	zst_zeilenende
	move.w	(a3)+,d1
	lea	0(a0,d0.w),a2
	moveq	#0,d0
	btst	d1,(a2)
	beq.b	zst_p1
	addq.w	#1,d0
zst_p1:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zst_p2
	addq.w	#2,d0
zst_p2:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zst_p3
	addq.w	#4,d0
zst_p3:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zst_p4
	addq.w	#8,d0
zst_p4:	adda.w	a5,a2
	btst	d1,(a2)
	beq.b	zst_p5
	or.w	#16,d0
zst_p5:
	tst.w	d0
	beq.b	zst_weiter		; Farbe 0: durchsichtig
	or.w	d2,d7
	move.b	ST_TAB(a6,d0.w),d0
	IFD	ZIEL_MONO
	add.w	#ST_MUSTER,d0		; mono: the value's pattern as the planes
	move.b	0(a6,d0.w),d0
	ENDC
	lsr.b	#1,d0
	bcc.b	zst_e1
	or.w	d2,d3
zst_e1:	lsr.b	#1,d0
	bcc.b	zst_e2
	or.w	d2,d4
zst_e2:	lsr.b	#1,d0
	bcc.b	zst_e3
	or.w	d2,d5
zst_e3:	lsr.b	#1,d0
	bcc.b	zst_weiter
	or.w	d2,d6
zst_weiter:
	add.w	d2,d2			; eine Spalte nach links
	bcc.b	zst_punkt
	bsr	zst_schreiben
	moveq	#1,d2
	lea	-SCREEN_GROUP(a1),a1
	bra.b	zst_punkt
zst_zeilenende:
	bsr	zst_schreiben
	IFD	COMBAT_ZOOM_CHECK
	tst.b	zck_old
	beq.b	zst_ze_aus
	bsr	Zoom_check_compare
zst_ze_aus:
	ENDC
	bra	zm_naechste

; zst_schreiben -- ST: die Gruppe nach a1: wo die Maske d7 gesetzt ist, die
; Ebenen 0..3 aus d3..d6; sonst bleibt der Schirm.  Danach d3..d7 = 0.
; Nimmt d0/d1.
zst_schreiben:
	IFD	ZK_ON
	tst.b	zk_capturing
	beq.b	zsts_go
	move.w	d7,d0			; the mask: every point not transparent
	bsr	zk_cap
	bra.b	zsts_clear		; kept only, nothing to the screen
zsts_go:
	ENDC
	tst.w	d7
	beq.b	zsts_aus		; ganz durchsichtig
	IFD	ZIEL_MONO
	move.w	d7,d0
	bsr	mono_zoom_group
	bra.b	zsts_clear
	ENDC
	move.w	d7,d1
	not.w	d1			; d1 = was bleibt
	move.w	(a1),d0
	and.w	d1,d0
	or.w	d3,d0
	move.w	d0,(a1)
	move.w	2(a1),d0
	and.w	d1,d0
	or.w	d4,d0
	move.w	d0,2(a1)
	move.w	4(a1),d0
	and.w	d1,d0
	or.w	d5,d0
	move.w	d0,4(a1)
	move.w	6(a1),d0
	and.w	d1,d0
	or.w	d6,d0
	move.w	d0,6(a1)
zsts_clear:
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
zsts_aus:
	rts

	IFD	ZIEL_MONO
; mono_zoom_group -- one group of the combat zoom onto layout M.  IN: d3..d6
; the pattern planes (top left, top right, bottom left, bottom right; bit
; 15-i = point i), d0.w the mask (not 0), a1 the group's upper long.  Where
; the mask is set the points take the planes' pattern, elsewhere the screen
; stays; two plane bytes become a word of a mono row through mono_paar.
; Takes d0/d1; keeps all others.
mono_zoom_group:
	move.l	d2,-(sp)		; (no movem: the register check would read
	move.l	d3,-(sp)		; it as zst_punkt's save list)
	move.l	a0,-(sp)
	jsr	mono_maske		; d0.l: two bits a point
	lea	mono_paar,a0
	moveq	#0,d1
	move.w	d3,d1
	clr.b	d1
	move.w	d4,d2
	lsr.w	#8,d2
	or.w	d2,d1			; the left eight: top left<<8 + top right
	add.l	d1,d1
	move.w	0(a0,d1.l),d2
	swap	d2
	moveq	#0,d1
	move.b	d3,d1
	lsl.w	#8,d1
	move.b	d4,d1			; the right eight
	add.l	d1,d1
	move.w	0(a0,d1.l),d2		; d2: the upper row
	move.l	(a1),d1
	eor.l	d2,d1
	and.l	d0,d1
	eor.l	d1,(a1)
	moveq	#0,d1
	move.w	d5,d1
	clr.b	d1
	move.w	d6,d3
	lsr.w	#8,d3
	or.w	d3,d1			; bottom left<<8 + bottom right
	add.l	d1,d1
	move.w	0(a0,d1.l),d2
	swap	d2
	moveq	#0,d1
	move.b	d5,d1
	lsl.w	#8,d1
	move.b	d6,d1
	add.l	d1,d1
	move.w	0(a0,d1.l),d2		; d2: the lower row
	move.l	ST_HALB(a1),d1
	eor.l	d2,d1
	and.l	d0,d1
	eor.l	d1,ST_HALB(a1)
	move.l	(sp)+,a0
	move.l	(sp)+,d3
	move.l	(sp)+,d2
	rts
	ENDC

; ***************************************************************************
; ST: the zoom through converted source rows (Falcon Tempo, 2026-11-13, with
; the ST session's profile: zst_punkt 17-21 % of a combat frame on the STE).
;
; zst_punkt pays per target point five btst on the five source planes, the
; look-up in ST_TAB and four bit tests, about 200-300 cycles.  Here a source
; row is converted once into one word per point, its colour times 32 (eight
; points at a time: a table per plane gives per plane byte the eight points
; with the plane's weight, the five planes are added; a byte empty in all
; five planes, more than half of them in the imps' fight, only writes
; zeros: 2026-12-13, Hatari STE 769 -> 393 cycles a source byte).  That word is the offset of the colour's
; slot in zr_slots, 32 bytes of code written for the row's set (a6, ST_GEN)
; when it changes: the slot ORs the target bits d2 into the planes its ST
; register has (register 0: into the mask d7), and fetches and jumps to the
; next run itself.  A run is the target columns of one group that take the
; same source point (an enlarged shape has several, 2026-12-12): zr_cols
; holds per run its point's offset and its bits, and at each group's end an
; entry whose offset finds the row's ZR_FULL word, whose slot writes the
; group (zr_full).  Per run then: three words and a jump, the ORs, about
; 44 + 4 a plane cycles (T79's pieces through a table of longs: 66 + 4 a
; plane, a point).  The mask of a group is d7 or the four planes, formed
; when it is written (zr_write, which writes a group without transparent
; points without masking).  The slots are copied from the templates zr_t*,
; which are position independent; the slots of group end and row end jump
; absolute (vasm makes a plain jmp pc-relative, hence the .l).  The slots
; stay from call to call while the set, its ST_GEN and the silhouette's
; colour stay (zr_skey).  A Python
; model of the bits agreed with zst_punkt on 20000 random rows (2026-11-14).
;
; A target row that takes the same source row as the row before, with the
; same slots, repeats that row's groups (zr_grp, kept by zr_write before it
; writes) through zr_write instead of the point loop (zr_repeat,
; 2026-12-12: a quarter of the rows in the imps' fight).
;
; A converted row holds for the source row it came from, within one call
; only (Zoom_rows_prepare forgets it): Thalion's source data cannot change during
; a draw, between calls they can (finding 271).  An enlarged object takes
; each source row for several target rows and converts it once.  Where the
; converted points are more than four times the target columns (a strongly
; shrunk object), or wider than the buffer, the call keeps zst_punkt.
;
; The row cache (T118, ST's wish of 2026-11-13): the whole shape is converted
; once into ST's central cache (St_cache_take, ST_LIB.S), every row in full
; width, and found again in the next frames while the source is the same;
; zr_row then takes its row from there.  Where the cache refuses (too big,
; NO_BLOCKCACHE), the call converts row by row as above.  Until 2026-11-15
; this was the switch ZOOM_CACHE; since St_cache_take is on main, the only
; way.
;
; Switches: COMBAT_ZOOM_OLD builds without this (zst_punkt only).
; COMBAT_ZOOM_CHECK draws every row both ways and counts in zck_rows the
; rows compared, in zck_diff those that differ (read in the debugger); the
; screen keeps zst_punkt's result.
; ***************************************************************************
	IFND	COMBAT_ZOOM_OLD

ZR_MAXBYTES	= 41			; source bytes a row converts at most
ZR_SLOT		= 32			; bytes of code a colour's slot
ZR_END		= 32*ZR_SLOT		; the row end's slot, behind colour 31
ZR_FULL		= ZR_END+ZR_SLOT	; the group end's slot
ZR_GROUPS	= 320/16+2		; groups a row at most (zr_grp)

	SECTION	Fast_BSS,bss
zr_table:	ds.l	4*256*5		; per plane p a byte -> its 8 points, 32<<p where set
zr_buf:		ds.w	ZR_MAXBYTES*8+2	; colour*32 per point, ZR_END and ZR_FULL behind
zr_cols:	ds.w	2*(320+ZR_GROUPS+1) ; per run from the right: its offset in
					; the row and its bits; group ends, row end
zr_slots:	ds.b	ZR_FULL+ZR_SLOT	; code, Zoom_rows_slots: colour n at n*ZR_SLOT,
					; the row end at ZR_END, the group end at ZR_FULL
zr_grp:		ds.w	5*ZR_GROUPS	; the row's groups as zr_write got them: d3..d7
zr_grpend:	ds.l	1		; ... behind the last
zr_last:	ds.l	1		; ... their source row, -1: none
zr_skey:	ds.w	1		; the slots' silhouette: 0, or zm_farbe+1
zr_src:		ds.l	1		; source row in zr_buf, -1: none
zr_set:		ds.l	1		; set zr_slots was written for, -1: none
zr_gen:		ds.w	1		; and that set's ST_GEN
zr_first:	ds.w	1		; first source byte converted
zr_count:	ds.w	1		; source bytes converted per plane - 1
zr_stride:	ds.w	1		; bytes per source plane
zr_on:		ds.b	1		; <> 0: this call takes zr_row
zr_cached:	ds.b	1		; <> 0: the rows come from zr_res
	even
zr_res:		ds.l	1		; the cache's result: all rows of the shape
zr_rowbytes:	ds.w	1		; bytes a row there: the points, ZR_END, ZR_FULL
zr_ready:	ds.b	1		; <> 0: zr_table is built
	IFD	COMBAT_ZOOM_CHECK
	even
zck_before:	ds.b	SCRROW		; the screen row before the new path
zck_new:	ds.b	SCRROW		; and after it
zck_row:	ds.l	1		; that screen row
zck_rows:	ds.l	1		; rows compared
zck_diff:	ds.l	1		; rows that differ
zck_old:	ds.b	1		; <> 0: zst_punkt draws the row again
	ENDC
	even

	SECTION	Program,code

; zr_row -- one target row, instead of zst_punkt.  In: a0 source row,
; a1 = zm_ziel, d3..d7 = 0, a6 the row's set; a4 (zm_ytab) and
; a5 (bytes per plane) are zm_naechste's and come back unchanged.
; In the point loop: d0 offset in the row, d1 colour*32, d2 the run's
; target bits, d3..d6 the planes, d7 the mask of register-0 points, a1
; target group, a2 the converted row, a3 zr_cols, a4 zr_slots, a5 zr_grp.
zr_row:
	move.l	a4,-(sp)		; zm_naechste's (no movem: the register
	move.l	a5,-(sp)		; check reads this part as Thalion's entry)
	IFD	COMBAT_ZOOM_CHECK
	bsr	Zoom_check_save
	ENDC
	tst.b	zr_cached
	beq.b	zrr_own
	move.l	a0,d0			; the source row's number
	sub.l	zm_quelle,d0
	divu.w	zm_zeilenlaenge,d0
	mulu.w	zr_rowbytes,d0
	move.l	zr_res,a2
	adda.l	d0,a2			; its converted row
	bra.b	zrr_src_ok
zrr_own:
	lea	zr_buf,a2
	cmp.l	zr_src,a0
	beq.b	zrr_src_ok
	bsr	Zoom_rows_convert
zrr_src_ok:
	cmp.l	zr_set,a6
	bne.b	zrr_new_set
	move.w	ST_GEN(a6),d0
	cmp.w	zr_gen,d0
	beq.b	zrr_set_ok
zrr_new_set:
	bsr	Zoom_rows_slots		; (forgets zr_last)
zrr_set_ok:
	lea	zr_grp,a5
	cmpa.l	zr_last,a0
	beq.b	zr_repeat		; the row before's source row, the same slots
	move.l	a0,zr_last
	lea	zr_cols,a3
	lea	zr_slots,a4
zr_point:
	move.w	(a3)+,d0		; offset in the row
	move.w	(a3)+,d2		; the run's bits
	move.w	0(a2,d0.w),d1		; its colour*32; ZR_FULL, ZR_END
	jmp	0(a4,d1.w)		; its slot

zr_full:				; a group is complete
	bsr	zr_write
	lea	-SCREEN_GROUP(a1),a1
	bra.b	zr_point
zr_end:
	bsr	zr_write
	move.l	a5,zr_grpend
zr_out:
	move.l	(sp)+,a5
	move.l	(sp)+,a4
	IFD	COMBAT_ZOOM_CHECK
	bra	zck_old_run
	ENDC
	bra	zm_naechste

; zr_repeat -- the row's groups again from zr_grp, through zr_write as the
; point loop handed them over.  a5 = zr_grp.
zr_repeat:
	movem.w	(a5)+,d3-d7
	bsr.b	zrw_kept
	cmpa.l	zr_grpend,a5
	bcc.b	zr_out
	lea	-SCREEN_GROUP(a1),a1
	bra.b	zr_repeat

; zr_write -- the group d3..d6 to a1; its mask d7 or the planes.  A group
; without transparent points is written without masking.  Then d3..d7 = 0.
; The group is kept at a5 first (zr_grp, a5 steps).  Takes d0/d1.
zr_write:
	movem.w	d3-d7,(a5)
	lea	10(a5),a5
zrw_kept:
	IFD	ZK_ON
	tst.b	zk_capturing
	beq.b	zrw_go
	move.w	d7,d0			; the mask as below: d7 or the planes
	or.w	d3,d0
	or.w	d4,d0
	or.w	d5,d0
	or.w	d6,d0
	bsr	zk_cap
	bra.b	zrw_clear		; kept only, nothing to the screen
zrw_go:
	ENDC
	or.w	d3,d7
	or.w	d4,d7
	or.w	d5,d7
	or.w	d6,d7
	beq.b	zrw_out			; all transparent: d3..d6 are 0 too
	IFD	ZIEL_MONO
	move.w	d7,d0
	bsr	mono_zoom_group
	bra.b	zrw_clear
	ENDC
	cmp.w	#-1,d7
	beq.b	zrw_opaque
	move.w	d7,d1
	not.w	d1			; d1 = what stays
	move.w	(a1),d0
	and.w	d1,d0
	or.w	d3,d0
	move.w	d0,(a1)
	move.w	2(a1),d0
	and.w	d1,d0
	or.w	d4,d0
	move.w	d0,2(a1)
	move.w	4(a1),d0
	and.w	d1,d0
	or.w	d5,d0
	move.w	d0,4(a1)
	move.w	6(a1),d0
	and.w	d1,d0
	or.w	d6,d0
	move.w	d0,6(a1)
	bra.b	zrw_clear
zrw_opaque:
	move.w	d3,(a1)
	move.w	d4,2(a1)
	move.w	d5,4(a1)
	move.w	d6,6(a1)
zrw_clear:
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
zrw_out:
	rts

; The templates of the slots.  ZR_TMPL name,register: register -1 for
; colour 0 (transparent), else its four planes in bits 0..3; register 0 sets
; only the mask.  Each ends in an absolute jmp to zr_full; everything before
; it is position independent (checked in the disassembly).
ZR_TMPL	macro
zr_t\1:
	IFEQ	\2
	or.w	d2,d7
	ENDC
	IFGT	\2
	IFNE	(\2)&1
	or.w	d2,d3
	ENDC
	IFNE	(\2)&2
	or.w	d2,d4
	ENDC
	IFNE	(\2)&4
	or.w	d2,d5
	ENDC
	IFNE	(\2)&8
	or.w	d2,d6
	ENDC
	ENDC
	move.w	(a3)+,d0		; the next run, as zr_point
	move.w	(a3)+,d2
	move.w	0(a2,d0.w),d1
	jmp	0(a4,d1.w)
zr_te\1:
	IFGT	zr_te\1-zr_t\1-ZR_SLOT
	fail	"zr_t\1 longer than a slot"
	ENDC
	endm

	ZR_TMPL	c,-1
	ZR_TMPL	0,0
	ZR_TMPL	1,1
	ZR_TMPL	2,2
	ZR_TMPL	3,3
	ZR_TMPL	4,4
	ZR_TMPL	5,5
	ZR_TMPL	6,6
	ZR_TMPL	7,7
	ZR_TMPL	8,8
	ZR_TMPL	9,9
	ZR_TMPL	10,10
	ZR_TMPL	11,11
	ZR_TMPL	12,12
	ZR_TMPL	13,13
	ZR_TMPL	14,14
	ZR_TMPL	15,15
zr_tend:
	jmp	(zr_end).l		; the row end's slot
	ds.b	ZR_SLOT-6		; (to ZR_FULL)
	jmp	(zr_full).l		; the group end's slot
zr_tend_e:

zr_tmpls:				; per register: its template, its words - 1
ZR_TENTRY	macro
	dc.l	zr_t\1
	dc.w	(zr_te\1-zr_t\1)/2-1
	dc.w	0
	endm
	ZR_TENTRY	0
	ZR_TENTRY	1
	ZR_TENTRY	2
	ZR_TENTRY	3
	ZR_TENTRY	4
	ZR_TENTRY	5
	ZR_TENTRY	6
	ZR_TENTRY	7
	ZR_TENTRY	8
	ZR_TENTRY	9
	ZR_TENTRY	10
	ZR_TENTRY	11
	ZR_TENTRY	12
	ZR_TENTRY	13
	ZR_TENTRY	14
	ZR_TENTRY	15

	IFD	COMBAT_ZOOM_CHECK
; zck_old_run -- after zr_row: its row into zck_new, the row as before, and
; zst_punkt draws it again (zst_zeilenende compares).
zck_old_run:
	IFD	ZK_ON
	tst.b	zk_capturing
	bne	zm_naechste		; a whole shape kept: nothing drawn to compare
	ENDC
	move.l	zck_row,a2
	lea	zck_new,a3
	lea	zck_before,a1
	move.w	#SCRROW/4-1,d0
zcko_copy:
	move.l	(a2),(a3)+
	move.l	(a1)+,(a2)+
	dbf	d0,zcko_copy
	move.l	zm_ziel,a1
	move.w	zm_bit,d2
	lea	zm_spalten,a3
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
	st	zck_old
	tst.b	zm_silh
	bne	zs_punkt
	bra	zst_punkt

	ENDC

; Zoom_rows_prepare -- once per call, after the column table zm_spalten: decides
; zr_on, builds zr_cols and the source range.  a5 = bytes per source plane.
; Keeps all registers.
Zoom_rows_prepare:
	movem.l	d0-d7/a0-a3,-(sp)
	sf	zr_on
	sf	zr_cached
	tst.b	zr_ready
	bne.b	zrp_table_ok
	bsr	zr_build_table
zrp_table_ok:
	; the range of source points the columns take
	lea	zm_spalten,a0
	move.w	#$7FFF,d6		; lowest point
	moveq	#-1,d7			; highest point
zrp_range:
	move.w	(a0)+,d0
	bmi.b	zrp_range_end
	move.w	(a0)+,d1
	lsl.w	#3,d0
	addq.w	#7,d0
	sub.w	d1,d0			; point = byte*8 + 7 - bit
	cmp.w	d6,d0
	bge.b	zrp_r1
	move.w	d0,d6
zrp_r1:	cmp.w	d7,d0
	ble.b	zrp_range
	move.w	d0,d7
	bra.b	zrp_range
zrp_range_end:
	tst.w	d7
	bmi	zrp_out			; no column
	lsr.w	#3,d6			; first byte
	lsr.w	#3,d7
	sub.w	d6,d7			; bytes - 1
	cmp.w	#ZR_MAXBYTES-1,d7
	bhi	zrp_out			; wider than zr_buf
	move.w	d7,d0
	addq.w	#1,d0
	lsl.w	#3,d0			; points converted per row
	move.w	zm_breite,d1
	lsl.w	#2,d1
	cmp.w	d1,d0
	bhi	zrp_out			; strongly shrunk: zst_punkt is cheaper
	move.w	d6,zr_first
	move.w	d7,zr_count
	move.w	a5,zr_stride
	; the whole shape in full width into the cache (ST_LIB.S)
	move.l	zm_quelle,d0
	btst	#0,d0
	bne.b	zrp_own			; odd: the cache wants it even
	move.w	zm_qhoehe,d4
	beq.b	zrp_own
	move.w	d4,d0
	mulu.w	zm_zeilenlaenge,d0	; source bytes
	cmp.l	#$7FFE,d0
	bhi.b	zrp_own
	move.w	a5,d1
	lsl.w	#4,d1
	addq.w	#4,d1			; a row: a word a point, ZR_END, ZR_FULL
	move.w	d1,zr_rowbytes
	mulu.w	d4,d1			; result bytes
	cmp.l	#$7FFE,d1
	bhi.b	zrp_own
	clr.w	zr_first		; the converter takes the full width
	move.w	a5,d2
	subq.w	#1,d2
	move.w	d2,zr_count
	swap	d2
	move.w	d4,d2			; key: bytes a plane - 1, rows
	move.l	zm_quelle,a0
	move.w	#CC_TAG_ZOOM,d3
	lea	Zoom_rows_fill,a1
	jsr	St_cache_take
	tst.l	d0
	bne.b	zrp_refused
	move.l	a3,zr_res
	st	zr_cached
	moveq	#0,d6			; first point converted: 0
	move.w	a5,d7
	subq.w	#1,d7			; bytes a plane - 1
	bra.b	zrp_own
zrp_refused:				; not cached: the range as above
	move.w	d6,zr_first		; (d6/d7 untouched)
	move.w	d7,zr_count
zrp_own:
	; per run of target columns with one source point its offset in the
	; converted row and its bits; at each group's end ZR_FULL's offset
	lsl.w	#3,d6			; first point converted
	addq.w	#1,d7
	lsl.w	#4,d7			; behind the last point: ZR_END
	lea	zm_spalten,a0
	lea	zr_cols,a1
	move.w	zm_bit,d2		; the column's bit
	moveq	#0,d3			; the run's bits
	moveq	#-1,d4			; the run's offset, -1: none
zrp_cols:
	move.w	(a0)+,d0
	bmi.b	zrp_cols_end
	move.w	(a0)+,d1
	lsl.w	#3,d0
	addq.w	#7,d0
	sub.w	d1,d0
	sub.w	d6,d0
	add.w	d0,d0			; a word a point
	cmp.w	d4,d0
	beq.b	zrp_same
	tst.w	d3
	beq.b	zrp_start
	move.w	d4,(a1)+		; the run before
	move.w	d3,(a1)+
zrp_start:
	move.w	d0,d4
	moveq	#0,d3
zrp_same:
	or.w	d2,d3
	add.w	d2,d2			; one column to the left
	bcc.b	zrp_cols
	move.w	d4,(a1)+		; the group is complete: its last run
	move.w	d3,(a1)+
	moveq	#0,d3
	moveq	#-1,d4
	move.w	d7,d0
	addq.w	#2,d0
	move.w	d0,(a1)+		; ZR_FULL's offset
	move.w	d3,(a1)+
	moveq	#1,d2
	bra.b	zrp_cols
zrp_cols_end:
	tst.w	d3
	beq.b	zrp_ends
	move.w	d4,(a1)+
	move.w	d3,(a1)+
zrp_ends:
	move.w	d7,(a1)+		; ZR_END's offset
	clr.w	(a1)
	moveq	#-1,d0
	move.l	d0,zr_src
	move.l	d0,zr_last
	moveq	#0,d1			; the slots' silhouette
	tst.b	zm_silh
	beq.b	zrp_skey
	move.w	zm_farbe,d1
	addq.w	#1,d1
zrp_skey:
	cmp.w	zr_skey,d1
	beq.b	zrp_slots_ok
	move.w	d1,zr_skey
	move.l	d0,zr_set		; other slots
zrp_slots_ok:
	st	zr_on
zrp_out:
	movem.l	(sp)+,d0-d7/a0-a3
	rts

; zr_build_table -- once: for plane p (0..4) and byte b, at (p*256+b)*16,
; 8 words, the leftmost point first, 32<<p where its bit in b is set.
; Takes d0-d3/a0.
zr_build_table:
	lea	zr_table,a0
	moveq	#32,d3			; plane 0's weight
zrb_plane:
	moveq	#0,d0
zrb_byte:
	moveq	#7,d1
zrb_bit:
	moveq	#0,d2
	btst	d1,d0
	beq.b	zrb_clear
	move.w	d3,d2
zrb_clear:
	move.w	d2,(a0)+
	dbf	d1,zrb_bit
	addq.w	#1,d0
	cmp.w	#256,d0
	bne.b	zrb_byte
	add.w	d3,d3
	cmp.w	#32<<5,d3
	bne.b	zrb_plane
	st	zr_ready
	rts

; Zoom_rows_slots -- zr_slots for the set a6: colour 0 transparent, colour n
; the template of register ST_TAB[n], the row end at ZR_END.  The silhouette:
; every colour 1..31 the register of zm_farbe (0 stays 0), as zs_schreiben
; draws it.  Keeps all registers.
Zoom_rows_slots:
	move.l	a6,zr_set
	move.w	ST_GEN(a6),zr_gen
	move.l	#-1,zr_last		; zr_grp was written with other slots
	movem.l	d0-d3/a0-a3,-(sp)
	lea	zr_slots,a2
	lea	zr_tc(pc),a0
	moveq	#(zr_tec-zr_tc)/2-1,d1
	bsr.b	zrs_copy
	lea	zr_tmpls(pc),a3
	moveq	#-1,d3			; d3 < 0: each colour its own register
	tst.b	zm_silh
	beq.b	zrs_own
	moveq	#0,d3			; the silhouette's one register
	move.w	zm_farbe,d0
	beq.b	zrs_own			; 0 stays 0
	moveq	#15,d3
	and.b	ST_TAB(a6,d0.w),d3
	IFD	ZIEL_MONO
	add.w	#ST_MUSTER,d3		; mono: the value's pattern
	move.b	0(a6,d3.w),d3
	ENDC
zrs_own:
	moveq	#1,d2
zrs_colour:
	move.w	d3,d0
	bpl.b	zrs_reg
	moveq	#15,d0
	and.b	ST_TAB(a6,d2.w),d0	; the four planes, as zst_punkt takes them
	IFD	ZIEL_MONO
	add.w	#ST_MUSTER,d0		; mono: the value's pattern
	move.b	0(a6,d0.w),d0
	ENDC
zrs_reg:
	lsl.w	#3,d0
	move.l	0(a3,d0.w),a0
	move.w	4(a3,d0.w),d1
	bsr.b	zrs_copy
	addq.w	#1,d2
	cmp.w	#32,d2
	bne.b	zrs_colour
	lea	zr_tend(pc),a0		; a2 is at ZR_END now, ZR_FULL behind
	moveq	#(zr_tend_e-zr_tend)/2-1,d1
	bsr.b	zrs_copy
	movem.l	(sp)+,d0-d3/a0-a3
	rts

; zrs_copy -- the template a0, d1+1 words, into the slot a2; a2 to the
; next slot.  Takes d1/a0/a1.
zrs_copy:
	move.l	a2,a1
zrsc_word:
	move.w	(a0)+,(a1)+
	dbf	d1,zrsc_word
	lea	ZR_SLOT(a2),a2
	rts

; Zoom_rows_convert -- the source row a0 into zr_buf, from source byte zr_first
; on, zr_count+1 bytes per plane; ZR_END and ZR_FULL behind.  Keeps all
; registers.
Zoom_rows_convert:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,zr_src
	lea	zr_buf,a1
	bsr	zr_convert
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; zr_convert -- the source row a0 into a1 (as above).  Takes d0-d3/d7,
; a0-a6; keeps d4-d6.
zr_convert:
ZR_PLANE	macro			; plane \2 from \1: add its points
	move.w	#\2<<8,d0
	move.b	(\1)+,d0
	lsl.w	#4,d0
	add.l	0(a6,d0.w),d1
	add.l	4(a6,d0.w),d2
	add.l	8(a6,d0.w),d3
	add.l	12(a6,d0.w),d4
	endm
	move.l	d4,-(sp)
	adda.w	zr_first,a0
	move.w	zr_stride,d7
	lea	0(a0,d7.w),a2
	lea	0(a2,d7.w),a3
	lea	0(a3,d7.w),a4
	lea	0(a4,d7.w),a5
	lea	zr_table,a6
	move.w	zr_count,d7
zrv_byte:
	move.b	(a5),d0			; empty in all five planes?
	or.b	(a4),d0
	or.b	(a3),d0
	or.b	(a2),d0
	or.b	(a0),d0
	beq.b	zrv_empty
	move.w	#4<<8,d0		; plane 4
	move.b	(a5)+,d0
	lsl.w	#4,d0
	movem.l	0(a6,d0.w),d1-d4
	ZR_PLANE	a4,3
	ZR_PLANE	a3,2
	ZR_PLANE	a2,1
	ZR_PLANE	a0,0
	movem.l	d1-d4,(a1)
	lea	16(a1),a1
	dbf	d7,zrv_byte
	bra.b	zrv_end
zrv_empty:				; eight points of colour 0
	addq.w	#1,a5
	addq.w	#1,a4
	addq.w	#1,a3
	addq.w	#1,a2
	addq.w	#1,a0
	moveq	#0,d0
	move.l	d0,(a1)+
	move.l	d0,(a1)+
	move.l	d0,(a1)+
	move.l	d0,(a1)+
	dbf	d7,zrv_byte
zrv_end:
	move.w	#ZR_END,(a1)+
	move.w	#ZR_FULL,(a1)
	move.l	(sp)+,d4
	rts

; Zoom_rows_fill -- St_cache_take's converter: all zm_qhoehe rows of the
; shape at zm_quelle into a3, zr_rowbytes a row, in the range zr_first,
; zr_count (Zoom_rows_prepare sets the full width).  Keeps all registers.
Zoom_rows_fill:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	zm_quelle,d5
	move.l	a3,d4
	move.w	zm_qhoehe,d6
	subq.w	#1,d6
zrf_row:
	move.l	d5,a0
	move.l	d4,a1
	bsr	zr_convert
	moveq	#0,d0
	move.w	zm_zeilenlaenge,d0
	add.l	d0,d5
	move.w	zr_rowbytes,d0
	add.l	d0,d4
	dbf	d6,zrf_row
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; The shape cache's ST pieces sit behind Zoom_rows_fill (all registers
; saved), where register_pruefen.py takes them as before the split.
	IFD	ZK_ON
; zk_invalid -- St_cache_take's converter: a room not yet filled.
zk_invalid:
	clr.w	(a3)
	rts

; zk_rowkeys -- the memo and each row's set with its ST_GEN into zk_buf.
; st_zs_ver is read before the sets: a change while they are taken makes
; the memo old, never wrong.  Takes d0/d3/a0/a2.
zk_rowkeys:
	lea	zk_buf+2,a2
	move.l	st_zs_ver,(a2)+
	move.w	zk_y,(a2)+
	lea	ZK_HEAD(a2),a2
	move.w	zk_y,d0
	move.w	zk_rows,d3
	subq.w	#1,d3
zkt_set:
	jsr	St_zeilensatz_schnell
	move.l	a0,(a2)+
	move.w	ST_GEN(a0),(a2)+
	addq.w	#1,d0
	dbf	d3,zkt_set
	rts

; zk_cap -- keep one group: d0 its mask, d3..d6 its planes.  All registers
; stay but the flags.
zk_cap:
	move.l	a0,-(sp)
	move.l	zk_capp,a0
	cmpa.l	zk_capend,a0
	bcc.b	zkc_over
	move.w	d0,(a0)+
	move.w	d3,(a0)+
	move.w	d4,(a0)+
	move.w	d5,(a0)+
	move.w	d6,(a0)+
	move.l	a0,zk_capp
	move.l	(sp)+,a0
	rts
zkc_over:				; more groups than reckoned: never stored
	move.l	zk_capend,a0
	addq.l	#2,a0
	move.l	a0,zk_capp
	move.l	(sp)+,a0
	rts

; zs_capture -- zs_schreiben while capturing: the group of the mask d3 in
; the colour zm_sfarbe kept, nothing on the screen.  Then d3 = 0.  Takes
; d0-d2.
zs_capture:
	movem.l	d4-d6,-(sp)
	move.w	d3,d0			; the mask
	move.w	zm_sfarbe,d1
	IFD	ZIEL_MONO
	add.w	#ST_MUSTER,d1		; mono: the value's pattern (a6 the row's set)
	move.b	0(a6,d1.w),d1
	ENDC
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	lsr.w	#1,d1
	bcc.b	zsc_1
	move.w	d0,d3
zsc_1:	lsr.w	#1,d1
	bcc.b	zsc_2
	move.w	d0,d4
zsc_2:	lsr.w	#1,d1
	bcc.b	zsc_3
	move.w	d0,d5
zsc_3:	lsr.w	#1,d1
	bcc.b	zsc_4
	move.w	d0,d6
zsc_4:	bsr	zk_cap
	movem.l	(sp)+,d4-d6
	moveq	#0,d3
	rts


; ZKR_EDGE edge,suffix -- zk_replay's edge group on the ST: mask AND edge,
; planes AND edge, with longs; a3 to the group on the left, a4 to the next.
; Takes d0/d1/d4.
ZKR_EDGE	macro
	move.w	(a4)+,d0
	and.w	\1,d0
	beq.b	zke_empty\2
	move.w	d0,d1
	swap	d1
	move.w	d0,d1
	not.l	d1			; what stays
	move.l	(a4)+,d0
	and.l	\1,d0
	move.l	(a3),d4
	and.l	d1,d4
	or.l	d0,d4
	move.l	d4,(a3)+
	move.l	(a4)+,d0
	and.l	\1,d0
	move.l	(a3),d4
	and.l	d1,d4
	or.l	d0,d4
	move.l	d4,(a3)
	lea	-TROW-4(a3),a3
	bra.b	zke_done\2
zke_empty\2:
	addq.l	#2*PLANES,a4
	lea	-TROW(a3),a3
zke_done\2:
	endm

zkr_st:				; from zk_replay (COMBAT_SUP.S)
	IFD	ZIEL_MONO
	bra	zkr_mono
	ENDC
; ST (2026-12-12, ST's wish of the same day: the replay is most of a spell
; frame's zoom): the right edge group, the groups between, the left edge
; group, two planes at a time with longs.  Between the edges the edge mask
; is $FFFF, so a group writes its planes unmasked where its mask is $FFFF,
; nothing where it is 0, else (screen AND NOT mask) OR planes; an edge group
; takes mask AND edge and planes AND edge.  The same result as one loop
; over all groups with the edge in each.  d2/d3 become edge longs (the
; edge in both words); a single group takes both edges in d3.
	move.w	d3,d0
	swap	d3
	move.w	d0,d3			; d3: the right edge, both words
	move.w	d2,d0
	swap	d2
	move.w	d0,d2			; d2: the left edge, both words
	move.w	a5,d5
	bne.b	zkr_row
	and.l	d2,d3			; one group: both edges
zkr_row:
	move.l	a1,a3
	move.l	a2,a4
	ZKR_EDGE	d3,r
	move.w	a5,d5
	beq.b	zkr_next		; one group
	subq.w	#2,d5
	bmi.b	zkr_left		; no group between the edges
	moveq	#-1,d4
zkr_mid:
	move.w	(a4)+,d0		; the mask
	beq.b	zkr_empty
	cmp.w	d4,d0
	beq.b	zkr_opaque
	move.w	d0,d1
	swap	d1
	move.w	d0,d1
	not.l	d1			; d1 = what stays, both words
	move.l	(a3),d0
	and.l	d1,d0
	or.l	(a4)+,d0
	move.l	d0,(a3)+
	move.l	(a3),d0
	and.l	d1,d0
	or.l	(a4)+,d0
	move.l	d0,(a3)
	lea	-TROW-4(a3),a3
	dbf	d5,zkr_mid
	bra.b	zkr_left
zkr_opaque:
	move.l	(a4)+,(a3)+
	move.l	(a4)+,(a3)
	lea	-TROW-4(a3),a3
	dbf	d5,zkr_mid
	bra.b	zkr_left
zkr_empty:
	addq.l	#2*PLANES,a4
	lea	-TROW(a3),a3
	dbf	d5,zkr_mid
zkr_left:
	ZKR_EDGE	d2,l
zkr_next:
	lea	SCRROW(a1),a1
	adda.w	d7,a2
	dbf	d6,zkr_row
	rts

; zkr_silh -- zk_replay's rows for the silhouette: per row the register of
; zm_farbe in the row's set (as zm_zeile takes it for zs_schreiben), as four
; plane words in zk_pl ($FFFF where the register has the plane); per group
; only the mask: each plane (screen AND NOT mask) OR (mask AND its word),
; two planes at a time with longs.  Registers as zkr_row (d2, d3 words);
; d7 is free here (the row's bytes in zk_rstride), a0 the row's set, a6
; zk_pl.
zkr_silh:
	IFD	ZIEL_MONO
	bra	zkr_mono_silh
	ENDC
	move.w	zm_y,zk_rowno
	move.w	d7,zk_rstride
zks_row:
	move.w	zk_rowno,d0
	addq.w	#1,zk_rowno
	jsr	St_zeilensatz_schnell	; a0 = the row's set
	moveq	#0,d1			; 0 stays 0
	move.w	zm_farbe,d0
	beq.b	zks_reg
	move.b	ST_TAB(a0,d0.w),d1
zks_reg:
	lea	zk_pl,a6
	moveq	#PLANES-1,d0
zks_pl:	lsr.b	#1,d1
	scs	d7
	ext.w	d7
	move.w	d7,(a6)+
	dbf	d0,zks_pl
	lea	zk_pl,a6
	move.l	a1,a3
	move.l	a2,a4
	move.w	a5,d5
	move.w	d3,d4			; the right edge
zks_group:
	tst.w	d5
	bne.b	zks_mask
	and.w	d2,d4			; the left edge
zks_mask:
	move.w	(a4),d0
	lea	2+2*PLANES(a4),a4
	and.w	d4,d0
	beq.b	zks_empty
	move.w	d0,d7
	swap	d7
	move.w	d0,d7			; d7 = the mask, both words
	move.l	d7,d1
	not.l	d1			; d1 = what stays
	move.l	(a3),d0
	and.l	d1,d0
	and.l	(a6),d7
	or.l	d7,d0
	move.l	d0,(a3)+
	move.l	d1,d7
	not.l	d7
	move.l	(a3),d0
	and.l	d1,d0
	and.l	4(a6),d7
	or.l	d7,d0
	move.l	d0,(a3)
	lea	-TROW-4(a3),a3
	moveq	#-1,d4
	dbf	d5,zks_group
	bra.b	zks_rowend
zks_empty:
	lea	-TROW(a3),a3
	moveq	#-1,d4
	dbf	d5,zks_group
zks_rowend:
	lea	SCRROW(a1),a1
	adda.w	zk_rstride,a2
	dbf	d6,zks_row
	rts
	IFNE	PLANES-4
	fail	"zkr_silh writes four planes"
	ENDC

	IFD	ZIEL_MONO
; zkr_mono -- zk_replay's rows on the SM124: per group mask AND edge, then
; mono_zoom_group with the kept pattern planes (the planes need no edge:
; only the mask's points are written).  Registers as zkr_row; d6, d7, d2
; and d3 go to zkm_rows, zk_rstride, zkm_le and zkm_re, a0 is the screen
; row, a3 the edge of the group, d7 the groups left.
zkr_mono:
	bsr	zkm_addr
	move.w	d7,zk_rstride
	move.w	d2,zkm_le
	move.w	d3,zkm_re
	move.w	d6,zkm_rows
	move.l	a1,a0
zkm_row:
	move.l	a0,a1
	move.l	a2,a4
	move.w	a5,d7
	move.w	zkm_re,a3		; the right edge
zkm_group:
	tst.w	d7
	bne.b	zkm_mask
	move.w	a3,d0
	and.w	zkm_le,d0		; the left edge
	move.w	d0,a3
zkm_mask:
	move.w	(a4)+,d0
	move.w	a3,d1
	and.w	d1,d0
	beq.b	zkm_empty
	movem.w	(a4)+,d3-d6
	bsr	mono_zoom_group
	bra.b	zkm_next
zkm_empty:
	addq.l	#2*PLANES,a4
zkm_next:
	lea	-SCREEN_GROUP(a1),a1
	move.w	#-1,a3
	dbf	d7,zkm_group
	lea	SCRROW(a0),a0
	adda.w	zk_rstride,a2
	subq.w	#1,zkm_rows
	bpl.b	zkm_row
	rts

; zkr_mono_silh -- zkr_silh on the SM124: per row the pattern of zm_farbe's
; value in the row's set as the fill of both mono rows (Mono_fuellung),
; per group only the mask.  a3 the group, d6 the edge, d7 the groups left.
zkr_mono_silh:
	bsr	zkm_addr
	move.w	zm_y,zk_rowno
	move.w	d7,zk_rstride
	move.w	d2,zkm_le
	move.w	d3,zkm_re
	move.w	d6,zkm_rows
zkms_row:
	move.w	zk_rowno,d0
	addq.w	#1,zk_rowno
	jsr	St_zeilensatz_schnell	; a0 = the row's set
	moveq	#0,d1			; 0 stays 0
	move.w	zm_farbe,d0
	beq.b	zkms_reg
	move.b	ST_TAB(a0,d0.w),d1
zkms_reg:
	add.w	#ST_MUSTER,d1
	move.b	0(a0,d1.w),d1		; the value's pattern
	and.w	#15,d1
	jsr	Mono_fuellung		; d4, d5: the upper and the lower row's fill
	move.l	a1,a3
	move.l	a2,a4
	move.w	a5,d7
	move.w	zkm_re,d6		; the right edge
zkms_group:
	tst.w	d7
	bne.b	zkms_mask
	and.w	zkm_le,d6		; the left edge
zkms_mask:
	move.w	(a4),d0
	lea	ZK_GROUP(a4),a4
	and.w	d6,d0
	beq.b	zkms_empty
	jsr	mono_maske		; d0.l: two bits a point
	move.l	(a3),d1
	eor.l	d4,d1
	and.l	d0,d1
	eor.l	d1,(a3)
	move.l	ST_HALB(a3),d1
	eor.l	d5,d1
	and.l	d0,d1
	eor.l	d1,ST_HALB(a3)
zkms_empty:
	lea	-SCREEN_GROUP(a3),a3
	moveq	#-1,d6
	dbf	d7,zkms_group
	lea	SCRROW(a1),a1
	adda.w	zk_rstride,a2
	subq.w	#1,zkm_rows
	bpl.b	zkms_row
	rts

; zkm_addr -- a1 anew: the screen row zm_y, its group d4 (zk_replay's right
; group) in layout M.  Interim: zk_replay (COMBAT_SUP.S) counts that group
; with TROW (8 bytes); once it counts SCREEN_GROUP (wish to Falcon Tempo,
; docs/05c), this goes.  Takes d0.
zkm_addr:
	move.l	Work_screen,a1
	move.w	zm_y,d0
	mulu.w	#SCRROW,d0
	adda.l	d0,a1
	move.w	d4,d0
	mulu.w	#SCREEN_GROUP,d0
	adda.w	d0,a1
	rts

	SECTION	Fast_BSS,bss
zkm_le:		ds.w	1		; zkr_mono: the left edge
zkm_re:		ds.w	1		; ... the right edge
zkm_rows:	ds.w	1		; ... rows left - 1
	SECTION	Program,code
	ENDC	; ZIEL_MONO
	ENDC	; ZK_ON

	IFD	COMBAT_ZOOM_CHECK
; Zoom_check_save -- the screen row of this target row into zck_before.  Keeps all.
Zoom_check_save:
	movem.l	d0/a0-a1,-(sp)
	move.l	Work_screen,a0
	move.w	zm_zeilennr,d0
	mulu.w	#SCRROW,d0
	add.l	d0,a0
	move.l	a0,zck_row
	lea	zck_before,a1
	move.w	#SCRROW/4-1,d0
zcks_copy:
	move.l	(a0)+,(a1)+
	dbf	d0,zcks_copy
	movem.l	(sp)+,d0/a0-a1
	rts

; Zoom_check_compare -- zst_punkt's row against zck_new.  Keeps all registers.
Zoom_check_compare:
	movem.l	d0/a2-a3,-(sp)
	sf	zck_old
	addq.l	#1,zck_rows
	move.l	zck_row,a2
	lea	zck_new,a3
	move.w	#SCRROW/4-1,d0
zckc_loop:
	cmpm.l	(a2)+,(a3)+
	dbne	d0,zckc_loop
	beq.b	zckc_same
	addq.l	#1,zck_diff
zckc_same:
	movem.l	(sp)+,d0/a2-a3
	rts
	ENDC

	ENDC	; COMBAT_ZOOM_OLD
