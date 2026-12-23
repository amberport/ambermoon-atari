; lader.s -- AMBER.TOS: startet die Programme nacheinander, wie auf dem
; Amiga Thalions Lader `Ambermoon` (docs/11-Intro-Extro.md, 1).
;
; Thalions Lader (1.20, Hunk 1 ab $1AE) laedt Saves und setzt den Merker,
; wenn das erste Wort (der zuletzt gespeicherte Platz) nicht 0 ist; startet
; Fantasy_intro, dann Ambermoon_intro mit {Musik, Merker}; bei der Wahl 3
; (QUIT) endet er, sonst startet er das Spiel mit der Wahl.  Wir ebenso:
;
;   SAVES        erstes Wort <> 0 -> Merker.  Fehlt SAVES, ist er 0 (Thalion
;                bricht dort ab).
;   ENGINE.TOS   first with the line "P" (user, 2026-11-21): the engine
;                shows its start page (build, machine, game files,
;                program address, settings) and ends at once, so the
;                page comes before the intros, not after the menu.
;   FANTASY.TOS  ohne Befehlszeile.
;   INTRO.TOS    Befehlszeile "1" mit Merker, sonst "0" (-> Merkerbyte).
;                Zurueck kommt die Menuewahl: 0 WEITERSPIELEN,
;                1 NEUE QUEST STARTEN, 3 QUIT.
;   ENGINE.TOS   Befehlszeile "0" (WEITERSPIELEN, nur mit Merker) oder "1"
;                (NEUE QUEST); bei QUIT gar nicht.  Sonst -- INTRO.TOS fehlt,
;                ein Ladefehler, eine unbekannte Wahl -- the line "-": the
;                engine then shows its own start menu (Absprache mit der
;                2D-Session, 2026-09-30).  A line of one character tells
;                the engine that the loader showed the start page; it
;                then only writes START.TXT.
;   EXTRO.TOS    wenn ENGINE mit -5000 bis -5002 endet (Thalions End_seq):
;                Befehlszeile n = -Wert-5000 ("0"-"2"); danach die Frage,
;                ob das Ende noch einmal laufen soll (Nutzer, 2026-10-01).
;
; Befehlszeile: Laengenbyte 1, eine ASCII-Ziffer, Endnull (nicht in der
; Laenge).  Jedes Programm laeuft auch allein.  Fehlt eines, geht es still
; mit dem naechsten weiter; jeder andere Ladefehler wird gemeldet.
;
; **Ablage wie Amberfiles/ beim Amiga** (Erkenntnis 262): Der Lader liegt
; oben, alles andere im Ordner AMBFILES.  Er sucht jede Datei zuerst als
; AMBFILES\Name, dann als blossen Namen (flache Ablage).  Das
; Arbeitsverzeichnis bleibt seines; ENGINE.TOS findet den Ordner von dort.
;
; **One AMBER.TOS for both machines** (user, 2026-10-21).  At the start
; it reads the cookie _MCH: high word 3 is a Falcon, which starts FANTASY,
; INTRO, ENGINE and EXTRO; high word 2 is a TT, which starts FANTSYTT,
; INTROTT, ENGINETT and EXTROTT (256 colours, user 2026-12-02; the TT's
; intros since 2026-12-06, Falcon Tempo's); anything else, or no cookie jar at all (old ST TOS), is an ST, which
; starts FANTSYST, INTROST, ENGINEST and EXTROST.  An ST, STE or Mega STE in
; ST high (XBIOS Getrez = 2, the SM124) starts FANTSYMO, INTROMO,
; ENGINEMO and EXTROMO (E48), and so does a Falcon with the SM124 (user,
; 2026-12-22), whatever VARIANT says.  A name 0 in the table is skipped like
; a missing file (Starten).
; 68000 instructions only.
;
; **The game variant VARIANT** (user, 2026-12-03; named PROGRAMS until
; 2026-12-06): AMBER.INF (read with
; shared/SETTINGS.S, AMBFILES\ first, then beside the loader) may say
; VARIANT=ST.  Then the Falcon and the TT start the ST's row instead of
; their own, as on an ST; the ST programs take Falcon and TT as an STE
; (Hatari smoke test of the four programs on both, 2026-12-03).  OWN, no
; line or no file: each machine its own row.  The ST reads nothing here.
; The colour handling stays the machine's (Ist_falcon).
;
; **Black between the programs** (user, 2026-12-02): the TOS screen with
; the desktop colours (colour 0 white) showed between the programs, white
; against the black of the intros.  At the start the loader saves the
; desktop colours and sets colour 0 black, every other colour white (text
; stays readable: the start page, a load error, the extro question).  Every
; program saves the colours it finds before it switches and puts them back
; at its end, so they find black and leave black.  At the end the loader
; puts the desktop colours back.  Falcon: the Videl colours of the desktop
; mode (as many as it has, like Open_screen in FALCON.S) and the sixteen ST
; colours; a true-colour desktop has no palette and stays as it is.
;
; **Started from AMBERCFG.PRG** (user, 2026-12-02): the line "C" leaves out
; the start page, as the settings window has shown the machine, the build
; and the settings already.  The engine still writes START.TXT when it
; starts for the game.  Any other line, or none, shows the page as before.

Cconws		equ	9
Fopen		equ	$3D
Fclose		equ	$3E
Fread		equ	$3F
Mshrink		equ	$4A
Pexec		equ	$4B
Pterm0		equ	0
EFILNF		equ	-33		; Datei nicht gefunden
EPTHNF		equ	-34		; Pfad nicht gefunden
WAHL_WEITER	equ	0		; Menuewahl des Intros
WAHL_NEU	equ	1
WAHL_QUIT	equ	3
SPIELENDE	equ	-5000		; GAME_COMPLETED; -5001, -5002 die anderen
Crawcin		equ	7
Cconis		equ	11
ENSMEM		equ	-39		; Pexec: not enough memory
Supexec		equ	38		; XBIOS
Cookie_jar	equ	$5A0
MCH_FALCON	equ	3		; high word of _MCH
MCH_TT		equ	2
Physbase	equ	2		; XBIOS
Logbase		equ	3
Setscreen	equ	5
Getrez		equ	4		; XBIOS
VgetMonitor	equ	89		; XBIOS, Falcon: 0 SM124, 1 RGB, 2 VGA, 3 TV
Setcolor	equ	7		; XBIOS
EsetPalette	equ	84		; XBIOS, TT and Falcon
EgetPalette	equ	85
VsetMode	equ	88		; XBIOS, Falcon
VsetRGB		equ	93
VgetRGB		equ	94
STMODES		equ	7		; bit of the Falcon mode word
WEISS_ST	equ	$0FFF
WEISS_VIDEL	equ	$00FFFFFF

	SECTION	Lader_code,code
start:
	move.l	4(sp),a0
	; The line "C" (or "c") comes from AMBERCFG.PRG: no start page.
	tst.b	$80(a0)
	beq.b	.zeile_aus
	move.b	$81(a0),d1
	and.b	#$DF,d1			; upper case
	cmp.b	#'C',d1
	seq	Von_config
.zeile_aus:
	; Speicher bis zum BSS-Ende behalten, den Rest den Programmen lassen.
	move.l	12(a0),d0
	add.l	20(a0),d0
	add.l	28(a0),d0
	add.l	#256,d0
	lea	Stapel_oben,sp
	move.l	d0,-(sp)
	move.l	a0,-(sp)
	clr.w	-(sp)
	move.w	#Mshrink,-(sp)
	trap	#1
	lea	12(sp),sp

	bsr	Rechner_waehlen
	bsr	Farben_dunkel
	bsr	Schirm_leeren
	bsr	Merker_lesen

	tst.b	Von_config		; AMBERCFG.PRG showed the settings
	bne.b	.ohne_seite
	move.l	Namen,a0
	move.l	8(a0),a4		; the engine, for its start page alone
	lea	Zeile_seite,a5
	bsr	Starten
	bsr	Schirm_leeren		; the page's text off the screen
.ohne_seite:

	move.l	Namen,a0
	move.l	(a0),a4			; the fantasy intro
	lea	Leere_zeile,a5
	bsr	Starten

	lea	Zeile_intro,a5
	move.b	#'0',1(a5)
	tst.b	Merker
	beq.b	.intro
	move.b	#'1',1(a5)
.intro:	move.l	Namen,a0
	move.l	4(a0),a4
	bsr	Starten

	; Die Wahl entscheidet, ob und wie das Spiel startet.  Ein Ladefehler
	; ist negativ und faellt wie jede unbekannte Wahl auf die Zeile "-".
	lea	Zeile_ohne_wahl,a5
	cmp.l	#WAHL_QUIT,d0
	beq	.ende
	cmp.l	#WAHL_NEU,d0
	beq.b	.neu
	cmp.l	#WAHL_WEITER,d0
	bne.b	.engine
	tst.b	Merker			; WEITERSPIELEN gibt es nur mit Merker
	beq.b	.engine
	lea	Zeile_engine,a5
	move.b	#'0',1(a5)
	bra.b	.engine
.neu:	lea	Zeile_engine,a5
	move.b	#'1',1(a5)
.engine:
	move.l	Namen,a0
	move.l	8(a0),a4
	bsr	Starten

	; Spielende (E2): Thalions End_seq gibt -5000 bis -5002 zurueck, sein
	; Lader rechnet das Ende n = -Wert-5000 und zeigt das Extro, danach
	; die Frage, ob es noch einmal laufen soll.  Verglichen wird das
	; untere Wort, denn Pterm gibt nur ein Wort.
	cmp.w	#SPIELENDE,d0
	bgt.b	.ende
	cmp.w	#SPIELENDE-2,d0
	blt.b	.ende
	neg.w	d0
	sub.w	#-SPIELENDE-'0',d0	; n als Ziffer
	lea	Zeile_extro,a5
	move.b	d0,1(a5)
.extro:	move.l	Namen,a0
	move.l	12(a0),a4
	bsr	Starten
	tst.l	d0
	bmi.b	.ende			; fehlt oder geht nicht: keine Frage
	bsr	Tasten_leeren		; a key from the extro answers nothing
	pea	Text_nochmal
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	move.w	#Crawcin,-(sp)
	trap	#1
	addq.l	#2,sp
	and.b	#$DF,d0			; gross
	cmp.b	#'Y',d0
	beq.b	.extro
.ende:
	bsr	Farben_zurueck
	move.w	#Pterm0,-(sp)
	trap	#1

; ***************************************************************************
; Rechner_waehlen -- Falcon, TT or ST, from the cookie _MCH -> Namen;
; on Falcon and TT, VARIANT=ST in AMBER.INF takes the ST's names.
; The TT keeps the ST's colour handling here (Ist_falcon clear).
;   Changes d0-d2/a0-a2 (XBIOS).
; ***************************************************************************
Rechner_waehlen:
	move.l	#Namen_st,Namen
	pea	Cookie_lesen
	move.w	#Supexec,-(sp)
	trap	#14
	addq.l	#6,sp
	cmp.w	#MCH_TT,Mch_wert
	bne.b	.kein_tt
	move.l	#Namen_tt,Namen
	bra.b	.schalter
.kein_tt:
	cmp.w	#MCH_FALCON,Mch_wert
	bne.b	.st_hoch
	move.l	#Namen_falcon,Namen
	st	Ist_falcon
	; The SM124 shows no colour: the mono row, whatever VARIANT says.
	move.w	#VgetMonitor,-(sp)
	trap	#14
	addq.l	#2,sp
	tst.w	d0
	beq.b	.mono
.schalter:
	move.l	a4,-(sp)
	lea	Name_inf,a4
	bsr	Pfad_bauen		; first AMBFILES\AMBER.INF
	bsr	Settings_read
	tst.l	d0
	bpl.b	.gelesen
	lea	Name_inf,a0		; then beside the loader
	bsr	Settings_read
.gelesen:
	move.l	(sp)+,a4
	cmp.b	#SET_ST,Settings_variant
	bne.b	.aus
	move.l	#Namen_st,Namen		; the player switch: the ST's row
.aus:	rts
; An ST, STE or Mega STE in ST high (Getrez 2, the SM124), and a Falcon with
; the SM124 (VgetMonitor 0; Getrez gives 2 there in colour modes too): the
; mono row, ST's programs for the SM124 (E48, docs/12a).  Colour screens and
; the TT keep the rows above.
.st_hoch:
	move.w	#Getrez,-(sp)
	trap	#14
	addq.l	#2,sp
	cmp.w	#2,d0
	bne.b	.aus
.mono:	move.l	#Namen_mono,Namen
	rts

; In supervisor mode (Supexec): the value of _MCH -> Mch_wert, or 0.
Cookie_lesen:
	clr.l	Mch_wert
	move.l	Cookie_jar.w,d0
	beq.b	.aus			; no cookie jar: an old ST
	move.l	d0,a0
.such:	move.l	(a0)+,d0
	beq.b	.aus			; end of the jar
	cmp.l	#'_MCH',d0
	beq.b	.da
	addq.l	#4,a0
	bra.b	.such
.da:	move.l	(a0),Mch_wert
.aus:	rts

; ***************************************************************************
; Farben_dunkel -- save the desktop colours, then colour 0 black and every
; other colour white.
;   Changes d0-d2/a0-a2 (XBIOS).
; ***************************************************************************
Farben_dunkel:
	movem.l	d3/a3,-(sp)
	tst.b	Ist_falcon
	bne.b	.falcon
	; ST: the sixteen colours through Setcolor (every TOS).
	moveq	#0,d3
	lea	Desk_st,a3
.st:	move.w	#-1,-(sp)
	move.w	d3,-(sp)
	move.w	#Setcolor,-(sp)
	trap	#14
	addq.l	#6,sp
	move.w	d0,(a3)+
	move.w	#WEISS_ST,d0
	tst.w	d3
	bne.b	.st_setzen
	moveq	#0,d0
.st_setzen:
	move.w	d0,-(sp)
	move.w	d3,-(sp)
	move.w	#Setcolor,-(sp)
	trap	#14
	addq.l	#6,sp
	addq.w	#1,d3
	cmp.w	#16,d3
	bne.b	.st
	bra	.aus

	; Falcon: the Videl colours of the desktop mode, then the ST colours.
.falcon:
	move.w	#-1,-(sp)
	move.w	#VsetMode,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	d0,Desk_modus
	move.w	#Logbase,-(sp)		; the desktop's screen, for Modus_zurueck
	trap	#14
	addq.l	#2,sp
	move.l	d0,Desk_log
	move.w	#Physbase,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	d0,Desk_phys
	move.w	Desk_modus,d0
	and.w	#7,d0			; 0-3: 1, 2, 4, 8 planes; 4 on: true colour
	cmp.w	#4,d0
	bcc.b	.videl_aus
	moveq	#1,d1
	lsl.w	d0,d1			; planes
	moveq	#1,d3
	lsl.w	d1,d3			; colours
	move.w	d3,Videl_zahl
	pea	Desk_videl
	move.w	d3,-(sp)
	clr.w	-(sp)
	move.w	#VgetRGB,-(sp)
	trap	#14
	lea	10(sp),sp
	lea	Dunkel_videl,a0
	clr.l	(a0)+			; colour 0 black
	subq.w	#2,d3
.weiss:	move.l	#WEISS_VIDEL,(a0)+
	dbra	d3,.weiss
	pea	Dunkel_videl
	move.w	Videl_zahl,-(sp)
	clr.w	-(sp)
	move.w	#VsetRGB,-(sp)
	trap	#14
	lea	10(sp),sp
.videl_aus:
	pea	Desk_st
	move.w	#16,-(sp)
	clr.w	-(sp)
	move.w	#EgetPalette,-(sp)
	trap	#14
	lea	10(sp),sp
	pea	Dunkel_st
	move.w	#16,-(sp)
	clr.w	-(sp)
	move.w	#EsetPalette,-(sp)
	trap	#14
	lea	10(sp),sp
.aus:	movem.l	(sp)+,d3/a3
	rts

; ***************************************************************************
; Farben_zurueck -- the desktop colours back (Farben_dunkel saved them).
; Falcon: the set the mode shows goes last, as in Close_screen (FALCON.S).
;   Changes d0-d2/a0-a2 (XBIOS).
; ***************************************************************************
Farben_zurueck:
	movem.l	d3/a3,-(sp)
	tst.b	Ist_falcon
	bne.b	.falcon
	moveq	#0,d3
	lea	Desk_st,a3
.st:	move.w	(a3)+,-(sp)
	move.w	d3,-(sp)
	move.w	#Setcolor,-(sp)
	trap	#14
	addq.l	#6,sp
	addq.w	#1,d3
	cmp.w	#16,d3
	bne.b	.st
	bra.b	.cursor
.falcon:
	btst	#STMODES,Desk_modus+1
	bne.b	.st_zuletzt
	bsr.b	.st_farben
	bsr.b	.videl_farben
	bra.b	.cursor
.st_zuletzt:
	bsr.b	.videl_farben
	bsr.b	.st_farben
.cursor:
	pea	Text_cursor_an
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	movem.l	(sp)+,d3/a3
	rts
.st_farben:
	pea	Desk_st
	move.w	#16,-(sp)
	clr.w	-(sp)
	move.w	#EsetPalette,-(sp)
	trap	#14
	lea	10(sp),sp
	rts
.videl_farben:
	move.w	Videl_zahl,d0
	beq.b	.v_aus			; true colour: no palette
	pea	Desk_videl
	move.w	d0,-(sp)
	clr.w	-(sp)
	move.w	#VsetRGB,-(sp)
	trap	#14
	lea	10(sp),sp
.v_aus:	rts

; ***************************************************************************
; Schirm_leeren -- clear the screen (colour 0, now black), cursor off.
;   Changes d0-d2/a0-a2 (GEMDOS).
; ***************************************************************************
Schirm_leeren:
	pea	Text_leeren
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	rts

; ***************************************************************************
; Tasten_leeren -- drop the keys still waiting (a key that ended an intro
; or the extro), so that a question waits for a new one.
;   Changes d0-d2/a0-a2 (GEMDOS).
; ***************************************************************************
Tasten_leeren:
	move.w	#Cconis,-(sp)
	trap	#1
	addq.l	#2,sp
	tst.w	d0
	beq.b	.aus
	move.w	#Crawcin,-(sp)
	trap	#1
	addq.l	#2,sp
	bra.b	Tasten_leeren
.aus:	rts

; ***************************************************************************
; Merker_lesen -- Thalions Regel: Merker = erstes Wort von SAVES <> 0.
; Fehlt SAVES oder ist es zu kurz, bleibt der Merker 0.
;   Veraendert d0-d2/a0-a2/a4.
; ***************************************************************************
Merker_lesen:
	clr.b	Merker
	lea	Name_saves,a4
	bsr	Pfad_bauen		; zuerst AMBFILES\SAVES
	bsr.b	.oeffnen
	bpl.b	.offen
	lea	Name_saves,a0		; dann flach
	bsr.b	.oeffnen
	bmi.b	.aus
.offen:
	move.w	d0,-(sp)		; Handle fuer Fclose
	pea	Saves_wort
	move.l	#2,-(sp)
	move.w	d0,-(sp)
	move.w	#Fread,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	#2,d0
	bne.b	.zu
	tst.w	Saves_wort
	sne	Merker
.zu:	move.w	#Fclose,-(sp)		; das Handle liegt schon auf dem Stapel
	trap	#1
	addq.l	#4,sp
.aus:	rts
; a0 = Name -> d0 = Handle oder Fehler (Flags danach)
.oeffnen:
	clr.w	-(sp)			; nur lesen
	move.l	a0,-(sp)
	move.w	#Fopen,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	rts

; ***************************************************************************
; Pfad_bauen -- der Ordner vor den Namen a4 -> a0 (Pfad).
;   Veraendert a0-a2.
; ***************************************************************************
Pfad_bauen:
	lea	Pfad,a0
	move.l	a0,a2
	lea	Ordner,a1
.o:	move.b	(a1)+,(a2)+
	bne.b	.o
	subq.l	#1,a2
	move.l	a4,a1
.n:	move.b	(a1)+,(a2)+
	bne.b	.n
	rts

; ***************************************************************************
; Starten -- Programm a4 mit Befehlszeile a5 laden und starten.
;   OUT: d0 = Rueckgabewert des Programms oder Ladefehler (-1 bis -127).
;   Veraendert d0-d2/a0-a2.
; ***************************************************************************
Starten:
	move.l	a4,d0			; no program for this machine (TT intros)
	bne.b	.da
	moveq	#EFILNF,d0		; quiet, like a missing file
	rts
.da:	bsr	Pfad_bauen		; zuerst AMBFILES\Name
	bsr.b	.pexec
	cmp.l	#EFILNF,d0
	beq.b	.flach
	cmp.l	#EPTHNF,d0
	bne.b	.pruefen
.flach:	move.l	a4,a0			; dann der blosse Name
	bsr.b	.pexec
.pruefen:
	; Nur "nicht gefunden" ist gewollt still; alles andere meldet der
	; Lader, und es geht trotzdem weiter.  Ladefehler sind kleine
	; GEMDOS-Nummern; tiefer ist es die Rueckgabe des Programms (-5000 ...).
	tst.l	d0
	bpl.b	.aus
	cmp.l	#-128,d0
	blt.b	.aus
	cmp.l	#EFILNF,d0
	beq.b	.aus
	cmp.l	#EPTHNF,d0
	beq.b	.aus
	move.l	d0,-(sp)
	pea	Text_fehler
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	a4,-(sp)
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	; The reason in a player's words, then wait: the next program would
	; clear the screen before anyone could read it.
	lea	Text_kaputt,a0
	cmp.l	#ENSMEM,(sp)
	bne.b	.grund
	lea	Text_speicher,a0
.grund:	move.l	a0,-(sp)
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	Tasten_leeren
	move.w	#Crawcin,-(sp)
	trap	#1
	addq.l	#2,sp
	bsr	Schirm_leeren
	move.l	(sp)+,d0
.aus:	rts
; a0 = Pfad, a5 = Befehlszeile -> d0
.pexec:
	; The cursor off while the program loads: the last program turned it
	; back on at its end.
	move.l	a0,-(sp)
	pea	Text_cursor_aus
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	(sp)+,a0
	clr.l	-(sp)			; Umgebung erben
	move.l	a5,-(sp)
	move.l	a0,-(sp)
	clr.w	-(sp)			; laden und starten
	move.w	#Pexec,-(sp)
	trap	#1
	lea	16(sp),sp
	; Falcon: the desktop's Videl mode back after every program.  The ST
	; programs (VARIANT=ST) end with Setscreen and Getrez, which knows
	; only the ST modes and leaves the Videl in an ST-compatible mode the
	; desktop does not expect (striped); the next program would take that
	; mode as the desktop's.  Unconditional: a program may also have
	; written the shifter registers behind TOS's back.
	tst.b	Ist_falcon
	beq.b	.p_aus
	move.l	d0,-(sp)
	bsr	Modus_zurueck
	move.l	(sp)+,d0
.p_aus:	rts

; ***************************************************************************
; Modus_zurueck -- Falcon: the desktop's mode back, the colours dark again.
; Setscreen with rez 3 sets the Videl and TOS's screen variables (line A,
; VT52) together; VsetMode alone left TOS at the ST mode's layout (the
; text came twice side by side, Hatari 2026-12-03).  It also loads the
; mode's default colours, so the dark set follows.
;   Changes d0-d2/a0-a2 (XBIOS).
; ***************************************************************************
Modus_zurueck:
	move.w	Desk_modus,-(sp)
	move.w	#3,-(sp)
	move.l	Desk_phys,-(sp)
	move.l	Desk_log,-(sp)
	move.w	#Setscreen,-(sp)
	trap	#14
	lea	14(sp),sp
	move.w	Videl_zahl,d0
	beq.b	.st
	pea	Dunkel_videl
	move.w	d0,-(sp)
	clr.w	-(sp)
	move.w	#VsetRGB,-(sp)
	trap	#14
	lea	10(sp),sp
.st:	pea	Dunkel_st
	move.w	#16,-(sp)
	clr.w	-(sp)
	move.w	#EsetPalette,-(sp)
	trap	#14
	lea	10(sp),sp
	rts

; AMBER.INF (E17): the reader with its results and its file buffer, in
; this code section (shared/SETTINGS.S has no SECTION).
	include	"shared/SETTINGS.S"

	SECTION	Lader_daten,data
; The program names are unique per machine, so Falcon and ST share one
; AMBFILES folder (tools/build_common.sh).  Order: fantasy intro, intro,
; engine, extro.
Namen_falcon:	dc.l	Name_fantasy,Name_intro,Name_engine,Name_extro
Namen_st:	dc.l	Name_fantasy_st,Name_intro_st,Name_engine_st,Name_extro_st
Namen_tt:	dc.l	Name_fantasy_tt,Name_intro_tt,Name_engine_tt,Name_extro_tt
; ST high, the SM124.
Namen_mono:	dc.l	Name_fantasy_mono,Name_intro_mono,Name_engine_mono,Name_extro_mono
Name_fantasy:	dc.b	"FANTASY.TOS",0
Name_intro:	dc.b	"INTRO.TOS",0
Name_engine:	dc.b	"ENGINE.TOS",0
Name_extro:	dc.b	"EXTRO.TOS",0
Name_fantasy_st:	dc.b	"FANTSYST.TOS",0
Name_intro_st:	dc.b	"INTROST.TOS",0
Name_engine_st:	dc.b	"ENGINEST.TOS",0
Name_fantasy_tt:	dc.b	"FANTSYTT.TOS",0
Name_intro_tt:	dc.b	"INTROTT.TOS",0
Name_engine_tt:	dc.b	"ENGINETT.TOS",0
Name_engine_mono:	dc.b	"ENGINEMO.TOS",0
Name_extro_mono:	dc.b	"EXTROMO.TOS",0
Name_intro_mono:	dc.b	"INTROMO.TOS",0
Name_fantasy_mono:	dc.b	"FANTSYMO.TOS",0
Name_extro_tt:	dc.b	"EXTROTT.TOS",0
Name_extro_st:	dc.b	"EXTROST.TOS",0
Name_saves:	dc.b	"SAVES",0
Name_inf:	dc.b	"AMBER.INF",0
Ordner:		dc.b	"AMBFILES",92,0	; 92 = Rueckstrich
Leere_zeile:	dc.b	0,0		; Befehlszeile: Laenge 0
Zeile_intro:	dc.b	1,"0",0		; die Ziffer setzt der Lader
Zeile_engine:	dc.b	1,"0",0
Zeile_seite:	dc.b	1,"P",0		; the engine's start page alone
Zeile_ohne_wahl:	dc.b	1,"-",0		; the engine with its own start menu
Zeile_extro:	dc.b	1,"0",0
; For players, in English; at most 38 characters a line (the ST's 40 columns).
Text_nochmal:	dc.b	27,"E",13,10,"See the ending again? (Y/N) ",0
Text_fehler:	dc.b	13,10,"Could not start ",0
Text_speicher:	dc.b	".",13,10,"There is not enough free memory.",13,10
		dc.b	"Press a key.",13,10,0
Text_kaputt:	dc.b	".",13,10,"The file may be damaged: copy the",13,10
		dc.b	"ATARI folder from the package again.",13,10
		dc.b	"Press a key.",13,10,0
Text_leeren:	dc.b	27,"E",27,"f",0	; clear, cursor off
Text_cursor_an:	dc.b	27,"e",0
Text_cursor_aus:	dc.b	27,"f",0
	even
; Colour 0 black, the others white (Farben_dunkel).
Dunkel_st:	dc.w	0
	dcb.w	15,WEISS_ST

	SECTION	Lader_bss,bss
Saves_wort:	ds.w	1
Namen:		ds.l	1		; Namen_falcon, Namen_st or Namen_tt
Mch_wert:	ds.l	1
Desk_videl:	ds.l	256		; the desktop's Videl colours
Dunkel_videl:	ds.l	256
Desk_st:	ds.w	16		; the desktop's ST colours
Desk_modus:	ds.w	1		; Falcon: VsetMode(-1) at the start
Desk_log:	ds.l	1		; Falcon: Logbase and Physbase at the start
Desk_phys:	ds.l	1
Videl_zahl:	ds.w	1		; Videl colours of that mode, 0: true colour
Pfad:		ds.b	32		; Ordner und ein 8.3-Name
Merker:		ds.b	1
Ist_falcon:	ds.b	1		; Rechner_waehlen
Von_config:	ds.b	1		; the line "C": started by AMBERCFG.PRG
	even
	ds.b	1024
Stapel_oben:
