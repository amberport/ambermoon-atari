; HULL/TT.S -- everything that talks to the TT's screen and palette
;
; Owner: main (CLAUDE.md, sessions).  The TT build only (tools/build_tt.sh,
; -DZIEL_TT=1); engine.s includes it instead of FALCON.S, right behind
; FALCON_LIB.S.  The goal (user, 2026-12-02): the TT with 256 colours, the
; music through the YM.
;
; **What the TT shares with the Falcon.**  TT low is 320 pixels wide with
; 256 colours from 4096 and eight interleaved planes, the Falcon's screen
; format.  So the Falcon's drawing library draws it unchanged
; (FALCON_LIB.S, colour banks: the bank is in the pixels, one palette per
; frame is enough, no raster interrupt).  The 68030 takes the Falcon's 3D
; path; TT-RAM as on a CT60.
;
; **What is new: 480 lines.**  TT low always shows 480 lines; it has no
; line doubling.  The library keeps drawing into its two screens of 200
; lines (Bildpuffer_anlegen, MAIN.S; in TT-RAM where there is some,
; SCREEN_RAM), and this file shows a line-doubled copy of the shown one,
; Schirm_vorn: 400 lines in the middle of the 480, 40 black lines above and
; below.  Two pictures in ST-RAM (the shifter reads only ST-RAM), the shown
; one (Tt_shown) and the hidden one (Tt_hidden):
;   * Anzeige_setzen (LIBRARY.S) calls Tt_new_front (SHOW_NEW_FRONT): the
;     new Schirm_vorn whole into the hidden picture, then the two change
;     places, then Basis_setzen shows it (SHOWN_BASE, SHOWN_ROWS).
;   * The pointer moves in Schirm_vorn every frame (Zeiger_nachfuehren);
;     Tt_spot (SHOWN_SPOT) copies the spot's lines into the shown picture.
;   * Thalion's code sometimes draws into the shown screen (Work_screen =
;     Schirm_vorn).  Zeichenliste notes that (SHOWN_DRAWN), and Tt_vbl
;     copies the whole screen into the shown picture, every frame until
;     the drawing has moved elsewhere.
; The hooks are in vorspann.i ("The TT"), empty on the Falcon and the ST.
;
; **The palette.**  256 words from $FFFF8400, $0RGB with four plain bits
; per component, the Amiga's format; only the ST registers at $FFFF8240
; take the STE's bit order (Hatari, video.c, converts from there to the
; TT registers).  Thalion's Amiga values go in unchanged, so the colours
; are the Amiga's exactly.  Colours_write puts them into a shadow, Tt_vbl
; writes the shadow at the start of the next frame (MACHINE_VBL, first in
; Bibliothek_vbl), in the border.

EsetShift	equ	80		; XBIOS: TT shifter mode, returns the old
EgetShift	equ	81		; XBIOS: TT shifter mode
TT_LOW		equ	$0700		; 320x480, 256 colours (mode bits 10-8 = 7)
TT_PAL		equ	$FFFF8400	; 256 words
TT_ROW		equ	SCRROW		; 320 bytes a line, as our screens
TT_LINES	equ	480
TT_TOP		equ	(TT_LINES-2*SCRH)/2	; 40 black lines above our 400
TT_EDGE		equ	2*SCHIRM_RAND	; lines above and below for the shake
TT_BLOCK	equ	TT_ROW*(TT_LINES+2*TT_EDGE)	; one picture with its edge

	SECTION	Program,code

; ***************************************************************************
; Enter_supervisor, Leave_supervisor -- as in FALCON.S.
; ***************************************************************************
Enter_supervisor:
	clr.l	-(sp)
	move.w	#Super,-(sp)
	Gemdos
	addq.l	#6,sp
	move.l	d0,oldssp(a5)
	rts

Leave_supervisor:
	move.l	oldssp(a5),-(sp)
	move.w	#Super,-(sp)
	Gemdos
	addq.l	#6,sp
	rts

; ***************************************************************************
; Open_screen -- TT low, our pictures, the start palette.
;
; The desktop's mode and all 256 colours are saved first (Close_screen puts
; them back).  The pictures are shown before the mode changes, so TT low
; never shows the 32 KB of the desktop's screen and the memory behind it.
; Supervisor.  Changes d0-d2/a0-a2.
; ***************************************************************************
Open_screen:
	move.w	#EgetShift,-(sp)
	Xbios
	addq.l	#2,sp
	move.w	d0,oldmode(a5)
	pea	savepal			; 1024 bytes, 512 used
	move.w	#256,-(sp)
	clr.w	-(sp)
	move.w	#EgetPalette,-(sp)
	Xbios
	lea	10(sp),sp

; ---- the two pictures in ST-RAM, black ----
	move.l	#2*TT_BLOCK+256,d0
	moveq	#0,d1			; mode 0: ST-RAM, the shifter reads only that
	jsr	Mxalloc_or_Malloc
	tst.l	d0
	bne.b	.da
	jmp	Speicher_voll		; MAIN.S: message, key, end
.da:	move.l	d0,Tt_block
	add.l	#255,d0
	and.l	#-256,d0
	move.l	d0,a0
	move.l	#(2*TT_BLOCK)/4-1,d1
	moveq	#0,d0
.leeren:
	move.l	d0,(a0)+
	subq.l	#1,d1
	bpl.b	.leeren
	suba.l	#2*TT_BLOCK,a0
	lea	TT_EDGE*TT_ROW(a0),a0
	move.l	a0,Tt_shown
	adda.l	#TT_BLOCK,a0
	move.l	a0,Tt_hidden
	sf	Tt_front_drawn
	sf	Tt_busy

	pea	cursoff(pc)
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp

	move.w	#Physbase,-(sp)
	Xbios
	addq.l	#2,sp
	move.l	d0,p_tos(a5)		; for the way back

; ---- our picture first, then TT low ----
; Setscreen leaves the address in screenpt, and TOS's VBL sets the base from
; there; after a frame screenpt is cleared, from then on only the library
; sets the base (Basis_setzen), as in FALCON.S.
	move.w	#-1,-(sp)
	move.l	Tt_shown,-(sp)
	move.l	#-1,-(sp)
	move.w	#Setscreen,-(sp)
	Xbios
	lea	12(sp),sp
	move.w	#Vsync,-(sp)
	Xbios
	addq.l	#2,sp
	clr.l	screenpt.w
	move.w	#TT_LOW,-(sp)
	move.w	#EsetShift,-(sp)
	Xbios
	addq.l	#4,sp

; ---- the palette: black, then the start colours ----
	lea	Tt_pal,a0
	move.w	#256/2-1,d0
.schwarz:
	clr.l	(a0)+
	dbf	d0,.schwarz
	bsr	Tt_pal_out
	bsr	Palette_anfang		; FALCON_LIB.S: Main_pal in bank 2
	st	Schirme_an
	st	Schirm_offen
	rts

; ***************************************************************************
; Close_screen -- the desktop's mode, screen and colours back.
;
; Only once and only after Open_screen (Schirm_offen), as in FALCON.S.  In
; the emergency exit (Im_notausgang) no GEMDOS: TOS frees the memory itself.
; ***************************************************************************
Close_screen:
	tst.b	Schirm_offen
	bne.b	.offen
	rts
.offen:
	sf	Schirm_offen
	sf	Schirme_an		; our VBL stops setting the base
	move.w	oldmode(a5),-(sp)
	move.w	#EsetShift,-(sp)
	Xbios
	addq.l	#4,sp
	move.w	#-1,-(sp)
	move.l	p_tos(a5),-(sp)
	move.l	#-1,-(sp)
	move.w	#Setscreen,-(sp)
	Xbios
	lea	12(sp),sp
	move.w	#Vsync,-(sp)
	Xbios
	addq.l	#2,sp
	pea	savepal
	move.w	#256,-(sp)
	clr.w	-(sp)
	move.w	#EsetPalette,-(sp)
	Xbios
	lea	10(sp),sp
	clr.l	Tt_shown
	tst.b	Im_notausgang
	bne.b	.ohne_gemdos
	move.l	Tt_block,d0
	beq.b	.bild_frei
	move.l	d0,-(sp)
	move.w	#Mfree,-(sp)
	Gemdos
	addq.l	#6,sp
	clr.l	Tt_block
.bild_frei:
	move.l	p_scrr(a5),d0		; the two screens (Bildpuffer_anlegen)
	beq.b	.schirme_frei
	move.l	d0,-(sp)
	move.w	#Mfree,-(sp)
	Gemdos
	addq.l	#6,sp
	clr.l	p_scrr(a5)
.schirme_frei:
	pea	curson(pc)
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
.ohne_gemdos:
	rts

; ***************************************************************************
; Tt_new_front -- Schirm_vorn is new: into the hidden picture, which then
; becomes the shown one (SHOW_NEW_FRONT in Anzeige_setzen, before the base
; is written).  All registers stay.
; ***************************************************************************
Tt_new_front:
	tst.l	Tt_shown
	beq.b	.aus
	movem.l	d0-d7/a0-a6,-(sp)
	st	Tt_busy			; Tt_vbl keeps off the pictures meanwhile
	move.l	Schirm_vorn,a0
	move.l	Tt_hidden,a1
	lea	TT_TOP*TT_ROW(a1),a1
	move.w	#SCRH-1,d7
	bsr.b	Tt_lines
	move.l	Tt_shown,d0
	move.l	Tt_hidden,Tt_shown
	move.l	d0,Tt_hidden
	sf	Tt_front_drawn		; the new picture holds all of it
	sf	Tt_busy
	movem.l	(sp)+,d0-d7/a0-a6
.aus:	rts

; ***************************************************************************
; Tt_lines -- d7.w + 1 screen lines from a0 into a1, each line twice.
; a0 and a1 advance.  Changes d0-d7/a2-a5.
; ***************************************************************************
Tt_lines:
.zeile:	moveq	#TT_ROW/40-1,d6
.stueck:
	movem.l	(a0)+,d0-d5/a2-a5	; 40 bytes
	movem.l	d0-d5/a2-a5,(a1)
	movem.l	d0-d5/a2-a5,TT_ROW(a1)
	lea	40(a1),a1
	dbf	d6,.stueck
	lea	TT_ROW(a1),a1		; over the second line of the pair
	dbf	d7,.zeile
	rts

; ***************************************************************************
; Tt_spot -- the pointer spot at the corner d0.w = x, d1.w = y changed in
; Schirm_vorn (SHOWN_SPOT in Zeiger_nachfuehren): its lines and two blocks
; into the shown picture.  Placed as Fleck_lage places it.  All registers
; stay.
; ***************************************************************************
	IFNE	MPTR_W-16
	fail	"Tt_spot copies two blocks: a pointer 16 pixels wide"
	ENDC
Tt_spot:
	tst.l	Tt_shown
	beq.b	.aus
	movem.l	d0-d7/a0-a2,-(sp)
	jsr	Fleck_lage		; LIBRARY.S: d2 = first block, d3 = line
	move.l	Schirm_vorn,a0
	move.l	Tt_shown,a1
	lea	TT_TOP*TT_ROW(a1),a1
	mulu.w	#TT_ROW,d3
	add.l	d3,a0
	add.l	d3,a1
	add.l	d3,a1			; two lines on the monitor per line
	mulu.w	#TROW,d2
	add.l	d2,a0
	add.l	d2,a1
	moveq	#MPTR_H-1,d0
.zeile:	movem.l	(a0),d1-d7/a2		; two blocks of eight planes
	movem.l	d1-d7/a2,(a1)
	movem.l	d1-d7/a2,TT_ROW(a1)
	lea	TT_ROW(a0),a0
	lea	2*TT_ROW(a1),a1
	dbf	d0,.zeile
	movem.l	(sp)+,d0-d7/a0-a2
.aus:	rts

; ***************************************************************************
; Tt_vbl -- first thing in Bibliothek_vbl (MACHINE_VBL), in the border:
; the palette shadow into the registers if it changed, and the whole shown
; screen into the shown picture if the library drew into it.
;
; The drawing note stays while Work_screen is still Schirm_vorn: a drawing
; that this frame catches half done is copied again next frame.  Not while
; Tt_new_front works on the pictures.  All registers stay.
; ***************************************************************************
Tt_vbl:
	tst.b	Tt_pal_new
	beq.b	.bild
	bsr.b	Tt_pal_out
.bild:	tst.b	Tt_front_drawn
	beq.b	.aus
	tst.b	Tt_busy
	bne.b	.aus
	tst.b	Schirme_an
	beq.b	.aus
	tst.l	Tt_shown
	beq.b	.aus
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	Work_screen,d0
	cmp.l	Schirm_vorn,d0
	beq.b	.noch			; still drawing there
	sf	Tt_front_drawn
.noch:	move.l	Schirm_vorn,a0
	move.l	Tt_shown,a1
	lea	TT_TOP*TT_ROW(a1),a1
	move.w	#SCRH-1,d7
	bsr	Tt_lines
	movem.l	(sp)+,d0-d7/a0-a6
.aus:	rts

; Tt_pal_out -- the shadow into the 256 registers.  All registers stay.
Tt_pal_out:
	movem.l	d0/a0-a1,-(sp)
	sf	Tt_pal_new
	lea	Tt_pal,a0
	lea	TT_PAL.w,a1
	move.w	#256/2-1,d0
.farbe:	move.l	(a0)+,(a1)+
	dbf	d0,.farbe
	movem.l	(sp)+,d0/a0-a1
	rts

; ***************************************************************************
; Colours_write -- d1.w colours from colour number d0.w on, a0 = as many
; Amiga words $0RGB: into the shadow, into the registers at the start of the
; next frame (Tt_vbl).  The TT side of the palette hook of FALCON_LIB.S
; (main's wish to Falcon Tempo, 2026-12-02).  All registers stay.
;
; Colours_vbl -- the same from inside the VBL (Drugged_FX): the colours go
; into the registers at once as well.  All registers stay.
; ***************************************************************************
Colours_write:
	movem.l	d0-d2/a0-a1,-(sp)
	lea	Tt_pal,a1
	add.w	d0,a1
	add.w	d0,a1
	subq.w	#1,d1
	bmi.b	.aus
.farbe:	move.w	(a0)+,d2
	and.w	#$0fff,d2
	move.w	d2,(a1)+
	dbf	d1,.farbe
	st	Tt_pal_new
.aus:	movem.l	(sp)+,d0-d2/a0-a1
	rts

Colours_vbl:
	bsr.b	Colours_write
	movem.l	d0-d1/a0-a1,-(sp)
	lea	Tt_pal,a0
	lea	TT_PAL.w,a1
	add.w	d0,a0
	add.w	d0,a0
	add.w	d0,a1
	add.w	d0,a1
	subq.w	#1,d1
	bmi.b	.aus
.farbe:	move.w	(a0)+,(a1)+
	dbf	d1,.farbe
.aus:	movem.l	(sp)+,d0-d1/a0-a1
	rts

; ***************************************************************************
; VT52 sequences for the text cursor.
; ***************************************************************************
cursoff: dc.b	27,'f',0
curson:	dc.b	27,'e',0
	even

	SECTION	Fast_BSS,bss
Tt_shown:	ds.l	1	; the shown picture, line 0 of its 480 (0: none)
Tt_hidden:	ds.l	1	; the other one
Tt_block:	ds.l	1	; both, unaligned, for Mfree
Tt_pal:		ds.w	256	; the palette shadow, register values
Tt_pal_new:	ds.b	1	; set: the shadow changed
Tt_front_drawn:	ds.b	1	; set: the library drew into Schirm_vorn
Tt_busy:	ds.b	1	; set: Tt_new_front works on the pictures
Schirm_offen:	ds.b	1	; set: Open_screen ran, Close_screen not yet
	even

	SECTION	Program,code
