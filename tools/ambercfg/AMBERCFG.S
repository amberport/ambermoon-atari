; ***************************************************************************
; AMBERCFG.S -- AMBERCFG.PRG: the settings of AMBER.INF in a GEM dialog,
; then Ambermoon.
;
; Lies beside AMBER.TOS in ATARI\.  At the top the dialog shows the machine
; as it reports itself (cookies _MCH, _CPU, _FPU, the TOS header or
; EmuTOS's own version, the RAM: TT-RAM or Fast RAM from ramvalid/ramtop,
; else Alt-RAM free from Mxalloc, on the Falcon the monitor) and the build
; from AMBFILES\BUILD.TXT; below,
; the settings of AMBFILES\AMBER.INF.  A click on a value switches to the
; next one, and the line below explains it.  Start (Return) writes
; AMBER.INF if anything changed and starts AMBER.TOS from this folder
; with the line "C", so the loader leaves out the engine's start page (this
; dialog has shown machine, build and settings already; an older AMBER.TOS
; ignores the line); Quit ends without saving.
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
; **The game variant** (VARIANT, Falcon and TT): its value OWN shows as
; this machine's name, FALCON or TT, with that machine's explanation
; (own_text); the file keeps OWN, as one AMBER.INF serves every machine.  On the Falcon with ST the ST's programs run and
; play YM, so MUSIC then shows only OFF and YM, as on the ST, and keeps
; the Falcon's value for the way back.  The key is found by its name; with
; another set_table (no VARIANT) the dialog works as before.
;
; Only the keys for this machine are shown (set_help's SET_FOR_*: BOTH
; every machine, FALCON the Falcon, ST the ST family, FALCON_TT the Falcon
; and the TT; any other machines value hides a key everywhere); the others
; keep their value.  The TT is a machine of its own for that; otherwise it
; goes with the ST: the ST's defaults, and MUSIC only OFF and YM, as the TT
; plays YM.  A missing line or a value the table does not know shows this
; machine's default, and Start then writes the file, so that every key
; stands in it.
;
; **Saving** writes the whole file anew from the template tools/amber.inf,
; built in, with its comments: in each KEY= line the value is put in and
; the comment kept in its column where the value leaves room.  The user's
; own comments, unknown keys and unknown values are lost.
;
; GEM without a resource file: the object tree is built in code and
; converted by rsrc_obfix.  The info lines and the explanations are G_TEXT
; in the small system font (6 x 6), 8 pixels a line where the system font
; is taller.  At most 38 x 21 characters, so it fits ST low
; (40 x 25).  68000 only; TOS 1.00 to 4.0x (no cookie jar: an ST, 68000).
; Build: sh tools/ambercfg/build.sh -> build/AMBERCFG.PRG.
; ***************************************************************************

Pterm0		equ	0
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
TE_SIZE		equ	28		; TEDINFO
TE_SMALL	equ	5		; te_font: the small system font
TE_COLOR	equ	$1100		; black text, transparent, hollow
SMALL_H		equ	8		; a small line, in pixels

DLG_W		equ	38		; the dialog, in characters
T_TITLE_LEN	equ	18		; "Ambermoon settings"
OBJ_MAX		equ	40
INFO_MAX	equ	6
TED_MAX		equ	INFO_MAX+KEY_MAX
LINE_LEN	equ	40		; an info line: 38 characters and the null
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
K_BTN		equ	26		; w: object of the value
K_EXP		equ	28		; w: object of the explanation
K_TEXT		equ	30		; the explanation shown, EXP_W and a null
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

	bsr	machine_read
	bsr	build_read
	lea	inf_name,a0
	jsr	Settings_read
	bsr	keys_read
	bsr	keys_link
	bsr	tree_make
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
.quit:	move.w	#19,d0			; appl_exit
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
	move.l	#objs,addr_in		; form_center
	move.w	#54,d0
	bsr	aes
	move.l	int_out+2,dlg_rect
	move.l	int_out+6,dlg_rect+4
	clr.w	d0			; form_dial(FMD_START)
	bsr	dial
.draw:	lea	dlg_rect,a0
	bsr	draw
.loop:	clr.w	int_in			; form_do(tree, no edit field)
	move.l	#objs,addr_in
	move.w	#50,d0
	bsr	aes
	and.w	#$7FFF,d0		; without the double click
	cmp.w	obj_start,d0
	beq.s	.start
	cmp.w	obj_quit,d0
	beq.s	.quit
	bsr	key_click
	bra.s	.loop
.start:	bsr	start_check		; d0 = 0: go
	beq.s	.go
	move.w	obj_start,d0		; back: Start no longer selected
	mulu	#OB_SIZE,d0
	lea	objs,a0
	and.w	#~SELECTED,10(a0,d0.l)
	bra.s	.draw
.go:	moveq	#1,d7
	bra.s	.end
.quit:	moveq	#0,d7
.end:	moveq	#3,d0			; form_dial(FMD_FINISH)
	bsr	dial
	clr.w	int_in			; wind_update(END_UPDATE)
	move.w	#107,d0
	bsr	aes
	move.w	d7,d0
	movem.l	(sp)+,d1-d7/a0-a6
	rts

; dial -- form_dial(d0, the dialog's rectangle).
dial:	move.w	d0,int_in
	clr.l	int_in+2
	clr.l	int_in+6
	move.l	dlg_rect,int_in+10
	move.l	dlg_rect+4,int_in+14
	move.w	#51,d0
	bra	aes

; draw -- objc_draw(tree, root, all levels, the rectangle at a0).
draw:	clr.w	int_in
	move.w	#8,int_in+2
	move.l	(a0),int_in+4
	move.l	4(a0),int_in+8
	move.l	#objs,addr_in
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
	beq.s	.plain
	tst.w	K_CUR(a4)		; MUSIC on the ST: OFF <-> on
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
	lea	K_TEXT(a4),a1		; the text, cut to the width
	moveq	#EXP_W-1,d0
.copy:	move.b	(a0)+,(a1)+
	dbeq	d0,.copy
	bne.s	.mark
	subq.l	#1,a1			; back on the null
.mark:	cmp.w	K_DEF(a4),d1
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
	cmp.l	var_key,a4		; VARIANT=OWN: this machine's name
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
	beq.s	.defst
	move.w	d2,d1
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
	clr.w	K_STMUS(a4)		; MUSIC on the ST?
	tst.b	is_falcon
	bne.s	.next
	move.l	K_NAME(a4),a0
	lea	t_music,a1
	bsr	str_eq
	bne.s	.next
	move.w	#1,K_STMUS(a4)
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
	beq.s	.none
	move.l	mus_key,d0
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
; machine_read -- the info lines about the machine.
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

	bsr	info_line		; machine, processor, FPU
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
	lea	t_comma,a0
	bsr	put
	lea	t_680,a0
	bsr	put
	move.l	cpu,d0
	divu	#10,d0
	add.b	#'0',d0
	move.b	d0,(a3)+
	move.b	#'0',(a3)+
	lea	t_comma,a0
	bsr	put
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
	bsr	info_end

	bsr	info_line		; TOS, the Falcon's monitor
	tst.b	is_emutos
	beq.s	.tos
	lea	t_emutos,a0		; EmuTOS: its own version, not os_version
	bsr	put
	move.l	etos_ver,d1		; 0: before 1.0, no extended header
	beq.s	.monitor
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
	beq.s	.monitor
	move.b	#'.',(a3)+
	bsr	put_dec
	bra.s	.monitor
.tos:	lea	t_tos,a0
	bsr	put
	move.w	tos_ver,d0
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
.monitor:
	tst.b	is_falcon
	beq.s	.tosend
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
.tosend:
	bsr	info_end

	move.w	#Sversion,-(sp)		; GEMDOS 0.19 and later know Mxalloc
	trap	#1
	addq.l	#2,sp
	ror.w	#8,d0
	cmp.w	#$0019,d0
	shs	has_mxalloc

	bsr	info_line		; ST-RAM
	lea	t_stram,a0
	bsr	put
	move.l	st_top,d0
	bsr	put_kb
	lea	t_kb_comma,a0
	bsr	put
	moveq	#0,d0
	bsr	mem_free
	bsr	put_kb
	lea	t_kb_free,a0
	bsr	put
	bsr	info_end

	tst.l	fast_total		; TT-RAM or Fast RAM, if there is any
	beq.s	.nofast
	bsr	info_line
	lea	t_fastram,a0
	cmp.w	#MCH_TT,mch
	bne.s	.fname
	lea	t_ttram,a0
.fname:	bsr	put
	move.l	fast_total,d0
	bsr	put_kb
	lea	t_kb_comma,a0
	bsr	put
	moveq	#1,d0
	bsr	mem_free
	bsr	put_kb
	lea	t_kb_free,a0
	bsr	put
	bsr	info_end
	bra.s	.ramend
.nofast:				; other TOS (EmuTOS on an ST, STE): ask GEMDOS
	tst.b	has_mxalloc
	beq.s	.ramend
	moveq	#1,d0
	bsr	mem_free
	tst.l	d0			; 0, or an error from a GEMDOS without it
	ble.s	.ramend
	bsr	info_line
	lea	t_altram,a0
	bsr	put
	bsr	put_kb
	lea	t_kb_free,a0
	bsr	put
	bsr	info_end
.ramend:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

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

; build_read -- the build's name and the game version from BUILD.TXT.
build_read:
	movem.l	d0-d7/a0-a6,-(sp)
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
	bsr	info_line		; line 1: the build
	bsr	text_line
	bsr	info_end
	bsr	next_line		; line 3: the game files
	bsr	next_line
	tst.b	(a0)
	beq.s	.out
	lea	t_for_game,a1		; without "for the game files "
	move.l	a0,a2
.pre:	move.b	(a1)+,d0
	beq.s	.cut
	cmp.b	(a2)+,d0
	beq.s	.pre
	bra.s	.game
.cut:	move.l	a2,a0
.game:	bsr	info_line
	bsr	text_line
	bsr	info_end
	bra.s	.out
.none:	bsr	info_line
	lea	t_no_build,a0
	bsr	put
	bsr	info_end
.out:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; text_line -- from a0 to (a3)+ up to the line's end, at most DLG_W-2
; characters.  a0 stays on the line's end.
text_line:
	moveq	#DLG_W-3,d1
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

; info_line -- a3 = the next free info line.
info_line:
	move.w	info_n,d0
	mulu	#LINE_LEN,d0
	lea	info_buf,a3
	add.l	d0,a3
	rts

; info_end -- close the line at a3.
info_end:
	clr.b	(a3)
	cmp.w	#INFO_MAX,info_n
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

; put_kb -- d0 bytes as kilobytes in decimal to (a3)+.
put_kb:
	movem.l	d0-d3/a0,-(sp)
	moveq	#10,d1
	lsr.l	d1,d0
	bra.s	put_num

; put_dec -- d0 in decimal to (a3)+.
put_dec:
	movem.l	d0-d3/a0,-(sp)
put_num:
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
; tree_make -- the object tree: title, info lines, the shown keys, Start
; and Quit; then rsrc_obfix.
tree_make:
	movem.l	d0-d7/a0-a6,-(sp)
	clr.w	obj_n
	clr.w	ted_n
	moveq	#0,d6			; the shown keys
	lea	keys,a4
	move.w	key_n,d1
	bra.s	.ccount
.cnt:	tst.w	K_SHOWN(a4)
	beq.s	.cnext
	addq.w	#1,d6
.cnext:	lea	K_SIZE(a4),a4
.ccount:
	dbf	d1,.cnt
	add.w	d6,d6			; two lines each
	add.w	info_n,d6
	add.w	#7,d6			; title, gaps, buttons, margins

	moveq	#G_BOX,d0		; the root
	moveq	#0,d1
	moveq	#OUTLINED,d2
	move.l	#ROOT_SPEC,a0
	moveq	#0,d3
	moveq	#0,d4
	moveq	#DLG_W,d5
	bsr	add_obj

	moveq	#G_STRING,d0		; the title
	moveq	#0,d2
	lea	t_title,a0
	moveq	#(DLG_W-T_TITLE_LEN)/2,d3
	moveq	#1,d4
	moveq	#T_TITLE_LEN,d5
	moveq	#1,d6
	bsr	add_obj

	lea	info_buf,a0		; the info lines from line 3
	moveq	#1,d3
	moveq	#3,d4
	moveq	#DLG_W-2,d5
	move.w	info_n,d7
	bra.s	.icount
.info:	moveq	#G_TEXT,d0
	moveq	#0,d1
	move.l	a0,-(sp)
	moveq	#LINE_LEN,d2
	bsr	add_ted
	moveq	#0,d2
	bsr	add_obj
	move.l	(sp)+,a0
	lea	LINE_LEN(a0),a0
	addq.w	#1,d4
.icount:
	dbf	d7,.info

	addq.w	#1,d4			; the keys, after a gap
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

	addq.w	#1,d4			; Start and Quit, after a gap
	moveq	#G_BUTTON,d0
	moveq	#SELECTABLE|DEFAULT|EXIT,d1
	lea	t_start,a0
	moveq	#8,d3
	moveq	#9,d5
	bsr	add_obj
	move.w	d0,obj_start
	moveq	#G_BUTTON,d0
	moveq	#SELECTABLE|EXIT,d1
	lea	t_quit,a0
	moveq	#21,d3
	bsr	add_obj
	move.w	d0,obj_quit
	mulu	#OB_SIZE,d0
	lea	objs,a0
	or.w	#LASTOB,8(a0,d0.l)

	moveq	#0,d7			; characters to pixels
.fix:	move.w	d7,int_in
	move.l	#objs,addr_in
	move.w	#114,d0			; rsrc_obfix
	bsr	aes
	addq.w	#1,d7
	cmp.w	obj_n,d7
	blo.s	.fix

	move.w	char_h,d1		; the small lines SMALL_H high, the
	sub.w	#SMALL_H,d1		; objects below them moved up
	ble.s	.air0
	neg.w	d1
	moveq	#1,d0
.small:	move.w	d0,d2
	mulu	#OB_SIZE,d2
	lea	objs,a0
	cmp.w	#G_TEXT,6(a0,d2.l)
	bne.s	.snext
	move.w	#SMALL_H,22(a0,d2.l)
	addq.w	#1,d0
	bsr	shift_from
	subq.w	#1,d0
.snext:	addq.w	#1,d0
	cmp.w	obj_n,d0
	blo.s	.small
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
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; shift_from -- objects d0 and after d1 pixels down, the root d1 taller.
shift_from:
	movem.l	d0/d2/a0,-(sp)
	lea	objs,a0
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

; add_obj -- a new object, a child of the root (the first is the root):
; d0 type, d1 flags, d2 state, a0 spec, d3 x, d4 y, d5 width, d6 height
; (characters).  d0 = its number.
add_obj:
	movem.l	d7/a1-a2,-(sp)
	lea	objs,a1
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
	lea	objs,a2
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
	dc.w	50,1,1,1,0		; form_do
	dc.w	51,9,1,0,0		; form_dial
	dc.w	52,1,1,1,0		; form_alert
	dc.w	54,0,5,1,0		; form_center
	dc.w	77,0,5,0,0		; graf_handle
	dc.w	78,1,1,1,0		; graf_mouse
	dc.w	107,1,1,0,0		; wind_update
	dc.w	114,1,1,1,0		; rsrc_obfix
	dc.w	0

; ---------------------------------------------------------------------------
; The settings: set_table, set_help, Settings_read (with SETTINGS_HELP).
	include	"SETTINGS.S"

	SECTION	data,data

	IFNE	SET_OFF
	fail	"MUSIC on the ST takes SET_OFF as 0"
	ENDC

aespb:		dc.l	control,global,int_in,int_out,addr_in,addr_out
vdipb:		dc.l	contrl,v_intin,v_ptsin,v_intout,v_ptsout

tmpl:		incbin	"amber.inf"
tmpl_end:
		even
inf_name:	dc.b	"AMBFILES",92,"AMBER.INF",0
build_name:	dc.b	"AMBFILES",92,"BUILD.TXT",0
amber_name:	dc.b	"AMBER.TOS",0
cmd_line:	dc.b	1,"C",0		; the loader: no start page
t_title:	dc.b	"Ambermoon settings",0
t_start:	dc.b	"Start",0
t_quit:		dc.b	"Quit",0
t_default:	dc.b	" (default)",0
t_none:		dc.b	0
t_music:	dc.b	"MUSIC",0
t_variant:	dc.b	"VARIANT",0
t_v_falcon:	dc.b	"FALCON",0
t_v_tt:		dc.b	"TT",0
t_e_falcon:	dc.b	"256 colours, DMA music",0	; EXP_W less " (default)"
t_e_tt:		dc.b	"256 colours, YM music",0
t_no_amber:	dc.b	"[3][AMBER.TOS is not|in this folder.][ OK ]",0
t_no_write:	dc.b	"[3][AMBFILES",92,"AMBER.INF|could not be written.][ OK ]",0
t_no_build:	dc.b	"no AMBFILES",92,"BUILD.TXT",0
t_for_game:	dc.b	"for the game files ",0
t_st:		dc.b	"ST",0
t_ste:		dc.b	"STE",0
t_mste:		dc.b	"Mega STE",0
t_stbook:	dc.b	"ST Book",0
t_tt:		dc.b	"TT",0
t_falcon:	dc.b	"Falcon",0
t_atari:	dc.b	"Atari",0
t_comma:	dc.b	", ",0
t_680:		dc.b	"680",0
t_fpu060:	dc.b	"FPU 68060",0
t_fpu040:	dc.b	"FPU 68040",0
t_fpu882:	dc.b	"FPU 68882",0
t_fpu881:	dc.b	"FPU 68881",0
t_fpu88x:	dc.b	"FPU 68881/2",0
t_sfp004:	dc.b	"FPU SFP004",0
t_nofpu:	dc.b	"no FPU",0
t_tos:		dc.b	"TOS ",0
t_emutos:	dc.b	"EmuTOS",0
t_mono:		dc.b	", mono monitor",0
t_rgb:		dc.b	", RGB monitor",0
t_vga:		dc.b	", VGA monitor",0
t_tv:		dc.b	", TV",0
t_stram:	dc.b	"ST-RAM ",0
t_ttram:	dc.b	"TT-RAM ",0
t_fastram:	dc.b	"Fast RAM ",0
t_altram:	dc.b	"Alt-RAM ",0
t_kb_comma:	dc.b	" KB, ",0
t_kb_free:	dc.b	" KB free",0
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
v_intout:	ds.w	16
v_ptsout:	ds.w	16
vdi_handle:	ds.w	1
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
is_falcon:	ds.b	1
is_tt:		ds.b	1
is_emutos:	ds.b	1
has_mxalloc:	ds.b	1
changed:	ds.b	1
token:		ds.b	SET_TOKEN
dec_buf:	ds.b	12
dec_end:
		even
objs:		ds.b	OB_SIZE*OBJ_MAX
teds:		ds.b	TE_SIZE*TED_MAX
keys:		ds.b	K_SIZE*KEY_MAX
info_buf:	ds.b	LINE_LEN*INFO_MAX
build_buf:	ds.b	BUILD_MAX
out_buf:	ds.b	OUT_MAX
		ds.b	4096
stack_end:
