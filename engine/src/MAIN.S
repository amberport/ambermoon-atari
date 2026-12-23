; MAIN.S -- Start, Restart_game, die aeussere Schleife, Exit_program
;
; **Unsere Bibliothek, nicht Thalions MAIN.S** (die steht in spiel.s).  Im
; Original lag das hier in AM2_CPU: Thalions Quelltext ruft Init_program
; nirgends selbst auf, sondern sagt an dessen Kopf
;
;     NOTE : Do not call this routine directly, but call [ Restart_game ]
;
; und Restart_game ist nur ein Name (Load_game springt hinein, ebenso
; DIAGNOST.S).  Genauso Exit_program (ACTIONS.S, EVENTS.S, WORDS.S,
; CONTROLS.S: "jmp Exit_program").  Beide kehren nie zurueck.
;
; Bis Stufe (c) (2026-09-27) stand hier unsere eigene Hauptschleife mit der
; v_screen-Kette, dem Kartenlader und dem Gruppenlauf.  Das ist alles
; Thalions Code geworden; hier bleibt, was die Hardware betrifft.

; ***************************************************************************
; start -- der Programmeinsprung.  Hardware aufsetzen, Bibliotheksdaten
; laden, dann Restart_game.
; ***************************************************************************
start:
	move.l	4(sp),a0
	; ---- Wahl des Laders (Erkenntnis 261) ----
	; AMBER.TOS (Intro-Session) startet uns mit der Wahl aus Thalions
	; Startmenue in der Befehlszeile: Laenge 1, dann '0' (Weiterspielen)
	; oder '1' (Neue Quest).  Sie geht nach Thalions Intro_menu_choice,
	; wie im Original von Ambermoon_intro an AM2_CPU; unser Startmenue
	; entfaellt dann.  Alles andere, auch eine leere Zeile: Startmenue.
	; Any line of one character comes from AMBER.TOS (user, 2026-11-21):
	; the loader showed the start page before the fantasy intro, so we
	; only write START.TXT (Start_page_quiet).  'P' is that showing: the
	; start page alone, then back to the loader; '-' is the loader's line
	; without a choice (our start menu).
	cmp.b	#1,$80(a0)
	bne.b	.keine_wahl
	st	Start_page_quiet	; START_PAGE.S
	moveq	#0,d0
	move.b	$81(a0),d0
	cmp.b	#'P',d0
	bne.b	.wahl
	sf	Start_page_quiet
	st	Start_page_only
	bra.b	.keine_wahl
.wahl:
	sub.b	#'0',d0
	cmp.b	#1,d0
	bhi.b	.keine_wahl
	move.w	d0,Intro_menu_choice
	st	Wahl_vom_lader
.keine_wahl:
	move.l	12(a0),d0
	add.l	20(a0),d0
	add.l	28(a0),d0
	add.l	#256,d0
	; **Eigener Stapel** (engine.s, 16 KB).  Vorher stand sp auf dem
	; BSS-Ende -- die 256 in d0 sind die Basepage, kein Stapelplatz --, und
	; der Stapel wuchs in die letzten BSS-Variablen (Erkenntnis 185).
	; Mshrink behaelt Basepage bis BSS-Ende, stacktop liegt darin.
	lea	stacktop,sp
	move.l	d0,-(sp)
	move.l	a0,-(sp)
	clr.w	-(sp)
	move.w	#Mshrink,-(sp)
	Gemdos
	lea	12(sp),sp
	; The machine (user, 2026-12-13): before any instruction of the
	; Falcon's or the TT's.  Up to here and in there plain 68000 code.
	bsr	Maschine_pruefen

	lea	vars,a5
	bsr	Enter_supervisor
	; Der Notausgang (unten) haengt an etv_term: TOS ruft ihn bei jedem
	; Programmende, auch nach Bomben.  So frueh wie moeglich, denn ab
	; Open_screen steht ohne ihn nach einem Absturz der Rechner still.
	pea	Notausgang(pc)
	move.w	#ETV_TERM,-(sp)
	move.w	#Setexc,-(sp)
	Bios
	addq.l	#8,sp
	move.l	d0,alter_term


; ---- Bibliotheksdaten ----
	; Was im Original in AM2_CPU lag und Thalions Code an festen Adressen
	; erwartet.  Das meiste steht schon im Programm (build/am2cpu_daten.i);
	; zur Laufzeit geladen wird nur, was aus einer Spieldatei kommt.
	bsr	Ordner_suchen		; AMBFILES\ vor jeden Dateinamen? (FILES_SUP.S)
	bsr	Einstellungen_lesen	; AMBER.INF, before Open_screen and Musik_install
	; The start page (T43): build, game files, program address, settings;
	; also into AMBFILES\START.TXT; 5 s or a key (START_PAGE.S).
	jsr	Start_page
	tst.b	Start_page_only		; AMBER.TOS showed only the page: back
	bne	quit
	lea	Zeichensatz,a0		; fuer Put_text_line (WORDS_SUP.S)
	move.l	a0,p_font(a5)
	jsr	Load_objects		; Objects.amb -> Object_data
	tst.l	d0
	bpl.b	.objekte_da
	pea	m_noobj(pc)
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
.objekte_da:
	bsr	Lade_tastengrafik	; Button_graphics -> Control_icons
	jsr	Lade_texte		; Text.amb -> Textdaten (Prompts, Namen, Vorlagen)
	jsr	Lade_keymap		; Keymap -> Tastenbelegung fuer Read_key
	jsr	D3_einrichten		; CPU_68020_plus (D3_SUP.S)
	bsr	Check_game_files		; game files of the version built for? else back

	; Selbsttest des Laufzeit-Entpackers (Leitziel 2).  Nur mit
	; -DENTPACKPRUEF=1 uebersetzt; schreibt LAYOUT.BIN zum Vergleich.
	IFD	ENTPACKPRUEF
	bsr	Pruefe_entpacker
	ENDC

; ---- Bildschirm, Raster, Maus ----
	bsr	Bildpuffer_anlegen
	tst.l	d0
	bpl.b	.puffer_da
	pea	m_voll(pc)		; Schirm noch nicht offen: nur melden
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	move.w	#Cconin,-(sp)
	Gemdos
	addq.l	#2,sp
	bra	quit
.puffer_da:
	bsr	Open_screen
	; Der Rasterinterrupt tut nichts, solange keine Liste gesetzt ist, und
	; im Falcon-Bau kommt keine (RASTER_VERFAHREN = RASTER_RAUM,
	; FALCON_OFF.S; Erkenntnis 154).  Raster_install rettet die Vektoren
	; und legt Timer B still.
	bsr	Raster_install
	jsr	Musik_install		; DMA-Ton (MUSIK_SUP.S)
	IFNE	RASTER_VERFAHREN-RASTER_RAUM
	FAIL	"RASTER_ZEIT ist noch nicht verdrahtet -- siehe FALCON_OFF.S"
	ENDC
	IFD	RASTERPRUEF
	lea	Raster_pruefliste,a0
	bsr	Raster_liste_setzen
	ENDC
	; Ein Zeigerhintergrund je Schirm und ein freier (Doppelpuffer B1a).
	lea	zeiger_saetze,a0
	move.l	#mousebg,ZS_BG(a0)
	sf	ZS_DA(a0)
	move.l	#mousebg2,ZS_SIZE+ZS_BG(a0)
	sf	ZS_SIZE+ZS_DA(a0)
	move.l	#mousebg3,zg_frei
	lea	Default_Mptr,a0		; Thalions Pfeil (AM2_CPU, AREAS.S)
	bsr	Set_mouse_ptr
	; Shadow_colour: der Schatten unter der Schrift.  Im Original holt ihn
	; die Ausgabeflaeche; ueblicherweise Default_shadow.
	move.w	#DEFAULT_SHADOW,Shadow_colour
	bsr	Mouse_install
	; Das Startmenue (STARTMENUE.S) setzt Intro_menu_choice; QUIT kehrt
	; nicht zurueck.  Hat der Lader schon gewaehlt, entfaellt es.  Load_game
	; kommt spaeter ohne Menue nach Restart_game und laedt dann den
	; gewaehlten Platz.
	tst.b	Wahl_vom_lader
	bne.b	.ohne_menue
	bsr	Startmenue
.ohne_menue:
	; weiter in Restart_game

; ***************************************************************************
; Restart_game -- stacks back to their start, Thalion's Init_program, then
; the outer loop.  Never returns.
;   IN : Initial_save, Intro_menu_choice (variables); registers and stack
;        do not matter, the stack is set anew.
;
; Gerufen von start und von Thalions Load_game ("jmp Restart_game", nachdem
; Initial_save gesetzt ist).  Der Prozessorstapel wird darum neu gesetzt:
; wer von Load_game kommt, steht tief in Modulen.
;
; **Die Reihenfolge der Stapel ist nicht beliebig** (Erkenntnisse 162, 172):
;   Reset_PA_stack       vor Reset_module_stack -- dessen Init_module legt
;                        fuer ein Modul ohne eigenen Druckbereich Default_PA
;                        auf, und PA_Sp muss dann schon stehen
;   Reset_module_stack   Thalions: legt Default_module auf (MODULES.S)
;   Reset_tree_stack     Default_Tree; Init_program legt Main_tree darauf
;   Reset_scroll_bar_stack  CONTROLS.S; ohne den Aufruf schreibt Push
;                        Scroll_bar nach Adresse 4
; Den Zeigerstapel (AREAS.S) leert niemand sonst: Reset_module_stack legt
; ueber Init_module Default_Mptr auf, und ohne das Leeren bliebe bei jedem
; Laden eines Spielstands ein Eintrag liegen -- nach sieben Ladevorgaengen
; waere der Stapel voll und Push_Mptr taete nichts mehr.  Den Mausbereich
; raeumt MA_vollbild.  Ebenso den Clip-Stapel (EFFECTS_SUP.S): laedt Thalion
; aus einem Fenster mit aufgelegter CA, beschnitte sie sonst jedes Bild danach
; (Block_beschneiden).
; Kill_all_memory clears what a previous game held.  Before it,
; Close_current_file: Out_of_memory or a load error can come here while
; Eintrag_lesen had a container open (FILES_SUP.S).
; Und vorher die Musik aus, mit Thalions eigenem Set_music (d0 = 0): es haelt
; den Spieler an, gibt das Stueck frei und loescht Loaded_music.  Sonst spielte
; der Spieler aus freigegebenem Speicher weiter, den das Laden ueberschreibt
; (schwarzer Schirm oder Grafikkonfetti nach Laden im Spiel, 2026-10-09), und
; weil Loaded_music den Neustart ueberdauert (VARIOUS.S, nicht in Game_data),
; hielte Set_map_music dasselbe Stueck fuer geladen.
; Erst nach Init_program steht Out_of_memory offen (Notweg, MEMORY.S): auch
; Thalions Out_of_memory kommt hierher, mit Initial_save = -1.
; ***************************************************************************
Restart_game:
	lea	stacktop,sp
	lea	vars,a5
	moveq	#0,d0
	jsr	Set_music		; Musik aus, Stueck frei (Thalions VARIOUS.S)
	jsr	Close_current_file	; a way out may have left a container open
	bsr	Kill_all_memory
	jsr	Reset_PA_stack
	clr.w	v_mpsp(a5)		; Zeigerstapel leeren
	clr.w	busy_bits		; and what a way out left of the disk/chip (AREAS.S, 279)
	sf	zeiger_sperre		; wer hierher sprang, gab sie nicht frei (269)
	move.l	#ca_bottom,CA_Sp	; Clip-Stapel: nur das Vollbild
	jsr	Reset_module_stack
	jsr	Reset_tree_stack
	jsr	Reset_scroll_bar_stack
	bsr	MA_vollbild
	jsr	Init_program
	st	Notweg			; ab jetzt Out_of_memory (MEMORY.S)
	IFD	ABSTURZTEST
	move.w	VBL_counter,at_beginn
	st	at_scharf
	ENDC
	IFD	SPEICHERTEST
	tst.b	Speichertest_scharf
	bne.b	.getestet
	st	Speichertest_scharf
	move.w	#SPEICHERTEST,Speichertest_zaehler
.getestet:
	ENDC

; ***************************************************************************
; Die aeussere Schleife.  Dieselben drei Schritte wie Thalions innere in
; Push_Module (HULL/MODULE_C.S), dort fuer ein lokales Modul:
;
;     .Loop3:  jsr Update_display / jsr Handle_input / jsr Switch_screens
;
; Hier ohne Pop_counter: das globale Modul unten auf dem Stapel wird nie
; heruntergenommen.  Beendet wird ueber Exit_program.
; ***************************************************************************
Main_loop:
	jsr	Update_display
	jsr	Handle_input
	jsr	Switch_screens
	bra.b	Main_loop

; ***************************************************************************
; Einstellungen_lesen -- AMBER.INF, the one settings file
; (shared/SETTINGS.S), read once at the start: after Ordner_suchen (Datei_name
; puts AMBFILES\ in front), before Open_screen (PLAIN_ST, ST.S) and
; Musik_install (MUSIC, MUSIK_SUP.S).  The start page (START_PAGE.S) shows
; what came of it.  Without the file every setting is SET_NONE, and each
; reader takes its default.  COARSE_WALLS is set here, into Coarse_walls
; (D3_WALLS.S, docs/17 D10); not named, the built-in value stays.
;   All registers are preserved.
; ***************************************************************************
Einstellungen_lesen:
	movem.l	d0-d2/a0-a2,-(sp)
	lea	m_amber_inf,a0
	moveq	#0,d1			; number 0: the name is in a0
	jsr	Datei_name		; FILES_SUP.S
	bsr	Settings_read		; no file: every setting SET_NONE
	move.b	Settings_coarse_walls,d0
	bmi.b	.text			; not named: the built-in value
	sne	Coarse_walls		; SET_YES: $FF, SET_NO: 0
.text:
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; ***************************************************************************
; Check_game_files -- are the game files the ones this program was built for?
; The engine takes places and library data from AM2_CPU at build time
; (am2cpu_daten.i); with the files of another version it would show wrong
; texts or crash.  Compared are Thalion's two version lines in the Text.amb
; just loaded (Version_string1/2, which Lade_texte found) with those of the
; build (Build_version1/2, build/build_name.i): version and date, not the
; language.  Every language of a version has the same AM2_CPU (1.21, 1.22),
; and Lade_texte finds the texts of any of them.  The loaded lines may hold
; control bytes (1.21 English starts line 1 with 6), which do not count, and
; line 2 ends in " / Deutsch" and the like, which the build's line leaves
; out.  When Lade_texte could not take the file apart, its lines are empty
; and differ as well.  On a difference: a message on the text screen (the
; screen is not open yet) with both versions, a key, back to the desktop.
; The version found is Found_version, which Lade_texte takes from the
; end of any Text.amb (WORDS_SUP.S); empty when there is none.
;   Returns only when they match; all registers are preserved.
; ***************************************************************************
Check_game_files:
	movem.l	d0/a0-a1,-(sp)
	lea	Version_string1,a0
	lea	Build_version1,a1
	bsr.b	.equal
	bne.b	.wrong
	lea	Version_string2,a0
	lea	Build_version2,a1
	bsr.b	.equal
	bne.b	.wrong
	movem.l	(sp)+,d0/a0-a1
	rts
; Z set when the loaded line at a0 equals the build's at a1: control bytes
; of the loaded line skipped, and where the build's line ends, the loaded
; one may go on with " /" (the language).
.equal:
	move.b	(a0)+,d0
	beq.b	.loaded_end
	cmp.b	#32,d0
	bcs.b	.equal			; a control byte
	tst.b	(a1)
	beq.b	.built_end
	cmp.b	(a1)+,d0
	beq.b	.equal
	rts				; Z clear: they differ
.built_end:
	cmp.b	#32,d0
	bne.b	.done
	cmp.b	#'/',(a0)
.done:	rts
.loaded_end:
	tst.b	(a1)
	rts
.wrong:
	pea	m_wrong1
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	pea	Build_display
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	pea	m_wrong2
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	pea	Found_version
	tst.b	Found_version
	bne.b	.found
	addq.l	#4,sp
	pea	m_unknown
.found:
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	pea	m_wrong3
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	move.w	#Cconin,-(sp)
	Gemdos
	addq.l	#2,sp
	lea	stacktop,sp		; out of this routine (a5 is still vars)
	bra	quit

; ***************************************************************************
; Exit_program -- back to the desktop in order.  Never returns.
;   IN : Return_value.l = the result for the loader (Pterm takes its low
;        word); registers and stack do not matter, Thalion jumps in from
;        any depth.
;
; Thalion springt mit jmp hinein, aus beliebiger Tiefe.  Also Stapel und a5
; neu, dann Raster, Maus, Bildschirm und Supervisor in umgekehrter Folge.
;
; **Return_value geht an den Aufrufer** (Erkenntnis 263), wie im Original:
; dort liest Thalions Lader `Ambermoon` die Rueckgabe von AM2_CPU und startet
; ab GAME_COMPLETED (-5000) abwaerts das Extro.  Bei uns endet das Programm
; mit Pterm und dem unteren Wort; der Lader AMBER.TOS (Intro-Session) startet
; bei -5000..-5002 EXTRO.TOS.  Ein normales Ende laesst Return_value auf 0.
;
; Diagnoseschalter ENDETEST=n (VASM_EXTRA="-DENDETEST=1"): ein Ende ohne
; eigenen Wert gilt als Spielende n (0..2), damit sich der Extro-Start
; pruefen laesst, ohne das Spiel durchzuspielen.
; ***************************************************************************
Exit_program:
	lea	stacktop,sp
	lea	vars,a5
	IFD	ENDETEST
	tst.l	Return_value
	bne.b	.eigener_wert
	move.l	#GAME_COMPLETED-ENDETEST,Return_value
.eigener_wert:
	ENDC
	IFD	FRAME_CLOCK
	jsr	Clock_write		; FRAMECLK.TXT (FRAME_CLOCK.S)
	ENDC
	jsr	Musik_remove		; DMA-Ton aus (MUSIK_SUP.S)
	bsr	Raster_remove
	bsr	Mouse_remove
	bsr	Close_screen
quit:
	jsr	Cache030_zurueck	; CACR wie vor dem Start (D3_SUP.S)
	bsr	Leave_supervisor
	move.w	Return_value+2,-(sp)	; unteres Wort
	move.w	#Pterm,-(sp)
	Gemdos

; ***************************************************************************
; Notausgang -- der Abbau, wenn das Programm nicht ueber Exit_program endet.
;
; Haengt an etv_term ($408, start).  GEMDOS ruft den Vektor in Pterm, also
; bei jedem Ende: nach Bomben beendet TOS das Programm selbst mit Pterm.
; Ohne diesen Abbau blieben dann unser VBL in der Warteschlange, der
; Mausvektor und Timer B auf Code, der gleich nicht mehr im Speicher ist,
; dazu Bildschirmmodus, Farben und Ton des Spiels.
;
; Dieselben Schritte wie Exit_program.  Jeder hat seinen Merker und tut
; nach einem geordneten Ende nichts mehr; so darf der Notausgang auch dann
; laufen.  Close_screen laesst hier GEMDOS weg (Im_notausgang, FALCON.S).
;
; Die Interrupts werden fuer die Dauer auf Stufe 3 gesetzt: kam der Absturz
; aus einem Interrupt, stuende die Maske noch hoch, und das Vsync in
; Close_screen wartete auf einen VBL, der nie kommt.  Ein Absturz in unserem
; VBL selbst ist damit nicht abgedeckt.
;
; Zum Schluss den alten Vektor zurueck und an ihn weiter.  Ob GEMDOS
; etv_term je Programm selbst zuruecksetzt, ist nicht belegt; so haengt es
; nicht davon ab.
; ***************************************************************************
Notausgang:
	movem.l	d0-d2/a0-a2/a5,-(sp)
	move.w	sr,-(sp)
	move.w	#$2300,sr
	lea	vars,a5
	st	Im_notausgang
	jsr	Musik_remove		; DMA-Ton aus (MUSIK_SUP.S)
	bsr	Raster_remove
	bsr	Mouse_remove
	bsr	Close_screen
	jsr	Cache030_zurueck	; CACR wie vor dem Start (D3_SUP.S), ohne TOS
	move.l	alter_term,$408.w	; ohne TOS: Setexc ist BIOS
	move.w	(sp)+,sr
	movem.l	(sp)+,d0-d2/a0-a2/a5
	move.l	alter_term,-(sp)	; weiter an den vorigen Halter
	rts

	IFD	ABSTURZTEST
; ---------------------------------------------------------------------------
; Absturz_pruefen -- Diagnoseschalter ABSTURZTEST (VASM_EXTRA=
; "-DABSTURZTEST=1"): etwa fuenf Sekunden nach Init_program (250 VBL) ein
; illegaler Befehl, vier Bomben.  Danach muss der Notausgang den Desktop mit
; seinen Farben, Maus und Ruhe zurueckgeben.  Aus Switch_screens (LIBRARY.S),
; das in jeder Schleife jedes Bild laeuft.
Absturz_pruefen:
	tst.b	at_scharf
	beq.b	.raus
	move.w	VBL_counter,d0
	sub.w	at_beginn,d0
	cmp.w	#250,d0
	blo.b	.raus
	illegal
.raus:	rts
	ENDC

; ***************************************************************************
; Bildpuffer_anlegen -- die beiden Schirme des Doppelpuffers.
;
; **Wie im Original zwei Schirme** (AM2_CPU 0:$21344, Erkenntnis 200/258):
; Schirm_vorn wird angezeigt, Off_screen ist der hintere, und Work_screen,
; das Ziel aller Zeichenroutinen, zeigt auf ihn.  Update_screen und
; Switch_screens tauschen die beiden (LIBRARY.S).
;
; Beide liegen in einem Block im ST-RAM (Mxalloc Modus 0, TOS 1.0x Malloc,
; Erkenntnis 277): der Bildspeicher
; des Falcon muss dort liegen.  Jeder Schirm hat oben und unten SCHIRM_RAND
; schwarze Zeilen, in die das Bildschuetteln hineinschiebt; die Schirme
; beginnen auf einer 256-Byte-Grenze.  Der ganze Block wird geloescht.
; The TT (SCREEN_RAM 3, vorspann.i) never shows these two screens itself
; (HULL/TT.S shows a line-doubled copy), so they go to TT-RAM where there
; is some: the processor draws there fastest.
; With SCREEN_SAME_HIGH (the ST, vorspann.i) the block may start up to
; BASE_SPAN bytes later, at a 64 KB step, so that both screens' video
; bases share the high byte.
; Zurueck: d0 = 0 gut, -1 kein Speicher.
; ***************************************************************************
Bildpuffer_anlegen:
	move.l	#2*SCHIRM_BLOCK+256+SCREEN_EXTRA,d0
	moveq	#SCREEN_RAM,d1		; 0 = ST-RAM (Malloc on TOS 1.0x, 277); TT: 3
	jsr	Mxalloc_or_Malloc
	tst.l	d0
	beq	.nichts
	move.l	d0,p_scrr(a5)		; unausgerichtet, zum Freigeben
	add.l	#255,d0
	and.l	#-256,d0
	IFNE	SCREEN_SAME_HIGH
	; Every base of both screens under one high byte (vorspann.i): if the
	; last one, BASE_SPAN behind the start, would cross a 64 KB step, the
	; block starts at that step.  Then no swap changes the high byte, and
	; none is left to the VBL (torn video base, docs/05 T200).  The tail
	; goes back to TOS; the block keeps its start, so Mfree stays as is.
	move.l	d0,d1
	and.l	#$FFFF,d1
	cmp.l	#$FFFF-BASE_SPAN,d1
	bls.b	.ein_byte
	add.l	#$FFFF,d0		; up to the next 64 KB step
	clr.w	d0
.ein_byte:
	move.l	d0,-(sp)		; TOS destroys d0-d2/a0-a2 (270)
	sub.l	p_scrr(a5),d0
	add.l	#2*SCHIRM_BLOCK,d0
	move.l	d0,-(sp)		; Mshrink(0, block, gap + both screens)
	move.l	p_scrr(a5),-(sp)
	clr.w	-(sp)
	move.w	#Mshrink,-(sp)
	Gemdos
	lea	12(sp),sp
	move.l	(sp)+,d0
	ENDC
	move.l	d0,a0
	move.l	#(2*SCHIRM_BLOCK)/4-1,d1
	moveq	#0,d0
.leeren:
	move.l	d0,(a0)+
	subq.l	#1,d1
	bpl.b	.leeren
	suba.l	#2*SCHIRM_BLOCK,a0	; zurueck an den Anfang
	lea	SCHIRM_RAND*SCRROW(a0),a0
	move.l	a0,Schirm_vorn
	adda.l	#SCHIRM_BLOCK,a0
	move.l	a0,Off_screen
	move.l	a0,Work_screen
	sf	Screen_flag
	clr.w	Vertical_screen_offset
	moveq	#0,d0
	rts
.nichts:
	moveq	#-1,d0
	rts

; ***************************************************************************
; Speicher_voll -- der letzte Halt, wenn kein ST-RAM mehr kommt.  Im Spiel
; springt der Speicherverwalter nach Thalions Out_of_memory, wie im Original
; (MEMORY.S, Erkenntnis 267); hierher nur, solange das nicht offen steht:
; vor dem Ende von Init_program und waehrend Out_of_memory selbst laeuft.
; Thalions Aufrufer pruefen das Handle nicht; ohne diesen Halt kopierte
; Show_layout das Layout nach Adresse 0 (Erkenntnis 182).
;
; Schirm zu, Meldung auf den TOS-Bildschirm, Taste, Ende.  Die Taste kommt
; ueber GEMDOS, denn die Maus ist dann abgemeldet.  a5 selbst laden -- der
; Aufrufer kann Thalions Code sein (Erkenntnis 177).
; ***************************************************************************
Speicher_voll:
	lea	stacktop,sp
	lea	vars,a5
	jsr	Musik_remove		; DMA-Ton aus (MUSIK_SUP.S)
	bsr	Raster_remove
	bsr	Mouse_remove
	bsr	Close_screen
	pea	m_voll(pc)
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	move.w	#Cconin,-(sp)		; auf eine Taste warten
	Gemdos
	addq.l	#2,sp
	bra	quit

; ***************************************************************************
	even
; For players, in English; at most 38 characters a line (the ST's 40
; columns).  m_voll: Allocate_memory got nothing (findings 182, 267).
m_voll:	dc.b	13,10,"Not enough memory to go on.",13,10
	dc.b	"Ambermoon needs 4 MB, and the more",13,10
	dc.b	"free, the better: take out desk",13,10
	dc.b	"accessories and AUTO programs.",13,10
	dc.b	13,10,"Press a key.",13,10,0
m_noobj: dc.b	"OBJECTS.AMB is missing in AMBFILES\\.",13,10,0
	even

; ***************************************************************************
; Maschine_pruefen -- on a machine other than MACHINE_MCH (vorspann.i) the
; line MACHINE_NEEDS, a key, then the end; started directly, ENGINE.TOS or
; ENGINETT.TOS took an exception on an ST before (user, 2026-12-13).  The
; ST build (MACHINE_MCH -1) runs anywhere and returns at once.  The same
; text as the intros' (amiga/amiga_rahmen_daten.i, fantasy/FEE_SUP.S).
; Plain 68000 code; before Enter_supervisor, so the cookie through Supexec.
;   Changes d0.
; ***************************************************************************
Maschine_pruefen:
	moveq	#MACHINE_MCH,d0
	bmi.b	.gut
	pea	Mch_lesen(pc)
	move.w	#Supexec,-(sp)
	Xbios
	addq.l	#6,sp
	cmp.w	#MACHINE_MCH,Maschine_mch	; the high word
	beq.b	.gut
	pea	m_machine
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
	move.w	#Cconin,-(sp)
	Gemdos
	addq.l	#2,sp
	move.w	#-1,-(sp)
	move.w	#Pterm,-(sp)
	Gemdos
.gut:	rts

; In supervisor mode (Supexec): _MCH -> Maschine_mch, 0 without the cookie
; (an ST with TOS 1.0 to 1.04 has no cookie jar).
Mch_lesen:
	clr.l	Maschine_mch
	move.l	$5A0.w,d0		; _p_cookies
	beq.b	.aus
	move.l	d0,a0
.such:	move.l	(a0)+,d0
	beq.b	.aus
	cmp.l	#'_MCH',d0
	beq.b	.da
	addq.l	#4,a0
	bra.b	.such
.da:	move.l	(a0),Maschine_mch
.aus:	rts

	SECTION	Fast_DATA,data
m_machine:	dc.b	13,10
		MACHINE_NEEDS		; per machine in vorspann.i
		dc.b	13,10,"Start AMBER.TOS: it picks the programs",13,10
		dc.b	"for this machine.  Press a key.",13,10,0
	even
m_amber_inf:	dc.b	"AMBER.INF",0
; at most 38 characters a line, for the ST's 40 columns
m_wrong1:	dc.b	13,10,"The game files in AMBFILES\\ are not",13,10
		dc.b	"the ones this program was built for.",13,10
		dc.b	13,10,"Built for:",13,10,"  ",0
m_wrong2:	dc.b	13,10,"Found:",13,10,"  ",0
m_unknown:	dc.b	"no version (TEXT.AMB missing)",0
m_wrong3:	dc.b	13,10,13,10,"Run install.py with the game files",13,10
		dc.b	"of this version, or build again from",13,10
		dc.b	"these.  Press a key.",13,10,0
	even

	SECTION	Fast_BSS,bss
	even
; Thalions Rueckgabe an den Aufrufer (Name und Vertrag aus AM2_CPU,
; 9:$9CB4): Thalion schreibt vor jmp Exit_program einen der Werte aus
; vorspann.i hinein (GAME_COMPLETED ...).  TOS loescht das BSS beim Start.
Return_value:	ds.l	1
Maschine_mch:	ds.l	1		; the cookie _MCH (Maschine_pruefen)
Tos_rette:	ds.l	5		; d1-d2/a0-a2 ueber einen TOS-Aufruf (FALCON_OFF.S, 270)
Wahl_vom_lader:	ds.b	1		; die Befehlszeile trug '0' oder '1'
Start_page_only:	ds.b	1	; the line was 'P': the start page, then quit
Im_notausgang:	ds.b	1		; gesetzt: Abbau aus etv_term, kein GEMDOS
	even
alter_term:	ds.l	1		; etv_term vor uns (Notausgang)
	IFD	ABSTURZTEST
at_beginn:	ds.w	1		; VBL_counter nach Init_program
at_scharf:	ds.b	1
	even
	ENDC
	even
	SECTION	Program,code
