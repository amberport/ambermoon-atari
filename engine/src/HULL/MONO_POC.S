; HULL/MONO_POC.S -- MONO_POC: the ST build on a monochrome monitor (SM124)
;
; A diagnostic build only (VASM_EXTRA="-DMONO_POC=1" sh tools/build_st.sh,
; delivered as MONOPOC.TOS), not in a round and not in a release: a first
; look at the idea of docs/12a, way A (user, 2026-12-17: "los mit Mono").
; Included at the end of ST_LIB.S behind IFD MONO_POC, so no file of
; main's changes; the places in ST.S, ST_LIB.S and MUSIK_YM.S that call it
; stand behind the same switch.  Without a monochrome monitor (Getrez is not 2) the build
; runs as the colour ST.
;
; **The drawing stays as it is.**  The library draws into its two ST-low
; screens (320x200, four planes, register numbers per point).  The monitor
; shows a picture of its own in ST high (640x400, one plane): each game
; point becomes 2x2 mono points, its register's four bits are the pattern,
;   plane 0 top left, plane 1 top right, plane 2 bottom left, plane 3
;   bottom right.
; So the conversion is the same for every palette and line: a fixed
; shuffle.  Mono_order (the set builders call it, ST_SETS.S) gives each
; colour a register by its own brightness on five levels: black, one point
; of four, two, three, white; on the middle level the hue picks the texture
; (grey: chequer, red to yellow: rows, green to blue: columns).  Several
; colours may share a register: dark ones go to register 0 with colour 0,
; so black is black and the picture no longer greys over (user,
; 2026-12-17: "wie ein grauer schleier über allem").  Each colour by its
; own value, not by the mean of the ST's register, since 2026-12-17: the
; UI in 3D was darker than in 2D.
;
; **What changes with it** (docs/12a, way A): the colour registers do
; nothing in ST high, bit 0 of register 0 inverts the picture.  So no
; palette writes and no Timer B (St_raster_vbl); fades, day and night, the
; 3D light level, the sky steps and Drugged_FX show nothing.
;
; **When the picture follows** (a 16-point group is converted only when it
; differs from the copy it was last converted from; two pictures, each
; with its copy, a record of picture and copy, mono_rec_a/b):
;   * at every swap the whole new front into the picture not shown, which
;     is shown from the next VBL on (Mono_swap, from Swap_check), so the
;     new frame is not seen building up;
;   * in every VBL, after the library's work (Mono_vbl, from ym_vbl, the
;     last step of Bibliothek_vbl): the bands around the mouse pointer,
;     this VBL's and the last one's, and a rolling stripe of MONO_ROLL
;     lines, for what is drawn into the shown screen without a swap; all
;     into the shown picture.  While Mono_swap converts, the stripe waits
;     (it would carry the new front into the old picture line by line).
;
; **The video base.**  The library writes Schirm_vorn into the video base
; in every VBL (Basis_setzen, LIBRARY.S) and at the swap (Base_on_swap); the
; hook for another picture (SHOWN_BASE, vorspann.i) is main's.  So:
;   * Mono_vbl writes the picture's base right after Basis_setzen, in the
;     same VBL; the shifter reloads it at the next frame's start.
;   * The picture's high byte differs from the screens' (Mono_open), so
;     Base_on_swap always asks BASE_WRITE_OK, and St_base_write_ok says
;     "not now" in mono.
;   * Swap_check, which looks for the counter inside the new screen, does
;     the conversion instead.
; A real mono version would take main's hooks (SHOWN_BASE, SHOW_NEW_FRONT,
; SHOWN_SPOT, MACHINE_VBL) as the TT does; docs/12a.
;
; **Memory**: the shuffle table 128 KB, the two pictures with their border
; lines and room to keep their high byte apart about 135 KB, the two copies
; 64000 bytes, all in the program's BSS (ST-RAM on an ST).
; ***************************************************************************

MONO_ROW	= 80			; bytes a mono row (640 points)
MONO_PIC	= (2*SCRH+4*SCHIRM_RAND)*MONO_ROW	; picture with the shake's border
MONO_ROOM	= 2*MONO_PIC+65536+256	; room to place both (Mono_open)
MONO_ROLL	= 4			; game lines of the rolling stripe a VBL
MONO_BAND	= 16			; the pointer band: Mouse_X/Y -16 .. +16
MONO_COLOUR0	= $0000			; register 0: bit 0 clear, 0 points black
MONO_GROUPS	= SCRW/16		; 16-point groups a line
	IFNE	(MONO_PIC|(2*SCHIRM_RAND*MONO_ROW))&255
	FAIL	"the plain ST's video base needs the pictures on 256-byte steps"
	ENDC
; Mono_order: the levels by brightness 3R+6G+B (0..150) of a register's
; mean colour, below each bound; and the hue's spread for a texture.
MONO_BLACK	= 30			; black ($333 is 30, $222 is 20)
MONO_ONE	= 60			; one point of four
MONO_TWO	= 90			; two
MONO_THREE	= 115			; three; from here white
MONO_HUE	= 6			; max-min of R, G, B: a hue, not grey

; ***************************************************************************
; Mono_open -- from Open_screen (ST.S) on a monochrome monitor, instead of
; Setscreen to ST low.  Schirm_vorn is set.  Builds the table, places the
; two pictures, shows the first, register 0 for black points.  Supervisor.
; Keeps all registers.
; ***************************************************************************
Mono_open:
	movem.l	d0-d3/a0-a2,-(sp)
	bsr	mono_table_build
	; ---- the pictures: 256-byte steps (the plain ST's video base), no
	; byte of them in the 64 KB page of the screens (Base_on_swap) ----
	move.l	Schirm_vorn,d3
	swap	d3
	and.w	#$FF,d3			; the screens' high byte
	move.l	#mono_room+255,d0
	and.l	#$FFFFFF00,d0
	bsr	mono_place_ok
	bcc.b	mop_da
	moveq	#0,d0			; just behind the screens' page
	move.w	d3,d0
	addq.w	#1,d0
	swap	d0
	bsr	mono_place_ok
	bcc.b	mop_da
	moveq	#0,d0			; just before it
	move.w	d3,d0
	swap	d0
	sub.l	#2*MONO_PIC,d0
	and.l	#$FFFFFF00,d0
	bsr	mono_place_ok
	bcc.b	mop_da
	move.l	#mono_room+255,d0	; (cannot happen: the room is 64 KB more)
	and.l	#$FFFFFF00,d0
mop_da:
	add.l	#SCHIRM_RAND*2*MONO_ROW,d0
	lea	mono_rec_a,a0		; line 0 of the game, and the copy
	move.l	d0,(a0)
	move.l	#mono_shadow,4(a0)
	move.l	a0,mono_shown
	lea	mono_rec_b,a0
	add.l	#MONO_PIC,d0
	move.l	d0,(a0)
	move.l	#mono_shadow_b,4(a0)
	sub.l	#MONO_PIC,d0
	; ---- show the first: ST high stays, the base as TOS's VBL writes it ----
	move.w	#-1,-(sp)		; resolution stays (ST high)
	move.l	d0,-(sp)		; physical: the picture
	move.l	#-1,-(sp)		; logical: TOS's
	move.w	#Setscreen,-(sp)
	Xbios
	lea	12(sp),sp
	move.w	#Vsync,-(sp)
	Xbios
	addq.l	#2,sp
	clr.l	screenpt.w
	move.w	#MONO_COLOUR0,ST_PALETTE.w
	clr.w	mono_band_lines		; no band from the VBL before
	clr.w	mono_roll
	sf	mono_busy
	st	Mono_on
	movem.l	(sp)+,d0-d3/a0-a2
	rts

; mono_place_ok -- may the two pictures start at d0?  IN: d3.w = the
; screens' high byte.  OUT: C clear: inside mono_room and its pages apart
; from d3.  Changes d1/d2.
mono_place_ok:
	cmp.l	#mono_room,d0
	bcs.b	mpo_no
	move.l	d0,d1
	add.l	#2*MONO_PIC,d1
	cmp.l	#mono_room+MONO_ROOM,d1
	bhi.b	mpo_no
	subq.l	#1,d1
	swap	d1
	and.w	#$FF,d1			; the last byte's page
	move.l	d0,d2
	swap	d2
	and.w	#$FF,d2			; the first byte's page
	cmp.w	d2,d3
	bcs.b	mpo_yes			; the screens' page before
	cmp.w	d1,d3
	bhi.b	mpo_yes			; behind
mpo_no:	ori.b	#1,ccr
	rts
mpo_yes:
	andi.b	#$FE,ccr
	rts

; mono_table_build -- mono_table: for the two bytes (a, b) of two planes,
; read with movep.w as a*256+b, the 16 mono points of their 8 game points
; side by side: bit k of a to bit 2k+1 (left), bit k of b to bit 2k.
; About 2 M cycles once.  Changes d0-d3/a0-a2.
mono_table_build:
	lea	mono_spread,a0		; byte -> its bits on the even places
	moveq	#0,d0
mtb_b:	moveq	#0,d1
	moveq	#7,d2
mtb_bit:
	lsl.w	#2,d1
	btst	d2,d0
	beq.b	mtb_0
	addq.w	#1,d1
mtb_0:	dbf	d2,mtb_bit
	move.w	d1,(a0)+
	addq.w	#1,d0
	cmp.w	#256,d0
	bcs.b	mtb_b
	lea	mono_table,a1
	lea	mono_spread,a2		; a: the left point
	move.w	#256-1,d0
mtb_a:	move.w	(a2)+,d1
	add.w	d1,d1
	lea	mono_spread,a0		; b: the right point
	move.w	#256-1,d2
mtb_c:	move.w	(a0)+,d3
	or.w	d1,d3
	move.w	d3,(a1)+
	dbf	d2,mtb_c
	dbf	d0,mtb_a
	rts

; ***************************************************************************
; Mono_vbl -- from ym_vbl (MUSIK_YM.S), the last step of Bibliothek_vbl,
; in every VBL.  Writes the picture's base after Basis_setzen wrote
; Schirm_vorn's, then follows the pointer and the rolling stripe in the
; shown picture.  Keeps all registers.
; ***************************************************************************
Mono_vbl:
	tst.b	Mono_on
	beq	mv_x
	movem.l	d0-d7/a0-a4,-(sp)
	move.l	mono_shown,a4		; read once: Mono_swap may change it
	bsr	mono_base_write
	; ---- the pointer: the band of the VBL before (the old spot) ----
	move.w	mono_band_lines,d1
	beq.b	mv_neu
	subq.w	#1,d1
	move.w	mono_band_y,d0
	move.w	mono_band_g,d2
	move.w	mono_band_groups,d3
	subq.w	#1,d3
	bsr	Mono_area
mv_neu:	; ---- and this VBL's (Zeiger_vbl drew it just before) ----
	move.w	Mouse_Y,d0
	sub.w	#MONO_BAND,d0
	bpl.b	mv_y0
	moveq	#0,d0
mv_y0:	move.w	Mouse_Y,d1
	add.w	#MONO_BAND,d1
	cmp.w	#SCRH-1,d1
	ble.b	mv_y1
	move.w	#SCRH-1,d1
mv_y1:	sub.w	d0,d1			; lines - 1
	bmi.b	mv_roll
	move.w	Mouse_X,d2
	sub.w	#MONO_BAND,d2
	bpl.b	mv_x0
	moveq	#0,d2
mv_x0:	lsr.w	#4,d2			; first group
	move.w	Mouse_X,d3
	add.w	#MONO_BAND,d3
	cmp.w	#SCRW-1,d3
	ble.b	mv_x1
	move.w	#SCRW-1,d3
mv_x1:	lsr.w	#4,d3
	sub.w	d2,d3			; groups - 1
	bmi.b	mv_roll
	bsr	Mono_area
	move.w	d0,mono_band_y
	move.w	d1,mono_band_lines
	addq.w	#1,mono_band_lines
	move.w	d2,mono_band_g
	move.w	d3,mono_band_groups
	addq.w	#1,mono_band_groups
mv_roll:
	; ---- the rolling stripe, not while Mono_swap converts ----
	tst.b	mono_busy
	bne.b	mv_done
	move.w	mono_roll,d0
	moveq	#MONO_ROLL-1,d1
	moveq	#0,d2
	moveq	#MONO_GROUPS-1,d3
	bsr	Mono_area
	add.w	#MONO_ROLL,d0
	cmp.w	#SCRH,d0
	bcs.b	mv_r
	moveq	#0,d0
mv_r:	move.w	d0,mono_roll
mv_done:	movem.l	(sp)+,d0-d7/a0-a4
mv_x:	rts

; mono_base_write -- the picture of the record a4 into the video base, with
; the screen shake (Vertical_screen_offset, as bs_rechnen in LIBRARY.S: at
; most SCHIRM_RAND lines, none without the low byte).  Changes d0/d1.
mono_base_write:
	move.l	(a4),d0
	tst.b	Feinbasis
	beq.b	mbw_w
	move.w	Vertical_screen_offset,d1
	cmp.w	#-SCHIRM_RAND,d1
	bge.b	mbw_1
	moveq	#-SCHIRM_RAND,d1
mbw_1:	cmp.w	#SCHIRM_RAND,d1
	ble.b	mbw_2
	moveq	#SCHIRM_RAND,d1
mbw_2:	muls.w	#2*MONO_ROW,d1		; two mono rows a game line
	sub.l	d1,d0
mbw_w:	move.l	d0,d1
	swap	d1
	move.b	d1,VIDEO_BASE_H.w	; high, middle, low: H and M clear L
	move.l	d0,d1
	lsr.w	#8,d1
	move.b	d1,VIDEO_BASE_M.w
	tst.b	Feinbasis		; plain ST: no low byte (bus error)
	beq.b	mbw_x
	move.b	d0,VIDEO_BASE_L.w
mbw_x:	rts

; ***************************************************************************
; Mono_swap -- from Swap_check (ST_TIMING.S) after every swap: the whole new
; front into the picture not shown, then that one is shown (the next VBL
; writes its base, the frame after shows it).  Main program, the VBL may
; come in between: it works on the shown picture only, and mono_shown
; changes with one move.l.  Keeps all registers.
; ***************************************************************************
Mono_swap:
	movem.l	d0-d3/a4,-(sp)
	st	mono_busy
	lea	mono_rec_a,a4
	cmpa.l	mono_shown,a4
	bne.b	ms_conv
	lea	mono_rec_b,a4		; the one not shown
ms_conv:
	moveq	#0,d0
	move.w	#SCRH-1,d1
	moveq	#0,d2
	moveq	#MONO_GROUPS-1,d3
	bsr	Mono_area
	move.l	a4,mono_shown
	sf	mono_busy
	movem.l	(sp)+,d0-d3/a4
	rts

; ***************************************************************************
; Mono_area -- the groups of Schirm_vorn that differ from a picture's copy
; into that picture.
;   IN : d0.w = first line, d1.w = lines - 1, d2.w = first group,
;        d3.w = groups - 1, a4 = the record (picture's line 0, copy).
;        Keeps all registers.
;
; A group that differs is copied into the copy first and converted from
; there, so the picture is always the conversion of its copy: whatever the
; screen holds afterwards differs from the copy and comes the next time.
; The VBL and Mono_swap never work on the same record.  Counted, not
; measured: about 74 cycles a group that stays, about 260 one that changes
; (four movep.w and table reads); the whole screen with nothing changed
; about 300 k cycles.
; ***************************************************************************
Mono_area:
	movem.l	d0-d7/a0-a4,-(sp)
	move.l	Schirm_vorn,d4
	beq	ma_x
	move.l	d4,a0
	mulu.w	#SCRROW,d0
	add.l	d0,a0			; the screen's line
	move.l	4(a4),a3
	add.l	d0,a3			; the copy's, laid out the same
	move.l	(a4),a2
	add.l	d0,a2			; the picture's: two rows, SCRROW bytes
	move.w	d2,d4
	lsl.w	#3,d4			; 8 bytes a group
	add.w	d4,a0
	add.w	d4,a3
	lsr.w	#1,d4			; 4 bytes a group and mono row
	add.w	d4,a2
	lea	mono_table,a1
	move.w	d3,d6
	addq.w	#1,d6
	move.w	d6,d7
	lsl.w	#3,d6
	neg.w	d6
	add.w	#SCRROW,d6		; to the next line: screen and copy
	lsl.w	#2,d7
	neg.w	d7
	add.w	#SCRROW,d7		; and picture
ma_line:
	move.w	d3,d5
ma_group:
	cmpm.l	(a0)+,(a3)+
	bne.b	ma_new1
	cmpm.l	(a0)+,(a3)+
	bne.b	ma_new2
	addq.l	#4,a2
	dbf	d5,ma_group
ma_line_end:
	add.w	d6,a0
	add.w	d6,a3
	add.w	d7,a2
	dbf	d1,ma_line
ma_x:	movem.l	(sp)+,d0-d7/a0-a4
	rts
ma_new1:
	addq.l	#4,a0
	addq.l	#4,a3
ma_new2:
	move.l	-8(a0),-8(a3)		; the copy first
	move.l	-4(a0),-4(a3)
	lea	-8(a3),a4
	moveq	#0,d4
	movep.w	0(a4),d4		; planes 0 and 1, points 0-7: upper row
	add.l	d4,d4
	move.w	0(a1,d4.l),(a2)+
	moveq	#0,d4
	movep.w	1(a4),d4		; points 8-15
	add.l	d4,d4
	move.w	0(a1,d4.l),(a2)+
	moveq	#0,d4
	movep.w	4(a4),d4		; planes 2 and 3: lower row
	add.l	d4,d4
	move.w	0(a1,d4.l),MONO_ROW-4(a2)
	moveq	#0,d4
	movep.w	5(a4),d4
	add.l	d4,d4
	move.w	0(a1,d4.l),MONO_ROW-2(a2)
	dbf	d5,ma_group
	bra.b	ma_line_end

; ***************************************************************************
; Mono_order -- a set's colours to mono patterns (only in mono).  From the
; end of St_bauen and St_from_file (ST_SETS.S).
;   IN : a5 = the entry (SE_*), its tables built.  Keeps all registers.
;
; Each colour 1..31 gets a level from its own brightness (3R+6G+B of its
; value in SE_KEY, the palette as it stands, so dimmed too; the bounds
; MONO_BLACK .. MONO_THREE), and a pattern of that level as its register:
;   black       0, the register of colour 0;
;   one point   1, 8, 2, 4;
;   two         grey 9, 6 (chequer); red to yellow 3, 12 (rows); green
;               to blue 5, 10 (columns): MONO_HUE;
;   three       14, 7, 13, 11;
;   white       15.
; The ST's grouping of the colours into registers does not count: in mono
; a register's value is never written, its number is the pattern.  Grouped,
; a colour took the mean of its register, and where Thalion's light level
; dims colours 0..15 (Set_D3_light_level) the UI colours in the same
; register went dark with them.
; The patterns of a level look alike over an area and differ only in their
; phase; the colours of a level take them in turn, in the order of their
; brightness, so neighbouring shades differ.  So several colours share a
; register, as on the colour ST.
; The sky colour (sky_pal set) keeps a pattern of its own: Thalion's stars
; (3D_MAP.S) are plotted only where Get_pixel reads it back.  It takes the
; first pattern of its level (black: one point) before the others, and the
; others pass over it (a level with one pattern: the darker neighbour).
; Then the representatives (Rep[r]: the first colour with r, colour 1 when
; none, as stb_satz), the ramp mask and the plane bits.  The register values
; (SE_MITTE, SE_HWERT, SE_HSUMME) stay as they are: in mono no register
; value is written (St_raster_vbl).
; ***************************************************************************
Mono_order:
	tst.b	Mono_on
	bne.b	mo_go
	rts
mo_go:	movem.l	d0-d7/a0-a4,-(sp)
	; ---- colours 1..31 by brightness: words brightness*256 + colour ----
	lea	mono_sort,a2
	move.l	a2,a0			; the end of the sorted ones
	moveq	#1,d7
mo_c1:	move.w	d7,d1
	add.w	d1,d1
	move.w	SE_KEY(a5,d1.w),d1
	and.w	#$0FFF,d1
	bsr	mono_luma		; d1 = 3R+6G+B
	lsl.w	#8,d1
	or.w	d7,d1
	move.l	a0,a1			; insert: brighter ones one up
mo_c2:	cmpa.l	a2,a1
	beq.b	mo_c3
	cmp.w	-2(a1),d1
	bcc.b	mo_c3
	move.w	-2(a1),(a1)
	subq.l	#2,a1
	bra.b	mo_c2
mo_c3:	move.w	d1,(a1)
	addq.l	#2,a0
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	mo_c1
	; ---- each level's turn from its first pattern ----
	lea	mono_turn,a1
	moveq	#8-1,d0
mo_p1:	clr.b	(a1)+
	dbf	d0,mo_p1
	lea	mono_turn,a1
	lea	mono_var,a3
	lea	mono_levels,a4
	; ---- the sky's pattern: d6, -1 none ----
	moveq	#-1,d6
	tst.l	sky_pal
	beq.b	mo_k
	move.w	sky_farbe,d0
	beq.b	mo_k
	add.w	d0,d0
	move.w	SE_KEY(a5,d0.w),d1
	and.w	#$0FFF,d1
	bsr	mono_level		; d0 = level
	moveq	#0,d1
	move.b	0(a4,d0.w),d1		; the level's first place
	bne.b	mo_k1
	moveq	#1,d1			; black: one point
mo_k1:	moveq	#0,d6
	move.b	0(a3,d1.w),d6
mo_k:	; ---- the table: colour -> pattern, in the order of brightness ----
	lea	SE_S+ST_TAB(a5),a0
	clr.b	(a0)			; colour 0: register 0
	moveq	#31-1,d7
mo_r:	moveq	#0,d4
	move.b	1(a2),d4		; the colour
	addq.l	#2,a2
	tst.w	d6
	bmi.b	mo_r0
	cmp.w	sky_farbe,d4
	bne.b	mo_r0
	move.b	d6,0(a0,d4.w)		; the sky: its own
	bra.b	mo_r_n
mo_r0:	move.w	d4,d1
	add.w	d1,d1
	move.w	SE_KEY(a5,d1.w),d1
	and.w	#$0FFF,d1
	bsr	mono_level		; d0 = level
	moveq	#0,d1
	move.b	0(a4,d0.w),d1		; the level's first place
	moveq	#0,d3
	move.b	0(a1,d0.w),d3		; its turn
mo_r1:	move.w	d1,d2
	add.w	d3,d2
	moveq	#0,d5
	move.b	0(a3,d2.w),d5		; the pattern in turn
	addq.b	#1,d3
	cmp.b	mono_level_n-mono_levels(a4,d0.w),d3
	bcs.b	mo_r2
	moveq	#0,d3
mo_r2:	cmp.w	d6,d5
	bne.b	mo_r3			; not the sky's
	cmp.b	#1,mono_level_n-mono_levels(a4,d0.w)
	bne.b	mo_r1			; the next of the level
	move.b	-1(a3,d1.w),d5		; its only one: the darker neighbour
mo_r3:	move.b	d3,0(a1,d0.w)
	move.b	d5,0(a0,d4.w)
mo_r_n:	dbf	d7,mo_r
	; ---- representatives: the first colour of each register ----
	lea	SE_S+ST_REP(a5),a1
	moveq	#16-1,d0
mo_e0:	move.b	#1,(a1)+		; none: colour 1, as stb_satz
	dbf	d0,mo_e0
	lea	SE_S+ST_REP(a5),a1
	moveq	#32-1,d7
mo_e1:	moveq	#0,d1
	move.b	SE_S+ST_TAB(a5,d7.w),d1
	move.b	d7,0(a1,d1.w)		; downwards: the first one is written last
	dbf	d7,mo_e1
	; ---- the ramp mask and the plane bits from the new table ----
	jsr	st_rmaske		; ST_SETS.S, changes d0/d1/d7
	lea	SE_S(a5),a0
	jsr	stb_ebenen		; ST_SETS.S, changes d0/d1/d7/a4
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; mono_level -- the level of a colour.  IN: d1.w = $0RGB.  OUT: d0.w =
; level: 0 black, 1 one point, 2 two grey, 3 two rows, 4 two columns,
; 5 three, 6 white.  Changes d1-d3.
mono_level:
	movem.l	d4-d5,-(sp)
	move.w	d1,d5			; the colour
	bsr	mono_luma		; d1 = 3R+6G+B
	moveq	#0,d0
	cmp.w	#MONO_BLACK,d1
	bcs.b	ml_x
	moveq	#1,d0
	cmp.w	#MONO_ONE,d1
	bcs.b	ml_x
	moveq	#6,d0
	cmp.w	#MONO_THREE,d1
	bcc.b	ml_x
	moveq	#5,d0
	cmp.w	#MONO_TWO,d1
	bcc.b	ml_x
	; ---- two: grey or a hue ----
	move.w	d5,d1
	lsr.w	#8,d1
	and.w	#15,d1			; R
	move.w	d5,d2
	lsr.w	#4,d2
	and.w	#15,d2			; G
	move.w	d5,d3
	and.w	#15,d3			; B
	move.w	d1,d4			; the largest
	cmp.w	d2,d4
	bcc.b	ml_1
	move.w	d2,d4
ml_1:	cmp.w	d3,d4
	bcc.b	ml_2
	move.w	d3,d4
ml_2:	move.w	d1,d5			; the smallest
	cmp.w	d2,d5
	bls.b	ml_3
	move.w	d2,d5
ml_3:	cmp.w	d3,d5
	bls.b	ml_4
	move.w	d3,d5
ml_4:	moveq	#2,d0
	sub.w	d4,d5
	neg.w	d5			; the spread
	cmp.w	#MONO_HUE,d5
	bcs.b	ml_x			; grey
	moveq	#3,d0
	cmp.w	d4,d1
	beq.b	ml_x			; red the largest: rows
	moveq	#4,d0			; columns
ml_x:	movem.l	(sp)+,d4-d5
	rts

; mono_luma -- d1.w = $0RGB, four bits a channel; OUT: d1.w = 3R+6G+B
; (0..150).  Changes d2/d3.
mono_luma:
	move.w	d1,d2
	lsr.w	#8,d2
	and.w	#15,d2
	move.w	d2,d3
	add.w	d2,d2
	add.w	d3,d2			; 3R
	move.w	d1,d3
	lsr.w	#4,d3
	and.w	#15,d3
	mulu.w	#6,d3
	add.w	d3,d2			; 6G
	and.w	#15,d1
	add.w	d2,d1			; B
	rts

	SECTION	Fast_DATA,data
mono_var:				; the patterns from dark to bright
	dc.b	0			; black
	dc.b	1,8,2,4			; one point of four
	dc.b	9,6,3,12,5,10		; two: chequer, rows, columns
	dc.b	14,7,13,11		; three
	dc.b	15			; white
mono_levels:				; level -> its first place in mono_var
	dc.b	0,1,5,7,9,11,15
mono_level_n:				; and how many patterns it has
	dc.b	1,4,2,2,2,4,1
	even

	SECTION	Fast_BSS,bss
Mono_on:	ds.b	1		; set: the picture is shown (Mono_open)
mono_busy:	ds.b	1		; set: Mono_swap converts
	even
mono_shown:	ds.l	1		; the record shown: mono_rec_a or _b
mono_rec_a:	ds.l	2		; a picture's line 0 of the game, its copy
mono_rec_b:	ds.l	2
mono_roll:	ds.w	1		; the rolling stripe's next line
mono_band_y:	ds.w	1		; the pointer band of the VBL before
mono_band_lines: ds.w	1		; (0: none)
mono_band_g:	ds.w	1
mono_band_groups: ds.w	1
mono_sort:	ds.w	31		; Mono_order: colours by brightness
mono_turn:	ds.b	8		; and each level's next pattern
mono_spread:	ds.w	256
mono_table:	ds.w	65536		; 128 KB, mono_table_build
mono_shadow:	ds.b	SCRH*SCRROW	; what picture a was converted from
mono_shadow_b:	ds.b	SCRH*SCRROW	; and picture b
	SECTION	Chip_BSS,bss
mono_room:	ds.b	MONO_ROOM	; the two pictures, placed by Mono_open
	SECTION	Program,code
