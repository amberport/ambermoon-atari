; HULL/FALCON.S -- alles, was mit der Falcon-Hardware spricht
;
; Diese Datei hat kein Vorbild im freigegebenen Quelltext, und sie kann auch
; keines haben: das Aufsetzen des Bildschirms lag bei Thalion im Lader, der
; nicht mitveroeffentlicht wurde.  Die Namen sind deshalb unsere, aber in der
; Familie der vorhandenen -- Clear_screen, Update_screen, Switch_screens
; heissen im Original ebenso.
;
; **Der Zweck dieser Datei ist die Grenze.**  Oberhalb, in MAIN.S und der
; ganzen Spiellogik, steht kein Hardwarezugriff mehr; im Original war das
; ebenso, dort greift von vierzig Dateien nur FAIRY.S und HULL/VARIOUS.S
; auf die Maschine zu.  Wer den STE bedienen will, schreibt HULL/STE.S
; daneben und bindet die andere Datei ein -- alles darueber bleibt eine
; Fassung.
;
; Was hier drinsteht, ist Falcon: VsetMode und VsetRGB gibt es auf dem ST
; nicht, der eigene Bildschirm muss im ST-RAM liegen, und die 256 VIDEL-
; Farbregister haben sechs Bit je Kanal statt vier.

; ***************************************************************************
; In den Supervisormodus und zurueck.
;
; Ohne ihn geht das Umbiegen des Mausvektors nicht: dabei muessen die
; Interrupts gesperrt werden, und schon das Lesen des Statusregisters ist ab
; dem 68010 privilegiert.  Auf dem 68000 waere es durchgegangen -- auf dem
; Falcon nicht, das Programm bricht mit einer Ausnahme ab.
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
; Bildschirm aufsetzen: Modus, Palette, eigener Bildspeicher.
;
; Die Farben setzt Palette_anfang (FADE_SUP.S): Main_pal in Bank 2, sonst
; schwarz.  Den Bildpuffer (Off_screen) legt Bildpuffer_anlegen an (MAIN.S).
; ***************************************************************************
Open_screen:
; ---- Bildschirmmodus setzen ----
	move.w	#-1,-(sp)
	move.w	#VsetMode,-(sp)
	Xbios
	addq.l	#4,sp
	move.w	d0,oldmode(a5)

; ---- alte Palette sichern, **vor** dem Moduswechsel ----
;
; Hier stand der Fehler, der die Desktopfarben kostete: gesichert wurde
; *nach* dem Umschalten, also die Palette des neuen Modus statt der des
; Desktops.  Beim Beenden kam folgerichtig etwas zurueck, das dort nie
; gestanden hatte (Erkenntnis 77).
;
; Beide Registersaetze werden gesichert -- die sechzehn ST-vertraeglichen
; bei $FF8240 und die von VIDEL bei $FF9800.  Welcher angezeigt wird, laesst
; sich dem Moduswort nicht sicher ansehen: der Desktop von TOS 4.04 hat
; sechzehn Farben und haengt trotzdem an VIDEL.  In Hatari nachgemessen --
; Eintrag 14 der VIDEL-Register ist $00a800a8, und dieses Dunkelcyan ist der
; tuerkise Hintergrund.  Die ST-Register bleiben dabei unberuehrt: sie sind
; vor und nach dem Lauf Byte fuer Byte gleich.
;
; **Von VIDEL nur so viele Eintraege, wie der Modus traegt.**  Die
; TOS-Beschreibung sagt es zu VsetRGB ausdruecklich: "One should not try to
; restore more colors than supported by the video mode."  Das ist keine
; Formsache -- mit allen 256 kommt der Desktop kaputt zurueck, mit den
; sechzehn des Modus richtig.  Die Zahl steht in den unteren drei Bits:
; 0,1,2,3 heisst 1,2,4,8 Ebenen und damit 2,4,16,256 Farben; ab 4 ist es
; Echtfarbe und hat keine Palette.
	move.w	d0,d1
	and.w	#7,d1
	cmp.w	#4,d1
	bcc.b	.echtfarbe
	moveq	#1,d2
	lsl.w	d1,d2			; Ebenen
	moveq	#1,d1
	lsl.w	d2,d1			; Farben
	move.w	d1,v_farbzahl(a5)
	pea	savepal
	move.w	d1,-(sp)
	move.w	#0,-(sp)
	move.w	#VgetRGB,-(sp)
	Xbios
	lea	10(sp),sp
	bra.b	.st_sichern
.echtfarbe:
	clr.w	v_farbzahl(a5)
.st_sichern:
	pea	savepal16
	move.w	#16,-(sp)
	move.w	#0,-(sp)
	move.w	#EgetPalette,-(sp)
	Xbios
	lea	10(sp),sp

; ---- jetzt erst umschalten ----
; **The time base is inherited, the rest is set** (T77, user 2026-11-09).
; oldmode is the mode the machine runs in now, the one that fits the
; *connected* monitor; of it we keep only MD_VGA (31 or 15 kHz).  Fixing a
; time base here locks out half the users; that was the case from 2026-09-12
; to 2026-09-13 (finding 152).  Everything else follows from the time base
; and our 200 lines, so we set it: eight planes, 40 columns, and
;   at RGB  MD_PAL, because Thalion counts VBLs for 50 Hz (T65, 2026-10-27);
;           no MD_VERTFLAG (it would be interlace, 400 lines);
;   at VGA  MD_VERTFLAG, the line doubling: 240 lines.  Without it the Videl
;           shows 480 lines, our second screen below the first and foreign
;           memory below that (seen in Hatari from a 640x480 desktop).  The
;           40 lines over our 200 go into the border: Vga_200_lines below.
; MD_OVERSCAN is not inherited either: we have no overscan screen.
	move.w	oldmode(a5),d0
	and.w	#MD_VGA,d0		; only the time base from the desktop
	or.w	#BPS8+COL40,d0
	btst	#4,d0			; MD_VGA
	bne.b	.vga
	or.w	#MD_PAL,d0
	bra.b	.modus
.vga:	or.w	#MD_VERTFLAG,d0
.modus:
	move.w	d0,-(sp)
	move.w	#VsetMode,-(sp)
	Xbios
	addq.l	#4,sp
	btst	#4,oldmode+1(a5)	; MD_VGA, in the low byte
	beq.b	.fenster
	move.w	#Vsync,-(sp)		; the Videl registers after a frame start
	Xbios
	addq.l	#2,sp
	bsr	Vga_200_lines
.fenster:

	pea	cursoff(pc)
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp

; ---- Palette setzen ----
	bsr	Palette_anfang

	move.w	#Physbase,-(sp)
	Xbios
	addq.l	#2,sp
	move.l	d0,p_tos(a5)		; nur zum Zurueckschalten beim Beenden

; ---- unsere Schirme anzeigen ----
;
; Nicht den von TOS: wie gross dessen Speicher ist, sagt niemand.  Er wurde
; im vorherigen Modus angelegt, und bei einem Desktop mit 16 Farben ist er
; halb so gross wie die 64000 Byte, die wir hineinschreiben.  Unsere zwei
; Schirme hat Bildpuffer_anlegen (MAIN.S) schon im ST-RAM angelegt.
;
; **Danach setzt nur noch die Bibliothek die Videobasis** (Basis_setzen,
; LIBRARY.S): bei jedem Tausch und in jedem Bild, wegen des Bildschuettelns.
; Setscreen legt die Adresse in screenpt ab, und der VBL von TOS setzt von
; dort die Basis -- stuende der Wert stehen, holte TOS nach jedem Tausch
; den ersten Schirm zurueck.  Also ein Bild abwarten und screenpt leeren.
	move.w	#-1,-(sp)
	move.l	Schirm_vorn,-(sp)
	move.l	#-1,-(sp)
	move.w	#Setscreen,-(sp)
	Xbios
	lea	12(sp),sp
	move.w	#Vsync,-(sp)
	Xbios
	addq.l	#2,sp
	clr.l	screenpt.w
	st	Schirme_an
	st	Schirm_offen
	rts

; ***************************************************************************
; Vga_200_lines -- at VGA show our 200 lines in the middle of the 240.
;
; VsetMode with MD_VERTFLAG gives 320x240 at VGA; there is no 200-line VGA
; mode.  So the display window of the Videl (VDB, VDE: where the picture
; begins and ends, the lines outside are border in colour 0, black) shrinks
; by 20 lines at the top and 20 at the bottom.  The picture is centred, the
; monitor gets the same timing as before (only the blanking moves), no
; memory is added, and the screen shake works as at RGB (SCHIRM_RAND).
; VsetMode on the way back (Close_screen) sets both registers anew.
;
; The registers count half-lines; how many make one of our lines is read off
; the window itself (its height / 240), so no unit is assumed.  If the
; height is not a multiple of 240, nothing is changed.
;   Supervisor, after a Vsync.  d0-d1 are lost.
; ***************************************************************************
VIDEL_VDB	equ	$FFFF82A8	; vertical display begin, half-lines
VIDEL_VDE	equ	$FFFF82AA	; vertical display end

Vga_200_lines:
	moveq	#0,d1
	move.w	VIDEL_VDE.w,d1
	sub.w	VIDEL_VDB.w,d1
	bls.b	.raus
	divu.w	#240,d1			; d1.w = half-lines per line
	move.l	d1,d0
	swap	d0
	tst.w	d0
	bne.b	.raus			; remainder: not our 240 lines
	mulu.w	#(240-SCRH)/2,d1	; 20 lines
	add.w	d1,VIDEL_VDB.w
	sub.w	d1,VIDEL_VDE.w
.raus:	rts

; ***************************************************************************
; Bildschirm abraeumen: zurueck auf den von TOS, alten Modus und alte
; Farben wiederherstellen.
;
; **Nur einmal und nur nach Open_screen** (Schirm_offen).  Der Notausgang
; (MAIN.S) ruft Close_screen bei jedem Programmende, also auch nach
; Exit_program; ein zweiter Lauf gaebe den Schirmspeicher zweimal frei.  Und
; Speicher_voll kann kommen, bevor der Schirm offen war: dann stuende in
; oldmode noch nichts.
;
; **Im Notausgang kein GEMDOS** (Im_notausgang): TOS beendet das Programm
; gerade, und dass GEMDOS dabei einen weiteren Aufruf vertraegt, ist nicht
; belegt.  Den Schirmspeicher gibt TOS beim Beenden ohnehin frei, die
; Cursorfolge entfaellt.  XBIOS bleibt, ohne VsetMode und Farben ginge es
; nicht.
; ***************************************************************************
Close_screen:
	tst.b	Schirm_offen
	bne.b	.offen
	rts
.offen:
	sf	Schirm_offen
; ---- wieder auf den Bildschirm von TOS ----
;
; Erst umschalten, dann den Bildwechsel abwarten, dann freigeben.  Wer den
; Speicher freigibt, waehrend die Videobasis noch hineinzeigt, laesst den
; Bildaufbau in fremdem Speicher weiterlaufen.  Vorher schweigt unser VBL
; (Schirme_an), sonst setzte er die Basis gleich wieder auf unseren Schirm.
	sf	Schirme_an
	move.w	#-1,-(sp)
	move.l	p_tos(a5),-(sp)
	move.l	#-1,-(sp)
	move.w	#Setscreen,-(sp)
	Xbios
	lea	12(sp),sp
	move.w	#Vsync,-(sp)
	Xbios
	addq.l	#2,sp
	tst.b	Im_notausgang
	bne.b	.kein_eigener		; gibt TOS frei
	move.l	p_scrr(a5),d0
	beq.b	.kein_eigener
	move.l	d0,-(sp)
	move.w	#Mfree,-(sp)
	Gemdos
	addq.l	#6,sp
	clr.l	p_scrr(a5)
.kein_eigener:

; ---- alten Modus und alte Palette zurueck ----
	move.w	oldmode(a5),-(sp)
	move.w	#VsetMode,-(sp)
	Xbios
	addq.l	#4,sp

	; Beide zurueck, und der massgebliche zuletzt.  Welcher das ist, sagt
	; das STMODES-Bit: bei einem ST-vertraeglichen Modus gelten die
	; sechzehn, sonst die von VIDEL.  Wer immer dieselbe Reihenfolge
	; nimmt, verfaerbt genau einen der beiden Faelle.
	move.w	oldmode(a5),d0
	btst	#7,d0			; STMODES ?
	bne.b	.st_zuletzt
	bsr	Set_st_palette
	bsr	Set_videl_palette
	bra.b	.pal_fertig
.st_zuletzt:
	bsr	Set_videl_palette
	bsr	Set_st_palette
.pal_fertig:

	tst.b	Im_notausgang
	bne.b	.ohne_cursor
	pea	curson(pc)
	move.w	#Cconws,-(sp)
	Gemdos
	addq.l	#6,sp
.ohne_cursor:
	rts

; ***************************************************************************
; Die beiden Farbregistersaetze des Desktops zurueckschreiben.
; ***************************************************************************
Set_videl_palette:
	move.w	v_farbzahl(a5),d0	; so viele, wie der Modus traegt
	beq.b	svp_out			; Echtfarbe: keine Palette
	pea	savepal
	move.w	d0,-(sp)
	move.w	#0,-(sp)
	move.w	#VsetRGB,-(sp)
	Xbios
	lea	10(sp),sp
svp_out:	rts

Set_st_palette:
	pea	savepal16
	move.w	#16,-(sp)
	move.w	#0,-(sp)
	move.w	#EsetPalette,-(sp)
	Xbios
	lea	10(sp),sp
	rts

; ***************************************************************************
; VT52-Folgen fuer den Textcursor.
; ***************************************************************************
cursoff: dc.b	27,'f',0
curson:	dc.b	27,'e',0
	even

	SECTION	Fast_BSS,bss
Schirm_offen:	ds.b	1	; gesetzt: Open_screen lief, Close_screen noch nicht
	even

	SECTION	Program,code
