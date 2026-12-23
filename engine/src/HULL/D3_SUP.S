; ***************************************************************************
; D3_SUP.S -- the hardware layer below Thalion's 3D view (MAP/3D_MAP.S).
; Unit "bibliothek" (engine.s).
;
; **Who does what** (docs/02-3D-Renderpfad.md, part A):
;
;   Thalion's 3D_MAP.S      scene, walls, objects, sky, horizon
;   Thalion's rasterisers   put_dpoly, draw_zoomshape, Insert_horizon,
;                           Fade_colour: taken from AM2_CPU at build time
;                           (tools/am2cpu_code.py -> build/am2cpu_code.i,
;                           part A7), with our loops in their place where
;                           D3_FRAME.S binds them (D8-D13).  They draw into
;                           Thalion's 3D buffer (MOVEP_ptr), never onto the
;                           screen.
;   this file               what depends on the screen: showing the buffer,
;                           clearing a plane, the CPU switch and the caches;
;                           it includes D3_FRAME.S (the frame and its
;                           binds).  The loops: D3_FLOOR.S and D3_WALLS.S
;                           (engine.s), the latter with D3_ZOOM.S,
;                           D3_GEOM.S, D3_TEX.S and FRAME_CLOCK.S.
;
; **The 3D buffer** (finding 195): 144x144 points, 72 bytes a row, four bytes
; for each eight points, one per plane 0..3.  The 3D view has 16 colours;
; plane 4 belongs to the stars (Draw_stars draws them with Plot_pixel
; straight onto the screen).
; ***************************************************************************

	; The 3D frame as a whole (E31): switches, macros, binds, frame start and
	; end, D3CHECK.  First, so that every file of the renderer has its macros.
	INCLUDE	"src/HULL/D3_FRAME.S"
	SECTION	Program,code

; ---------------------------------------------------------------------------
; D3_CPU -- which way does Thalion's 3D code take?
;
; Thalion decides this itself (3D_MAP.S, CPU_68020_plus): from the 68020 on
; the code draws textured floors and ceilings (Draw_floor/Draw_ceiling),
; below it plain ones.  The switch sets the way:
;
;   D3_CPU_68000 (0)  always the 68000 way -- runs everywhere
;   D3_CPU_AUTO  (1)  by the cookie _CPU: from 20 on the 68020 way (default)
;   D3_CPU_68020 (2)  always the 68020 way
;
; Draw_floor/Draw_ceiling are ours (D3_FLOOR.S, D9) in place of Thalion's
; 68020 code.  Thalion calls them only with CPU_68020_plus; they use 68020
; instructions, so D3_CPU_68020 on a 68000 crashes.  The default is AUTO
; (user, 2026-09-29, after the Falcon test): the Falcon with floors, a 68000
; and a machine without cookie jar without.  Fixed at build time with
;     VASM_EXTRA="-DD3_CPU=0" sh tools/build_all.sh
; ---------------------------------------------------------------------------
D3_CPU_68000	= 0
D3_CPU_AUTO	= 1
D3_CPU_68020	= 2
	IFND	D3_CPU
D3_CPU	= D3_CPU_AUTO
	ENDC

; Show_MOVEP_screen and Clear_1plane_block know two screens: eight planes
; (Falcon, plane 4 and the bank planes 5..7) and four (ST).
	IFNE	(PLANES-8)*(PLANES-4)
	FAIL	"D3_SUP.S: PLANES = 8 or 4 only"
	ENDC

	SECTION	Fast_DATA,data
; Blitter_or_CPU -- $FF: Thalion's CPU versions and the FAST files
; (Wall3D/Object3D in the 3D buffer's format).  The Atari has no Amiga
; blitter; the rasterisers taken from AM2_CPU are the CPU versions, and the
; edge routine in put_dpoly asks the flag once more itself.
Blitter_or_CPU:	dc.b	$FF
	even
	IFGT	PLANES-Data_depth
; sms_tab -- the four bits of a number as plane masks, in the order the
; registers have after PLANE_SWAP: two longwords per number 0..15, (bit 0 :
; bit 2) and (bit 1 : bit 3), each word $FFFF or 0.  For the gradient rows of
; Show_MOVEP_screen (sms_grad0).
sms_tab:
	dc.w	$0000,$0000,$0000,$0000	; 0
	dc.w	$FFFF,$0000,$0000,$0000	; 1
	dc.w	$0000,$0000,$FFFF,$0000	; 2
	dc.w	$FFFF,$0000,$FFFF,$0000	; 3
	dc.w	$0000,$FFFF,$0000,$0000	; 4
	dc.w	$FFFF,$FFFF,$0000,$0000	; 5
	dc.w	$0000,$FFFF,$FFFF,$0000	; 6
	dc.w	$FFFF,$FFFF,$FFFF,$0000	; 7
	dc.w	$0000,$0000,$0000,$FFFF	; 8
	dc.w	$FFFF,$0000,$0000,$FFFF	; 9
	dc.w	$0000,$0000,$FFFF,$FFFF	; 10
	dc.w	$FFFF,$0000,$FFFF,$FFFF	; 11
	dc.w	$0000,$FFFF,$0000,$FFFF	; 12
	dc.w	$FFFF,$FFFF,$0000,$FFFF	; 13
	dc.w	$0000,$FFFF,$FFFF,$FFFF	; 14
	dc.w	$FFFF,$FFFF,$FFFF,$FFFF	; 15
	ENDC

	SECTION	Fast_BSS,bss
CPU_68020_plus:	ds.b	1		; 0 = the 68000 way (D3_einrichten)
	even
cpk_wert:	ds.l	1		; Cpu_kennung without _CPU: the value tried out + 1
cache_gesetzt:	ds.b	1		; $FF: CACR set by us, the old value in cache_alt
	even
cache_alt:	ds.l	1
	IFGT	PLANES-Data_depth
; The record of a gradient row in Show_MOVEP_screen (each word $FFFF or 0):
; bits 0..3 of the gradient colour, bits 0..3 of the place, bits 5..7 of the
; place, and the row's bank masks (d2/d5/a3 of the loop).
SME_FARBE	equ	0
SME_PLATZ	equ	8
SME_PBANK	equ	16
SME_BANK	equ	22
sme_satz:	ds.w	14
	ENDC

	SECTION	Program,code

; ***************************************************************************
; D3_einrichten -- set CPU_68020_plus by D3_CPU, on the 68030 switch the
; caches on (Cache030_ein); then bind our 3D routines into Thalion's code
; (D3_bind, D3_FRAME.S), once, behind the caches.
;   From start (MAIN.S), after Enter_supervisor: the cookie pointer $5A0 can
;   be read in supervisor mode only.
;   All registers are preserved.
; ***************************************************************************
D3_einrichten:
	movem.l	d0,-(sp)
	bsr.b	Cpu_kennung
	sf	CPU_68020_plus
	IFEQ	D3_CPU-D3_CPU_68020
	st	CPU_68020_plus
	ENDC
	IFEQ	D3_CPU-D3_CPU_AUTO
	cmp.l	#20,d0			; 0, 10, 20, 30, 40, 60
	scc	CPU_68020_plus
	ENDC
	cmp.l	#30,d0
	bne.b	d3e_aus
	bsr.b	Cache030_ein
d3e_aus:
	jsr	D3_bind			; our 3D routines in place (D3_FRAME.S)
	movem.l	(sp)+,d0
	rts

; Cpu_kennung -- d0.l = the value of the cookie _CPU (0, 10, 20, 30, 40, 60).
; Without cookie jar or without _CPU (TOS 1.00-1.04) the processor is tried
; out once (Cpu_probe): 0, 10 or 20.  Supervisor mode only.
; Changes d0 only.
Cpu_kennung:
	move.l	a0,-(sp)
	IFD	NO_CPU_COOKIE		; diagnostic: as if there were no _CPU
	bra.b	cpk_keins
	ENDC
	move.l	$5A0.w,d0		; _p_cookies; 0 = no cookie jar
	beq.b	cpk_keins
	move.l	d0,a0
cpk_such:
	move.l	(a0),d0
	beq.b	cpk_keins		; the end of the list, no _CPU
	cmp.l	#'_CPU',d0
	beq.b	cpk_da
	addq.l	#8,a0
	bra.b	cpk_such
cpk_da:
	move.l	4(a0),d0
	move.l	(sp)+,a0
	rts
cpk_keins:
	move.l	cpk_wert,d0		; tried out before: the value + 1
	bne.b	cpk_alt
	bsr	Cpu_probe		; at the end of the file
	move.l	cpk_wert,d0
cpk_alt:
	subq.l	#1,d0
	move.l	(sp)+,a0
	rts

; ***************************************************************************
; Code_changed -- after code was written at run time (D3_bind in
; D3_FRAME.S, Clock_bind in FRAME_CLOCK.S), push the data cache and clear
; the instruction cache, so the new bytes are what runs.  On the 68040/060 the data cache may hold them
; back (copyback, above all in TT-RAM); on the 68030 the data cache writes
; through, only the instruction cache is cleared; the 68000/010 has no cache.
; Without the cookie _CPU (TOS 1.0-1.04) Cpu_kennung tries the processor
; out, a 68020/030 card counts as 20.  cpusha and movec as dc.w (engine.s
; must pass the 68000 cross-check).  The one routine for this job (main and
; ST, 2026-11-10); from the cloud session's CT60 test (2026-11-09), T76.
; Supervisor mode only.  All registers are preserved.
; ***************************************************************************
Code_changed:
	move.l	d0,-(sp)
	bsr	Cpu_kennung
	cmp.l	#40,d0
	bcs.b	cch_030
	dc.w	$F4F8			; cpusha bc (68040, 68060)
	bra.b	cch_out
cch_030:
	cmp.l	#20,d0
	bcs.b	cch_out			; 68000/68010: no cache
	dc.w	$4E7A,$0002		; movec cacr,d0
	or.w	#$0808,d0		; CD, CI
	dc.w	$4E7B,$0002		; movec d0,cacr
cch_out:
	move.l	(sp)+,d0
	rts

; ***************************************************************************
; Cache030_ein / Cache030_zurueck -- instruction and data cache of the 68030.
;
; Before, what the desktop had set held (Options, Cache).  With the cache
; off everything runs slower, Thalion's tight loops (rasterisers, floor,
; ceiling) most.  We switch both caches on, with write allocate, and clear
; them as we do; the other bits (burst) stay as TOS had them.
; Cache030_zurueck sets the old value at the end and clears the caches
; again.
;
; On the 68030 only (cookie _CPU = 30): the 68040/060 has another CACR.  The
; Falcon keeps the I/O area from $FF0000 out of the cache itself
; (assumption: TOS runs the same with the cache on).  Code written at run
; time (D3_WALLS.S) is followed by Code_changed (above).
;
; movec stands as dc.w: engine.s must pass the 68000 cross-check, and on the
; ST this place never runs.
;   CACR: EI bit 0, CI 3, ED 8, CD 11, WA 13.
; Supervisor mode only.  All registers are preserved.
; ***************************************************************************
Cache030_ein:
	move.l	d0,-(sp)
	dc.w	$4E7A,$0002		; movec cacr,d0
	move.l	d0,cache_alt
	or.w	#$2909,d0		; WA, ED, EI; CD and CI clear both
	dc.w	$4E7B,$0002		; movec d0,cacr
	st	cache_gesetzt
	move.l	(sp)+,d0
	rts


Cache030_zurueck:
	tst.b	cache_gesetzt
	beq.b	c3z_aus
	move.l	d0,-(sp)
	move.l	cache_alt,d0
	or.w	#$0808,d0		; CD, CI: leave nothing stale
	dc.w	$4E7B,$0002		; movec d0,cacr
	sf	cache_gesetzt
	move.l	(sp)+,d0
c3z_aus:
	rts

; ***************************************************************************
; Show_MOVEP_screen -- bring the 3D buffer onto the screen.
;   IN : d0.w/d1.w = top left corner (x a multiple of 16), d6.w = width in
;        groups of 16, d7.w = rows, a0 = buffer (d6*8 bytes a row)
;   All registers are preserved (as in the original, AM2_CPU 0:$21B06).
;
; Each 16 points are eight bytes in the buffer: 0..3 planes 0..3 of the left
; eight points, 4..7 those of the right.  Plane p of our screen is the word
; (byte p, byte p+4).  That is Thalion's format for movep: one movep.l puts
; the left half into the high bytes of plane words 0..3, one the right half
; into the low bytes.  The Falcon builds the four words in registers instead
; (PLANE_WORDS, T76): the 68060 has no movep, and on the 68030 it is as
; fast.  The ST keeps movep (St_movep_schirm, ST_LIB.S).
;
; **Plane 4 stays**, as in the original: the stars are there (Draw_stars),
; and Clear_1plane_block clears them before the next frame.  The planes above
; it (Falcon only) carry the row's colour bank where the point is not colour
; 0: the same rule as in Put_unmasked_block, **0 stays 0**.
;
; **Speed** (finding 271): the bank is asked from Farbbank_spanne again only
; at the limit, not every row.  Without bits 5..7 (bank 0) the planes 5..7
; hold only zeros, and the mask goes.
;
; **Gradient (R_range, Falcon only):** in a gradient Thalion's copper sets
; one colour anew every row, with C3_RL colour 9 (the sky of the 3D towns);
; below the gradient it keeps the last value.  So every row asks Zeilenersatz
; (RASTER.S, a table, cheap).  If it names a colour, every point of that
; colour gets the row's place instead of bank+colour, planes 0..3 and 5..7.
; The colour is recognised by planes 0..3, as the buffer has only four (a
; colour from 16 on does not occur in it).  Plane 4 stays here too: the
; places in the 3D window have 0 there, and Clear_1plane_block clears the
; last frame's stars afterwards.
;
; Registers in the loop: d0/d1/d3 free, d2/d5/a3 the masks of planes 5..7
; ($FFFF where the bank has the bit, else 0), d4 groups, d6 width (high word:
; the bank's limit), d7 rows, a4 screen row.  In a gradient row the masks are
; in sme_satz (a5), and d2/d5 are free there.
;
; **A gradient row in bank 0 (sms_grad0, T80).**  In Thalion's lists the 3D
; window lies under the second R_palette, bank 0, and in the 3D towns every
; row of it is a gradient row (C3_RL: the sky above the horizon, its last
; colour below).  The general way (sme_gruppe) reads the plane words back
; from the screen and builds the mask with memory operands; on the user's
; Falcon the towns took 1.75 VBL a frame here against 0.58 in the cellar
; (T74).  With the row's bank 0 the planes 5..7 are 0 outside the mask, so
; this loop needs no "point not 0" word: it builds the mask from the plane
; words still in the registers, writes a group without the gradient colour
; like sms_null, and under the mask puts the place.  The same picture as
; sme_gruppe, which stays for a gradient row in another bank.
;   Registers there: d0/d3 the plane words (W0:W2, W1:W3), d1 the mask in
;   both words, d4 free, d2/d5 the colour's masks, d6/d7 the place's of
;   planes 0..3, a6 those of planes 5 and 6, a5 that of plane 7, a3 the end
;   of the row in the buffer.
; ***************************************************************************
; PLANE_WORDS -- what two movep.l of a group would write, without movep (the
; 68060 has none and traps on each one; on the 68030 the word way is as fast,
; user's ZEIGERTAKT 2026-11-10).  IN: d0 = L0 L1 L2 L3, d3 = R0 R1 R2 R3
; (bytes, high to low), a2 = the group on the screen.  Writes the plane words
; (L0,R0), (L1,R1), (L2,R2), (L3,R3) to 0, 2, 4, 6(a2).  OUT: d0 = W2:W0,
; d3 = W3:W1; d1 changed.  The byte swap: t = ((R>>8) ^ L) & $00FF00FF,
; L ^= t gives W0:W2, R ^= t<<8 gives W1:W3.  From the cloud session's CT60
; test (2026-11-09), T76.
; PLANE_SWAP is its register part alone: OUT d0 = W0:W2, d3 = W1:W3.
PLANE_SWAP	macro
	move.l	d3,d1
	lsr.l	#8,d1
	eor.l	d0,d1
	and.l	#$00FF00FF,d1
	eor.l	d1,d0			; W0:W2
	lsl.l	#8,d1
	eor.l	d1,d3			; W1:W3
	endm

PLANE_WORDS	macro
	PLANE_SWAP
	move.w	d0,4(a2)
	move.w	d3,6(a2)
	swap	d0
	swap	d3
	move.w	d0,(a2)
	move.w	d3,2(a2)
	endm


Show_MOVEP_screen:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	Work_screen,a1
	; The end of the 3D frame (D3_FRAME.S): a floor still waiting, D3CHECK.
	; Behind the first two instructions: FRAME_CLOCK.S binds by them.
	jsr	D3_frame_end		; all registers stay
	IFD	D3CHECK
	tst.b	D3_thalion
	bne	sms_aus			; the inner run shows nothing
	ENDC
	move.w	d1,a4			; a4 = screen row
	move.w	d1,d2
	mulu.w	#SCRROW,d2
	add.l	d2,a1
	lsr.w	#4,d0
	mulu.w	#SCREEN_GROUP,d0
	add.l	d0,a1			; a1 = the top left corner
	subq.w	#1,d6
	bmi	sms_aus
	subq.w	#1,d7
	bmi	sms_aus
	IFD	ZIEL_ST
	; ---- ST: the four planes through two tables and movep (ST_LIB.S,
	; St_movep_schirm).  The ST has no plane 4 (the stars).
	; With colour copies (E12) the buffer already holds register values:
	; only copy (St_abschrift_zeigen). ----
	jsr	St_abschrift_aktiv
	beq.b	sms_st_alt
	jsr	St_abschrift_zeigen
	bra	sms_aus
sms_st_alt:
	jsr	St_movep_schirm
	bra	sms_aus
	ENDC
	IFGT	PLANES-Data_depth
	swap	d6
	clr.w	d6			; limit 0: the first row asks
	swap	d6
	ENDC
sms_zeile:
	move.l	a1,a2
	move.w	d6,d4
	IFGT	PLANES-Data_depth
	; ---- this row's bank, asked again only at the limit ----
	move.w	a4,d0
	swap	d6
	cmp.w	d6,d0
	bcs.b	sms_bank_gilt
	bsr	Farbbank_spanne
	move.w	d1,d6
	moveq	#0,d2
	btst	#5,d0
	beq.b	sms_b6
	moveq	#-1,d2
sms_b6:	moveq	#0,d5
	btst	#6,d0
	beq.b	sms_b7
	moveq	#-1,d5
sms_b7:	sub.l	a3,a3
	btst	#7,d0
	beq.b	sms_bank_gilt
	move.w	#-1,a3
sms_bank_gilt:
	swap	d6
	; ---- a gradient in this row? ----
	move.w	a4,d0
	jsr	Zeilenersatz		; d0 = colour (0 none), d1 = place
	bne	sms_verlauf
sms_flach:
	addq.w	#1,a4
	move.w	d2,d0
	or.w	d5,d0
	move.w	a3,d1
	or.w	d1,d0
	beq.b	sms_null		; a bank without bits 5..7
	ENDC
sms_gruppe:
	IFGT	PLANES-Data_depth
	; Left and right halves become the four plane words, W(p) =
	; (L(p)<<8)|R(p).  Their OR is the "point not 0" word: high byte the
	; left eight points, low byte the right eight.
	move.l	(a0)+,d0		; L0 L1 L2 L3
	move.l	(a0)+,d3		; R0 R1 R2 R3
	PLANE_WORDS
	or.l	d3,d0
	move.l	d0,d1
	swap	d1
	or.w	d1,d0			; d0.w = (L0|..|L3, R0|..|R3)
	or.w	8(a2),d0		; plane 4 stays, but counts
	move.w	d0,d1
	and.w	d2,d1
	move.w	d1,10(a2)
	move.w	d0,d1
	and.w	d5,d1
	move.w	d1,12(a2)
	move.w	a3,d1
	and.w	d0,d1
	move.w	d1,14(a2)
	ELSE
	; four planes only (the ST build, which never comes here: St_movep_schirm)
	move.l	(a0)+,d0
	movep.l	d0,0(a2)
	move.l	(a0)+,d0
	movep.l	d0,1(a2)
	ENDC
	lea	TROW(a2),a2
	dbf	d4,sms_gruppe
	IFGT	PLANES-Data_depth
	bra	sms_weiter
sms_null:
	move.l	(a0)+,d0
	move.l	(a0)+,d3
	PLANE_WORDS
	move.w	d2,10(a2)		; d2 = 0
	move.l	d2,12(a2)
	lea	TROW(a2),a2
	dbf	d4,sms_null
	bra	sms_weiter

	; ---- gradient row: d0 = colour, d1 = place ----
sms_verlauf:
	cmp.w	#16,d0
	bcc	sms_flach		; from 16 on not in the buffer
	move.w	a3,d3
	or.w	d2,d3
	or.w	d5,d3
	beq	sms_grad0		; the row's bank is 0: the short way
	lea	sme_satz,a5
	move.w	d2,SME_BANK(a5)
	move.w	d5,SME_BANK+2(a5)
	move.w	a3,SME_BANK+4(a5)
	move.l	a5,a6
	moveq	#0,d3
smv_bit:
	btst	d3,d0			; bits 0..3 of the colour
	sne	d2
	ext.w	d2
	move.w	d2,SME_FARBE(a6)
	btst	d3,d1			; bits 0..3 of the place
	sne	d2
	ext.w	d2
	move.w	d2,SME_PLATZ(a6)
	addq.l	#2,a6
	addq.w	#1,d3
	cmp.w	#4,d3
	bne.b	smv_bit
	lea	SME_PBANK(a5),a6
	moveq	#5,d3
smv_bank:
	btst	d3,d1			; bits 5..7 of the place
	sne	d2
	ext.w	d2
	move.w	d2,(a6)+
	addq.w	#1,d3
	cmp.w	#8,d3
	bne.b	smv_bank
	addq.w	#1,a4
sme_gruppe:
	move.l	(a0)+,d0
	move.l	(a0)+,d3		; d3 is set again below
	PLANE_WORDS
	; the gradient colour's mask: all four planes as the colour
	move.w	(a2),d1		; eor takes only a data register as source
	move.w	SME_FARBE(a5),d2
	eor.w	d2,d1
	move.w	2(a2),d0
	move.w	SME_FARBE+2(a5),d2
	eor.w	d2,d0
	or.w	d0,d1
	move.w	4(a2),d0
	move.w	SME_FARBE+4(a5),d2
	eor.w	d2,d0
	or.w	d0,d1
	move.w	6(a2),d0
	move.w	SME_FARBE+6(a5),d2
	eor.w	d2,d0
	or.w	d0,d1
	not.w	d1			; d1 = mask
	; point not 0, plane 4 counts; the bank only outside the mask
	move.w	(a2),d2
	or.w	2(a2),d2
	or.w	4(a2),d2
	or.w	6(a2),d2
	or.w	8(a2),d2
	move.w	d1,d3
	not.w	d3
	and.w	d3,d2
	tst.w	d1
	beq.b	sme_bank
	; planes 0..3 under the mask: the place
	move.w	SME_PLATZ(a5),d0
	and.w	d1,d0
	and.w	d3,(a2)
	or.w	d0,(a2)
	move.w	SME_PLATZ+2(a5),d0
	and.w	d1,d0
	and.w	d3,2(a2)
	or.w	d0,2(a2)
	move.w	SME_PLATZ+4(a5),d0
	and.w	d1,d0
	and.w	d3,4(a2)
	or.w	d0,4(a2)
	move.w	SME_PLATZ+6(a5),d0
	and.w	d1,d0
	and.w	d3,6(a2)
	or.w	d0,6(a2)
sme_bank:
	; planes 5..7: the row's bank outside, the place's bank under the mask
	move.w	SME_BANK(a5),d0
	and.w	d2,d0
	move.w	SME_PBANK(a5),d5
	and.w	d1,d5
	or.w	d5,d0
	move.w	d0,10(a2)
	move.w	SME_BANK+2(a5),d0
	and.w	d2,d0
	move.w	SME_PBANK+2(a5),d5
	and.w	d1,d5
	or.w	d5,d0
	move.w	d0,12(a2)
	move.w	SME_BANK+4(a5),d0
	and.w	d2,d0
	move.w	SME_PBANK+4(a5),d5
	and.w	d1,d5
	or.w	d5,d0
	move.w	d0,14(a2)
	lea	TROW(a2),a2
	dbf	d4,sme_gruppe
	move.w	SME_BANK(a5),d2		; the bank masks back
	move.w	SME_BANK+2(a5),d5
	move.w	SME_BANK+4(a5),a3
	bra	sms_weiter

	; ---- gradient row in bank 0: d0 = colour 1..15, d1 = place,
	; d2 = d5 = a3 = 0 ----
sms_grad0:
	movem.l	d6-d7,-(sp)		; width and rows: the loop takes both
	lea	sms_tab,a5
	lsl.w	#3,d0
	move.l	0(a5,d0.w),d2		; the colour, C0:C2
	move.l	4(a5,d0.w),d5		; C1:C3
	move.w	d1,d0
	and.w	#15,d0
	lsl.w	#3,d0
	move.l	0(a5,d0.w),d6		; bits 0..3 of the place, P0:P2
	move.l	4(a5,d0.w),d7		; P1:P3
	lsr.w	#5,d1			; its bits 5..7 (d1 <= 255)
	lsl.w	#3,d1
	move.w	0(a5,d1.w),d3		; bit 5
	swap	d3
	move.w	4(a5,d1.w),d3		; bit 6
	move.l	d3,a6			; planes 5 and 6 as one longword
	move.w	2(a5,d1.w),a5		; bit 7
	addq.w	#1,d4
	lsl.w	#3,d4
	lea	0(a0,d4.w),a3		; the end of the row in the buffer
	addq.w	#1,a4
sms_grad0_group:
	move.l	(a0)+,d0		; L0 L1 L2 L3
	move.l	(a0)+,d3		; R0 R1 R2 R3
	PLANE_SWAP			; d0 = W0:W2, d3 = W1:W3
	; 0 bits where a point's four planes are those of the colour
	move.l	d0,d1
	eor.l	d2,d1
	move.l	d3,d4
	eor.l	d5,d4
	or.l	d4,d1
	move.l	d1,d4
	swap	d4
	or.l	d4,d1
	not.l	d1			; the mask, in both words
	bne.b	sms_grad0_place
	move.w	d0,4(a2)
	move.w	d3,6(a2)
	swap	d0
	swap	d3
	move.w	d0,(a2)
	move.w	d3,2(a2)
	clr.w	10(a2)			; bank 0, as in sms_null
	clr.l	12(a2)
	lea	TROW(a2),a2
	cmp.l	a3,a0
	bne.b	sms_grad0_group
	bra.b	sms_grad0_end
sms_grad0_place:
	; under the mask the place, W ^= (W ^ P) & mask
	move.l	d6,d4
	eor.l	d0,d4
	and.l	d1,d4
	eor.l	d4,d0
	move.l	d7,d4
	eor.l	d3,d4
	and.l	d1,d4
	eor.l	d4,d3
	move.w	d0,4(a2)
	move.w	d3,6(a2)
	swap	d0
	swap	d3
	move.w	d0,(a2)
	move.w	d3,2(a2)
	; planes 5..7: the place's bits under the mask, 0 beside it
	move.l	a6,d0
	and.l	d1,d0
	move.l	d0,10(a2)
	move.w	a5,d0
	and.w	d1,d0
	move.w	d0,14(a2)
	lea	TROW(a2),a2
	cmp.l	a3,a0
	bne.w	sms_grad0_group
sms_grad0_end:
	moveq	#0,d2			; the bank masks again: bank 0
	moveq	#0,d5
	sub.l	a3,a3
	movem.l	(sp)+,d6-d7
sms_weiter:
	ENDC
	lea	SCRROW(a1),a1
	dbf	d7,sms_zeile
sms_aus:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ***************************************************************************
; Clear_1plane_block -- clear one plane in a rectangle.
;   IN : d0.w/d1.w = top left corner (x a multiple of 16), d5.w = plane,
;        d6.w = width in groups of 16, d7.w = rows
;   All registers are preserved (the original saves d2/d3/a0/a6 and leaves
;   the rest alone; AM2_CPU 0:$21592).
;
; 3D_MAP.S clears the last frame's stars from plane 4 with it.  A plane our
; screen does not have (ST: plane 4) needs no clearing.
;
; **0 stays 0:** if a point becomes colour 0 by this (in Thalion's five
; planes), its bank bits go too.  Otherwise the bank's colour 0 would stand
; there instead of 0.
;
; **Speed:** as in Show_MOVEP_screen, the bank is asked from Farbbank_spanne
; only at the limit.  Without bits 5..7 (bank 0, always so in the 3D view)
; there are only zeros, and the clr.w is all that stays.
; ***************************************************************************
Clear_1plane_block:
	movem.l	d0-d7/a0-a2,-(sp)
	cmp.w	#PLANES,d5
	bcc.b	c1p_aus
	move.l	Work_screen,a1
	move.w	d1,a0			; a0 = screen row
	mulu.w	#SCRROW,d1
	add.l	d1,a1
	lsr.w	#4,d0
	mulu.w	#TROW,d0
	add.l	d0,a1
	subq.w	#1,d6
	bmi.b	c1p_aus
	subq.w	#1,d7
	bmi.b	c1p_aus
	add.w	d5,d5			; the plane's offset in the group
	IFGT	PLANES-Data_depth
	moveq	#0,d2			; limit 0: the first row asks
	ENDC
c1p_zeile:
	move.l	a1,a2
	move.w	d6,d4
	IFGT	PLANES-Data_depth
	; ---- this row's bank, asked again only at the limit ----
	move.w	a0,d0
	cmp.w	d2,d0
	bcs.b	c1p_bank_gilt
	bsr	Farbbank_spanne
	move.w	d1,d2
	move.w	d0,d1
	and.w	#$E0,d1			; d1 = bits 5..7 of the bank
c1p_bank_gilt:
	addq.w	#1,a0
	tst.w	d1
	bne.b	c1p_gruppe
	add.w	d5,a2
c1p_nur:
	clr.w	(a2)
	lea	TROW(a2),a2
	dbf	d4,c1p_nur
	bra.b	c1p_weiter
	ENDC
c1p_gruppe:
	clr.w	0(a2,d5.w)
	IFGT	PLANES-Data_depth
	move.w	(a2),d3
	or.w	2(a2),d3
	or.w	4(a2),d3
	or.w	6(a2),d3
	or.w	8(a2),d3
	and.w	d3,10(a2)
	and.w	d3,12(a2)
	and.w	d3,14(a2)
	ENDC
	lea	TROW(a2),a2
	dbf	d4,c1p_gruppe
c1p_weiter:
	lea	SCRROW(a1),a1
	dbf	d7,c1p_zeile
c1p_aus:
	movem.l	(sp)+,d0-d7/a0-a2
	rts

; ***************************************************************************
; Cpu_probe -- for Cpu_kennung without the cookie _CPU: the processor tried
; out, cpk_wert = the value + 1.  0 a 68000 (the exception frame has six
; bytes), 10 a 68010 (a format word, but no CACR), 20 a 68020 or 68030
; (CACR there; Code_changed clears both the same way).  The caches stay as
; they are.  For the moment the illegal instruction vector is ours, at IPL
; 7; it is taken at $10, as with VBR 0 (TOS 1.0x never moves the VBR).  A
; 68040/060 without the cookie would count as 20 (no such ST card known).
; The ST intros do the same (intro_st/CPU_ST.S).
; Supervisor mode only.  All registers are preserved.
; ***************************************************************************
Cpu_probe:
	movem.l	d0-d1/a0-a2,-(sp)
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	$10.w,a0		; the illegal instruction vector as it was
	lea	cpp_trap(pc),a1
	move.l	a1,$10.w
	moveq	#1,d0			; 0 + 1
	move.l	sp,a1			; the stack before the exception
	lea	cpp_frame(pc),a2	; where cpp_trap goes on
	illegal
cpp_frame:
	subq.l	#6,d1			; d1 = the frame's size
	beq.b	cpp_out			; six bytes: a 68000
	moveq	#11,d0			; 10 + 1
	lea	cpp_out(pc),a2
	dc.w	$4E7A,$1002		; movec cacr,d1: an exception on a 68010
	moveq	#21,d0			; 20 + 1
cpp_out:
	move.l	d0,cpk_wert
	move.l	a0,$10.w
	move.w	(sp)+,sr
	movem.l	(sp)+,d0-d1/a0-a2
	rts
; The borrowed vector: d1 = the size of the frame, the stack as before
; the instruction, on at a2.
cpp_trap:
	move.l	a1,d1
	sub.l	sp,d1
	move.l	a1,sp
	jmp	(a2)
