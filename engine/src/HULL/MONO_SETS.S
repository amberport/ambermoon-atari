; HULL/MONO_SETS.S -- the SM124's sets: Thalion's colours to values and 2x2 patterns.
; Part of ST_LIB.S, only in ENGINEMO.TOS (ZIEL_MONO, E48, docs/12a section 10);
; ST's file.
;
; **Values and patterns.**  The mono build keeps the ST's model: a set maps
; each of Thalion's colours to a value 0..15 (ST_TAB, the "register"), and
; value 0 belongs to colour 0 alone, so 0 stays transparent wherever the
; library and Thalion's 3D renderer mask by it.  What the colour ST does
; with the register values in hardware, the mono build does when it
; converts: ST_MUSTER gives each value its 2x2 pattern (bit 0 top left,
; 1 top right, 2 bottom left, 3 bottom right; layout M in ST_LIB.S).  So a
; dark colour can show black (pattern 0) and still be opaque.  15 values
; for 16 patterns: when a set's colours want all sixteen, the last one new
; shares the value of a pattern of the nearest level.
;
; **Which pattern** (as MONO_POC's third step, docs/12a section 9): each
; colour 1..31 by its own brightness 3R+6G+B as the palette stands (SE_KEY,
; dimmed too): black, one point of four, two (the hue picks chequer, rows
; or columns), three, white.  The colours of a level take its patterns in
; turn, in the order of their brightness, so neighbouring shades differ.
;   The levels are stretched per palette (mono_gain; the user, 2026-12-21:
; NPCs hard to read in Spannenberg at night): the brightness of each colour
; is scaled so that the brightest of colours 1..25 comes near white, by at
; most 2.  Thalion's 3D light level dims colours 0..15 only, so 16..25
; mostly keep the scale, and a dimmed palette stays darker than at full
; light.  Bright palettes (the 2D maps, Main_pal) hardly change.  The sky
; colour is not stretched: Thalion dims the sky apart (Current_sky), and
; stretched, the night sky came out lighter than the town.
; The sky colour (sky_pal) keeps a pattern of its own, taken first:
; Thalion's stars are plotted only where Get_pixel reads it back.
; Colours 26..31 take fixed patterns where they are a UI ramp (MONO_UI_PAT):
; the same frame on every screen.
; Hand patterns per palette and colour (tools/mono_patterns.txt, written
; behind the entries of STPAL.DAT, D1) replace the computed ones
; (mono_hand) for a palette at full light.
;
; **Reading back** goes by the pattern on the screen: ST_REP holds, per
; pattern, the first colour that shows it (pattern 0: colour 0).  So a
; colour that shows black comes back as colour 0, transparent.  On a dummy
; screen nobody sees that would cut the outlines off (the item on the
; pointer, Create_object_graphics; the strings of Create_string_graphics):
; there the lines take a set of their own whose patterns are the values
; themselves (mono_hilfs_satz).
; ***************************************************************************

; Mono_set -- the set of the entry a5 for the SM124.  From the end of
; St_bauen and St_from_file (ST_SETS.S), after the colour ST's tables:
; ST_TAB, ST_MUSTER, ST_REP and ST_TAB2 are rebuilt here.
;   IN : a5 = the entry (SE_*).  Keeps all registers.
Mono_set:
	movem.l	d0-d7/a0-a4,-(sp)
	bsr	mono_patterns		; mono_pat: colour -> pattern
	bsr	mono_hand		; the hand patterns of STPAL.DAT
	; ---- values: colour 0 -> 0; each new pattern the next value ----
	lea	mono_pv,a2		; pattern -> value, $FF: none yet
	moveq	#16-1,d0
mse_c:	st	(a2)+
	dbf	d0,mse_c
	lea	mono_pv,a2
	lea	SE_S+ST_MUSTER(a5),a1
	moveq	#16-1,d0
mse_m:	clr.b	(a1)+
	dbf	d0,mse_m
	lea	SE_S+ST_MUSTER(a5),a1
	lea	SE_S+ST_TAB(a5),a0
	lea	mono_pat,a3
	clr.b	(a0)			; colour 0: value 0
	moveq	#1,d6			; the next value
	moveq	#1,d7			; the colour
mse_f:	moveq	#0,d1
	move.b	0(a3,d7.w),d1		; its pattern
	moveq	#0,d2
	move.b	0(a2,d1.w),d2
	cmp.b	#$FF,d2
	bne.b	mse_da
	cmp.w	#16,d6
	bcc.b	mse_voll
	move.w	d6,d2			; a value of its own
	move.b	d2,0(a2,d1.w)
	move.b	d1,0(a1,d2.w)
	addq.w	#1,d6
	bra.b	mse_da
mse_voll:
	bsr	mono_naechster		; d2 = the value of the nearest level
mse_da:	move.b	d2,0(a0,d7.w)
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	mse_f
	; ---- reading back: per pattern the first colour showing it ----
	lea	SE_S+ST_REP(a5),a2
	moveq	#16-1,d0
mse_r0:	clr.b	(a2)+
	dbf	d0,mse_r0
	lea	SE_S+ST_REP(a5),a2
	moveq	#31,d7
mse_r1:	moveq	#0,d1
	move.b	0(a0,d7.w),d1		; the value
	move.b	0(a1,d1.w),d1		; its pattern
	beq.b	mse_r2			; pattern 0 stays colour 0
	move.b	d7,0(a2,d1.w)		; downwards: the first one written last
mse_r2:	subq.w	#1,d7
	bne.b	mse_r1
	; ---- the ramp mask (values) and the pattern bits ----
	jsr	st_rmaske		; ST_SETS.S, changes d0/d1/d7
	lea	SE_S(a5),a0
	bsr	mono_tab2
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; mono_naechster -- all fifteen values taken: the value whose pattern is
; of the level nearest to pattern d1 (the number of its points), never the
; sky's.  IN: d1.w = pattern, a1 = ST_MUSTER, a2 = mono_pv.  OUT: d2.w =
; value.  Changes d3-d5.
mono_naechster:
	movem.l	d0/a4,-(sp)
	lea	mono_bits,a4
	moveq	#0,d3
	move.b	0(a4,d1.w),d3		; the points of the pattern wanted
	moveq	#0,d0			; the distance tried
mna_d:	moveq	#1,d2
mna_v:	moveq	#0,d4
	move.b	0(a1,d2.w),d4		; the value's pattern
	cmp.w	mono_sky_p,d4
	beq.b	mna_n			; the sky's: never shared
	moveq	#0,d5
	move.b	0(a4,d4.w),d5
	sub.w	d3,d5
	bpl.b	mna_abs
	neg.w	d5
mna_abs:
	cmp.w	d0,d5
	beq.b	mna_x
mna_n:	addq.w	#1,d2
	cmp.w	#16,d2
	bcs.b	mna_v
	addq.w	#1,d0
	cmp.w	#5,d0
	bcs.b	mna_d
	moveq	#1,d2			; (cannot happen)
mna_x:	movem.l	(sp)+,d0/a4
	rts

; mono_hilfs_satz -- the set for a dummy screen (Work_screen is not
; Off_screen: Thalion draws there and reads back with Get_block).  The
; values of the set a0, but each value's pattern is its own number, so only
; colour 0 leaves pattern 0 and Get_block finds every value again.
;   IN : a0 = the set of the place (st_zeilen_bauen, ST_LINES.S).
;   OUT: a0 = the set for the dummy screen.  All other registers stay.
mono_hilfs_satz:
	movem.l	d0-d1/d7/a1-a4,-(sp)
	lea	mono_hs+SE_S,a1
	move.w	ST_GEN(a0),d0
	cmpa.l	mono_hs_von,a0
	bne.b	mhs_neu
	cmp.w	mono_hs_gen,d0
	beq.b	mhs_da			; built from this set already
mhs_neu:
	move.l	a0,mono_hs_von
	move.w	d0,mono_hs_gen
	lea	-SE_S(a0),a2		; the key with it
	lea	mono_hs,a3
	move.w	#(SE_S+ST_SUB)/2-1,d7
mhs_c:	move.w	(a2)+,(a3)+
	dbf	d7,mhs_c
	addq.w	#1,st_gen		; a build of its own: the caches' key
	move.w	st_gen,ST_GEN(a1)
	lea	ST_MUSTER(a1),a2	; value -> pattern: itself
	lea	ST_REP(a1),a3		; pattern -> the first colour of the value
	moveq	#16-1,d7
mhs_m:	move.b	d7,0(a2,d7.w)
	clr.b	0(a3,d7.w)
	dbf	d7,mhs_m
	moveq	#31,d7
mhs_r:	moveq	#0,d1
	move.b	ST_TAB(a1,d7.w),d1
	move.b	d7,0(a3,d1.w)		; downwards: the first one written last
	subq.w	#1,d7
	bne.b	mhs_r
	clr.b	(a3)			; value 0: colour 0 alone
	move.l	a1,a0
	bsr.b	mono_tab2
mhs_da:	move.l	a1,a0
	movem.l	(sp)+,d0-d1/d7/a1-a4
	rts

; mono_tab2 -- the pattern bits (ST_TAB2) of the set a0 from ST_TAB and
; ST_MUSTER, for St_block's eight points at a time (st_acht_m): per colour
; a long with bit 0 of its pattern at bit 17, bit 1 at bit 16, bit 2 at
; bit 1, bit 3 at bit 0.  Shifted left by two per point, eight points give
; the upper mono row in the high word and the lower in the low word.
; Changes d0/d1/d7/a4.
mono_tab2:
	move.l	a1,-(sp)
	lea	ST_MUSTER(a0),a1
	lea	ST_TAB2(a0),a4
	moveq	#0,d7
mt2_c:	moveq	#0,d0
	move.b	ST_TAB(a0,d7.w),d0
	move.b	0(a1,d0.w),d0		; the pattern
	moveq	#0,d1
	btst	#0,d0
	beq.b	mt2_0
	bset	#17,d1
mt2_0:	btst	#1,d0
	beq.b	mt2_1
	bset	#16,d1
mt2_1:	btst	#2,d0
	beq.b	mt2_2
	bset	#1,d1
mt2_2:	btst	#3,d0
	beq.b	mt2_3
	bset	#0,d1
mt2_3:	move.l	d1,(a4)+
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	mt2_c
	move.l	(sp)+,a1
	rts

; mono_patterns -- mono_pat: colour 0..31 -> pattern, of the entry a5;
; mono_sky_p = the sky's pattern, -1 none.  Changes d0-d7/a0-a4.
mono_patterns:
	move.w	#256,mono_gain		; the sky's level: not stretched
	; ---- colours 1..31 by brightness: words brightness*256 + colour ----
	lea	mono_sort,a2
	move.l	a2,a0			; the end of the sorted ones
	moveq	#1,d7
mp_c1:	move.w	d7,d1
	add.w	d1,d1
	move.w	SE_KEY(a5,d1.w),d1
	and.w	#$0FFF,d1
	bsr	mono_luma		; d1 = 3R+6G+B
	lsl.w	#8,d1
	or.w	d7,d1
	move.l	a0,a1			; insert: brighter ones one up
mp_c2:	cmpa.l	a2,a1
	beq.b	mp_c3
	cmp.w	-2(a1),d1
	bcc.b	mp_c3
	move.w	-2(a1),(a1)
	subq.l	#2,a1
	bra.b	mp_c2
mp_c3:	move.w	d1,(a1)
	addq.l	#2,a0
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	mp_c1
	; ---- each level's turn from its first pattern ----
	lea	mono_turn,a1
	moveq	#8-1,d0
mp_p1:	clr.b	(a1)+
	dbf	d0,mp_p1
	lea	mono_turn,a1
	lea	mono_var,a3
	lea	mono_levels,a4
	; ---- the sky's pattern: d6, -1 none ----
	moveq	#-1,d6
	tst.l	sky_pal
	beq.b	mp_k
	move.w	sky_farbe,d0
	beq.b	mp_k
	add.w	d0,d0
	move.w	SE_KEY(a5,d0.w),d1
	and.w	#$0FFF,d1
	bsr	mono_level		; d0 = level
	moveq	#0,d1
	move.b	0(a4,d0.w),d1		; the level's first place
	bne.b	mp_k1
	moveq	#1,d1			; black: one point
mp_k1:	moveq	#0,d6
	move.b	0(a3,d1.w),d6
mp_k:	move.w	d6,mono_sky_p
	bsr	mono_strecken		; mono_gain for the colours
	; ---- the UI ramp: 26..31 each near Main_pal's in brightness ----
	sf	mono_ui
	lea	Main_pal+26*2,a0
	moveq	#26,d7
mp_u1:	move.w	(a0)+,d1
	and.w	#$0FFF,d1
	bsr	mono_luma		; d1 = Main_pal's brightness
	move.w	d1,d5
	move.w	d7,d1
	add.w	d1,d1
	move.w	SE_KEY(a5,d1.w),d1
	and.w	#$0FFF,d1
	bsr	mono_luma		; d1 = this palette's
	sub.w	d5,d1
	bpl.b	mp_u2
	neg.w	d1
mp_u2:	cmp.w	#MONO_UI_NEAR,d1
	bhi.b	mp_u3			; not a UI ramp: computed patterns
	addq.w	#1,d7
	cmp.w	#32,d7
	bcs.b	mp_u1
	st	mono_ui
mp_u3:
	; ---- the table: colour -> pattern, in the order of brightness ----
	lea	mono_pat,a0
	clr.b	(a0)			; colour 0: pattern 0
	moveq	#31-1,d7
mp_r:	moveq	#0,d4
	move.b	1(a2),d4		; the colour
	addq.l	#2,a2
	tst.w	d6
	bmi.b	mp_r0
	cmp.w	sky_farbe,d4
	bne.b	mp_r0
	move.b	d6,0(a0,d4.w)		; the sky: its own
	bra	mp_r_n
mp_r0:	tst.b	mono_ui
	beq.b	mp_r4
	cmp.w	#26,d4
	bcs.b	mp_r4
	move.w	d4,d1			; the UI ramp: a fixed pattern
	sub.w	#26,d1
	lsl.w	#2,d1
	move.l	#MONO_UI_PAT,d5
	lsr.l	d1,d5
	and.w	#15,d5
	cmp.w	d6,d5
	bne.b	mp_u4
	move.l	#MONO_UI_ALT,d5		; the sky's: the alternative
	lsr.l	d1,d5
	and.w	#15,d5
mp_u4:	move.b	d5,0(a0,d4.w)
	bra.b	mp_r_n
mp_r4:	move.w	d4,d1
	add.w	d1,d1
	move.w	SE_KEY(a5,d1.w),d1
	and.w	#$0FFF,d1
	bsr	mono_level		; d0 = level
	moveq	#0,d1
	move.b	0(a4,d0.w),d1		; the level's first place
	moveq	#0,d3
	move.b	0(a1,d0.w),d3		; its turn
mp_r1:	move.w	d1,d2
	add.w	d3,d2
	moveq	#0,d5
	move.b	0(a3,d2.w),d5		; the pattern in turn
	addq.b	#1,d3
	cmp.b	mono_level_n-mono_levels(a4,d0.w),d3
	bcs.b	mp_r2
	moveq	#0,d3
mp_r2:	cmp.w	d6,d5
	bne.b	mp_r3			; not the sky's
	cmp.b	#1,mono_level_n-mono_levels(a4,d0.w)
	bne.b	mp_r1			; the next of the level
	move.b	-1(a3,d1.w),d5		; its only one: the darker neighbour
mp_r3:	move.b	d3,0(a1,d0.w)
	move.b	d5,0(a0,d4.w)
mp_r_n:	dbf	d7,mp_r
	rts

; mono_strecken -- the stretch of the entry a5: mono_gain = 256*150 / the
; brightest of colours 1..25, at most MONO_GAIN_MAX.  For the walls'
; patterns and for floor and ceiling (MONO_FLOOR.S).  Changes d0-d3/d5/d7.
mono_strecken:
	moveq	#0,d5			; the brightest so far
	moveq	#1,d7
mp_g1:	move.w	d7,d1
	add.w	d1,d1
	move.w	SE_KEY(a5,d1.w),d1
	and.w	#$0FFF,d1
	bsr	mono_luma		; d1 = 3R+6G+B
	cmp.w	d5,d1
	bls.b	mp_g2
	move.w	d1,d5
mp_g2:	addq.w	#1,d7
	cmp.w	#26,d7
	bcs.b	mp_g1
	move.w	#MONO_GAIN_MAX,d0
	cmp.w	#150*256/MONO_GAIN_MAX,d5
	bls.b	mp_g3			; dark, or all black: the most
	move.l	#150*256,d0
	divu.w	d5,d0			; at least 256: 150 is the brightest
mp_g3:	move.w	d0,mono_gain
	rts

; mono_hand -- the hand patterns (tools/mono_patterns.txt, behind the
; entries of STPAL.DAT): for a palette exactly as the file holds it (full
; light; dimmed or faded it keeps the computed patterns), each colour whose
; row byte is not $FF takes that pattern.  IN: a5 = the entry.  Changes
; mono_pat, d0/d7/a0-a3.
mono_hand:
	move.w	stp_anzahl,d7
	beq.b	mh_x			; no file
	move.w	d7,d0
	mulu.w	#STP_GROESSE,d0
	lea	stp_puffer+STP_KOPF,a0	; the entries
	lea	0(a0,d0.l),a2		; behind them
	cmp.l	#'MON1',(a2)
	bne.b	mh_x			; no hand patterns
	cmp.w	4(a2),d7
	bne.b	mh_x
	cmp.w	#STM_ZEILE,6(a2)
	bne.b	mh_x
	lea	STM_KOPF(a2),a3		; the rows
	lea	SE_KEY(a5),a1
	subq.w	#1,d7
mh_g:	jsr	St_gleich		; ST_SETS.S: Z = the same palette
	beq.b	mh_da
	lea	STP_GROESSE(a0),a0
	lea	STM_ZEILE(a3),a3
	dbf	d7,mh_g
mh_x:	rts
mh_da:	lea	mono_pat+1,a0		; colours 1..31
	addq.l	#1,a3
	moveq	#31-1,d7
mh_c:	move.b	(a3)+,d0
	cmp.b	#$FF,d0
	beq.b	mh_n
	move.b	d0,(a0)
mh_n:	addq.l	#1,a0
	dbf	d7,mh_c
	rts

; mono_level -- the level of a colour, its brightness stretched by
; mono_gain.  IN: d1.w = $0RGB.  OUT: d0.w = level: 0 black, 1 one
; point, 2 two grey, 3 two rows, 4 two columns, 5 three, 6 white.
; Changes d1-d3.
mono_level:
	movem.l	d4-d5,-(sp)
	move.w	d1,d5			; the colour
	bsr	mono_luma		; d1 = 3R+6G+B
	mulu.w	mono_gain,d1		; stretched (mono_patterns)
	lsr.l	#8,d1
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

; The levels by brightness 3R+6G+B (0..150), below each bound; and the
; hue's spread for a texture.
MONO_BLACK	= 30			; black ($333 is 30, $222 is 20)
MONO_ONE	= 55			; one point of four (60 until 2026-12-18; the user:
				; Thalion's UI grey $665, 59, now two points)
MONO_TWO	= 90			; two
MONO_THREE	= 115			; three; from here white
MONO_HUE	= 6			; max-min of R, G, B: a hue, not grey
MONO_GAIN_MAX	= 512			; the stretch at most 2 (mono_gain, 256 = 1)

; The UI ramp (the user, 2026-12-19: "ui rampe ueberall (erstmal) gleich").
; Thalion tints colours 26..31 per palette (Spannenberg $ACC, the inventory's
; Main_pal $CCB); in mono a tint is lost and only a step of the patterns
; stays, so the frame changed from screen to screen.  A palette whose 26..31
; are each within MONO_UI_NEAR of Main_pal's brightness (the game's UI
; ramps: at most 12 off; picture and combat background ramps: 26 and more)
; takes for them the patterns Main_pal's own set gives, one nibble a colour
; from 26 up: black, one point (8), the chequer (9, then 6), three points (11),
; white.  Where the sky has one of them, MONO_UI_ALT (chequer 6 for both, three
; points 11).  DEVIATION (goal 2) D1
MONO_UI_NEAR	= 16
MONO_UI_PAT	= $00FB6980
MONO_UI_ALT	= $00BB6680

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
mono_bits:				; pattern -> its points
	dc.b	0,1,1,2,1,2,2,3,1,2,2,3,2,3,3,4
	even

; mono_zeiger_tab2 -- the pointer's patterns for St_zeiger_bilder, the same
; under every palette and light (D1; the user, 2026-12-18: "heller Koerper").
; Thalion's pointer values 2..7 are colours 26..31: 2 (the outline) black,
; 3 a chequer, 4 and 5 three points, 6 and 7 white.  In mono_tab2's form
; (pattern bit 0 at bit 17, 1 at 16, 2 at 1, 3 at 0), then a word in
; ST_GEN's place: St_block's memo keys on the table's address and that word.
	cnop	0,4
mono_zeiger_tab2:
	dcb.l	27,0			; colours 0..26
	dc.l	$00010002		; 27: pattern 6, chequer
	dc.l	$00010003		; 28: pattern 14, three points
	dc.l	$00010003		; 29: pattern 14
	dc.l	$00030003		; 30: pattern 15, white
	dc.l	$00030003		; 31: pattern 15
	IFNE	*-mono_zeiger_tab2-(ST_GEN-ST_TAB2)
	FAIL	"mono_zeiger_tab2: ST_GEN's word must follow the 32 longs"
	ENDC
	dc.w	0			; ST_GEN: built once, never again

	SECTION	Fast_BSS,bss
mono_sort:	ds.w	31		; colours by brightness
mono_sky_p:	ds.w	1		; the sky's pattern, -1 none
mono_gain:	ds.w	1		; the stretch of this set, 256 = 1
mono_turn:	ds.b	8		; each level's next pattern
mono_pat:	ds.b	32		; colour -> pattern
mono_pv:	ds.b	16		; pattern -> value ($FF none)
mono_ui:	ds.b	1		; -1: 26..31 are a UI ramp (MONO_UI_PAT)
	even
mono_hs_von:	ds.l	1		; mono_hilfs_satz: the set it was built from
mono_hs_gen:	ds.w	1		; and that one's ST_GEN
	cnop	0,4
mono_hs:	ds.b	SE_S+ST_SUB	; key and set for a dummy screen
	SECTION	Program,code
