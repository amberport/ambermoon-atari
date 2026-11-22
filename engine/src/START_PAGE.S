; ***************************************************************************
; START_PAGE.S -- the start page of ENGINE.TOS / ENGINEST.TOS (T43).
;
; User's wish, 2026-11-12 (docs/05b "Wishes to main", Falcon Tempo): the
; bare start lines ("Ladeadresse $...", the build, the AMBER.INF line) stood
; too short to read and looked like an error.  Now one framed page in words:
;
;	+------------------------------------+
;	| Ambermoon Atari 0.9.5 (1b80ad4+)   |
;	| Machine: Falcon                    |
;	| Game files: Ambermoon v1.07        |
;	|             26-3-1994 / English    |
;	| Program at $00123456 (ST-RAM)      |
;	| Music: DSP                         |
;	| Coarse walls: off                  |
;	+------------------------------------+
;	Starting in 5 s, a key goes on now.
;
; The build line leads, as BUILD.TXT has it, so a bug report can copy it
; (user, 2026-11-20); the machine follows (MACHINE_NAME, vorspann.i).
; ST: "Machine: ST(E)", the music shows YM for every MUSIC= but OFF, as the
; ST build plays only YM (MACHINE_YM_ONLY); one line more, "Plain ST: yes"
; or "Plain ST: no (as detected)" (MACHINE_PLAIN_ST, vorspann.i).  A
; missing AMBER.INF or an unknown key in it gets a line too.  The program address leads, with the PC of a crash and
; the symbol map, to the routine (CLAUDE.md "Bombs on the Falcon"); at or
; above $01000000 it is TT-RAM (the CT60).
;
; The framed lines go fresh into AMBFILES\START.TXT at each start, so a bug
; report can carry them; if the file cannot be written (a locked card), the
; game starts all the same.  Then 5 s of _hz_200, a key goes on at once;
; keys already waiting (from the intro) are taken first, the key that
; skips is taken too, so neither reaches the game.
;
; **Shown by AMBER.TOS** (user, 2026-11-21): the loader starts us first
; with the line "P" (MAIN.S), we show the page and end, then come the
; intros and the start menu.  When the loader starts us for the game
; (a line of one character), MAIN.S sets Start_page_quiet: the page goes
; only into START.TXT, now with the address of this load, and nothing is
; shown.  Started alone (tests, an empty line) the page shows as before.
;
; At most 38 characters a line, for the ST's 40 columns.  From MAIN.S after
; Einstellungen_lesen (the settings and the AMBFILES\ folder are known),
; in supervisor mode.  TOS only through Gemdos/Bios.
;   All registers are preserved.
; ***************************************************************************

SP_WIDTH	equ	34		; characters inside "| " and " |"
SP_WAIT		equ	5*200		; 5 s in steps of _hz_200 (user, after T43)
SP_HZ200	equ	$4BA		; _hz_200, the 200 Hz counter of TOS
SP_TT_RAM	equ	$01000000	; from here on the address is TT-RAM

	SECTION	Program,code

Start_page:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	sp_text,a0
	bsr	sp_rule

	bsr	sp_open
	lea	Build_line,a1		; its first line (build/build_name.i)
	bsr	sp_put
	bsr	sp_close

	bsr	sp_open
	lea	sp_t_machine(pc),a1
	bsr	sp_put
	bsr	sp_close

	bsr	sp_open
	lea	sp_t_files(pc),a1
	bsr	sp_put
	lea	Build_version1,a1
	bsr	sp_put
	bsr	sp_close
	bsr	sp_open
	lea	sp_t_indent(pc),a1
	bsr	sp_put
	lea	Build_version2,a1
	bsr	sp_put
	bsr	sp_close

	bsr	sp_open
	lea	sp_t_at(pc),a1
	bsr	sp_put
	lea	start,a1		; the program's first instruction (MAIN.S)
	move.l	a1,d0
	bsr	sp_hex
	lea	sp_t_st_ram(pc),a1
	cmp.l	#SP_TT_RAM,d0
	bcs.b	.st_ram
	lea	sp_t_tt_ram(pc),a1
.st_ram:
	bsr	sp_put
	bsr	sp_close

	bsr	sp_open
	lea	sp_t_music(pc),a1
	bsr	sp_put
	jsr	Musik_inf_lesen		; the choice Musik_install takes (MUSIK_SUP.S)
	moveq	#0,d0
	move.b	mi_wahl,d0
	IFNE	MACHINE_YM_ONLY
	beq.b	.music			; OFF stays OFF
	moveq	#SET_YM,d0		; anything else plays YM (= MI_YM, MUSIK_SUP.S)
.music:
	ENDC
	lea	sp_t_off(pc),a1		; MI_AUS, MI_DSP, MI_CPU, MI_YM in turn
	bra.b	.count
.over:	tst.b	(a1)+
	bne.b	.over
.count:	dbf	d0,.over
	bsr	sp_put
	bsr	sp_close

	bsr	sp_open
	lea	sp_t_coarse(pc),a1
	bsr	sp_put
	lea	sp_t_on(pc),a1
	tst.b	Coarse_walls		; D3_WALLS.S, set by Einstellungen_lesen
	bne.b	.coarse
	lea	sp_t_off_small(pc),a1
.coarse:
	bsr	sp_put
	bsr	sp_close

	IFNE	MACHINE_PLAIN_ST
	bsr	sp_open
	lea	sp_t_plain_yes(pc),a1
	cmp.b	#SET_YES,Settings_plain_st
	beq.b	.plain
	lea	sp_t_plain_no(pc),a1
.plain:
	bsr	sp_put
	bsr	sp_close
	ENDC

	tst.b	Settings_found		; shared/SETTINGS.S
	bne.b	.inf_there
	bsr	sp_open
	lea	sp_t_no_inf(pc),a1
	bsr	sp_put
	bsr	sp_close
	bra.b	.inf_done
.inf_there:
	tst.b	Settings_bad
	beq.b	.inf_done
	bsr	sp_open
	lea	sp_t_unknown(pc),a1
	bsr	sp_put
	lea	Settings_bad,a1
	bsr	sp_put
	bsr	sp_close
.inf_done:
	bsr	sp_rule
	move.l	a0,d7			; the end of the framed lines

	; ---- AMBFILES\START.TXT ----
	lea	sp_t_name(pc),a0
	moveq	#0,d1			; number 0: the name is in a0
	jsr	Datei_name		; AMBFILES\ in front (FILES_SUP.S)
	clr.w	-(sp)			; Fcreate(name, 0)
	move.l	a0,-(sp)
	move.w	#Fcreate,-(sp)
	Gemdos
	addq.l	#8,sp
	tst.w	d0
	bmi.b	.no_file
	move.w	d0,d5
	pea	sp_text			; Fwrite(handle, length, text)
	move.l	d7,d0
	sub.l	#sp_text,d0
	move.l	d0,-(sp)
	move.w	d5,-(sp)
	move.w	#Fwrite,-(sp)
	Gemdos
	lea	12(sp),sp
	move.w	d5,-(sp)		; Fclose(handle)
	move.w	#Fclose,-(sp)
	Gemdos
	addq.l	#4,sp
.no_file:
	tst.b	Start_page_quiet	; the loader showed it already (MAIN.S)
	bne	.done

	; ---- the screen: the page and the closing line ----
	move.l	d7,a0
	lea	sp_t_wait(pc),a1
.last:	move.b	(a1)+,(a0)+
	bne.b	.last
	pea	sp_t_clear(pc)
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	pea	sp_text
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp

	; ---- 5 s, a key goes on at once ----
.flush:	bsr	sp_key_waiting
	beq.b	.waited
	bsr	sp_key_take
	bra.b	.flush
.waited:
	move.l	SP_HZ200.w,d6
.wait:	bsr	sp_key_waiting
	bne.b	.key
	move.l	SP_HZ200.w,d0
	sub.l	d6,d0
	cmp.l	#SP_WAIT,d0
	bcs.b	.wait
	bra.b	.done
.key:	bsr	sp_key_take
.done:
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; sp_key_waiting -- Z clear when a key waits (Bconstat of the keyboard).
sp_key_waiting:
	move.w	#2,-(sp)
	move.w	#Bconstat,-(sp)
	Bios
	addq.l	#4,sp
	tst.w	d0
	rts

; sp_key_take -- takes one key (Bconin of the keyboard).
sp_key_take:
	move.w	#2,-(sp)
	move.w	#Bconin,-(sp)
	Bios
	addq.l	#4,sp
	rts

; sp_rule -- "+" 36 times "-" "+", CR LF to (a0)+.
sp_rule:
	move.b	#'+',(a0)+
	moveq	#SP_WIDTH+2-1,d0
.dash:	move.b	#'-',(a0)+
	dbf	d0,.dash
	move.b	#'+',(a0)+
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	rts

; sp_open -- "| " to (a0)+; a3 = where the line's text begins.
sp_open:
	move.b	#'|',(a0)+
	move.b	#' ',(a0)+
	move.l	a0,a3
	rts

; sp_put -- the string at a1 to (a0)+, up to its null or CR, cut at
; SP_WIDTH characters of the line (a3).  d0 and a1 are lost.
sp_put:
	move.l	a0,d0
	sub.l	a3,d0
	cmp.w	#SP_WIDTH,d0
	bcc.b	.end
	move.b	(a1)+,d0
	beq.b	.end
	cmp.b	#13,d0
	beq.b	.end
	move.b	d0,(a0)+
	bra.b	sp_put
.end:	rts

; sp_close -- blanks up to SP_WIDTH, then " |" CR LF.  d0 is lost.
sp_close:
	move.l	a0,d0
	sub.l	a3,d0
	cmp.w	#SP_WIDTH,d0
	bcc.b	.end
	move.b	#' ',(a0)+
	bra.b	sp_close
.end:	move.b	#' ',(a0)+
	move.b	#'|',(a0)+
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	rts

; sp_hex -- d0.l as eight hex digits to (a0)+.  d0 stays; d1, d2, a1 lost.
sp_hex:
	move.l	d0,d2
	lea	sp_digits(pc),a1
	moveq	#7,d1
.digit:	rol.l	#4,d2
	move.w	d2,-(sp)
	and.w	#$F,d2
	move.b	(a1,d2.w),(a0)+
	move.w	(sp)+,d2
	dbf	d1,.digit
	rts

; ESC E clears the text screen, ESC v wraps long lines (the ST's 40 columns)
sp_t_clear:	dc.b	27,"E",27,"v",0
sp_t_machine:	dc.b	"Machine: "
		MACHINE_NAME		; per machine in vorspann.i
		dc.b	0
sp_t_files:	dc.b	"Game files: ",0
sp_t_indent:	dc.b	"            ",0
sp_t_at:	dc.b	"Program at $",0
sp_t_st_ram:	dc.b	" (ST-RAM)",0
sp_t_tt_ram:	dc.b	" (TT-RAM)",0
sp_t_music:	dc.b	"Music: ",0
sp_t_off:	dc.b	"OFF",0,"DSP",0,"CPU",0,"YM",0	; in the order of MI_*
sp_t_coarse:	dc.b	"Coarse walls: ",0
sp_t_on:	dc.b	"on",0
sp_t_off_small:	dc.b	"off",0
sp_t_plain_yes:	dc.b	"Plain ST: yes",0
sp_t_plain_no:	dc.b	"Plain ST: no (as detected)",0
sp_t_no_inf:	dc.b	"AMBER.INF: none, the defaults",0
sp_t_unknown:	dc.b	"AMBER.INF: unknown ",0
sp_t_wait:	dc.b	"Starting in 5 s, a key goes on now.",13,10,0
sp_t_name:	dc.b	"START.TXT",0
sp_digits:	dc.b	"0123456789ABCDEF"
	even

	SECTION	Fast_BSS,bss
sp_text:	ds.b	16*40		; the page: at most 12 lines of 40 and the closing line
Start_page_quiet:	ds.b	1	; set by MAIN.S: write START.TXT, show nothing
	even
