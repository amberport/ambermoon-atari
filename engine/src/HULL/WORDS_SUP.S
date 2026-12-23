; ===========================================================================
; WORDS_SUP.S -- Unterbau fuer Thalions HULL/WORDS.S.
;
; **Put_text_line** setzt eine Zeile; Thalions WORDS.S ruft es, aber es steht in
; der nicht freigegebenen Bibliothek.  Bis 2026-09-25 lag es in unserer
; src/HULL/WORDS.S neben dem Nachbau von Process_text und Display_text; der
; ist geloescht, und die Datei mit ihm.
;
; **Texte der Bibliothek.**  Thalions Code liest sie ueber feste Marken:
;
;     lea.l Prompts,a0 / jsr Do_text          ; CONTROLS.S, Do_prompt
;     lea.l Race_names,a0 / jsr Find_small_text   ; INVENTOR.S
;     lea.l Age_nr,a0 / jsr DecL_convert      ; schreibt in Age_txt hinein
;
; Die Tabellen muessen also *an* den Marken liegen, nicht hinter Zeigern.
; Im Original stehen sie in AM2_CPU.  The versions 1.1x and later keep them
; in Text.amb, and Lade_texte takes the whole file into Textdaten at run time
; (goal 2).  Where each name lies in it depends on the language (Age_nr -
; Age_txt: "ALTER:012" against "AGE:012"), so Lade_texte works it out and
; writes the address into every place of Thalion's code that holds one
; (tools/text_labels.py and tools/text_places.py say how).  One program fits
; every language of a version.
; ===========================================================================

	SECTION	Fast_DATA,data
	even
; Zeigerliste: MAP/MAP.S holt "move.l 0(a0,d0.w),a0" je Welt.
World_map_names:	dc.l	Weltname_1,Weltname_2,Weltname_3

; The places of Thalion's code that hold a text name's address, for
; Write_text_places.  tools/text_places.py finds them after the link and the
; build links once more with the list (build/textstellen.i, empty the first
; time); the room stays the same, so nothing else moves.  The header: mark,
; Textdaten (below the slots: no place), slot width, slots, room, count.
TEXT_STELLEN_MAX	equ	256		; 179 in 0.9.7
TXST_KOPF	equ	16
	even
Text_stellen:
	dc.l	'TXST'
	dc.l	Textdaten
	dc.w	TEXT_SCHRITT,TEXT_FAECHER,TEXT_STELLEN_MAX
	INCLUDE	"textstellen.i"		; dc.w count, then 6 bytes per place
	ds.b	6*(TEXT_STELLEN_MAX-TEXT_STELLEN_ZAHL)

	SECTION	Fast_BSS,bss
ltx_geladen:	ds.b	1
	even
lt_felder:	ds.w	8		; Parse_text_amb: number fields of a part-4 text
; Rune font on (~RUN1~) or off (~NORM~).  Thalion's Display_text clears it
; before every text; it holds across lines, as in AM2_CPU (9:$A1AD).
Rune_flag:	ds.b	1
	even
; The version lines of the Text.amb loaded, without control bytes, for
; the message of Check_game_files (MAIN.S); empty when none was found.
Found_version:	ds.b	80
	even
	SECTION	Program,code

; ***************************************************************************
; Lade_texte -- Text.amb into Textdaten; the place of every text name worked
; out and its address written into Thalion's code (build/textmarken.i,
; build/textstellen.i; tools/text_labels.py says how).
;
; The file is taken apart as tools/text_labels.py (parse_text_amb) does it,
; one offset per slot into Text_lage (Parse_text_amb); then every place of
; Text_stellen gets Textdaten + the offset of its slot + its offset in the
; slot (Write_text_places), as TOS writes the addresses of a program it loads.
; Thalion's instructions stay as they are, only the addresses in them
; change.  Any language of a version fits the same program.
;
; If the file is larger than TEXT_PUFFER or its layout does not work out,
; Textdaten stays zero and the places keep the slot addresses inside it:
; every name is an empty text (Find_small_text finds zeros, Do_prompt counts
; 0 texts), and Check_game_files stops, because the version lines are empty
; too.  Once; a failure is not repeated.  Supervisor mode (Code_changed).
; All registers are preserved.
;
; Whatever its length, the file's version lines go to Found_version
; (Find_version), so that Check_game_files can name the version found.
; ***************************************************************************
Lade_texte:
	movem.l	d0-d3/a0-a1,-(sp)
	tst.b	ltx_geladen
	bne.b	ltx_out
	st	ltx_geladen
	moveq	#Text_file,d0
	jsr	Load_file		; JH-Huelle und LOB, ausgepackt
	tst.l	d0
	beq.b	ltx_out
	move.w	d0,d3			; d3 = Handle
	jsr	Get_memory_length	; genau die entpackte Groesse
	move.l	d0,d2			; d2 = length
	moveq	#0,d0
	move.w	d3,d0
	jsr	Block_adresse
	move.l	d0,a0
	bsr	Find_version		; for Check_game_files, any length
	cmp.l	#TEXT_PUFFER,d2
	bhi.b	ltx_frei		; too large: Textdaten stays zero
	lea	Textdaten,a1
	move.w	d2,d1
	bra.b	ltx_kop_test
ltx_kop:	move.b	(a0)+,(a1)+
ltx_kop_test:
	dbf	d1,ltx_kop
	bsr	Parse_text_amb		; d0 = 0: every slot has its offset
	tst.l	d0
	bne.b	ltx_leeren
	bsr	Write_text_places
	bra.b	ltx_frei
ltx_leeren:
	lea	Textdaten,a1		; as if nothing had been loaded
	move.w	#TEXT_PUFFER/4-1,d1
ltx_null:	clr.l	(a1)+
	dbf	d1,ltx_null
ltx_frei:
	moveq	#0,d0
	move.w	d3,d0
	jsr	Free_memory
ltx_out:
	movem.l	(sp)+,d0-d3/a0-a1
	rts

; ---------------------------------------------------------------------------
; Parse_text_amb -- the offset of every slot in the Text.amb in Textdaten, in
; the order of text_labels.py's slots(), into Text_lage; the checks of
; parse_text_amb.  What the layout holds that does not depend on the
; language comes from Text_aufbau (build/textmarken.i).  Every word read
; lies on an even offset whatever the file holds (part 1 has an even
; length, part 3 starts at 2 mod 4, lists have whole longwords), so a
; broken file cannot make a 68000 read a word from an odd address.
;   IN : d2.l = length of the file.  OUT: d0.l = 0 when it works out, -1
;   when not.  Other registers are preserved.
; ---------------------------------------------------------------------------
Parse_text_amb:
	movem.l	d1-d7/a0-a5,-(sp)
	lea	Textdaten,a0
	lea	Text_lage,a2		; out: one word per slot
	lea	Text_aufbau,a3
	lea	lt_felder,a5		; the number fields of a part-4 text
	move.l	d2,d7			; d7 = length
	; part 1: longwords, count, count offsets, the texts
	cmp.l	#4,d7
	bcs	ltz_falsch
	moveq	#0,d1
	move.w	2(a0),d1		; count
	cmp.w	(a3),d1
	bne	ltz_falsch
	move.l	d1,d0
	add.l	d0,d0
	addq.l	#4,d0			; d0 = base of the texts
	moveq	#0,d4
	move.w	(a0),d4
	lsl.l	#2,d4
	add.l	d0,d4			; d4 = the prompts, behind part 1
	move.l	d4,d3
	addq.l	#2,d3
	cmp.l	d7,d3
	bhi	ltz_falsch
	lea	4(a0),a1
	subq.w	#1,d1
ltz_t1:	moveq	#0,d3
	move.w	(a1)+,d3
	add.l	d0,d3
	cmp.l	d4,d3			; inside part 1
	bcc	ltz_falsch
	move.w	d3,(a2)+		; Textamb_n
	dbf	d1,ltz_t1
	; part 2: Prompts, word count, length words, the texts
	move.w	d4,(a2)+		; Prompts
	moveq	#0,d1
	move.w	(a0,d4.l),d1		; count
	move.l	d1,d5
	add.l	d5,d5
	add.l	d4,d5
	addq.l	#2,d5			; d5 = behind the length words
	cmp.l	d7,d5
	bhi	ltz_falsch
	lea	2(a0,d4.l),a1
	bra.b	ltz_p_test
ltz_p:	moveq	#0,d3
	move.w	(a1)+,d3
	add.l	d3,d5
ltz_p_test:
	dbf	d1,ltz_p
	; zero bytes up to 2 mod 4
ltz_fill:
	move.l	d5,d0
	addq.l	#2,d0
	and.w	#3,d0
	beq.b	ltz_listen
	cmp.l	d7,d5
	bcc	ltz_falsch
	tst.b	(a0,d5.l)
	bne	ltz_falsch
	addq.l	#1,d5
	bra.b	ltz_fill
	; part 3: lists, [word n][n longwords], the last byte zero
ltz_listen:
	moveq	#0,d6			; list number
ltz_l:	cmp.w	2(a3),d6
	beq.b	ltz_teil4
	move.l	d5,d0
	addq.l	#2,d0			; d0 = the list's texts
	cmp.l	d7,d0
	bhi	ltz_falsch
	moveq	#0,d1
	move.w	(a0,d5.l),d1
	beq	ltz_falsch
	lsl.l	#2,d1
	add.l	d0,d1			; d1 = behind the list
	cmp.l	d7,d1
	bhi	ltz_falsch
	tst.b	-1(a0,d1.l)
	bne	ltz_falsch
	move.w	d0,(a2)+		; the list
	cmp.w	4(a3),d6
	bne.b	ltz_l_weiter
	; Magic_txt: behind the seventh text, as AM2_CPU's start routine
	; counts (1.21 French: behind the list)
	moveq	#7-1,d2
	move.l	d0,d3
ltz_m:	cmp.l	d7,d3
	bcc	ltz_falsch
	move.b	(a0,d3.l),d4
	addq.l	#1,d3
	tst.b	d4
	bne.b	ltz_m
	dbf	d2,ltz_m
	move.w	d3,(a2)+		; Magic_txt
ltz_l_weiter:
	move.l	d1,d5
	addq.w	#1,d6
	bra.b	ltz_l
	; part 4: table of length words with $FFxx before them, the texts
ltz_teil4:
	move.l	d5,d0
	addq.l	#2,d0
	cmp.l	d7,d0
	bhi	ltz_falsch
	moveq	#0,d1
	move.w	(a0,d5.l),d1		; table words
	lea	(a0,d0.l),a1		; the table
	add.l	d1,d1
	add.l	d0,d1			; d1 = the first text
	cmp.l	d7,d1
	bhi	ltz_falsch
	lea	(a0,d1.l),a4		; behind the table
	move.l	d1,d5			; d5 = the text
	move.w	6(a3),d6		; texts expected
	lea	8(a3),a3		; per text: $80 with a name, + number fields
	moveq	#0,d2			; number fields so far
ltz_4:	cmp.l	a4,a1
	bcc	ltz_4_ende
	moveq	#0,d0
	move.w	(a1)+,d0
	cmp.w	#$FF00,d0
	bcs.b	ltz_4_text
	cmp.w	#8,d2			; room in lt_felder
	bcc	ltz_falsch
	and.w	#$FF,d0
	move.w	d2,d3
	add.w	d3,d3
	move.w	d0,(a5,d3.w)		; a number field: its place in the text
	addq.w	#1,d2
	bra.b	ltz_4
ltz_4_text:				; d0 = length of the text
	subq.w	#1,d6
	bmi	ltz_falsch		; more texts than expected
	move.b	(a3)+,d3
	moveq	#$7F,d4
	and.b	d3,d4
	cmp.w	d4,d2			; as many number fields as expected
	bne	ltz_falsch
	tst.w	d0
	beq	ltz_falsch
	move.l	d5,d1
	add.l	d0,d1			; d1 = behind the text
	cmp.l	d7,d1
	bhi	ltz_falsch
	tst.b	-1(a0,d1.l)		; ends in its zero
	bne	ltz_falsch
	move.l	d5,d4			; and has none before
ltz_z:	addq.l	#1,d4
	cmp.l	d1,d4
	bcc.b	ltz_z_gut
	tst.b	-1(a0,d4.l)
	bne.b	ltz_z
	bra	ltz_falsch
ltz_z_gut:
	tst.b	d3
	bpl.b	ltz_f_anfang
	move.w	d5,(a2)+		; the text's name
ltz_f_anfang:
	moveq	#0,d3
ltz_f:	cmp.w	d2,d3
	bcc.b	ltz_f_ende
	move.w	d3,d4
	add.w	d4,d4
	move.w	(a5,d4.w),d4		; place in the text, in front of its end
	addq.w	#1,d4
	cmp.w	d0,d4
	bcc	ltz_falsch
	subq.w	#1,d4
	add.w	d5,d4
	move.w	d4,(a2)+		; the number field's name
	addq.w	#1,d3
	bra.b	ltz_f
ltz_f_ende:
	moveq	#0,d2
	move.l	d1,d5
	bra	ltz_4
ltz_4_ende:
	tst.w	d6			; every text there
	bne.b	ltz_falsch
	tst.w	d2			; no number field left over
	bne.b	ltz_falsch
	; part 5: two bytes, the two version lines, zeros
	addq.l	#2,d5
	moveq	#2-1,d6
ltz_v:	cmp.l	d7,d5
	bcc.b	ltz_falsch
	tst.b	(a0,d5.l)		; not empty
	beq.b	ltz_falsch
	move.w	d5,(a2)+		; Version_string1/2
ltz_v_zeichen:
	cmp.l	d7,d5
	bcc.b	ltz_falsch		; no end zero
	tst.b	(a0,d5.l)
	beq.b	ltz_v_ende
	addq.l	#1,d5
	bra.b	ltz_v_zeichen
ltz_v_ende:
	addq.l	#1,d5
	dbf	d6,ltz_v
ltz_rest:
	cmp.l	d7,d5
	bcc.b	ltz_alle
	tst.b	(a0,d5.l)
	bne.b	ltz_falsch
	addq.l	#1,d5
	bra.b	ltz_rest
ltz_alle:
	lea	Text_lage+2*TEXT_FAECHER,a1	; every slot once
	cmp.l	a1,a2
	bne.b	ltz_falsch
	moveq	#0,d0
	bra.b	ltz_aus
ltz_falsch:
	moveq	#-1,d0
ltz_aus:
	movem.l	(sp)+,d1-d7/a0-a5
	rts

; ---------------------------------------------------------------------------
; Write_text_places -- the address of every text name into its places (the list
; Text_stellen, tools/text_places.py): start of the program text + place
; <- Textdaten + Text_lage[slot] + offset in the slot.  Then the caches
; (Code_changed, D3_SUP.S): the places are in instructions too.
;   Supervisor mode.  All registers are preserved.
; ---------------------------------------------------------------------------
Write_text_places:
	movem.l	d0-d3/a0-a3,-(sp)
	lea	Text_stellen+TXST_KOPF-2,a0	; the count, then the places
	lea	Text_lage,a1
	lea	Textdaten,a2
	lea	start,a3		; the start of the program text (MAIN.S)
	move.w	(a0)+,d1
	bra.b	lte_test
lte_stelle:
	move.l	(a0)+,d0		; place
	moveq	#0,d2
	move.b	(a0)+,d2		; slot
	add.w	d2,d2
	move.w	(a1,d2.w),d2		; its offset in Textdaten
	moveq	#0,d3
	move.b	(a0)+,d3		; offset in the slot
	add.l	d3,d2
	add.l	a2,d2
	move.l	d2,(a3,d0.l)
lte_test:
	dbf	d1,lte_stelle
	jsr	Code_changed		; caches (D3_SUP.S), registers kept
	movem.l	(sp)+,d0-d3/a0-a3
	rts

; ***************************************************************************
; Find_version -- the version lines of a Text.amb, for the message of
; Check_game_files when the game files are not the build's.  Thalion's
; Version_string1 and Version_string2 are the last two texts of the file
; (1.01 to 1.21, every language), behind them only zero bytes.  Without
; the build's offsets (another version has another length) they are found
; from the end: skip the zeros, take the last two texts.  Copied to
; Found_version as "line1 line2", without control bytes (1.21 starts
; line 1 with 5 or 6), at most 79 characters.  A file that does not end
; in a zero byte, or holds fewer than two texts, leaves it empty.
;   IN : a0 = the file, d2.l = its length.  All registers are preserved.
; ***************************************************************************
Find_version:
	movem.l	d0-d1/a0-a4,-(sp)
	tst.l	d2
	beq.b	.out
	tst.b	-1(a0,d2.l)		; the last text must end in the file
	bne.b	.out
	lea	(a0,d2.l),a1		; behind the file
.zeros:
	cmp.l	a0,a1			; the zero bytes at the end
	bls.b	.out
	tst.b	-(a1)
	beq.b	.zeros
.line2:	cmp.l	a0,a1			; back over line 2 to its zero byte
	bls.b	.out
	tst.b	-(a1)
	bne.b	.line2
	lea	1(a1),a3		; a3 = line 2, a1 = the zero ending line 1
	move.l	a1,a2
.line1:	cmp.l	a0,a2			; back to the start of line 1
	bls.b	.copy
	tst.b	-1(a2)
	beq.b	.copy
	subq.l	#1,a2
	bra.b	.line1
.copy:
	lea	Found_version,a4
	moveq	#79,d1			; room left
	move.l	a2,a0
	bsr.b	.copy_line
	tst.w	d1
	beq.b	.finish
	move.b	#32,(a4)+
	subq.w	#1,d1
	move.l	a3,a0
	bsr.b	.copy_line
.finish:
	clr.b	(a4)
.out:	movem.l	(sp)+,d0-d1/a0-a4
	rts
; copy the text at a0 to a4 without control bytes, while d1 > 0
.copy_line:	tst.w	d1
	beq.b	.copy_end
	move.b	(a0)+,d0
	beq.b	.copy_end
	cmp.b	#32,d0
	blo.b	.copy_line
	move.b	d0,(a4)+
	subq.w	#1,d1
	bra.b	.copy_line
.copy_end:
	rts

; ***************************************************************************
; Put_text_line -- print one line of text at a position.
;   IN : d0.w = x, d1.w = y, a0 = text, ending with a zero byte.  The ink
;        is not a parameter but the variable Ink_colour, as in the original.
;   OUT: a0 = behind the terminating zero
;   All other registers are preserved.
;
; **Zurueck kommt a0 hinter der Endnull**, alle anderen Register bleiben.
; Das verlangt Thalions Refresh_text_window, das Zeile um Zeile ausgibt, ohne
; a0 neu zu laden:
;
;     .Loop2: move.b (a0)+,d6 / ... / jsr Put_text_line / addq.w #7,d1
;
; Mit erhaltenem a0 druckte jede Zeile denselben Text, um ein Zeichen
; versetzt, und ein Buchstabe wurde zur Tinte (Erkenntnis 173).
;
; **Befehle im Text wertet diese Routine aus**, nicht Process_text.  Thalions
; Process_text laesst "~INK 22~" und Verwandte in der Zeile stehen (Add_line
; kopiert sie mit, beim Umbruch zaehlen sie nicht zur Breite), und sein
; Scan_line_for_ink liest daraus nur die Anfangstinte.  Also: alles zwischen
; zwei Command_char ueberspringen, "INK nn" setzt Ink_colour wie dort
; (zwei Ziffern, "and.w #Pal_size-1").  Unbekannte Befehle -- solange
; HLC_table leer ist auch ~LEAD~ und Verwandte -- fallen still weg.  "$" ist
; ein geschuetztes Leerzeichen: beim Umbruch ein Zeichen, im Bild leer
; (Erkenntnis 174).
;
; Die drei Register werden sofort in a5-relative Plaetze uebernommen; ab da
; laeuft nichts mehr ueber Registergrenzen.  Der Grund steht bei Display_2D_map.
;
; **a5 holt sich die Routine selbst** (Erkenntnis 177).  Sein Display_portrait
; ruft sie ueber Print_centered_string mit a5 auf einem lokalen Rahmen im
; Stapel; mit dem lasen p_font und txt_y Muell, und Put_char_at schrieb
; nach $567018.  a5 gehoert nicht zu seinem Bibliotheksvertrag.
;
; Je Zeichen: ASCII-32 in der Umsetzungstabelle nachschlagen.  $FF heisst
; "kein Zeichen" -- Leerzeichen und alles Undarstellbare landen dort und
; erzeugen nur Vorschub.  Sonst zeigt der Wert auf das Muster, fuenf Zeilen
; zu acht Pixeln.  Vorschub ist konstant 6, die Schrift ist nicht
; proportional; nachgemessen am Amiga-Speicherauszug.
; ***************************************************************************
Put_text_line:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	vars,a5			; unser Variablenblock, nicht seiner
	move.w	d0,txt_x(a5)
	move.w	d1,txt_y(a5)
	move.l	a0,p_txt(a5)
	move.l	p_font(a5),a4
	move.w	4(a4),d7		; Vorschub
	move.w	2(a4),d6		; Zeilen je Zeichen
	; The line buffer (LIBRARY.S, Line_flush) for shadow colour 0 or -1
	; and a font it fits (Line_font_check); otherwise character by
	; character.
	cmp.l	lb_font,a4
	beq.b	pt_geprueft
	jsr	Line_font_check
pt_geprueft:
	tst.b	lb_wide
	bne.b	pt_loop
	cmp.w	#-1,Shadow_colour
	beq	pt_puffer
	tst.w	Shadow_colour
	beq	pt_puffer
pt_loop:
	move.l	p_txt(a5),a0
	moveq	#0,d0
	move.b	(a0)+,d0
	beq	pt_out
	move.l	a0,p_txt(a5)
	cmp.b	#Command_char,d0	; Befehl ?
	beq	pt_befehl
	cmp.b	#"$",d0			; geschuetztes Leerzeichen ?
	bne.b	pt_zeichen
	moveq	#" ",d0
pt_zeichen:
	sub.b	#32,d0
	bcs.b	pt_next			; unter dem Leerzeichen: nichts
	lea	FONT_TAB(a4),a0
	tst.b	Rune_flag		; runes: the other table, same glyphs
	beq.b	pt_tabelle
	lea	Runentabelle,a0
pt_tabelle:
	move.b	(a0,d0.w),d0
	and.w	#$ff,d0
	cmp.w	#FONT_NONE,d0
	beq.b	pt_next
	mulu.w	d6,d0
	lea	FONT_GLY(a4),a1
	add.l	d0,a1			; a1 = Muster des Zeichens
	bsr	Put_char
pt_next:
	move.w	txt_x(a5),d0
	add.w	d7,d0
	move.w	d0,txt_x(a5)
	bra	pt_loop
; ---- Befehl: a0 steht hinter dem ersten Command_char ----
pt_befehl:
	bsr	Text_befehl
	tst.w	d0
	bmi.b	pt_bk
	move.w	d0,Ink_colour
pt_bk:	tst.l	d2
	beq	pt_out			; end zero inside: a0 is behind it
	move.l	a0,p_txt(a5)
	bra	pt_loop
pt_out:
	move.l	a0,8*4(sp)		; a0 hinter der Endnull zurueckgeben
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ---- The line buffer: collect the points, write each block once ----
; Speed (2026-12-13): the characters' rows are ORed into lb_ink in this
; loop, the place kept in registers: a2 = the buffer word under the
; character, d3 = the shift of its pattern byte into the long word at a2
; (9..24), d1 = x.  Line_flush writes and empties the buffer; what it
; writes is the same as Put_char_pair or Put_char_at character by
; character (LIBRARY.S, at Line_flush).  The font is Line_font_check's:
; advance 6, at most LB_ROWS-1 rows.
;   d0 character, d1 x, d2 row counter, d3 shift, d4 row, d5 characters
;   in the segment, d6 rows, d7 rows * LB_STRIDE; a0 text, a1 pattern,
;   a2 buffer word, a3 translation table, a4 font, a6 places (lb_xs).
pt_puffer:
	move.w	txt_x(a5),d1
	move.w	d6,d7
	mulu.w	#LB_STRIDE,d7
	bsr	pb_tabelle
	bsr	pb_neu
pb_loop:
	moveq	#0,d0
	move.b	(a0)+,d0
	beq	pb_out
	cmp.b	#Command_char,d0
	beq.b	pb_befehl
	cmp.b	#"$",d0			; geschuetztes Leerzeichen
	bne.b	pb_z
	moveq	#" ",d0
pb_z:	sub.b	#32,d0
	bcs.b	pb_vor			; unter dem Leerzeichen: nichts
	move.b	0(a3,d0.w),d0
	cmp.b	#FONT_NONE,d0
	beq.b	pb_vor
	mulu.w	d6,d0
	lea	FONT_GLY(a4),a1
	adda.w	d0,a1			; the pattern
	move.w	d1,(a6)+		; the place, for the afterwork
	addq.w	#1,d5
	move.w	d6,d2
	subq.w	#1,d2
pb_row:	moveq	#0,d4
	move.b	(a1)+,d4
	beq.b	pb_rn
	lsl.l	d3,d4
	or.l	d4,(a2)
pb_rn:	lea	LB_STRIDE(a2),a2
	dbf	d2,pb_row
	suba.w	d7,a2
pb_vor:	addq.w	#6,d1			; advance 6 (Line_font_check)
	subq.w	#6,d3
	cmp.w	#9,d3
	bge.b	pb_loop
	add.w	#16,d3			; on to the next word
	addq.l	#2,a2
	cmpa.l	#lb_ink+2+(LB_WORDS-3)*2,a2	; the last word a long word fits
	bls.b	pb_loop
	bsr.b	pb_flush		; buffer full: write it, start anew
	bsr.b	pb_neu
	bra.b	pb_loop
pb_befehl:
	bsr	Text_befehl
	tst.w	d0
	bmi.b	pb_bk
	bsr.b	pb_flush		; the text so far in the old ink
	move.w	d0,Ink_colour
	bsr.b	pb_neu
pb_bk:	bsr.b	pb_tabelle		; ~RUN1~ or ~NORM~ may have switched
	tst.l	d2
	bne	pb_loop
pb_out:					; a0 is behind the end zero
	bsr.b	pb_flush
	move.w	d1,txt_x(a5)
	bra	pt_out

; the translation table: normal or runes
pb_tabelle:
	lea	FONT_TAB(a4),a3
	tst.b	Rune_flag
	beq.b	pb_tr
	lea	Runentabelle,a3
pb_tr:	rts

; a new segment from x = d1: its block is word 1 of the buffer
pb_neu:
	move.w	d1,d4
	and.w	#-16,d4
	move.w	d4,lb_x0
	move.w	d1,d4
	and.w	#15,d4
	moveq	#24,d3
	sub.w	d4,d3
	lea	lb_ink+2,a2
	lea	lb_xs,a6
	moveq	#0,d5
	move.w	txt_y(a5),lb_y
	move.w	d6,lb_rows
	rts

; write the segment (Line_flush keeps every register)
pb_flush:
	move.w	d5,lb_n
	move.l	a2,d4
	sub.l	#lb_ink+2-4,d4		; bytes in use: this word and the next
	move.w	d4,lb_hi
	jmp	Line_flush

; ***************************************************************************
; Text_befehl -- a command in a text line (Put_text_line).
;   IN : a0 = behind the opening Command_char
;   OUT: a0 = behind the closing Command_char, or behind the end zero;
;        d0.w = the ink of "INK nn", else -1; d2.l = 0 (Z) if the end zero
;        came first.  Sets Rune_flag.  All other registers preserved.
; Jede Endnull unterwegs beendet die Zeile; a0 steht dann schon dahinter.
; ***************************************************************************
Text_befehl:
	movem.l	d3-d4,-(sp)
	moveq	#-1,d4			; no ink
	moveq	#0,d3			; vier Zeichen Befehlswort
	moveq	#4-1,d2
tb_wort:
	move.b	(a0)+,d0
	beq.b	tb_ende
	lsl.l	#8,d3
	move.b	d0,d3
	dbf	d2,tb_wort
	; ~RUN1~ and ~NORM~ switch the font, as in AM2_CPU (0:$23C80); in
	; Super_chicken mode the runes stay readable (0:$23C94).
	cmp.l	#"RUN1",d3
	bne.b	tb_norm
	cmp.w	#Super_chicken,Travel_mode
	beq.b	tb_rest
	st	Rune_flag
	bra.b	tb_rest
tb_norm:
	cmp.l	#"NORM",d3
	bne.b	tb_ink
	sf	Rune_flag
	bra.b	tb_rest
tb_ink:
	cmp.l	#Ink_command,d3		; "INK " ?
	bne.b	tb_rest
	moveq	#0,d3			; zwei Ziffern -> Tinte
	move.b	(a0)+,d3
	beq.b	tb_ende
	sub.b	#"0",d3
	mulu.w	#10,d3
	move.b	(a0)+,d0
	beq.b	tb_ende
	sub.b	#"0",d0
	add.b	d0,d3
	and.w	#Pal_size-1,d3
	move.w	d3,d4
tb_rest:
	move.b	(a0)+,d0		; bis hinter das schliessende Command_char
	beq.b	tb_ende
	cmp.b	#Command_char,d0
	bne.b	tb_rest
	move.w	d4,d0
	movem.l	(sp)+,d3-d4
	moveq	#1,d2
	rts
tb_ende:
	move.w	d4,d0
	movem.l	(sp)+,d3-d4
	moveq	#0,d2
	rts
