; ***************************************************************************
; AMBERCFG.S -- AMBERCFG.PRG: the settings of AMBER.INF in a GEM dialog,
; then Ambermoon.
;
; Lies beside AMBER.TOS in ATARI\.  At the top the dialog shows Thalion's
; Ambermoon logo (below, "The logo"), or its title; below, the settings of
; AMBFILES\AMBER.INF.  A click on a value switches to the next one, and
; the line below explains it.  Start (Return) writes AMBER.INF if anything
; changed and starts AMBER.TOS from this folder with the line "C", so the
; loader leaves out the engine's start page (an older AMBER.TOS ignores
; the line); Info shows the system information; Quit ends without saving.
;
; **System information**, a second dialog over the first, until OK: the
; machine as it reports itself (cookies _MCH, _CPU, _FPU, the TOS header or
; EmuTOS's own version, the screen from the VDI and on the Falcon the
; monitor, the RAM: TT-RAM or Fast RAM from ramvalid/ramtop, else Alt-RAM
; free from Mxalloc) in two columns; below a rule the build and the game
; files from AMBFILES\BUILD.TXT, whether AMBFILES\MUSIK_YM.BIN is there,
; and whether the port draws floor and ceiling textured in 3D on this
; machine (from the 68020 on).
;
; **The logo** is built in from build/ambercfg_logo.bin (tools/ambercfg/
; logo.py, out of Thalion's intro in the build's game files: half size,
; black and white; assembled with LOGO only when the file was written).  A
; G_USERDEF object draws it (logo_draw) with vrt_cpyfm in black on white,
; like the dialog's text, on every screen whose pixels are nearly square or
; two to one; "Settings" stands under it.  Elsewhere the title.
;
; **Snow** (user, 2026-12-22): behind the logo the file holds the same logo
; in a winter night over a small house with a light in its window (snow.py:
; 272 x 54 pixels, white on black).  A click on the logo makes it snow
; there for a while, until a key or the next click;
; the small flakes stay lying on the letters, the trees and the ground.
; In December by the machine's clock the winter picture
; stands all the time, "Merry Christmas!" under "Settings"; a machine
; without a battery-backed clock does not get it (season_read).  The snow is put together in memory
; and copied in one piece, nothing flickers and nothing but the logo's
; place is drawn to.
;
; **The settings** come from shared/SETTINGS.S, assembled with
; SETTINGS_HELP: the keys and values from set_table, the defaults on the
; Falcon and on the ST, the machines, the title and the explanations from
; set_help, the current values from Settings_read.  The explanation of this
; machine's default value says "(default)".  This program knows no key of
; its own, with one exception: on the ST, MUSIC shows only OFF and YM,
; because the ST plays YM for every value but OFF.  Switched on there, it
; writes the value the file had, else the Falcon's default, not YM, so
; that the Falcon, which reads the same file, keeps its music.
;
; **MUSIC on the Falcon and on the TT** shows OFF, AMIGA and YM.  DSP and CPU both play
; Thalion's Amiga music and differ only in who mixes it; the DSP does it
; well and costs the processor about half as much, so AMIGA writes DSP,
; "Amiga music, DSP mixes (default)".  A file with CPU, set by hand, shows
; AMIGA with "Amiga music, CPU mixes" and keeps CPU while the value goes
; round (amiga, K_AMI).  CPU stays a value of AMBER.INF.  The TT has no
; DSP: its processor mixes Thalion's music on the STE/TT DMA sound, so the
; text there is always "Amiga music, CPU mixes", AMIGA is the default, and
; DSP and CPU in the file both mean the processor; the file keeps what it
; had (DSP, as the Falcon reads the same file), else AMIGA writes DSP.
;
; **The game variant** (VARIANT, Falcon and TT): its value OWN shows as
; this machine's name, FALCON or TT, with that machine's explanation
; (own_text); the file keeps OWN, as one AMBER.INF serves every machine.  On the Falcon or the TT with ST the ST's programs run
; and play YM, so MUSIC then shows only OFF and YM, as on the ST, and keeps
; the Falcon's value for the way back.  The key is found by its name; with
; another set_table (no VARIANT) the dialog works as before.
;
; Only the keys for this machine are shown (set_help's SET_FOR_*: BOTH
; every machine, FALCON the Falcon, ST the ST family, FALCON_TT the Falcon
; and the TT; any other machines value hides a key everywhere); the others
; keep their value.  The TT is a machine of its own for that; otherwise it
; goes with the ST: the ST's defaults, except MUSIC, which is the Falcon's
; (AMIGA).  A missing line or a value the table does not know shows this
; machine's default, and Start then writes the file, so that every key
; stands in it.
;
; **Saving** writes the whole file anew from the template tools/amber.inf,
; built in, with its comments: in each KEY= line the value is put in and
; the comment kept in its column where the value leaves room.  The user's
; own comments, unknown keys and unknown values are lost.
;
; GEM without a resource file: both object trees are built in code and
; converted by rsrc_obfix.  The information rows and the explanations are
; G_TEXT in the small system font (6 x 6), 8 pixels a line where the
; system font is taller.  38 characters wide; what the desk leaves free
; goes between the keys, at most two lines each.  68000 only; TOS 1.00
; to 4.0x (no cookie jar: an ST, 68000).
; Build: sh tools/ambercfg/build.sh -> build/AMBERCFG.PRG.
; ***************************************************************************

Pterm0		equ	0
Tgetdate	equ	$2A
Fcreate		equ	$3C
Fopen		equ	$3D
Fclose		equ	$3E
Fread		equ	$3F
Fwrite		equ	$40
Mxalloc		equ	$44
Malloc		equ	$48
Mshrink		equ	$4A
Pexec		equ	$4B
Sversion	equ	$30
Supexec		equ	38		; XBIOS
VgetMonitor	equ	89		; XBIOS, Falcon
Random		equ	17		; XBIOS
Vsync		equ	37		; XBIOS

_hz_200		equ	$4BA
_sysbase	equ	$4F2
phystop		equ	$42E
p_cookies	equ	$5A0
ramtop		equ	$5A4
ramvalid	equ	$5A8
RAMMAGIC	equ	$1357BD13

MCH_TT		equ	2		; high word of _MCH
MCH_FALCON	equ	3

; GEM objects
OB_SIZE		equ	24
G_BOX		equ	20
G_TEXT		equ	21
G_USERDEF	equ	24
G_BUTTON	equ	26
G_STRING	equ	28
SELECTABLE	equ	1
DEFAULT		equ	2
EXIT		equ	4
LASTOB		equ	32
TOUCHEXIT	equ	64
SELECTED	equ	1
OUTLINED	equ	16
ROOT_SPEC	equ	$00021100	; border 2 inside, black, white inside
RULE_SPEC	equ	$00001171	; no border, solid black
TE_SIZE		equ	28		; TEDINFO
TE_SMALL	equ	5		; te_font: the small system font
TE_COLOR	equ	$1100		; black text, transparent, hollow
SMALL_H		equ	8		; a small line, in pixels

DLG_W		equ	38		; the dialog, in characters
T_TITLE_LEN	equ	18		; "Ambermoon settings", "System information"
T_SUB_LEN	equ	16		; "Settings", "Merry Christmas!"
OBJ_MAX		equ	40
INFO_MAX	equ	9
TED_MAX		equ	INFO_MAX+KEY_MAX
ROW_LEN		equ	48		; an info row in the small font, with the null
C_VAL1		equ	9		; its columns: label, value, label, value
C_LAB2		equ	24
C_VAL2		equ	32
VAL_MAX		equ	36		; longest value in the second column of one

; The logo (tools/ambercfg/logo.py, built into build/ambercfg_logo.bin):
; width, height, words a line, one plane in standard form.
LOGO_W		equ	131
LOGO_H		equ	44
LOGO_WD		equ	9
LOGO_PLANE	equ	LOGO_WD*2*LOGO_H	; bytes of it

; The winter picture behind it (snow.py): width, height, then three planes:
; the white pixels, what snow stays on, the lit window (GLOW_WD x GLOW_H).
PAN_W		equ	272
PAN_H		equ	54
PAN_WD		equ	17
PAN_PLANE	equ	PAN_WD*2*PAN_H
PAN_LX		equ	71		; the logo in it
PAN_LY		equ	9
CUT_AT		equ	4		; the part shown where every column is
CUT_WD		equ	9		; drawn twice: first word, words
GLOW_X		equ	178		; the house's window in it
GLOW_Y		equ	45
GLOW_W		equ	7
GLOW_H		equ	5
GLOW_WD		equ	1

FLAKES		equ	60		; on the whole picture
FLAKES_CUT	equ	34		; on the part
SNOW_STEP	equ	10		; a picture takes 1/20 s, in 1/200 s; more
					; on an ST
SNOW_TIME	equ	300		; one snowfall, in such steps
SNOW_LAST	equ	110		; no new flakes in the last ones
FL_X		equ	0		; a flake: x and y in 1/16 pixels, its
FL_Y		equ	2		; fall per picture, not 0: a big one
FL_V		equ	4
FL_BIG		equ	6
FL_SIZE		equ	8
FL_GONE		equ	$7000		; FL_Y: none any more

; MFDB
FD_ADDR		equ	0
FD_W		equ	4
FD_H		equ	6
FD_WD		equ	8
FD_STAND	equ	10
FD_PLANES	equ	12
FD_SIZE		equ	20
BUILD_MAX	equ	256		; bytes of BUILD.TXT that are read
OUT_MAX		equ	4096		; the file written

; One record per key of set_table
K_NAME		equ	0		; l: the key in set_table
K_VALS		equ	4		; l: its first value
K_HELP		equ	8		; l: the title in set_help, the texts behind
K_N		equ	12		; w: number of values
K_CUR		equ	14		; w: current value
K_DEF		equ	16		; w: the default on this machine
K_FOR		equ	18		; w: SET_FOR_*
K_SHOWN		equ	20		; w: not 0: in the dialog
K_STMUS		equ	22		; w: not 0: MUSIC on the ST
K_KEEP		equ	24		; w: MUSIC on the ST: the value when on
K_AMI		equ	26		; w: not 0: MUSIC on the Falcon, the value
					; AMIGA writes (SET_DSP, or SET_CPU)
K_BTN		equ	28		; w: object of the value
K_EXP		equ	30		; w: object of the explanation
K_TEXT		equ	32		; the explanation shown, EXP_W and a null
K_SIZE		equ	K_TEXT+EXP_W+2
EXP_W		equ	34		; the explanation's width, in characters
KEY_MAX		equ	8

	SECTION	text,code

start:	move.l	4(sp),a0		; the basepage
	lea	stack_end,sp
	move.l	$0C(a0),d0		; text, data, bss and the basepage
	add.l	$14(a0),d0
	add.l	$1C(a0),d0
	add.l	#$100,d0
	move.l	d0,-(sp)		; Mshrink(0, basepage, size)
	move.l	a0,-(sp)
	clr.w	-(sp)
	move.w	#Mshrink,-(sp)
	trap	#1
	lea	12(sp),sp

	move.w	#10,d0			; appl_init
	bsr	aes
	tst.w	d0
	bmi	term
	move.w	#77,d0			; graf_handle
	bsr	aes
	move.w	d0,vdi_handle
	move.w	int_out+4,char_h
	clr.w	d0			; ARROW
	bsr	mouse
	bsr	vdi_open

	bsr	machine_read
	move.w	info_n,hw_n
	bsr	build_read
	lea	inf_name,a0
	jsr	Settings_read
	bsr	keys_read
	bsr	keys_link
	bsr	season_read
	bsr	logo_prepare
	bsr	tree_make
	bsr	info_make
	bsr	dialog			; d0: 0 Quit, 1 Start
	tst.w	d0
	beq.s	.quit

	move.w	#256,d0			; M_OFF
	bsr	mouse
	moveq	#3,d0			; v_enter_cur: the screen to the TOS program
	bsr	vdi_esc
	clr.l	-(sp)			; Pexec(0, AMBER.TOS, "C", parent's environment)
	pea	cmd_line
	pea	amber_name
	clr.w	-(sp)
	move.w	#Pexec,-(sp)
	trap	#1
	lea	16(sp),sp
	moveq	#2,d0			; v_exit_cur
	bsr	vdi_esc
	move.w	#257,d0			; M_ON
	bsr	mouse
.quit:	bsr	vdi_close
	move.w	#19,d0			; appl_exit
	bsr	aes
term:	move.w	#Pterm0,-(sp)
	trap	#1

; ---------------------------------------------------------------------------
; dialog -- show the tree, until Start or Quit.  d0 = 1 Start, 0 Quit.
dialog:
	movem.l	d1-d7/a0-a6,-(sp)
	move.w	#1,int_in		; wind_update(BEG_UPDATE)
	move.w	#107,d0
	bsr	aes
	move.l	#objs,tree
	lea	dlg_rect,a0
	bsr	center
	clr.w	d0			; form_dial(FMD_START)
	bsr	dial
.draw:	lea	dlg_rect,a0
	bsr	draw
	IFD	SNOWTEST
	bsr	snow			; a test build: as if clicked at once
	ENDC
.loop:	clr.w	int_in			; form_do(tree, no edit field)
	move.l	#objs,addr_in
	move.w	#50,d0
	bsr	aes
	and.w	#$7FFF,d0		; without the double click
	cmp.w	obj_start,d0
	beq.s	.start
	cmp.w	obj_quit,d0
	beq.s	.quit
	cmp.w	obj_info,d0
	beq.s	.info
	tst.b	logo_ok
	beq.s	.key
	cmp.w	obj_logo,d0
	bne.s	.key
	bsr	snow
	bra.s	.loop
.key:	bsr	key_click
	bra.s	.loop
.info:	bsr	info_dialog
	move.w	obj_info,d0
	bra.s	.back
.start:	bsr	start_check		; d0 = 0: go
	beq.s	.go
	move.w	obj_start,d0
.back:	mulu	#OB_SIZE,d0		; back: the button no longer selected
	lea	objs,a0
	and.w	#~SELECTED,10(a0,d0.l)
	bra	.draw
.go:	moveq	#1,d7
	bra.s	.end
.quit:	moveq	#0,d7
.end:	moveq	#3,d0			; form_dial(FMD_FINISH)
	lea	dlg_rect,a0
	bsr	dial
	clr.w	int_in			; wind_update(END_UPDATE)
	move.w	#107,d0
	bsr	aes
	move.w	d7,d0
	movem.l	(sp)+,d1-d7/a0-a6
	rts

; info_dialog -- the system information over the dialog, until OK.  Then
; the dialog drawn again where it was covered.
info_dialog:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	#iobjs,tree
	lea	info_rect,a0
	bsr	center
	lea	info_rect,a0
	bsr	draw
	clr.w	int_in			; form_do
	move.l	#iobjs,addr_in
	move.w	#50,d0
	bsr	aes
	move.w	obj_ok,d0		; OK no longer selected, for next time
	mulu	#OB_SIZE,d0
	lea	iobjs,a0
	and.w	#~SELECTED,10(a0,d0.l)
	move.l	#objs,tree
	lea	info_rect,a0		; inside the dialog: draw that over it
	lea	dlg_rect,a1
	move.w	(a0),d0
	cmp.w	(a1),d0
	blt.s	.out
	move.w	2(a0),d0
	cmp.w	2(a1),d0
	blt.s	.out
	move.w	(a0),d0
	add.w	4(a0),d0
	move.w	(a1),d1
	add.w	4(a1),d1
	cmp.w	d1,d0
	bgt.s	.out
	move.w	2(a0),d0
	add.w	6(a0),d0
	move.w	2(a1),d1
	add.w	6(a1),d1
	cmp.w	d1,d0
	bgt.s	.out
	bsr	draw			; a0: the information's rectangle
	bra.s	.end
.out:	moveq	#3,d0			; else let the desktop clear it
	bsr	dial
	lea	dlg_rect,a0
	bsr	draw
.end:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; center -- form_center(tree), the rectangle with the outline to a0.
center:	move.l	tree,addr_in
	move.w	#54,d0
	bsr	aes
	move.l	int_out+2,(a0)
	move.l	int_out+6,4(a0)
	rts

; dial -- form_dial(d0, the rectangle at a0).
dial:	move.w	d0,int_in
	clr.l	int_in+2
	clr.l	int_in+6
	move.l	(a0),int_in+10
	move.l	4(a0),int_in+14
	move.w	#51,d0
	bra	aes

; draw -- objc_draw(tree, root, all levels, the rectangle at a0).
draw:	clr.w	int_in
	move.w	#8,int_in+2
	move.l	(a0),int_in+4
	move.l	4(a0),int_in+8
	move.l	tree,addr_in
	move.w	#42,d0
	bra	aes

; mouse -- graf_mouse(d0).
mouse:	move.w	d0,int_in
	clr.l	addr_in
	move.w	#78,d0
	bra	aes

; alert -- form_alert(1, a0).
alert:	move.w	#1,int_in
	move.l	a0,addr_in
	move.w	#52,d0
	bra	aes

; ---------------------------------------------------------------------------
; start_check -- AMBER.TOS there, AMBER.INF written if anything changed.
; d0 = 0 (Z) go; else an alert was shown.
start_check:
	clr.w	-(sp)			; Fopen(AMBER.TOS, read)
	pea	amber_name
	move.w	#Fopen,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bpl.s	.there
	lea	t_no_amber,a0
	bsr	alert
	moveq	#-1,d0
	rts
.there:	move.w	d0,-(sp)		; Fclose
	move.w	#Fclose,-(sp)
	trap	#1
	addq.l	#4,sp
	tst.b	changed
	beq.s	.ok
	bsr	inf_write
	beq.s	.ok
	lea	t_no_write,a0
	bsr	alert
	moveq	#-1,d0
	rts
.ok:	moveq	#0,d0
	rts

; ---------------------------------------------------------------------------
; key_click -- d0 = the object clicked.  A value: the next one, redrawn.
key_click:
	movem.l	d0-d2/a0-a4,-(sp)
	lea	keys,a4
	move.w	key_n,d1
	bra.s	.count
.find:	tst.w	K_SHOWN(a4)
	beq.s	.other
	cmp.w	K_BTN(a4),d0
	beq.s	.found
.other:	lea	K_SIZE(a4),a4
.count:	dbf	d1,.find
	bra	.out

.found:	tst.w	K_STMUS(a4)
	bne.s	.stmus
	tst.w	K_AMI(a4)
	beq.s	.plain
	move.w	K_CUR(a4),d0		; MUSIC on the Falcon: OFF, AMIGA, YM
	beq.s	.amiga			; OFF -> AMIGA
	cmp.w	#SET_YM,d0
	bne.s	.toym
	moveq	#SET_OFF,d0		; YM -> OFF
	bra.s	.next
.toym:	moveq	#SET_YM,d0		; AMIGA (DSP or CPU) -> YM
	bra.s	.next
.amiga:	move.w	K_AMI(a4),d0
	bra.s	.next
.stmus:	tst.w	K_CUR(a4)		; MUSIC on the ST: OFF <-> on
	beq.s	.on
	move.w	#SET_OFF,K_CUR(a4)
	bra.s	.set
.on:	move.w	K_KEEP(a4),K_CUR(a4)
	bra.s	.set
.plain:	move.w	K_CUR(a4),d0
	addq.w	#1,d0
	cmp.w	K_N(a4),d0
	blo.s	.next
	moveq	#0,d0
.next:	move.w	d0,K_CUR(a4)
.set:	st	changed
	bsr	key_show
	bsr	variant_music		; Z clear: MUSIC changed, all redrawn
	bne.s	.out

	move.w	K_BTN(a4),int_in	; redraw its two lines
	move.l	#objs,addr_in		; objc_offset
	move.w	#44,d0
	bsr	aes
	lea	clip,a0
	move.w	dlg_rect,(a0)
	move.w	int_out+4,d0
	subq.w	#3,d0
	move.w	d0,2(a0)
	move.w	dlg_rect+4,4(a0)
	move.w	char_h,d0
	add.w	d0,d0
	addq.w	#6,d0
	move.w	d0,6(a0)
	bsr	draw
.out:	movem.l	(sp)+,d0-d2/a0-a4
	rts

; key_show -- a4 = key: its value and explanation into its two objects.
key_show:
	movem.l	d0-d1/a0-a2,-(sp)
	bsr	key_shown		; a0 value, a1 explanation
	lea	objs,a2
	move.w	K_BTN(a4),d0
	mulu	#OB_SIZE,d0
	move.l	a0,12(a2,d0.l)
	move.w	K_EXP(a4),d0		; a G_TEXT: into its TEDINFO
	mulu	#OB_SIZE,d0
	move.l	12(a2,d0.l),a2
	move.l	a1,(a2)
	movem.l	(sp)+,d0-d1/a0-a2
	rts

; key_shown -- a4 = key.  a0 = the value to show, a1 = its explanation in
; K_TEXT, with "(default)" for this machine's default.  Changes d0, d1.
key_shown:
	move.w	K_CUR(a4),d0
	tst.w	K_STMUS(a4)
	beq.s	.val
	tst.w	d0
	beq.s	.val			; OFF as always
	moveq	#SET_YM,d0		; else the ST plays YM
.val:	move.w	d0,d1
	move.l	K_HELP(a4),a0		; the title, then one text per value
	addq.w	#1,d0
	bsr	skip_n
	bsr	own_text		; VARIANT=OWN: this machine's text
	bsr	amiga			; MUSIC on the Falcon, DSP or CPU:
	beq.s	.cut			; AMIGA, and who mixes
	lea	t_e_cpu,a0
	tst.b	is_tt			; the TT has no DSP: DSP in the file
	bne.s	.cut			; means the processor there
	cmp.w	#SET_DSP,d1
	bne.s	.cut
	lea	t_e_dsp,a0
.cut:	lea	K_TEXT(a4),a1		; the text, cut to the width
	moveq	#EXP_W-1,d0
.copy:	move.b	(a0)+,(a1)+
	dbeq	d0,.copy
	bne.s	.mark
	subq.l	#1,a1			; back on the null
.mark:	move.w	d1,d0
	tst.b	is_tt			; the TT: CPU and DSP are the same music
	beq.s	.cmp			; and its default
	cmp.w	#SET_CPU,d0
	bne.s	.cmp
	moveq	#SET_DSP,d0
.cmp:	cmp.w	K_DEF(a4),d0
	bne.s	.end
	lea	t_default,a0		; " (default)", as far as it fits
	lea	K_TEXT+EXP_W(a4),a2
.def:	cmp.l	a2,a1
	bhs.s	.end
	move.b	(a0)+,(a1)+
	bne.s	.def
	subq.l	#1,a1
.end:	clr.b	(a1)
	move.w	d1,d0
	bsr	value_name
	bsr	amiga
	beq.s	.var
	lea	t_amiga,a0
.var:	cmp.l	var_key,a4		; VARIANT=OWN: this machine's name
	bne.s	.own
	tst.w	d1
	bne.s	.own
	tst.b	is_falcon
	beq.s	.tt
	lea	t_v_falcon,a0
.tt:	tst.b	is_tt
	beq.s	.own
	lea	t_v_tt,a0
.own:	lea	K_TEXT(a4),a1
	rts

; amiga -- a4 = key, d1 = its value.  Z clear: MUSIC on the Falcon (not as
; on the ST) with DSP or CPU, shown as AMIGA.  Both are Thalion's Amiga
; music; only who mixes it differs, and the Falcon's DSP does it well, so
; the dialog offers OFF, AMIGA and YM and keeps CPU only when the file has
; it.  Changes no register.
amiga:	tst.w	K_STMUS(a4)
	bne.s	.no
	tst.w	K_AMI(a4)
	beq.s	.out			; Z set: not MUSIC on the Falcon
	cmp.w	#SET_DSP,d1
	beq.s	.yes
	cmp.w	#SET_CPU,d1
	bne.s	.no
.yes:	andi.b	#$FB,ccr		; Z clear
	rts
.no:	ori.b	#$04,ccr		; Z set
.out:	rts

; own_text -- a4 = key, d1 = its value.  For VARIANT=OWN on a Falcon or a
; TT a0 = that machine's explanation, short enough for " (default)" beside
; it; else a0 stays.  The machine's name is on the value button.
own_text:
	cmp.l	var_key,a4
	bne.s	.out
	tst.w	d1
	bne.s	.out
	tst.b	is_falcon
	beq.s	.tt
	lea	t_e_falcon,a0
.tt:	tst.b	is_tt
	beq.s	.out
	lea	t_e_tt,a0
.out:	rts

; key_saved -- a4 = key.  a0 = the value to write.  Changes d0.
key_saved:
	move.w	K_CUR(a4),d0
;	(falls through)
; value_name -- a4 = key, d0 = number of a value.  a0 = its name.
value_name:
	move.l	K_VALS(a4),a0
;	(falls through)
; skip_n -- a0 past d0.w strings.  Changes d0.
skip_n:	bra.s	.count
.str:	tst.b	(a0)+
	bne.s	.str
.count:	dbf	d0,.str
	rts

; ---------------------------------------------------------------------------
; keys_read -- one record per key of set_table, with set_help beside it.
keys_read:
	movem.l	d0-d2/a0-a4,-(sp)
	lea	set_table,a2
	lea	set_help,a3
	lea	keys,a4
	clr.w	key_n
.key:	move.w	(a2)+,d0
	bmi	.out
	cmp.w	#KEY_MAX,key_n
	bhs	.out
	lea	Settings,a0
	move.b	(a0,d0.w),d1
	ext.w	d1
	move.w	d1,K_CUR(a4)
	move.w	d1,K_KEEP(a4)		; MUSIC on the ST: set below
	move.l	a2,K_NAME(a4)
.name:	tst.b	(a2)+
	bne.s	.name
	move.l	a2,K_VALS(a4)
	moveq	#0,d1
.val:	tst.b	(a2)
	beq.s	.vend
.vs:	tst.b	(a2)+
	bne.s	.vs
	addq.w	#1,d1
	bra.s	.val
.vend:	move.w	d1,K_N(a4)
	move.l	a2,d1			; on the extra null: the next even byte
	addq.l	#2,d1
	and.w	#$FFFE,d1
	move.l	d1,a2

	moveq	#0,d1			; set_help: the defaults, machines, title, texts
	moveq	#0,d2
	move.b	(a3)+,d2		; on the Falcon
	move.b	(a3)+,d1		; on the ST
	tst.b	is_falcon
	bne.s	.falcon
	tst.b	is_tt			; the TT: the ST's defaults, but MUSIC
	beq.s	.defst			; plays Amiga music as the Falcon
	move.l	K_NAME(a4),a0
	lea	t_music,a1
	bsr	str_eq
	bne.s	.defst
.falcon:	move.w	d2,d1
.defst:	move.w	d1,K_DEF(a4)
	tst.w	K_CUR(a4)
	bpl.s	.cur
	move.w	d1,K_CUR(a4)		; missing or not known: the default,
	st	changed			; and the file is written
.cur:	tst.w	K_KEEP(a4)		; MUSIC on the ST, on: the file's value,
	bgt.s	.kept			; else the Falcon's default
	move.w	d2,K_KEEP(a4)
.kept:	moveq	#0,d1
	move.b	(a3)+,d1
	move.w	d1,K_FOR(a4)
	move.l	a3,K_HELP(a4)
.title:	tst.b	(a3)+
	bne.s	.title
.text:	tst.b	(a3)
	beq.s	.tend
.ts:	tst.b	(a3)+
	bne.s	.ts
	bra.s	.text
.tend:	move.l	a3,d1
	addq.l	#2,d1
	and.w	#$FFFE,d1
	move.l	d1,a3

	moveq	#1,d1			; shown on this machine?
	move.w	K_FOR(a4),d0
	beq.s	.shown			; every machine
	cmp.w	#SET_FOR_FALCON_TT,d0
	bne.s	.alone
	tst.b	is_falcon
	bne.s	.shown
	tst.b	is_tt
	bne.s	.shown
	bra.s	.hide
.alone:	moveq	#SET_FOR_ST,d2		; this machine alone
	tst.b	is_falcon
	beq.s	.st
	moveq	#SET_FOR_FALCON,d2
.st:	tst.b	is_tt
	beq.s	.mine
	moveq	#-1,d2			; the TT: neither the Falcon's nor the ST's
.mine:	cmp.w	d2,d0
	beq.s	.shown
.hide:	moveq	#0,d1			; another machine, or none
.shown:	move.w	d1,K_SHOWN(a4)
	clr.w	K_STMUS(a4)		; MUSIC on the ST or the Falcon?
	clr.w	K_AMI(a4)
	move.l	K_NAME(a4),a0
	lea	t_music,a1
	bsr	str_eq
	bne.s	.next
	tst.b	is_falcon
	bne.s	.fal
	tst.b	is_tt
	beq.s	.stmus
.fal:	moveq	#SET_DSP,d0		; Falcon and TT: OFF, AMIGA, YM; AMIGA
	cmp.w	#SET_CPU,K_CUR(a4)	; writes DSP, or CPU if the file has it
	bne.s	.ami
	moveq	#SET_CPU,d0
.ami:	move.w	d0,K_AMI(a4)
	bra.s	.next
.stmus:	move.w	#1,K_STMUS(a4)
	tst.w	K_CUR(a4)		; on: the value written
	beq.s	.next
	move.w	K_KEEP(a4),K_CUR(a4)
.next:	lea	K_SIZE(a4),a4
	addq.w	#1,key_n
	bra	.key
.out:	movem.l	(sp)+,d0-d2/a0-a4
	rts

; keys_link -- var_key and mus_key; on the Falcon, MUSIC as on the ST
; when the game variant is ST.  Before tree_make.
keys_link:
	movem.l	d0/a2/a4,-(sp)
	lea	t_music,a2
	bsr	key_find
	beq.s	.nom
	move.l	a4,mus_key
.nom:	lea	t_variant,a2
	bsr	key_find
	beq.s	.out
	move.l	a4,var_key
	bsr	variant_music
.out:	movem.l	(sp)+,d0/a2/a4
	rts

; variant_music -- a4 = a key just set.  On the Falcon MUSIC follows
; VARIANT: with ST only OFF and YM, the Falcon's value kept for OWN.  Z
; clear: MUSIC's line was set and, once the tree stands, the whole
; dialog redrawn.  Changes d0.
variant_music:
	movem.l	d1/a0/a3-a4,-(sp)
	cmp.l	var_key,a4
	bne.s	.none
	tst.b	is_falcon
	bne.s	.mine
	tst.b	is_tt
	beq.s	.none
.mine:	move.l	mus_key,d0
	beq.s	.none
	move.l	d0,a3
	moveq	#0,d1
	cmp.w	#SET_ST,K_CUR(a4)
	bne.s	.set
	moveq	#1,d1
	tst.w	K_CUR(a3)		; on: the Falcon's value, for the way back
	beq.s	.set
	move.w	K_CUR(a3),K_KEEP(a3)
.set:	move.w	d1,K_STMUS(a3)
	tst.w	obj_start		; keys_link: no tree yet
	beq.s	.none
	move.l	a3,a4
	bsr	key_show
	lea	dlg_rect,a0
	bsr	draw
	moveq	#1,d0
	bra.s	.out
.none:	moveq	#0,d0
.out:	movem.l	(sp)+,d1/a0/a3-a4
	rts

; key_find -- a2 = a key name.  a4 = its record, Z clear; Z set: none.
; Changes d0.
key_find:
	movem.l	d1/a0-a1,-(sp)
	lea	keys,a4
	move.w	key_n,d1
	bra.s	.count
.key:	move.l	K_NAME(a4),a0
	move.l	a2,a1
	bsr	str_eq
	beq.s	.found
	lea	K_SIZE(a4),a4
.count:	dbf	d1,.key
	moveq	#0,d0
	bra.s	.out
.found:	moveq	#1,d0
.out:	movem.l	(sp)+,d1/a0-a1
	rts

; str_eq -- the strings at a0 and a1: Z set if equal.  Changes d0, a0, a1.
str_eq:	move.b	(a0)+,d0
	cmp.b	(a1)+,d0
	bne.s	.out
	tst.b	d0
	bne.s	str_eq
.out:	rts

; ---------------------------------------------------------------------------
; inf_write -- AMBFILES\AMBER.INF from the template, with the values.
; d0 = 0 (Z) written, else -1.
inf_write:
	movem.l	d1-d7/a0-a6,-(sp)
	lea	tmpl,a0
	lea	tmpl_end,a1
	lea	out_buf,a3
.line:	cmp.l	a1,a0
	bhs	.write
	move.l	a3,a5			; the line written
	move.l	a0,a6			; the template's line
	move.b	(a0),d0
	cmp.b	#'A',d0
	blo	.copy
	cmp.b	#'Z',d0
	bhi	.copy
	lea	token,a2		; the key, up to "="
	moveq	#SET_TOKEN-2,d1
.k:	cmp.l	a1,a0
	bhs.s	.notkey
	move.b	(a0)+,d0
	cmp.b	#'=',d0
	beq.s	.kend
	cmp.b	#' ',d0
	bls.s	.notkey
	move.b	d0,(a2)+
	dbf	d1,.k
.notkey:
	move.l	a6,a0
	bra	.copy
.kend:	clr.b	(a2)
	lea	token,a2
	bsr	key_find
	beq.s	.notkey
	move.l	a0,-(sp)
	move.l	K_NAME(a4),a0		; KEY=VALUE
	bsr	put
	move.b	#'=',(a3)+
	bsr	key_saved
	bsr	put
	move.l	(sp)+,a0
.old:	cmp.l	a1,a0			; past the template's value
	bhs.s	.eol
	move.b	(a0),d0
	cmp.b	#' ',d0
	bls.s	.eol
	cmp.b	#';',d0
	beq.s	.eol
	addq.l	#1,a0
	bra.s	.old
.eol:	move.l	a0,a2			; its comment, before the line's end
.sc:	cmp.l	a1,a2
	bhs.s	.nosc
	move.b	(a2),d0
	cmp.b	#';',d0
	beq.s	.gotsc
	cmp.b	#13,d0
	beq.s	.nosc
	cmp.b	#10,d0
	beq.s	.nosc
	addq.l	#1,a2
	bra.s	.sc
.gotsc:	move.l	a2,d0			; the comment's column
	sub.l	a6,d0
	move.l	a3,d1			; ours
	sub.l	a5,d1
	sub.l	d1,d0
	bgt.s	.pad
	moveq	#1,d0			; no room: one blank
.pad:	subq.w	#1,d0
.blank:	move.b	#' ',(a3)+
	dbf	d0,.blank
.nosc:	move.l	a2,a0			; the comment or the line's end
.copy:	cmp.l	a1,a0			; the rest of the line
	bhs.s	.write
	move.b	(a0)+,d0
	move.b	d0,(a3)+
	cmp.b	#10,d0
	bne.s	.copy
	bra	.line

.write:	move.l	a3,d6			; length
	sub.l	#out_buf,d6
	clr.w	-(sp)			; Fcreate(AMBER.INF, 0)
	pea	inf_name
	move.w	#Fcreate,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.fail
	move.w	d0,d7
	pea	out_buf			; Fwrite(handle, length, buffer)
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#Fwrite,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d5
	move.w	d7,-(sp)		; Fclose
	move.w	#Fclose,-(sp)
	trap	#1
	addq.l	#4,sp
	cmp.l	d6,d5
	bne.s	.fail
	moveq	#0,d0
	bra.s	.out
.fail:	moveq	#-1,d0
.out:	movem.l	(sp)+,d1-d7/a0-a6
	tst.l	d0
	rts

; put -- the string at a0 to (a3)+, without its null.
put:	move.b	(a0)+,(a3)+
	bne.s	put
	subq.l	#1,a3
	rts

; ---------------------------------------------------------------------------
; machine_read -- the rows about the machine: machine and TOS, processor
; and screen, FPU and colours, then the RAM.
machine_read:
	movem.l	d0-d7/a0-a6,-(sp)
	pea	sys_read		; Supexec: cookies, TOS header, RAM
	move.w	#Supexec,-(sp)
	trap	#14
	addq.l	#6,sp
	move.w	mch,d0
	cmp.w	#MCH_FALCON,d0
	seq	is_falcon
	cmp.w	#MCH_TT,d0
	seq	is_tt

	bsr	row_begin		; machine, TOS
	lea	t_machine,a0
	bsr	put
	moveq	#C_VAL1,d0
	bsr	at
	lea	t_st,a0
	move.w	mch,d0
	beq.s	.name
	lea	t_tt,a0
	cmp.w	#MCH_TT,d0
	beq.s	.name
	lea	t_falcon,a0
	cmp.w	#MCH_FALCON,d0
	beq.s	.name
	lea	t_atari,a0
	cmp.w	#1,d0
	bne.s	.name
	lea	t_ste,a0
	move.w	mch+2,d0
	beq.s	.name
	lea	t_mste,a0
	cmp.w	#$10,d0
	beq.s	.name
	lea	t_stbook,a0
.name:	bsr	put
	moveq	#C_LAB2,d0
	bsr	at
	lea	t_tos,a0
	bsr	put
	moveq	#C_VAL2,d0
	bsr	at
	tst.b	is_emutos
	beq.s	.tos
	lea	t_emutos,a0		; EmuTOS: its own version, not os_version
	bsr	put
	move.l	etos_ver,d1		; 0: before 1.0, no extended header
	beq.s	.tosend
	move.b	#' ',(a3)+
	rol.l	#8,d1			; major
	moveq	#0,d0
	move.b	d1,d0
	bsr	put_dec
	move.b	#'.',(a3)+
	rol.l	#8,d1			; minor
	move.b	d1,d0
	bsr	put_dec
	rol.l	#8,d1			; fix, only when not 0
	move.b	d1,d0
	beq.s	.tosend
	move.b	#'.',(a3)+
	bsr	put_dec
	bra.s	.tosend
.tos:	move.w	tos_ver,d0
	move.w	d0,d1
	lsr.w	#8,d1
	cmp.w	#$10,d1
	blo.s	.major
	move.w	d1,d2
	lsr.w	#4,d2
	bsr	hex_digit
.major:	move.w	d1,d2
	bsr	hex_digit
	move.b	#'.',(a3)+
	move.w	d0,d2
	lsr.w	#4,d2
	bsr	hex_digit
	move.w	d0,d2
	bsr	hex_digit
.tosend:
	bsr	row_end

	bsr	row_begin		; processor, screen
	lea	t_cpu,a0
	bsr	put
	moveq	#C_VAL1,d0
	bsr	at
	lea	t_680,a0
	bsr	put
	move.l	cpu,d0
	divu	#10,d0
	add.b	#'0',d0
	move.b	d0,(a3)+
	move.b	#'0',(a3)+
	moveq	#C_LAB2,d0
	bsr	at
	lea	t_screen,a0
	bsr	put
	moveq	#C_VAL2,d0
	bsr	at
	moveq	#0,d0
	move.w	scr_w,d0
	bsr	put_dec
	move.b	#'x',(a3)+
	move.w	scr_h,d0
	bsr	put_dec
	tst.b	is_falcon		; the Falcon's monitor
	beq.s	.scrend
	move.w	#VgetMonitor,-(sp)
	trap	#14
	addq.l	#2,sp
	lea	t_mono,a0
	tst.w	d0
	beq.s	.mon
	lea	t_rgb,a0
	cmp.w	#1,d0
	beq.s	.mon
	lea	t_vga,a0
	cmp.w	#2,d0
	beq.s	.mon
	lea	t_tv,a0
.mon:	bsr	put
.scrend:
	bsr	row_end

	bsr	row_begin		; FPU, colours
	lea	t_fpu,a0
	bsr	put
	moveq	#C_VAL1,d0
	bsr	at
	move.w	fpu,d0			; high word: the kind
	lea	t_fpu060,a0
	btst	#4,d0
	bne.s	.fpu
	lea	t_fpu040,a0
	btst	#3,d0
	bne.s	.fpu
	move.w	d0,d1
	and.w	#6,d1
	lea	t_fpu882,a0
	cmp.w	#6,d1
	beq.s	.fpu
	lea	t_fpu881,a0
	cmp.w	#4,d1
	beq.s	.fpu
	lea	t_fpu88x,a0
	cmp.w	#2,d1
	beq.s	.fpu
	lea	t_sfp004,a0
	btst	#0,d0
	bne.s	.fpu
	lea	t_nofpu,a0
.fpu:	bsr	put
	move.w	planes,d1		; 0: the VDI did not say
	beq.s	.colend
	moveq	#C_LAB2,d0
	bsr	at
	lea	t_colours,a0
	bsr	put
	moveq	#C_VAL2,d0
	bsr	at
	moveq	#1,d0			; 2 to the planes, at most 2^24
	cmp.w	#24,d1
	bls.s	.pow
	moveq	#24,d1
.pow:	lsl.l	d1,d0
	bsr	put_dec
.colend:
	bsr	row_end

	move.w	#Sversion,-(sp)		; GEMDOS 0.19 and later know Mxalloc
	trap	#1
	addq.l	#2,sp
	ror.w	#8,d0
	cmp.w	#$0019,d0
	shs	has_mxalloc

	bsr	row_begin		; ST-RAM
	lea	t_stram,a0
	bsr	put
	moveq	#C_VAL1,d0
	bsr	at
	move.l	st_top,d0
	bsr	put_kb
	moveq	#0,d0
	bsr	ram_free
	bsr	row_end

	tst.l	fast_total		; TT-RAM or Fast RAM, if there is any
	beq.s	.nofast
	bsr	row_begin
	lea	t_fastram,a0
	cmp.w	#MCH_TT,mch
	bne.s	.fname
	lea	t_ttram,a0
.fname:	bsr	put
	moveq	#C_VAL1,d0
	bsr	at
	move.l	fast_total,d0
	bsr	put_kb
	moveq	#1,d0
	bsr	ram_free
	bsr	row_end
	bra.s	.ramend
.nofast:				; other TOS (EmuTOS on an ST, STE): ask GEMDOS
	tst.b	has_mxalloc
	beq.s	.ramend
	moveq	#1,d0
	bsr	mem_free
	tst.l	d0			; 0, or an error from a GEMDOS without it
	ble.s	.ramend
	bsr	row_begin
	lea	t_altram,a0
	bsr	put
	moveq	#1,d0
	bsr	ram_free
	bsr	row_end
.ramend:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ram_free -- d0 = 0 ST-RAM, 1 the other RAM: "free" and its largest free
; block into the second column of the row at a2.
ram_free:
	move.w	d0,-(sp)
	moveq	#C_LAB2,d0
	bsr	at
	lea	t_free,a0
	bsr	put
	moveq	#C_VAL2,d0
	bsr	at
	move.w	(sp)+,d0
	bsr	mem_free
	bra	put_kb

; sys_read -- in supervisor mode: TOS header, RAM, cookies.
sys_read:
	move.l	_sysbase.w,a0
	move.l	8(a0),a0		; os_beg: the ROM's header
	move.w	2(a0),tos_ver
	cmp.l	#'ETOS',$2C(a0)	; EmuTOS: os_version is the TOS it acts as
	seq	is_emutos
	bne.s	.ram
	cmp.l	#'OSXH',$34(a0)		; extended header (EmuTOS 1.0 and later)
	bne.s	.ram
	move.l	$3C(a0),etos_ver	; major, minor, fix, 0
.ram:	move.l	phystop.w,st_top
	cmp.l	#RAMMAGIC,ramvalid.w
	bne.s	.cookies
	move.l	ramtop.w,d0
	sub.l	#$01000000,d0
	bls.s	.cookies
	move.l	d0,fast_total
.cookies:
	move.l	p_cookies.w,d0		; none before TOS 1.06: an ST, 68000
	beq.s	.out
	move.l	d0,a0
.cookie:
	move.l	(a0)+,d0
	beq.s	.out
	move.l	(a0)+,d1
	cmp.l	#'_MCH',d0
	bne.s	.cpu
	move.l	d1,mch
.cpu:	cmp.l	#'_CPU',d0
	bne.s	.fpu
	move.l	d1,cpu
.fpu:	cmp.l	#'_FPU',d0
	bne.s	.cookie
	move.l	d1,fpu
	bra.s	.cookie
.out:	rts

; mem_free -- d0 = 0 ST-RAM, 1 the other RAM.  d0 = the largest free block.
mem_free:
	movem.l	d1-d2/a0-a2,-(sp)
	tst.b	has_mxalloc
	beq.s	.old
	move.w	d0,-(sp)		; Mxalloc(-1, mode)
	move.l	#-1,-(sp)
	move.w	#Mxalloc,-(sp)
	trap	#1
	addq.l	#8,sp
	bra.s	.out
.old:	tst.w	d0			; no Mxalloc: no other RAM to ask
	bne.s	.none
	move.l	#-1,-(sp)		; Malloc(-1): ST-RAM is all there is
	move.w	#Malloc,-(sp)
	trap	#1
	addq.l	#6,sp
	bra.s	.out
.none:	moveq	#0,d0
.out:	movem.l	(sp)+,d1-d2/a0-a2
	rts

; build_read -- the rows of the port: the build and the game files (from
; BUILD.TXT), the YM music (is MUSIK_YM.BIN there) and the 3D view.
build_read:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	row_begin		; the build: line 1
	lea	t_port,a0
	bsr	put
	moveq	#C_VAL1,d0
	bsr	at
	clr.w	-(sp)			; Fopen(BUILD.TXT, read)
	pea	build_name
	move.w	#Fopen,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.none
	move.w	d0,d7
	pea	build_buf		; Fread(handle, BUILD_MAX-1, buffer)
	move.l	#BUILD_MAX-1,-(sp)
	move.w	d7,-(sp)
	move.w	#Fread,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d6
	bpl.s	.close
	moveq	#0,d6
.close:	move.w	d7,-(sp)		; Fclose
	move.w	#Fclose,-(sp)
	trap	#1
	addq.l	#4,sp
	lea	build_buf,a0
	clr.b	(a0,d6.l)
	bsr	text_line
	bsr	row_end
	bsr	next_line		; line 3: the game files
	bsr	next_line
	tst.b	(a0)
	beq.s	.ym
	lea	t_for_game,a1		; without "for the game files "
	move.l	a0,a4
.pre:	move.b	(a1)+,d0
	beq.s	.cut
	cmp.b	(a4)+,d0
	beq.s	.pre
	bra.s	.game
.cut:	move.l	a4,a0
.game:	move.l	a0,a4
	bsr	row_begin
	lea	t_game,a0
	bsr	put
	moveq	#C_VAL1,d0
	bsr	at
	move.l	a4,a0
	bsr	text_line
	bsr	row_end
	bra.s	.ym
.none:	lea	t_no_build,a0
	bsr	put
	bsr	row_end
.ym:	bsr	row_begin		; the YM music
	lea	t_ym,a0
	bsr	put
	moveq	#C_VAL1,d0
	bsr	at
	clr.w	-(sp)			; Fopen(MUSIK_YM.BIN, read)
	pea	ym_name
	move.w	#Fopen,-(sp)
	trap	#1
	addq.l	#8,sp
	lea	t_ym_no,a0
	tst.l	d0
	bmi.s	.ymput
	move.w	d0,-(sp)		; Fclose
	move.w	#Fclose,-(sp)
	trap	#1
	addq.l	#4,sp
	lea	t_ym_yes,a0
.ymput:	bsr	put
	bsr	row_end
	bsr	row_begin		; floor and ceiling in 3D: textured
	lea	t_3dview,a0		; from the 68020 on (Thalion's rule,
	bsr	put			; D3_einrichten asks the same cookie)
	moveq	#C_VAL1,d0
	bsr	at
	lea	t_plain,a0
	cmp.l	#20,cpu
	blo.s	.floor
	lea	t_textured,a0
.floor:	bsr	put
	bsr	row_end
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; text_line -- from a0 to (a3)+ up to the line's end, at most VAL_MAX
; characters.  a0 stays on the line's end.
text_line:
	moveq	#VAL_MAX-1,d1
.char:	move.b	(a0),d0
	beq.s	.out
	cmp.b	#13,d0
	beq.s	.out
	cmp.b	#10,d0
	beq.s	.out
	addq.l	#1,a0
	move.b	d0,(a3)+
	dbf	d1,.char
.out:	rts

; next_line -- a0 to the start of the next line (or on the null).
next_line:
	move.b	(a0),d0
	beq.s	.out
	addq.l	#1,a0
	cmp.b	#10,d0
	bne.s	next_line
.out:	rts

; row_begin -- a2 = a3 = the next free info row, spaces up to its null.
row_begin:
	move.w	info_n,d0
	mulu	#ROW_LEN,d0
	lea	info_buf,a2
	add.l	d0,a2
	move.l	a2,a3
	moveq	#ROW_LEN-2,d0
.space:	move.b	#' ',(a3)+
	dbf	d0,.space
	clr.b	(a3)
	move.l	a2,a3
	rts

; at -- a3 to column d0 of the row at a2.
at:	lea	(a2,d0.w),a3
	rts

; row_end -- the row at a2 closed: the nulls put left in it become spaces,
; the spaces at its end go.  The next row.
row_end:
	move.l	a2,a3
	moveq	#ROW_LEN-2,d0
.null:	tst.b	(a3)+
	bne.s	.next
	move.b	#' ',-1(a3)
.next:	dbf	d0,.null
.trim:	cmp.l	a2,a3			; a3 on the last null
	beq.s	.done
	cmp.b	#' ',-1(a3)
	bne.s	.done
	clr.b	-(a3)
	bra.s	.trim
.done:	cmp.w	#INFO_MAX,info_n
	bhs.s	.out
	addq.w	#1,info_n
.out:	rts

; hex_digit -- the low nibble of d2 to (a3)+.
hex_digit:
	and.w	#$F,d2
	move.b	t_hex(pc,d2.w),(a3)+
	rts
t_hex:	dc.b	"0123456789ABCDEF"
	even

; put_kb -- d0 bytes as kilobytes in decimal and " KB" to (a3)+.
put_kb:
	move.l	d0,-(sp)
	lsr.l	#8,d0
	lsr.l	#2,d0
	bsr.s	put_dec
	move.b	#' ',(a3)+
	move.b	#'K',(a3)+
	move.b	#'B',(a3)+
	move.l	(sp)+,d0
	rts

; put_dec -- d0 in decimal to (a3)+.
put_dec:
	movem.l	d0-d3/a0,-(sp)
	lea	dec_end,a0
.digit:	move.l	d0,d2			; d0 / 10 in two steps of divu
	clr.w	d2
	swap	d2
	divu	#10,d2
	move.w	d2,d3
	swap	d3
	move.w	d0,d2
	divu	#10,d2
	move.w	d2,d3
	swap	d2
	add.b	#'0',d2
	move.b	d2,-(a0)
	move.l	d3,d0
	bne.s	.digit
.copy:	move.b	(a0)+,(a3)+
	cmp.l	#dec_end,a0
	blo.s	.copy
	movem.l	(sp)+,d0-d3/a0
	rts

; ---------------------------------------------------------------------------
; tree_make -- the dialog: the logo (or the title), the shown keys, Start,
; Info and Quit; then rsrc_obfix.
tree_make:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#objs,tree
	clr.w	obj_n
	moveq	#G_BOX,d0		; the root (its height at the end)
	moveq	#0,d1
	moveq	#OUTLINED,d2
	move.l	#ROOT_SPEC,a0
	moveq	#0,d3
	moveq	#0,d4
	moveq	#DLG_W,d5
	moveq	#1,d6
	bsr	add_obj

	moveq	#G_STRING,d0		; the title, or the logo in its place
	moveq	#0,d1
	moveq	#0,d2
	lea	t_title,a0
	tst.b	logo_ok
	beq.s	.title
	moveq	#G_USERDEF,d0
	moveq	#TOUCHEXIT,d1		; a click: snow
	lea	logo_user,a0
.title:	moveq	#(DLG_W-T_TITLE_LEN)/2,d3
	moveq	#1,d4
	moveq	#T_TITLE_LEN,d5
	bsr	add_obj
	move.w	d0,obj_logo

	tst.b	logo_ok			; under the logo, in the gap: what the
	beq.s	.nosub			; window is
	moveq	#G_STRING,d0
	moveq	#0,d1
	lea	t_sub,a0
	moveq	#(DLG_W-T_SUB_LEN)/2,d3
	moveq	#2,d4
	moveq	#T_SUB_LEN,d5
	bsr	add_obj
	tst.b	season			; at Christmas a line more
	beq.s	.nosub
	moveq	#G_STRING,d0
	lea	t_xmas,a0
	moveq	#3,d4
	bsr	add_obj
.nosub:
	moveq	#3,d4			; the keys, after a gap
	tst.b	season
	beq.s	.keys
	tst.b	logo_ok
	beq.s	.keys
	addq.w	#1,d4
.keys:
	lea	keys,a4
	move.w	key_n,d7
	bra	.kcount
.key:	tst.w	K_SHOWN(a4)
	beq.s	.knext
	moveq	#G_STRING,d0		; title
	moveq	#0,d1
	move.l	K_HELP(a4),a0
	moveq	#1,d3
	moveq	#27,d5
	bsr	add_obj
	moveq	#G_BUTTON,d0		; value
	moveq	#TOUCHEXIT,d1	; (its text: key_show)
	moveq	#29,d3
	moveq	#8,d5
	bsr	add_obj
	move.w	d0,K_BTN(a4)
	moveq	#G_TEXT,d0		; explanation (key_show puts in the text)
	moveq	#0,d1
	lea	K_TEXT(a4),a0
	moveq	#EXP_W+2,d2
	bsr	add_ted
	moveq	#0,d2
	moveq	#3,d3
	addq.w	#1,d4
	moveq	#EXP_W,d5
	bsr	add_obj
	move.w	d0,K_EXP(a4)
	addq.w	#1,d4
	bsr	key_show
.knext:	lea	K_SIZE(a4),a4
.kcount:
	dbf	d7,.key

	addq.w	#1,d4			; Start, Info and Quit, after a gap
	moveq	#G_BUTTON,d0
	moveq	#SELECTABLE|DEFAULT|EXIT,d1
	lea	t_start,a0
	moveq	#5,d3
	moveq	#8,d5
	bsr	add_obj
	move.w	d0,obj_start
	moveq	#G_BUTTON,d0
	moveq	#SELECTABLE|EXIT,d1
	lea	t_info,a0
	moveq	#15,d3
	bsr	add_obj
	move.w	d0,obj_info
	moveq	#G_BUTTON,d0
	lea	t_quit,a0
	moveq	#25,d3
	bsr	add_obj
	move.w	d0,obj_quit
	bsr	tree_close		; root height, LASTOB, obfix, small lines

	tst.b	logo_ok			; the logo: its size in pixels, centred,
	beq	.air0			; the objects below it moved down
	move.w	pan_w,d1		; columns twice (640 x 200): the dialog
	add.w	#16,d1			; wider than the picture, its objects
	sub.w	objs+20,d1		; moved to the middle
	ble.s	.fits
	add.w	d1,objs+20
	asr.w	#1,d1
	lea	objs+OB_SIZE,a0
	move.w	obj_n,d0
	subq.w	#2,d0
.wider:	add.w	d1,16(a0)
	lea	OB_SIZE(a0),a0
	dbf	d0,.wider
.fits:	move.w	obj_logo,d0
	mulu	#OB_SIZE,d0
	lea	objs,a0
	add.l	d0,a0
	move.w	pan_w,20(a0)		; the winter picture's size, the logo
	move.w	pan_h,22(a0)		; in its place there (logo_draw)
	move.w	objs+20,d1
	sub.w	pan_w,d1
	asr.w	#1,d1
	move.w	d1,16(a0)
	move.w	char_h,d0		; half a line up: the picture has room
	lsr.w	#1,d0			; above the logo
	sub.w	d0,18(a0)
	move.w	pan_h,d1
	sub.w	char_h,d1
	sub.w	d0,d1
	move.w	obj_logo,d0
	addq.w	#1,d0
	bsr	shift_from
	move.w	obj_logo,d0		; "Settings": a little room above it
	addq.w	#1,d0			; and more below
	move.w	char_h,d1
	lsr.w	#2,d1
	bsr	shift_from
	addq.w	#1,d0
	tst.b	season
	beq.s	.below
	addq.w	#1,d0			; below "Merry Christmas!"
.below:	move.w	char_h,d1
	lsr.w	#1,d1
	bsr	shift_from
.air0:
	lea	keys,a4			; a little air: char_h/8 above each
	move.w	key_n,d7		; explanation, char_h/4 below it
	bra.s	.acount
.air:	tst.w	K_SHOWN(a4)
	beq.s	.anext
	move.w	K_EXP(a4),d0
	move.w	char_h,d1
	lsr.w	#3,d1
	bsr	shift_from
	addq.w	#1,d0
	move.w	char_h,d1
	lsr.w	#2,d1
	bsr	shift_from
.anext:	lea	K_SIZE(a4),a4
.acount:
	dbf	d7,.air

	clr.w	int_in			; spread: the desk's free height, less
	move.w	#4,int_in+2		; the outline, shared out between the
	move.w	#104,d0			; keys (wind_get 0, WF_WORKXYWH)
	bsr	aes
	move.w	int_out+8,d6
	sub.w	objs+22,d6
	subq.w	#6,d6
	ble.s	.done
	moveq	#-1,d5			; the gaps: the shown keys less one
	lea	keys,a4
	move.w	key_n,d7
	bra.s	.ccount
.cnt:	tst.w	K_SHOWN(a4)
	beq.s	.cnext
	addq.w	#1,d5
.cnext:	lea	K_SIZE(a4),a4
.ccount:
	dbf	d7,.cnt
	tst.w	d5
	ble.s	.done
	ext.l	d6
	divu	d5,d6			; each its share, at most half a line
	move.w	char_h,d1
	lsr.w	#1,d1
	cmp.w	d1,d6
	bhs.s	.gap
	move.w	d6,d1
.gap:	lea	keys,a4
	bra.s	.gcount
.give:	tst.w	K_SHOWN(a4)		; below each explanation but the last
	beq.s	.gnext
	move.w	K_EXP(a4),d0
	addq.w	#1,d0
	bsr	shift_from
	subq.w	#1,d5
.gnext:	lea	K_SIZE(a4),a4
.gcount:
	tst.w	d5
	bne.s	.give
.done:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; info_make -- the system information: title, the rows about the machine,
; a rule, the rows about build, game files and music, OK.
info_make:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#iobjs,tree
	clr.w	obj_n
	moveq	#G_BOX,d0		; the root
	moveq	#0,d1
	moveq	#OUTLINED,d2
	move.l	#ROOT_SPEC,a0
	moveq	#0,d3
	moveq	#0,d4
	moveq	#DLG_W,d5
	moveq	#1,d6
	bsr	add_obj
	moveq	#G_STRING,d0		; the title
	moveq	#0,d2
	lea	t_sysinfo,a0
	moveq	#(DLG_W-T_TITLE_LEN)/2,d3
	moveq	#1,d4
	moveq	#T_TITLE_LEN,d5
	bsr	add_obj

	lea	info_buf,a0		; the rows from line 3
	moveq	#3,d4
	moveq	#0,d7
.row:	cmp.w	info_n,d7
	bhs.s	.rows
	cmp.w	hw_n,d7			; the rule between machine and build
	bne.s	.text
	moveq	#G_BOX,d0
	moveq	#0,d1
	move.l	a0,-(sp)
	move.l	#RULE_SPEC,a0
	moveq	#2,d3
	moveq	#DLG_W-4,d5
	bsr	add_obj
	move.w	d0,obj_rule
	move.l	(sp)+,a0
	addq.w	#1,d4
.text:	moveq	#G_TEXT,d0
	moveq	#0,d1
	move.l	a0,-(sp)
	moveq	#ROW_LEN,d2
	bsr	add_ted
	moveq	#0,d2
	moveq	#2,d3
	moveq	#DLG_W-3,d5
	bsr	add_obj
	move.l	(sp)+,a0
	lea	ROW_LEN(a0),a0
	addq.w	#1,d4
	addq.w	#1,d7
	bra.s	.row
.rows:	addq.w	#1,d4			; OK, after a gap
	moveq	#G_BUTTON,d0
	moveq	#SELECTABLE|DEFAULT|EXIT,d1
	lea	t_ok,a0
	moveq	#15,d3
	moveq	#8,d5
	bsr	add_obj
	move.w	d0,obj_ok
	bsr	tree_close
	move.w	obj_rule,d0		; the rule: one pixel, in the middle of
	mulu	#OB_SIZE,d0		; its line
	lea	iobjs,a0
	add.l	d0,a0
	move.w	char_h,d0
	lsr.w	#1,d0
	add.w	d0,18(a0)
	move.w	#1,22(a0)
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; tree_close -- the tree's last object at row d4: the root two rows
; taller, LASTOB set, rsrc_obfix, the small lines SMALL_H high.
tree_close:
	move.l	tree,a0
	addq.w	#2,d4
	move.w	d4,22(a0)
	move.w	obj_n,d0
	subq.w	#1,d0
	mulu	#OB_SIZE,d0
	or.w	#LASTOB,8(a0,d0.l)
	moveq	#0,d7			; characters to pixels
.fix:	move.w	d7,int_in
	move.l	tree,addr_in
	move.w	#114,d0			; rsrc_obfix
	bsr	aes
	addq.w	#1,d7
	cmp.w	obj_n,d7
	blo.s	.fix
	move.w	char_h,d1		; the small lines SMALL_H high, the
	sub.w	#SMALL_H,d1		; objects below them moved up
	ble.s	.out
	neg.w	d1
	moveq	#1,d0
.small:	move.w	d0,d2
	mulu	#OB_SIZE,d2
	move.l	tree,a0
	cmp.w	#G_TEXT,6(a0,d2.l)
	bne.s	.snext
	move.w	#SMALL_H,22(a0,d2.l)
	addq.w	#1,d0
	bsr	shift_from
	subq.w	#1,d0
.snext:	addq.w	#1,d0
	cmp.w	obj_n,d0
	blo.s	.small
.out:	rts

; shift_from -- objects d0 and after d1 pixels down, the root d1 taller.
shift_from:
	movem.l	d0/d2/a0,-(sp)
	move.l	tree,a0
	add.w	d1,22(a0)
.obj:	cmp.w	obj_n,d0
	bhs.s	.out
	move.w	d0,d2
	mulu	#OB_SIZE,d2
	add.w	d1,18(a0,d2.l)
	addq.w	#1,d0
	bra.s	.obj
.out:	movem.l	(sp)+,d0/d2/a0
	rts

; add_ted -- a new TEDINFO for a G_TEXT in the small font: a0 = the text,
; d2 = its buffer length with the null.  a0 = the TEDINFO.
add_ted:
	movem.l	d0/a1,-(sp)
	move.l	a0,a1
	lea	teds,a0
	move.w	ted_n,d0
	mulu	#TE_SIZE,d0
	add.l	d0,a0
	cmp.w	#TED_MAX-1,ted_n
	bhs.s	.full
	addq.w	#1,ted_n
.full:	move.l	a1,(a0)			; te_ptext
	move.l	#t_none,4(a0)		; te_ptmplt
	move.l	#t_none,8(a0)		; te_pvalid
	move.w	#TE_SMALL,12(a0)	; te_font
	clr.w	14(a0)			; te_fontid
	clr.w	16(a0)			; te_just: left
	move.w	#TE_COLOR,18(a0)	; te_color
	clr.w	20(a0)			; te_fontsize
	clr.w	22(a0)			; te_thickness
	move.w	d2,24(a0)		; te_txtlen
	move.w	#1,26(a0)		; te_tmplen
	movem.l	(sp)+,d0/a1
	rts

; add_obj -- a new object in the tree, a child of the root (the first is
; the root):
; d0 type, d1 flags, d2 state, a0 spec, d3 x, d4 y, d5 width, d6 height
; (characters).  d0 = its number.
add_obj:
	movem.l	d7/a1-a2,-(sp)
	move.l	tree,a1
	move.w	obj_n,d7
	mulu	#OB_SIZE,d7
	add.l	d7,a1
	move.w	#-1,(a1)		; ob_next, ob_head, ob_tail
	move.w	#-1,2(a1)
	move.w	#-1,4(a1)
	move.w	d0,6(a1)
	move.w	d1,8(a1)
	move.w	d2,10(a1)
	move.l	a0,12(a1)
	move.w	d3,16(a1)
	move.w	d4,18(a1)
	move.w	d5,20(a1)
	move.w	d6,22(a1)
	move.w	obj_n,d0
	beq.s	.root
	clr.w	(a1)			; the last child points to the root
	move.l	tree,a2
	move.w	4(a2),d7		; the root's last child so far
	bmi.s	.first
	mulu	#OB_SIZE,d7
	move.w	d0,(a2,d7.l)
	bra.s	.tail
.first:	move.w	d0,2(a2)
.tail:	move.w	d0,4(a2)
.root:	cmp.w	#OBJ_MAX-1,obj_n
	bhs.s	.out
	addq.w	#1,obj_n
.out:	movem.l	(sp)+,d7/a1-a2
	rts

; ---------------------------------------------------------------------------
; vdi_open -- a virtual workstation on the AES's screen: its size, the
; planes and whether the pixels are nearly square.  my_handle 0: none.
vdi_open:
	movem.l	d0-d2/a0-a1,-(sp)
	lea	v_intin,a0
	moveq	#9,d0
.in:	move.w	#1,(a0)+
	dbf	d0,.in
	move.w	#2,(a0)			; raster coordinates
	move.w	vdi_handle,my_handle
	moveq	#100,d0			; v_opnvwk
	moveq	#0,d1
	moveq	#11,d2
	bsr	vdi
	move.w	contrl+12,my_handle
	beq.s	.out
	lea	v_intout,a0
	move.w	(a0),d0
	addq.w	#1,d0
	move.w	d0,scr_w
	move.w	2(a0),d0
	addq.w	#1,d0
	move.w	d0,scr_h
	move.w	6(a0),d0		; pixel width and height, microns
	move.w	8(a0),d1
	bsr	pix_kind
	move.b	d2,pix_shape
	move.w	#1,v_intin		; vq_extnd(1): the planes
	moveq	#102,d0
	moveq	#0,d1
	moveq	#1,d2
	bsr	vdi
	move.w	v_intout+8,planes
.out:	movem.l	(sp)+,d0-d2/a0-a1
	rts

; pix_kind -- d0.w, d1.w the pixel's width and height -> d2.b: 0 nearly
; square (each less than 3/2 of the other, ST low 338 x 372), 1 about
; twice as wide as high (below three times: TT low, Falcon 320 x 400),
; 2 about twice as high as wide (ST medium, Falcon 640 x 200), -1 else.
pix_kind:
	movem.l	d0-d1/d3-d4,-(sp)
	and.l	#$FFFF,d0
	and.l	#$FFFF,d1
	moveq	#1,d2			; d0 the longer side
	cmp.l	d1,d0
	bhs.s	.long
	exg	d0,d1
	moveq	#2,d2
.long:	move.l	d1,d3			; 3 x the shorter
	add.l	d3,d3
	add.l	d1,d3
	move.l	d0,d4			; 2 x the longer
	add.l	d4,d4
	cmp.l	d3,d4
	bhs.s	.twice
	moveq	#0,d2
	bra.s	.out
.twice:	cmp.l	d3,d0
	blo.s	.out
	moveq	#-1,d2
.out:	movem.l	(sp)+,d0-d1/d3-d4
	rts

; vdi_close -- the virtual workstation closed.
vdi_close:
	movem.l	d0-d2,-(sp)
	tst.w	my_handle
	beq.s	.out
	moveq	#101,d0			; v_clsvwk
	moveq	#0,d1
	moveq	#0,d2
	bsr	vdi
	clr.w	my_handle
.out:	movem.l	(sp)+,d0-d2
	rts

; vdi -- opcode d0, d1 points, d2 integers, on my_handle; contrl[7..10]
; set by the caller where needed.  Keeps every register.
vdi:	movem.l	d0-d2/a0-a2,-(sp)
	lea	contrl,a0
	move.w	d0,(a0)
	move.w	d1,2(a0)
	move.w	d2,6(a0)
	clr.w	10(a0)
	move.w	my_handle,12(a0)
	move.l	#vdipb,d1
	moveq	#$73,d0
	trap	#2
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; ---------------------------------------------------------------------------
; season_read -- season and winter: in December.  A machine without a
; battery-backed clock starts at the same date every time, mostly a 1 January
; (TOS 1.62: 1990; others 2000 or later), so January does not count, and
; neither does a year before this program's (another date of a TOS).
SEASON_FROM	equ	2026
season_read:
	movem.l	d0-d2/a0-a2,-(sp)
	IFD	SEASON
	move.w	#SEASON,d0		; a test build: 0 or 1
	bne.s	.yes
	bra.s	.out
	ENDC
	move.w	#Tgetdate,-(sp)
	trap	#1
	addq.l	#2,sp
	move.w	d0,d1			; year since 1980, month, day
	lsr.w	#8,d1
	lsr.w	#1,d1
	cmp.w	#SEASON_FROM-1980,d1
	blo.s	.out
	and.w	#$1FF,d0
	cmp.w	#(12<<5),d0		; December
	blo.s	.out
.yes:	st	season
	st	winter
.out:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; logo_prepare -- logo_ok when the logo is built in and the screen's pixels
; are nearly square (ST low, monochrome, TT medium, the Falcon's 320 x 200
; and 640 x 400) or about two to one: then every line twice for wide
; pixels (TT low, the Falcon's 320 x 400 and 320 x 480), every column twice
; for tall ones (ST medium, the Falcon's 640 x 200), so that the logo keeps
; its shape.  logo_w, logo_h its size on the screen, pan_w, pan_h that of
; the winter picture; with the columns twice only its middle part, CUT_WD
; words, has room.  Elsewhere the title stays.
logo_prepare:
	IFD	LOGO
	movem.l	d0-d7/a0-a2,-(sp)
	tst.w	my_handle
	beq	.out
	move.b	pix_shape,d6
	bmi	.out
	lea	logo_bin,a0		; the file as this program expects it
	cmp.w	#LOGO_W,(a0)+
	bne	.out
	cmp.w	#LOGO_H,(a0)+
	bne	.out
	cmp.w	#LOGO_WD,(a0)+
	bne	.out
	cmp.w	#PAN_W,pan_bin
	bne	.out
	cmp.w	#PAN_H,pan_bin+2
	bne	.out
	move.w	#LOGO_W,logo_w
	move.w	#LOGO_H,logo_h
	move.w	#LOGO_WD,logo_fw
	move.w	#PAN_W,pan_w
	move.w	#PAN_H,pan_h
	move.w	#PAN_WD,pan_fw
	move.w	#PAN_WD,pan_wd
	move.w	#PAN_W,pan_lw
	clr.w	pan_cut
	move.w	#PAN_LX,logo_x
	move.w	#PAN_LY,logo_y
	move.w	#GLOW_X,glow_x
	move.w	#GLOW_Y,glow_y
	move.w	#GLOW_W,glow_w
	move.w	#GLOW_H,glow_h
	move.w	#GLOW_WD,glow_fw
	cmp.b	#1,d6
	bne.s	.tall
	move.w	#2*LOGO_H,logo_h
	move.w	#2*PAN_H,pan_h
	move.w	#2*PAN_LY,logo_y
	move.w	#2*GLOW_Y,glow_y
	move.w	#2*GLOW_H,glow_h
.tall:	cmp.b	#2,d6
	bne.s	.build
	move.w	#2*LOGO_W,logo_w
	move.w	#2*LOGO_WD,logo_fw
	move.w	#2*CUT_WD*16,pan_w
	move.w	#2*CUT_WD,pan_fw
	move.w	#CUT_WD,pan_wd
	move.w	#CUT_WD*16,pan_lw
	move.w	#CUT_AT,pan_cut
	move.w	#2*(PAN_LX-CUT_AT*16),logo_x
	move.w	#2*(GLOW_X-CUT_AT*16),glow_x
	move.w	#2*GLOW_W,glow_w
	move.w	#2*GLOW_WD,glow_fw
.build:	lea	logo_bin+6,a0
	lea	logo_std,a1
	moveq	#LOGO_WD,d0
	moveq	#0,d1
	moveq	#LOGO_WD,d2
	moveq	#LOGO_H,d3
	bsr	plane_make
	lea	glow_bin,a0
	lea	glow_std,a1
	moveq	#GLOW_WD,d0
	moveq	#GLOW_WD,d2
	moveq	#GLOW_H,d3
	bsr	plane_make
	bsr	scene_reset

	lea	dev_mfdb,a1		; one plane: the same in the screen's
	move.l	#logo_std,FD_ADDR(a1)	; form
	move.w	logo_fw,d0
	move.w	logo_h,d1
	bsr	mfdb_dims
	lea	pan_mfdb,a1
	move.l	#pan_std,FD_ADDR(a1)
	move.w	pan_fw,d0
	move.w	pan_h,d1
	bsr	mfdb_dims
	lea	frm_mfdb,a1
	move.l	#out_buf,FD_ADDR(a1)
	bsr	mfdb_dims
	lea	glow_mfdb,a1
	move.l	#glow_std,FD_ADDR(a1)
	move.w	glow_fw,d0
	move.w	glow_h,d1
	bsr	mfdb_dims
	st	logo_ok
.out:	movem.l	(sp)+,d0-d7/a0-a2
	ENDC
	rts

	IFD	LOGO
; mfdb_dims -- a1 = an MFDB: one plane, d0 words a line, d1 lines.
mfdb_dims:
	movem.l	d0,-(sp)
	move.w	d0,FD_WD(a1)
	lsl.w	#4,d0
	move.w	d0,FD_W(a1)
	move.w	d1,FD_H(a1)
	clr.w	FD_STAND(a1)
	move.w	#1,FD_PLANES(a1)
	movem.l	(sp)+,d0
	rts

; plane_make -- a plane for this screen: a0 = it in the file, d0 words a
; line, of them d2 from word d1 on, d3 lines -> a1, every line (pix_shape
; 1) or every column (2) twice.
plane_make:
	movem.l	d0-d6/a0-a2,-(sp)
	move.b	pix_shape,d6
	sub.w	d2,d0			; from a line's last word to the next
	add.w	d0,d0			; line's first
	move.w	d0,d5
	add.w	d1,d1
	add.w	d1,a0
	subq.w	#1,d2
	subq.w	#1,d3
.line:	move.w	d2,d4
	move.l	a1,a2			; the line's start, to copy it
.word:	move.w	(a0)+,d0
	cmp.b	#2,d6
	beq.s	.cols
	move.w	d0,(a1)+
	bra.s	.next
.cols:	bsr	bits_twice
	move.l	d0,(a1)+
.next:	dbf	d4,.word
	add.w	d5,a0
	cmp.b	#1,d6
	bne.s	.lnext
	move.w	d2,d4			; the line again
.again:	move.w	(a2)+,(a1)+
	dbf	d4,.again
.lnext:	dbf	d3,.line
	movem.l	(sp)+,d0-d6/a0-a2
	rts

; bits_twice -- d0.w with every bit twice -> d0.l: a line of one plane
; twice as wide.
bits_twice:
	movem.l	d1-d2,-(sp)
	moveq	#0,d1
	moveq	#15,d2
.bit:	lsl.l	#2,d1
	lsl.w	#1,d0
	bcc.s	.zero
	addq.l	#3,d1
.zero:	dbf	d2,.bit
	move.l	d1,d0
	movem.l	(sp)+,d1-d2
	rts

; scene_reset -- the winter picture without fallen snow: pan_std for the
; screen, solid as in the file.
scene_reset:
	movem.l	d0-d3/a0-a1,-(sp)
	lea	pan_bin+4,a0
	lea	pan_std,a1
	moveq	#PAN_WD,d0
	move.w	pan_cut,d1
	move.w	pan_wd,d2
	moveq	#PAN_H,d3
	bsr	plane_make
	lea	PAN_PLANE(a0),a0	; solid: the same words, nothing twice
	lea	solid,a1
	move.b	pix_shape,-(sp)
	clr.b	pix_shape
	bsr	plane_make
	move.b	(sp)+,pix_shape
	movem.l	(sp)+,d0-d3/a0-a1
	rts

; blit -- part d0,d1 to d2,d3 (inclusive) of the plane in the MFDB a1 to
; the screen, its pixel 0,0 at org_x, org_y, only within clp.  d4.l = the
; pens of its set and its other pixels (words), d5.w = 1 replace, 2
; transparent.
blit:	movem.l	d0-d3/d6-d7/a0,-(sp)
	move.w	org_x,d6
	move.w	org_y,d7
	add.w	d6,d0			; on the screen
	add.w	d6,d2
	add.w	d7,d1
	add.w	d7,d3
	lea	clp,a0
	cmp.w	(a0)+,d0
	bge.s	.x1
	move.w	-2(a0),d0
.x1:	cmp.w	(a0)+,d1
	bge.s	.y1
	move.w	-2(a0),d1
.y1:	cmp.w	(a0)+,d2
	ble.s	.x2
	move.w	-2(a0),d2
.x2:	cmp.w	(a0)+,d3
	ble.s	.y2
	move.w	-2(a0),d3
.y2:	cmp.w	d0,d2
	blt.s	.out
	cmp.w	d1,d3
	blt.s	.out
	movem.w	d0-d3,v_ptsin+8		; the destination
	sub.w	d6,d0
	sub.w	d6,d2
	sub.w	d7,d1
	sub.w	d7,d3
	movem.w	d0-d3,v_ptsin		; the source
	move.w	d5,v_intin
	move.l	d4,v_intin+2
	move.l	a1,contrl+14
	move.l	#scr_mfdb,contrl+18
	moveq	#121,d0			; vrt_cpyfm
	moveq	#4,d1
	moveq	#3,d2
	bsr	vdi
.out:	movem.l	(sp)+,d0-d3/d6-d7/a0
	rts

; blit_all -- the whole plane in the MFDB a1; the rest as blit.
blit_all:
	movem.l	d0-d3,-(sp)
	moveq	#0,d0
	moveq	#0,d1
	move.w	FD_W(a1),d2
	subq.w	#1,d2
	move.w	FD_H(a1),d3
	subq.w	#1,d3
	bsr	blit
	movem.l	(sp)+,d0-d3
	rts
	ENDC

; logo_draw -- G_USERDEF: the AES calls it with the PARMBLK on the stack.
; The logo, or in winter the winter picture, copied into the object with
; vrt_cpyfm, only within the clipping rectangle.  The logo: pen 1 black for
; the set bits, pen 0 white for the others; the winter picture the other
; way round, and with sixteen colours or more the lit window in pen 6,
; yellow, else it stays white.  d0 = 0: no state left for the AES
; to draw.
PB_X		equ	10
PB_Y		equ	12
PB_W		equ	14
PB_XC		equ	18
PB_YC		equ	20
PB_WC		equ	22
PB_HC		equ	24
logo_draw:
	move.l	4(sp),a0
	movem.l	d1-d7/a1-a6,-(sp)
	IFD	LOGO
	move.w	PB_X(a0),org_x
	move.w	PB_Y(a0),org_y
	move.w	PB_XC(a0),d0
	move.w	PB_YC(a0),d1
	move.w	d0,clp
	move.w	d1,clp+2
	add.w	PB_WC(a0),d0
	add.w	PB_HC(a0),d1
	subq.w	#1,d0
	subq.w	#1,d1
	move.w	PB_X(a0),d2		; not beyond the object: with the columns
	add.w	PB_W(a0),d2		; twice the logo's form is wider than its
	subq.w	#1,d2			; place, over the dialog's frame
	cmp.w	d2,d0
	ble.s	.right
	move.w	d2,d0
.right:	move.w	d0,clp+4
	move.w	d1,clp+6
	moveq	#1,d5			; MD_REPLACE
	tst.b	winter
	bne.s	.winter
	move.w	logo_x,d0
	add.w	d0,org_x
	move.w	logo_y,d0
	add.w	d0,org_y
	lea	dev_mfdb,a1
	move.l	#$00010000,d4
	bsr	blit_all
	bra.s	.out
.winter:
	lea	pan_mfdb,a1
	moveq	#1,d4
	bsr	blit_all
	cmp.w	#4,planes
	blo.s	.out
	move.w	glow_x,d0
	add.w	d0,org_x
	move.w	glow_y,d0
	add.w	d0,org_y
	lea	glow_mfdb,a1
	move.l	#$00060000,d4
	moveq	#2,d5			; MD_TRANS
	bsr	blit_all
.out:
	ENDC
	movem.l	(sp)+,d1-d7/a1-a6
	moveq	#0,d0
	rts

; ---------------------------------------------------------------------------
; snow -- a snowfall over the winter picture, SNOW_TIME long or until
; a key or a click (the click that began it has to be over).  Outside the
; season the winter picture and "Merry Christmas!" (in place of "Settings")
; go again at the end.
snow:
	IFD	LOGO
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	#3,int_in		; wind_update(BEG_MCTRL): the clicks
	move.w	#107,d0			; are ours
	bsr	aes
	bsr	scene_reset
	st	winter
	tst.b	season
	bne.s	.shown
	move.w	obj_logo,d0
	addq.w	#1,d0
	mulu	#OB_SIZE,d0
	lea	objs,a0
	move.l	#t_xmas,12(a0,d0.l)
.shown:	move.w	obj_logo,int_in		; objc_offset
	move.l	#objs,addr_in
	move.w	#44,d0
	bsr	aes
	move.w	int_out+2,d2
	move.w	int_out+4,d3
	lea	snow_rect,a0		; the picture and "Settings"
	move.w	dlg_rect,(a0)
	move.w	d3,2(a0)
	move.w	dlg_rect+4,4(a0)
	move.w	pan_h,d0
	add.w	char_h,d0
	add.w	char_h,d0
	move.w	d0,6(a0)
	bsr	draw

	move.w	#256,d0			; M_OFF
	bsr	mouse
	move.w	d2,org_x		; blit: the screen, inclusive
	move.w	d3,org_y
	clr.l	clp
	move.w	scr_w,d0
	subq.w	#1,d0
	move.w	d0,clp+4
	move.w	scr_h,d0
	subq.w	#1,d0
	move.w	d0,clp+6
	bsr	flakes_make
	move.w	#SNOW_TIME,snow_n
	clr.b	let_go
	bsr	ticks
	move.l	d0,d6			; the last picture's time

.frame:	bsr	flakes_draw		; into out_buf
	bsr	ticks			; what is left of the step, in ms, and
	sub.l	d6,d0			; at least 5 for the other programs
	moveq	#SNOW_STEP,d1
	sub.l	d0,d1
	bgt.s	.wait
	moveq	#1,d1
.wait:	mulu	#5,d1
	move.w	#1+32,int_in		; evnt_multi: a key or the time and,
	clr.l	int_in+2		; once the first click is over, the
	clr.w	int_in+6		; left button going down: the AES
	tst.b	let_go			; keeps a click that is over before
	beq.s	.multi			; the picture is drawn, graf_mkstate
	addq.w	#2,int_in		; does not
	move.w	#1,int_in+2
	move.l	#$10001,int_in+4
.multi:	move.w	d1,int_in+28
	clr.w	int_in+30
	move.l	#msg_buf,addr_in
	move.w	#25,d0
	bsr	aes
	btst	#0,d0
	bne.s	.end
	btst	#1,d0
	bne.s	.down
	tst.b	let_go			; no graf_mkstate after the first
	bne.s	.go			; click: it can take a click away
	bsr	button
	seq	let_go			; up
	bra.s	.go
.down:	cmp.w	#SNOW_TIME-12,snow_n	; not the second half of a double
	blo.s	.end			; click
.go:	move.w	#Vsync,-(sp)
	trap	#14
	addq.l	#2,sp
	bsr	snow_show
	bsr	ticks			; the steps it took, at least one
	move.l	d0,d1
	sub.l	d6,d1
	move.l	d0,d6
	divu	#SNOW_STEP,d1
	tst.w	d1
	bne.s	.took
	moveq	#1,d1
.took:	sub.w	d1,snow_n
	bgt	.frame

.end:	bsr	button			; form_do must not take the click
	bne.s	.end
	move.w	#257,d0			; M_ON
	bsr	mouse
	tst.b	season
	bne.s	.stay
	clr.b	winter
	move.w	obj_logo,d0
	addq.w	#1,d0
	mulu	#OB_SIZE,d0
	lea	objs,a0
	move.l	#t_sub,12(a0,d0.l)
.stay:	lea	snow_rect,a0
	bsr	draw
	move.w	#2,int_in		; wind_update(END_MCTRL)
	move.w	#107,d0
	bsr	aes
	movem.l	(sp)+,d0-d7/a0-a6
	ENDC
	rts

	IFD	LOGO
; ticks -- d0.l = the system's 200 Hz counter.
ticks:	movem.l	d1-d2/a0-a2,-(sp)
	pea	.read(pc)
	move.w	#Supexec,-(sp)
	trap	#14
	addq.l	#6,sp
	movem.l	(sp)+,d1-d2/a0-a2
	rts
.read:	move.l	_hz_200.w,d0
	rts

; button -- Z clear while a mouse button is down (graf_mkstate).
button:	move.w	#79,d0
	bsr	aes
	move.w	int_out+6,d0
	and.w	#3,d0
	rts

; snow_show -- out_buf to the screen, but for the window: its yellow lies
; on the picture and would flicker.
snow_show:
	movem.l	d0-d5/a1,-(sp)
	lea	frm_mfdb,a1
	moveq	#1,d4			; pens 0 white, 1 black
	moveq	#1,d5
	moveq	#0,d0			; above the window
	moveq	#0,d1
	move.w	pan_w,d2
	subq.w	#1,d2
	move.w	glow_y,d3
	subq.w	#1,d3
	bsr	blit
	move.w	glow_y,d1		; below it
	add.w	glow_h,d1
	move.w	pan_h,d3
	subq.w	#1,d3
	bsr	blit
	move.w	d1,d3			; right of it
	subq.w	#1,d3
	move.w	glow_y,d1
	move.w	glow_x,d0
	add.w	glow_w,d0
	bsr	blit
	moveq	#0,d0			; left of it
	move.w	glow_x,d2
	subq.w	#1,d2
	bsr	blit
	movem.l	(sp)+,d0-d5/a1
	rts

; random -- d0.w = 0 to d0.w-1.
random:	move.l	d1,-(sp)
	move.w	seed,d1
	mulu	#25173,d1
	add.w	#13849,d1
	move.w	d1,seed
	mulu	d1,d0
	swap	d0
	move.l	(sp)+,d1
	rts

; flakes_make -- the flakes, all above the picture, so that the snow begins
; slowly.
flakes_make:
	movem.l	d0-d2/a0-a2,-(sp)
	move.w	#Random,-(sp)
	trap	#14
	addq.l	#2,sp
	move.w	d0,seed
	move.w	#FLAKES,flake_n
	cmp.b	#2,pix_shape
	bne.s	.n
	move.w	#FLAKES_CUT,flake_n
.n:	lea	flakes,a0
	move.w	flake_n,d1
	subq.w	#1,d1
.one:	bsr	flake_new
	move.w	#75*16,d0
	bsr	random
	sub.w	d0,FL_Y(a0)
	lea	FL_SIZE(a0),a0
	dbf	d1,.one
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; flake_new -- a0 = a flake: a new one above the picture; one in four big
; and faster.  None any more in the last SNOW_LAST pictures.
flake_new:
	move.l	d0,-(sp)
	move.w	pan_lw,d0
	bsr	random
	lsl.w	#4,d0
	move.w	d0,FL_X(a0)
	move.w	#-2*16,FL_Y(a0)
	clr.w	FL_BIG(a0)
	moveq	#4,d0
	bsr	random
	tst.w	d0
	bne.s	.small
	move.w	#1,FL_BIG(a0)
	moveq	#8,d0
	bsr	random
	add.w	#13,d0
	bra.s	.v
.small:	moveq	#8,d0
	bsr	random
	addq.w	#7,d0
.v:	move.w	d0,FL_V(a0)
	move.l	(sp)+,d0
	rts

; flakes_draw -- one picture on: the winter picture with the snow that
; lies, and every flake moved and drawn into out_buf.  A small flake stays
; on what is solid below it; a big one falls in front of everything.
flakes_draw:
	movem.l	d0-d7/a0-a2,-(sp)
	lea	pan_std,a0
	lea	out_buf,a1
	move.w	pan_fw,d0		; fw * 2 * h / 4 longs, h even
	mulu	pan_h,d0
	lsr.l	#1,d0
	subq.w	#1,d0
.copy:	move.l	(a0)+,(a1)+
	dbf	d0,.copy

	lea	flakes,a0
	move.w	flake_n,d7
	subq.w	#1,d7
.flake:	cmp.w	#FL_GONE,FL_Y(a0)
	beq	.next
	moveq	#13,d0			; a little to the left or right
	bsr	random
	subq.w	#6,d0
	add.w	FL_X(a0),d0
	bpl.s	.x0
	moveq	#0,d0
.x0:	move.w	d0,FL_X(a0)
	move.w	FL_V(a0),d1
	add.w	d1,FL_Y(a0)
	asr.w	#4,d0			; whole pixels
	move.w	FL_Y(a0),d1
	asr.w	#4,d1
	bmi.s	.next
	cmp.w	#PAN_H-1,d1
	bge.s	.again
	tst.w	FL_BIG(a0)
	bne.s	.big
	addq.w	#1,d1			; solid below it?
	bsr	solid_at
	beq.s	.falls
	subq.w	#1,d1			; it stays
	bsr	solid_set
	lea	pan_std,a1
	bsr	dot
	lea	out_buf,a1
	bsr	dot
.again:	bsr	flake_new
	cmp.w	#SNOW_LAST,snow_n
	bge.s	.next
	move.w	#FL_GONE,FL_Y(a0)
	bra.s	.next
.falls:	subq.w	#1,d1
	lea	out_buf,a1
	bsr	dot
	bra.s	.next
.big:	lea	out_buf,a1		; two by two
	bsr	dot
	addq.w	#1,d0
	bsr	dot
	addq.w	#1,d1
	bsr	dot
	subq.w	#1,d0
	bsr	dot
.next:	lea	FL_SIZE(a0),a0
	dbf	d7,.flake
	movem.l	(sp)+,d0-d7/a0-a2
	rts

; solid_at, solid_set -- is pixel d0,d1 of the picture solid (Z clear)?
; Make it so.  Outside: not solid, nothing.
solid_at:
	movem.l	d0/d2/a1,-(sp)
	bsr	solid_adr
	bne.s	.no
	btst	d0,(a1)
	bra.s	.out
.no:	moveq	#0,d0
.out:	movem.l	(sp)+,d0/d2/a1
	rts
solid_set:
	movem.l	d0/d2/a1,-(sp)
	bsr	solid_adr
	bne.s	.out
	bset	d0,(a1)
.out:	movem.l	(sp)+,d0/d2/a1
	rts

; solid_adr -- pixel d0,d1 of solid: a1 its byte, d0 its bit (modulo 8),
; Z set; Z clear outside.  Takes d2.
solid_adr:
	cmp.w	pan_lw,d0
	bhs.s	.no
	cmp.w	#PAN_H,d1
	bhs.s	.no
	move.w	pan_wd,d2
	add.w	d2,d2
	mulu	d1,d2
	lea	solid,a1
	add.l	d2,a1
	move.w	d0,d2
	lsr.w	#3,d2
	add.w	d2,a1
	not.w	d0
	moveq	#0,d2
	rts
.no:	moveq	#1,d2
	rts

; dot -- pixel d0,d1 of the picture white in the plane at a1 (pan_std or
; out_buf), two high or two wide where lines or columns are twice.
; Outside: nothing.
dot:	movem.l	d0-d3/a1,-(sp)
	cmp.w	pan_lw,d0
	bhs.s	.out
	cmp.w	#PAN_H,d1
	bhs.s	.out
	move.w	pan_fw,d3
	add.w	d3,d3
	cmp.b	#1,pix_shape
	bne.s	.high
	add.w	d1,d1
.high:	mulu	d3,d1
	add.l	d1,a1
	cmp.b	#2,pix_shape
	bne.s	.wide
	add.w	d0,d0
.wide:	move.w	d0,d2
	lsr.w	#3,d2
	add.w	d2,a1
	not.w	d0
	bset	d0,(a1)
	tst.b	pix_shape
	beq.s	.out
	cmp.b	#1,pix_shape
	beq.s	.two
	subq.w	#1,d0
	bset	d0,(a1)
	bra.s	.out
.two:	bset	d0,(a1,d3.w)
.out:	movem.l	(sp)+,d0-d3/a1
	rts
	ENDC

; ---------------------------------------------------------------------------
; aes -- d0 = the opcode (counts from aes_counts); int_in and addr_in set.
; d0 = int_out[0].  Keeps every other register.
aes:	movem.l	d1-d2/a0-a2,-(sp)
	lea	control,a0
	move.w	d0,(a0)
	lea	aes_counts,a1
.find:	move.w	(a1)+,d1
	beq.s	.go			; not in the table: none
	cmp.w	d0,d1
	beq.s	.got
	addq.l	#8,a1
	bra.s	.find
.got:	move.l	(a1)+,2(a0)
	move.l	(a1)+,6(a0)
.go:	move.l	#aespb,d1
	move.w	#$C8,d0
	trap	#2
	move.w	int_out,d0
	movem.l	(sp)+,d1-d2/a0-a2
	rts

; vdi_esc -- VDI escape 5, sub-opcode d0, on the AES's workstation.
vdi_esc:
	movem.l	d0-d2/a0-a2,-(sp)
	lea	contrl,a0
	move.w	#5,(a0)
	clr.w	2(a0)
	clr.w	6(a0)
	move.w	d0,10(a0)
	move.w	vdi_handle,12(a0)
	move.l	#vdipb,d1
	moveq	#$73,d0
	trap	#2
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; opcode, int_in, int_out, addr_in, addr_out
aes_counts:
	dc.w	10,0,1,0,0		; appl_init
	dc.w	19,0,1,0,0		; appl_exit
	dc.w	42,6,1,1,0		; objc_draw
	dc.w	44,1,3,1,0		; objc_offset
	dc.w	25,16,7,1,0		; evnt_multi
	dc.w	50,1,1,1,0		; form_do
	dc.w	51,9,1,0,0		; form_dial
	dc.w	52,1,1,1,0		; form_alert
	dc.w	54,0,5,1,0		; form_center
	dc.w	77,0,5,0,0		; graf_handle
	dc.w	78,1,1,1,0		; graf_mouse
	dc.w	79,0,5,0,0		; graf_mkstate
	dc.w	104,2,5,0,0		; wind_get
	dc.w	107,1,1,0,0		; wind_update
	dc.w	114,1,1,1,0		; rsrc_obfix
	dc.w	0

; ---------------------------------------------------------------------------
; The settings: set_table, set_help, Settings_read (with SETTINGS_HELP).
	include	"SETTINGS.S"

	SECTION	data,data

	IFGT	2*PAN_PLANE-OUT_MAX
	fail	"the winter picture is put together in out_buf"
	ENDC
	IFNE	SET_OFF
	fail	"MUSIC on the ST and the Falcon takes SET_OFF as 0"
	ENDC
	IFEQ	SET_DSP*SET_CPU
	fail	"K_AMI takes 0 as no AMIGA value"
	ENDC

aespb:		dc.l	control,global,int_in,int_out,addr_in,addr_out
vdipb:		dc.l	contrl,v_intin,v_ptsin,v_intout,v_ptsout
logo_user:	dc.l	logo_draw,0	; USERBLK of the logo
	IFD	LOGO
logo_bin:	incbin	"ambercfg_logo.bin"
pan_bin		equ	logo_bin+6+LOGO_PLANE
glow_bin	equ	pan_bin+4+2*PAN_PLANE
		even
	ENDC

tmpl:		incbin	"amber.inf"
tmpl_end:
		even
inf_name:	dc.b	"AMBFILES",92,"AMBER.INF",0
build_name:	dc.b	"AMBFILES",92,"BUILD.TXT",0
amber_name:	dc.b	"AMBER.TOS",0
cmd_line:	dc.b	1,"C",0		; the loader: no start page
t_title:	dc.b	"Ambermoon settings",0
t_sub:		dc.b	"    Settings    ",0	; T_SUB_LEN
t_xmas:		dc.b	"Merry Christmas!",0
t_sysinfo:	dc.b	"System information",0
t_start:	dc.b	"Start",0
t_info:		dc.b	"Info",0
t_quit:		dc.b	"Quit",0
t_ok:		dc.b	"OK",0
t_default:	dc.b	" (default)",0
t_none:		dc.b	0
t_music:	dc.b	"MUSIC",0
t_variant:	dc.b	"VARIANT",0
t_v_falcon:	dc.b	"FALCON",0
t_v_tt:		dc.b	"TT",0
t_e_falcon:	dc.b	"256 colours, Amiga music",0	; EXP_W less " (default)"
t_e_tt:		dc.b	"256 colours, Amiga music",0
t_amiga:	dc.b	"AMIGA",0
t_e_dsp:	dc.b	"Amiga music, DSP mixes",0	; EXP_W less " (default)"
t_e_cpu:	dc.b	"Amiga music, CPU mixes",0
t_no_amber:	dc.b	"[3][AMBER.TOS is not|in this folder.][ OK ]",0
t_no_write:	dc.b	"[3][AMBFILES",92,"AMBER.INF|could not be written.][ OK ]",0
t_no_build:	dc.b	"no AMBFILES",92,"BUILD.TXT",0
ym_name:	dc.b	"AMBFILES",92,"MUSIK_YM.BIN",0
t_port:		dc.b	"Port",0
t_game:		dc.b	"Game",0
t_ym:		dc.b	"YM music",0
t_ym_yes:	dc.b	"installed",0
t_ym_no:	dc.b	"not installed",0
t_machine:	dc.b	"Machine",0
t_cpu:		dc.b	"CPU",0
t_fpu:		dc.b	"FPU",0
t_screen:	dc.b	"Screen",0
t_colours:	dc.b	"Colours",0
t_free:		dc.b	"free",0
t_3dview:	dc.b	"3D view",0
t_textured:	dc.b	"textured floor and ceiling (68020+)",0
t_plain:	dc.b	"plain floor and ceiling (68000)",0
t_for_game:	dc.b	"for the game files ",0
t_st:		dc.b	"ST",0
t_ste:		dc.b	"STE",0
t_mste:		dc.b	"Mega STE",0
t_stbook:	dc.b	"ST Book",0
t_tt:		dc.b	"TT",0
t_falcon:	dc.b	"Falcon",0
t_atari:	dc.b	"Atari",0
t_680:		dc.b	"680",0
t_fpu060:	dc.b	"68060",0
t_fpu040:	dc.b	"68040",0
t_fpu882:	dc.b	"68882",0
t_fpu881:	dc.b	"68881",0
t_fpu88x:	dc.b	"68881/2",0
t_sfp004:	dc.b	"SFP004",0
t_nofpu:	dc.b	"none",0
t_tos:		dc.b	"TOS",0
t_emutos:	dc.b	"EmuTOS",0
t_mono:		dc.b	" mono",0
t_rgb:		dc.b	" RGB",0
t_vga:		dc.b	" VGA",0
t_tv:		dc.b	" TV",0
t_stram:	dc.b	"ST-RAM",0
t_ttram:	dc.b	"TT-RAM",0
t_fastram:	dc.b	"Fast RAM",0
t_altram:	dc.b	"Alt-RAM",0
		even

	SECTION	bss,bss

control:	ds.w	5
global:		ds.w	15
int_in:		ds.w	16
int_out:	ds.w	7
addr_in:	ds.l	3
addr_out:	ds.l	1
contrl:		ds.w	12
v_intin:	ds.w	16
v_ptsin:	ds.w	16
v_intout:	ds.w	48		; v_opnvwk and vq_extnd: 45
v_ptsout:	ds.w	16
vdi_handle:	ds.w	1		; the AES's workstation
my_handle:	ds.w	1		; ours, 0 without
scr_w:		ds.w	1
scr_h:		ds.w	1
planes:		ds.w	1
tree:		ds.l	1		; the tree add_obj, draw and center take
hw_n:		ds.w	1		; info rows about the machine
info_rect:	ds.w	4
obj_info:	ds.w	1
obj_ok:		ds.w	1
obj_logo:	ds.w	1
obj_rule:	ds.w	1
dev_mfdb:	ds.b	FD_SIZE
scr_mfdb:	ds.b	FD_SIZE		; fd_addr 0: the screen
char_h:		ds.w	1
dlg_rect:	ds.w	4
clip:		ds.w	4
obj_n:		ds.w	1
obj_start:	ds.w	1
obj_quit:	ds.w	1
key_n:		ds.w	1
info_n:		ds.w	1
ted_n:		ds.w	1
mch:		ds.l	1		; the cookies, 0 without
cpu:		ds.l	1
fpu:		ds.l	1
var_key:	ds.l	1		; VARIANT's record, 0 without
mus_key:	ds.l	1		; MUSIC's record, 0 without
st_top:		ds.l	1
fast_total:	ds.l	1
etos_ver:	ds.l	1		; EmuTOS's own version, 0 without
tos_ver:	ds.w	1
logo_w:		ds.w	1		; the logo on the screen, pixels
logo_h:		ds.w	1
logo_fw:	ds.w	1		; words per line of its forms
pan_w:		ds.w	1		; the winter picture on the screen
pan_h:		ds.w	1
pan_fw:		ds.w	1
pan_wd:		ds.w	1		; it before lines or columns are drawn
pan_lw:		ds.w	1		; twice: words a line, width
pan_cut:	ds.w	1		; its first word in the file
logo_x:		ds.w	1		; the logo in it, on the screen
logo_y:		ds.w	1
glow_x:		ds.w	1		; the lit window in it, on the screen
glow_y:		ds.w	1
glow_w:		ds.w	1
glow_h:		ds.w	1
glow_fw:	ds.w	1		; words a line of its plane
org_x:		ds.w	1		; blit: the source's place on the screen
org_y:		ds.w	1
clp:		ds.w	4		; and the limits, inclusive
snow_n:		ds.w	1		; pictures left
flake_n:	ds.w	1
seed:		ds.w	1
snow_rect:	ds.w	4
msg_buf:	ds.w	8
pan_mfdb:	ds.b	FD_SIZE
frm_mfdb:	ds.b	FD_SIZE
glow_mfdb:	ds.b	FD_SIZE
is_falcon:	ds.b	1
is_tt:		ds.b	1
is_emutos:	ds.b	1
has_mxalloc:	ds.b	1
changed:	ds.b	1
pix_shape:	ds.b	1		; pix_kind: 0, 1 wide, 2 tall, -1
logo_ok:	ds.b	1
season:		ds.b	1		; December
winter:		ds.b	1		; the winter picture shows
let_go:		ds.b	1		; the button was up since the click
token:		ds.b	SET_TOKEN
dec_buf:	ds.b	12
dec_end:
		even
objs:		ds.b	OB_SIZE*OBJ_MAX
iobjs:		ds.b	OB_SIZE*OBJ_MAX
teds:		ds.b	TE_SIZE*TED_MAX
keys:		ds.b	K_SIZE*KEY_MAX
info_buf:	ds.b	ROW_LEN*INFO_MAX
	IFD	LOGO
logo_std:	ds.b	2*LOGO_PLANE	; lines or columns twice
pan_std:	ds.b	2*PAN_PLANE
glow_std:	ds.b	2*GLOW_WD*2*GLOW_H
solid:		ds.b	PAN_PLANE	; never twice
flakes:		ds.b	FL_SIZE*FLAKES
	ENDC
build_buf:	ds.b	BUILD_MAX
out_buf:	ds.b	OUT_MAX		; and the picture with the flakes
		ds.b	4096
stack_end:
