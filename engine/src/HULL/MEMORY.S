; HULL/MEMORY.S -- der Speicherverwalter
;
; Entspricht dem Speicherteil von Thalions Bibliothek.  Die Datei selbst ist
; nicht freigegeben; ihre Schnittstelle steht in den Aufrufstellen, und die
; sind eindeutig.  Create_string_graphics (HULL/CONTROLS.S) benutzt sie
; vollstaendig und in einem Stueck:
;
;     jsr	Allocate_CHIP		; d0 = Groesse -> d0 = Handle
;     move.b	d0,d4
;     move.l	#...,d0
;     jsr	Allocate_CHIP
;     jsr	Clear_memory		; d0 = Handle
;     move.w	d0,-(sp)
;     jsr	Claim_pointer		; d0 = Handle -> d0 = Adresse
;     ...
;     Get	d4,a0			; = Claim_pointer nach a0
;     jsr	Get_block
;     Free	d4			; = Free_pointer
;     ...
;     jsr	Free_pointer
;     jsr	Free_memory
;
; **Handles, keine Zeiger.**  Das ist der wichtigste Punkt und kein Zufall:
; auf dem Amiga durfte die Bibliothek einen nicht festgenagelten Block
; verschieben, um Luecken zu schliessen.  Claim_pointer nagelt fest und
; liefert die Adresse, Free_pointer gibt wieder frei.  Ueber hundert
; Aufrufstellen im Originalquelltext arbeiten so; wer das mit rohen Zeigern
; nachbaut, muss sie alle anfassen.
;
; **Bei uns verschiebt nichts.**  Ein Handle zeigt sein Leben lang auf
; dieselbe Adresse.  Die Handles bleiben trotzdem, weil die Aufrufstellen sie
; fuehren -- und weil ein spaeterer Verdichter genau hier hineinpasst, ohne
; dass eine einzige Aufrufstelle sich aendert.
;
; **Gezaehlt wird trotzdem, wie im Original** (Erkenntnis 267): Claim_pointer
; zaehlt hoch, Free_pointer herunter (AM2_CPU 0:$24B30/$24B6E, Byte 19 des
; Blockkopfs, bei 255 bleibt er stehen).  Davon lebt Kill_unclaimed_memory,
; das Out_of_memory ruft.  **Unsere eigene Schicht zaehlt nicht mit**: sie
; holt Adressen ueber Block_adresse.  Sonst trueg jeder Block, den
; Load_subfile an Thalion gibt, einen Zaehler, den niemand mehr abbaut.
;
; Ein Handle ist eine Zahl ab eins; null heisst "keins".  Das Original
; nimmt dafuer ein Byte ("OUT : d0 - Memory handle (.b)") und vergibt
; hoechstens 199: Invalidate_memory in AM2_CPU uebergeht alles ab 200
; (Erkenntnis 196).  Ein 3D-Raum allein braucht bis zu 32 Waende
; (Max_3D_walls) und 64 Objekte (Max_3D_objects), dazu seine Puffer; die
; frueheren 32 Handles reichten dafuer nicht.

MEM_MAX  = 199			; gleichzeitig vergebene Handles
MEM_ADR  = 0			; .l address, aligned; 0: empty or kept
MEM_ROH  = 4			; .l Adresse, wie Mxalloc sie gab
MEM_LEN  = 8			; .l angeforderte Laenge
MEM_ZAHL = 12			; .b wie oft festgehalten (Claim_pointer)
MEM_ART  = 13			; .b bits ART_DATEI, ART_UNGUELTIG
MEM_ALTER = 14			; .l when it was kept (mem_uhr)
MEM_KEY  = 18			; .l container << 16 + entry; 0: none
MEM_SZ   = 22
ART_DATEI     = 0		; bit: a file block (Load_file, Load_subfile)
ART_UNGUELTIG = 1		; bit: no longer like its file (Invalidate_memory)

; **Freed file blocks stay, as in AM2_CPU** (1.21 0:$24068, the same code
; in 1.07; user 2026-11-17, "B").  An entry of the table is in one of three
; states:
;
;   empty   MEM_ADR = 0, MEM_ROH = 0
;   in use  MEM_ADR <> 0 (a fake handle: MEM_ROH = 0)
;   kept    MEM_ADR = 0, MEM_ROH <> 0: freed, but its memory still holds
;           the file entry MEM_KEY
;
; Thalion's library does the same with its block headers (byte 17 bit 0
; allocated, bit 1 invalid, byte 20 file type, word 22 entry):
;
; - Free_memory keeps a valid file block instead of giving it back, and
;   lets go of its handle (0:$24CB4): the old handle reaches nothing, here
;   because Mem_eintrag sees MEM_ADR = 0.  A claimed block is left alone,
;   an invalid one or one without a file type really goes.
; - Load_subfile and Load_file first ask Reallocate_memory (0:$23EB4): an
;   entry in use gives the same handle again, a kept one comes back
;   without loading.  So equal monsters in a combat share one graphic, as
;   COMBAT.S expects (Recolour_monsters groups by Part_gfx_handle).
; - Kill_memory really gives back (claimed: only invalid), and
;   Invalidate_memory marks a block that no longer matches its file.
; - Without memory the kept blocks go, oldest first (0:$243F2 by age).
;
; Ours on top: kept blocks leave MEM_RESERVE of ST-RAM free (vorspann.i,
; E44); below it the oldest revisit item goes, a kept block or the machine's
; own, by one clock (mem_uhr, Mem_alt_weg).  Writing a file (Save_subfile,
; Datei_sichern) drops what is kept of it (Mem_geschrieben); and the key
; names the container part, not only Thalion's file type (Mem_schluessel).

; **Two zero bytes behind every block** (ST's wish, 2026-11-14, user: "los,
; wunsch 1 und 2"; T45).  Some map texts of 1.01 de and 1.07 en lack their
; end zero (1.07 en: MAPTEXT1 156 and 157 as the last text of their block,
; four more in the middle of theirs; 1.20 and 1.21: none).  Thalion's
; Display_text (WORDS.S) prints up to the next zero, so the last text of a
; block ran on into whatever lay behind it ("...OUT OF THE SAND. ND.  P").
; Speicher_holen and Shrink_memory put the zero right behind the block;
; MEM_LEN stays the length asked for, so nothing that writes a block back
; (save games) writes more.  A text in the middle of its block still runs
; on into the next text, as the data say.
MEM_NULL = 2

; Diagnostic switch MEMZAEHLER (VASM_EXTRA="-DMEMZAEHLER=1"): counts what
; the memory list does into Mem_zaehler (below), for the debugger.
MEMZ	macro
	IFD	MEMZAEHLER
	addq.l	#1,\1
	ENDC
	endm

; ***************************************************************************
; Allocate_CHIP, Allocate_FAST, Allocate_memory -- request memory, get a
; handle.
;   IN : d0.l = size in bytes
;   OUT: d0 = handle (1 to MEM_MAX).  Without memory they do not return
;        (below).
;   All other registers are preserved.
;
; **The Amiga's split, with the Atari's names** (CT60, 2026-11-10).  On the
; Amiga what the chips read belongs in Chip RAM, the rest goes to Fast RAM.
; On the Atari the chips (Videl, sound DMA, the ST's blitter) read only
; ST-RAM, and TT-RAM (a CT60's Alt-RAM) is much faster for the processor.
; So Allocate_CHIP asks Mxalloc mode 0 (ST-RAM only), Allocate_FAST and
; Allocate_memory mode 3 (TT-RAM first, else ST-RAM), and so do our own
; loads (Speicher_anfordern) and File_allocate.  Without TT-RAM, mode 3 gives
; ST-RAM: on a plain Falcon or ST nothing changes.  Thalion asks for CHIP
; only for the blitter's way (3D_MAP.S "CHIP !!", COMBAT.S, WINDOWS.S ...),
; our library draws with the processor; the screens the Videl shows come
; only from Bildpuffer_anlegen (MAIN.S, mode 0 itself).  The cloud session's
; CT60 test (switch CT60_FAST, 2026-11-09) made 3D visibly smoother.
;
; **Ohne Speicher kehren Thalions Namen nicht zurueck**, wie im Original:
; dort springt der Speicherverwalter nach Out_of_memory (0:$240D8 "jmp
; Out_of_memory", Thalions DIAGNOST.S).  Das zeigt einen Hinweis, sichert
; die Gruppe und startet neu (Restart_game).  Thalions Aufrufer pruefen das
; Handle nie; mit 0 kopierte Show_layout das Layout nach Adresse 0
; (Erkenntnis 182).
;
; **Out_of_memory gibt es nur einmal und erst im Spiel** (Notweg): vor
; Init_program stuende in Party_data nichts, und Out_of_memory schriebe das
; als Spielstand.  Und waehrend Out_of_memory laeuft, darf es sich nicht
; selbst wieder rufen.  Ohne Notweg geht es nach Speicher_voll (MAIN.S,
; Meldung auf dem TOS-Schirm, Ende).  Restart_game oeffnet ihn wieder, wenn
; Init_program durch ist.
;
; **Speicher_anfordern ist der Weg unserer eigenen Schicht** (FILES_SUP.S,
; SPIELSTAND.S): ohne Notweg kommt 0 zurueck, und der Aufrufer weicht aus.
; Waehrend Out_of_memory die Gruppe sichert, muss Save_subfile so weiter
; koennen.  Speicher_holen ist die Anforderung selbst.
; ***************************************************************************
Allocate_CHIP:
	move.w	#0,mem_modus		; ST-RAM only
	bra.b	am_holen
Allocate_FAST:
Allocate_memory:
	move.w	#3,mem_modus		; TT-RAM first
am_holen:
	bsr.b	Speicher_holen
	tst.l	d0
	beq.b	am_fehlt
	rts
am_fehlt:
	tst.b	Notweg
	beq.b	am_voll
	sf	Notweg			; nur einmal
	jsr	Close_current_file	; Eintrag_lesen may have a container open
	jmp	Out_of_memory		; Thalions, DIAGNOST.S
am_voll:
	jmp	Speicher_voll

Speicher_anfordern:
	move.w	#3,mem_modus		; TT-RAM first: loads, save games
	bsr.b	Speicher_holen
	tst.l	d0
	bne.b	san_out
	tst.b	Notweg
	beq.b	san_out			; kein Notweg: 0 zurueck
	sf	Notweg
	jsr	Close_current_file	; Eintrag_lesen may have a container open
	jmp	Out_of_memory
san_out:
	rts

; Diagnoseschalter SPEICHERTEST=n (VASM_EXTRA="-DSPEICHERTEST=5"): die n-te
; Anforderung, nachdem Init_program durch ist, schlaegt einmal fehl.  So
; laesst sich Out_of_memory pruefen.  Speichertest_zaehler stellt
; Restart_game einmal auf n.
Speicher_holen:
	IFD	SPEICHERTEST
	tst.w	Speichertest_zaehler
	beq.b	sh_echt
	subq.w	#1,Speichertest_zaehler
	bne.b	sh_echt
	moveq	#0,d0			; diesmal nicht
	rts
sh_echt:
	ENDC
	movem.l	d1-d2/a0-a1,-(sp)
	move.l	d0,d2			; Laenge merken
	bsr	Mem_platz		; a0 = an empty entry, d1 = its place
	bmi.b	am_kein_platz		;  (a kept block may have made it)
am_versuch:
	; 256 bytes extra as for the screen memory, so the block starts on a
	; 256-byte boundary (once thought to become a video base; the screens
	; now come only from Bildpuffer_anlegen, the alignment stays).
	move.l	d2,d0
	add.l	#256+MEM_NULL,d0	; alignment, then the zero (MEM_NULL)
	move.w	d1,-(sp)		; the table place
	move.w	mem_modus,d1		; 0 ST-RAM, 3 TT-RAM first (above)
	jsr	Mxalloc_or_Malloc
	move.w	(sp)+,d1
	tst.l	d0
	bne.b	am_hat
	; No memory: the revisit items go back, oldest first, kept blocks
	; and the machine's own (Mem_alt_weg), then the machine's working
	; caches (MEM_FULL_HOOK, vorspann.i); after each a new try.
	; Meanwhile the memory chip, as AM2_CPU shows it while its memory list
	; makes room (AREAS.S, finding 279); once per request.
	tst.b	mem_chip
	bne.b	am_chip_da
	st	mem_chip
	jsr	Memory_pointer
am_chip_da:
	bsr	Mem_alt_weg
	bne.b	am_versuch
	MEM_FULL_HOOK			; d2 = the length; d0 = 0: nothing freed
	tst.l	d0
	bne.b	am_versuch
	MEMZ	mz_kein_speicher
	bsr.b	Mem_chip_weg
am_kein_platz:
	moveq	#0,d0			; kein Speicher, oder kein Platz mehr
	bra.b	am_out
am_hat:
	bsr.b	Mem_chip_weg
	addq.w	#1,Data_change_count	; new memory (the ST's tile cache)
	move.l	d0,MEM_ROH(a0)		; zum Freigeben
	add.l	#255,d0
	and.l	#-256,d0
	move.l	d0,MEM_ADR(a0)
	move.l	d2,MEM_LEN(a0)
	move.l	d0,a1			; the zero behind the block (MEM_NULL);
	clr.b	0(a1,d2.l)		;  bytes, the length may be odd
	clr.b	1(a1,d2.l)
	clr.w	MEM_ZAHL(a0)		; Zaehler und Art
	clr.l	MEM_KEY(a0)		; no file entry (Dateiblock sets it)
	moveq	#0,d0			; oberes Wort raeumen -- trap #1 laesst
	move.w	d1,d0			;  dort den Rest der Adresse stehen
	addq.w	#1,d0			; Handles zaehlen ab eins
am_out:
	movem.l	(sp)+,d1-d2/a0-a1
	rts

; The memory chip down again, if this request put it up.  All registers stay.
Mem_chip_weg:
	tst.b	mem_chip
	beq.b	mcw_out
	sf	mem_chip
	jmp	Busy_pointer_end
mcw_out:
	rts

; ***************************************************************************
; Mem_platz -- an empty entry of the table.  With none left, the oldest
; kept block goes back and leaves its entry.
;   OUT: a0 = the entry, d1.w = its place (0 to MEM_MAX-1); d1 = -1 (N
;        set) if every entry is in use.  Changes d0.
; mem_hoch follows the highest place given out, so that the searches
; (Mem_finden) do not walk the empty end of the table.
; ***************************************************************************
Mem_platz:
	lea	memtab,a0
	moveq	#0,d1
mp_l:	move.l	MEM_ADR(a0),d0
	or.l	MEM_ROH(a0),d0
	beq.b	mp_da
	lea	MEM_SZ(a0),a0
	addq.w	#1,d1
	cmp.w	#MEM_MAX,d1
	blo.b	mp_l
	bsr	Mem_aeltester_weg	; full: a kept one makes room
	bne.b	Mem_platz
	moveq	#-1,d1
	rts
mp_da:	cmp.w	mem_hoch,d1
	blo.b	mp_raus
	move.w	d1,mem_hoch
	addq.w	#1,mem_hoch
mp_raus:
	tst.w	d1			; N clear: found
	rts

; ***************************************************************************
; Mem_weg -- give the memory of an entry back to TOS (none for a fake
; handle) and empty the entry; also a kept one.  A kept one takes what the
; machine kept with it (MEM_KEPT_GO_HOOK, vorspann.i: the renderer's form),
; with the handle it had (place + 1); ST's wish of 2026-11-27 (docs/05c).
;   IN : a0 = the entry.  All registers are preserved.
; ***************************************************************************
Mem_weg:
	move.l	d0,-(sp)
	tst.l	MEM_ADR(a0)
	bne.b	mw_frei
	move.l	MEM_LEN(a0),d0		; a kept one: no longer counted
	sub.l	d0,mem_behalten
	move.l	a0,d0
	sub.l	#memtab,d0
	divu.w	#MEM_SZ,d0
	addq.w	#1,d0			; the handle it had
	MEM_KEPT_GO_HOOK		; its form goes (vorspann.i)
mw_frei:
	move.l	MEM_ROH(a0),d0
	beq.b	mw_leeren		; vorgetaeuscht: nichts bei TOS
	move.l	d0,-(sp)
	move.w	#Mfree,-(sp)
	Gemdos
	addq.l	#6,sp
mw_leeren:
	clr.l	MEM_ADR(a0)
	clr.l	MEM_ROH(a0)
	clr.l	MEM_LEN(a0)
	clr.w	MEM_ZAHL(a0)		; and MEM_ART
	clr.l	MEM_KEY(a0)
	move.l	(sp)+,d0
	rts

; ***************************************************************************
; Mem_halten -- keep a freed file block (in use, not claimed, valid, with
; a file entry): its handle goes, its memory stays.  While the largest free
; block of ST-RAM is below MEM_RESERVE, the oldest revisit items go back
; (Mem_make_room), this one last: it is the newest (E44).
;   IN : a0 = the entry.  All registers are preserved.
; ***************************************************************************
Mem_halten:
	move.l	d0,-(sp)
	clr.l	MEM_ADR(a0)		; the handle reaches nothing now
	addq.l	#1,mem_uhr		; stamps start at 1 (0: none, MEM_OLD_HOOK)
	move.l	mem_uhr,MEM_ALTER(a0)
	move.l	MEM_LEN(a0),d0
	add.l	d0,mem_behalten
	IFD	MEMZAEHLER
	move.l	mem_behalten,d0
	cmp.l	mz_behalten_max,d0
	bls.b	mh_grenze
	move.l	d0,mz_behalten_max
	ENDC
mh_grenze:
	moveq	#0,d0			; the reserve only
	bsr	Mem_make_room
	move.l	(sp)+,d0
	rts

; ***************************************************************************
; Mem_make_room -- make room (E44; ST's wish of 2026-12-04): the oldest
; revisit items go back (Mem_alt_weg), kept file blocks and the machine's
; own, until the largest free block of ST-RAM is at least MEM_RESERVE and,
; if d0 is not 0, the largest free block of mode d1 is at least
; MEM_RESERVE + d0.  The one loop for every cache that makes room this way.
;   IN : d0.l = the bytes the caller wants beyond the reserve (0: the
;        reserve only), d1.w = the mode of the caller's request (Mxalloc:
;        0 ST-RAM, 3 TT-RAM first; Malloc on TOS 1.0x).
;   OUT: Z set if nothing was left to give back and the room is still
;        missing.  All registers are preserved.
; Calls GEMDOS: outside interrupts, like Mem_alt_weg.
; ***************************************************************************
Mem_make_room:
	movem.l	d0-d3,-(sp)
	move.l	d0,d2			; the bytes wanted
	move.w	d1,d3			; their mode
mmr_l:	bsr	Mem_frei		; the largest block of ST-RAM
	cmp.l	#MEM_RESERVE,d0
	bcs.b	mmr_give
	tst.l	d2
	beq.b	mmr_ok			; the reserve only: there
	moveq	#-1,d0			; the largest block of the caller's mode
	move.w	d3,d1
	jsr	Mxalloc_or_Malloc
	sub.l	#MEM_RESERVE,d0
	bcs.b	mmr_give		; not even the reserve
	cmp.l	d2,d0
	bcc.b	mmr_ok
mmr_give:
	bsr	Mem_alt_weg
	bne.b	mmr_l
	moveq	#0,d2			; Z: nothing left, no room
	bra.b	mmr_out
mmr_ok:	moveq	#1,d2			; not Z
mmr_out:
	movem.l	(sp)+,d0-d3		; (movem leaves the flags)
	rts

; ***************************************************************************
; Mem_frei -- the largest free block of ST-RAM (Mxalloc -1, mode 0; Malloc
; -1 on TOS 1.00-1.04).
;   OUT: d0.l = its length.  All other registers are preserved.
; Only ST-RAM: the screens, TOS and on the ST everything live there.  A
; CT60's TT-RAM is far larger than what the game loads; there a request
; that fails still makes room (Speicher_holen).
; ***************************************************************************
Mem_frei:
	move.w	d1,-(sp)
	moveq	#-1,d0
	moveq	#0,d1			; ST-RAM
	jsr	Mxalloc_or_Malloc
	move.w	(sp)+,d1
	rts

; ***************************************************************************
; Mem_zurueck -- a kept block is in use again, at the same place (its
; handle is the place plus one, as before).
;   IN : a0 = the kept entry.  All registers are preserved.
; ***************************************************************************
Mem_zurueck:
	move.l	d0,-(sp)
	move.l	MEM_LEN(a0),d0
	sub.l	d0,mem_behalten
	move.l	MEM_ROH(a0),d0
	add.l	#255,d0			; aligned as in Speicher_holen
	and.l	#-256,d0
	move.l	d0,MEM_ADR(a0)
	clr.b	MEM_ZAHL(a0)
	addq.w	#1,Data_change_count	; memory in use again (the ST's tile cache)
	move.l	(sp)+,d0
	rts

; ***************************************************************************
; Mem_alt_weg -- the oldest revisit item goes back to TOS (E44, user
; 2026-11-19): the kept file block kept longest ago, or the machine's oldest
; own one (MEM_OLD_HOOK, the ST's parks), whichever is older by mem_uhr.
;   OUT: d0 = 1, or 0 (Z set) if nothing was left.
;   All other registers are preserved.  The machine's layer may call it
;   outside interrupts (the ST: its central cache before it grows).
;
; Mem_aeltester_weg -- the same among the kept blocks only: Mem_platz
; needs an entry of the table, which a park of the machine does not free.
; ***************************************************************************
Mem_alt_weg:
	movem.l	d1/a0-a1,-(sp)
	bsr.b	Mem_aeltester		; a1 = the oldest kept, d1 = its stamp
	MEM_OLD_HOOK			; d0 = the machine's oldest stamp, 0: none
	tst.l	d0
	beq.b	maw_block
	cmp.l	d1,d0			; no kept block: d1 = -1, the machine's goes
	bcc.b	maw_block
	MEM_OLD_GO_HOOK
	MEMZ	mz_alt_eigen
	moveq	#1,d0
	bra.b	maw_out
Mem_aeltester_weg:
	movem.l	d1/a0-a1,-(sp)
	bsr.b	Mem_aeltester
maw_block:
	moveq	#0,d0
	move.l	a1,d1
	beq.b	maw_out
	move.l	a1,a0
	bsr	Mem_weg
	MEMZ	mz_alt_weg
	moveq	#1,d0
maw_out:
	movem.l	(sp)+,d1/a0-a1
	tst.l	d0
	rts

; Mem_aeltester -- the kept block with the smallest stamp.  OUT: a1 = its
; entry, d1.l = its stamp; a1 = 0 and d1 = -1 if none is kept.  Changes a0.
Mem_aeltester:
	move.l	d2,-(sp)
	sub.l	a1,a1
	moveq	#-1,d1
	lea	memtab,a0
	move.w	mem_hoch,d2
	bra.b	mae_next
mae_l:	tst.l	MEM_ADR(a0)
	bne.b	mae_weiter
	tst.l	MEM_ROH(a0)
	beq.b	mae_weiter
	cmp.l	MEM_ALTER(a0),d1	; kept: older than the oldest so far?
	bls.b	mae_weiter
	move.l	MEM_ALTER(a0),d1
	move.l	a0,a1
mae_weiter:
	lea	MEM_SZ(a0),a0
mae_next:
	dbf	d2,mae_l
	move.l	(sp)+,d2
	rts

; ***************************************************************************
; Mem_address -- the block of a handle as loaded: no claim, no MEM_ADDRESS
; hook (E33, Falcon Tempo's wish of 2026-11-18, main's OK: the renderer
; makes its own forms from Thalion's block, and on the ST Claim_pointer
; hands out E12's copy during a 3D frame; D3_TEX.S).
;   IN : d0.b = handle
;   OUT: d0.l = its address (MEM_ADR), 0 for none.
;   All other registers are preserved.
; ***************************************************************************
Mem_address:
	move.l	a0,-(sp)
	bsr	Mem_eintrag		; a0 = the entry, Z: none
	beq.b	mad_none
	move.l	MEM_ADR(a0),d0
	move.l	(sp)+,a0
	rts
mad_none:
	moveq	#0,d0
	move.l	(sp)+,a0
	rts

; ***************************************************************************
; Mem_schluessel -- the key of a file entry, as MEM_KEY holds it.
;   IN : d0.w = entry (0 for a whole file), d1.b = file type
;   OUT: d1.l = container << 16 + entry; 0 (Z set) if the type is 0, which
;        is Thalion's "Memory block (NOT A FILE)" and our "name in a0".
;   All other registers are preserved.
; The key names the container the entry is read from, not Thalion's file
; type: for the nine types in two or three parts the part follows Map_nr
; (Teildatei_waehlen), and 2Wall3D and 3Wall3D hold other graphics under
; the same entry.  AM2_CPU keys by type and entry only (0:$23FE2) and could
; hand out the wrong part's data; this key cannot.
; ***************************************************************************
Mem_schluessel:
	and.l	#$FF,d1
	beq.b	msl_out
	bsr	Teildatei_waehlen	; d1 = the container's file number
	swap	d1
	move.w	d0,d1
	tst.l	d1
msl_out:
	rts

; ***************************************************************************
; Mem_finden -- the entry that holds a file entry, in use or kept; an
; invalid one does not count (as 0:$23FE2).
;   IN : d1.l = key (Mem_schluessel), not 0
;   OUT: d0.l = its handle, 0 (Z set) if there is none; a0 = the entry.
;   All other registers are preserved.
; Mem_suchen -- the same, and a kept block is in use again (Reallocate_
; memory, 0:$23EB4).
; ***************************************************************************
Mem_finden:
	move.l	d2,-(sp)
	lea	memtab,a0
	move.w	mem_hoch,d2
	bra.b	mf_next
mf_l:	cmp.l	MEM_KEY(a0),d1
	beq.b	mf_treffer
mf_weiter:
	lea	MEM_SZ(a0),a0
mf_next:
	dbf	d2,mf_l
	moveq	#0,d0
	bra.b	mf_out
mf_treffer:
	btst	#ART_UNGUELTIG,MEM_ART(a0)
	bne.b	mf_weiter
	moveq	#0,d0			; the handle: place plus one
	move.w	mem_hoch,d0
	sub.w	d2,d0
mf_out:	move.l	(sp)+,d2
	tst.l	d0
	rts

Mem_suchen:
	bsr.b	Mem_finden
	beq.b	msu_nix
	tst.l	MEM_ADR(a0)
	bne.b	msu_geteilt
	bsr	Mem_zurueck		; kept: in use again, no load
	MEMZ	mz_zurueck
	tst.l	d0
	rts
msu_geteilt:
	MEMZ	mz_geteilt		; in use: the same handle again
	tst.l	d0
	rts
msu_nix:
	MEMZ	mz_geladen
	tst.l	d0
	rts

; ***************************************************************************
; Mem_geschrieben -- a file was written: what is kept of it goes back, and
; a block of it in use that was not the one written no longer counts as
; the file (invalid).  Thalion's library does not need this (Thalion kills
; what was written), but our layer writes the working files from other
; blocks too (Get_saved_game).
;   IN : d1.l = key, d2.l = mask (-1: this entry; $FFFF0000: the whole
;        file type), a0 = the data written.  All registers are preserved.
; ***************************************************************************
Mem_geschrieben:
	movem.l	d0/d3/a0-a1,-(sp)
	move.l	a0,a1			; a1 = the data written
	lea	memtab,a0
	move.w	mem_hoch,d3
	bra.b	mg_next
mg_l:	move.l	MEM_KEY(a0),d0
	beq.b	mg_weiter
	and.l	d2,d0
	cmp.l	d1,d0
	bne.b	mg_weiter
	move.l	MEM_ADR(a0),d0
	beq.b	mg_kept
	cmp.l	d0,a1
	beq.b	mg_weiter		; the block written: like the file
	bset	#ART_UNGUELTIG,MEM_ART(a0)
	bra.b	mg_weiter
mg_kept:
	tst.l	MEM_ROH(a0)
	beq.b	mg_weiter
	bsr	Mem_weg
mg_weiter:
	lea	MEM_SZ(a0),a0
mg_next:
	dbf	d3,mg_l
	movem.l	(sp)+,d0/d3/a0-a1
	rts

; ***************************************************************************
; Mxalloc_or_Malloc -- a block of d0.l bytes of the kind d1.w (Mxalloc mode:
; 0 ST-RAM, 3 TT-RAM first).  Mxalloc came with GEMDOS 0.19; TOS 1.00-1.04
; (ST, Stacy) answer EINVFN (-32), which Speicher_holen took for an address,
; and the first load went to address 0 (finding 277).  Then Malloc with the
; same size: such a TOS knows no TT-RAM, every block is ST-RAM, the screens
; too.  An accelerator whose own driver adds fast RAM to such a TOS is not
; covered (Malloc might then give fast RAM for the screens).
; Out: d0 = address or 0.  All other registers are preserved.
; ***************************************************************************
Mxalloc_or_Malloc:
	move.l	d0,-(sp)		; the size, for Malloc
	move.w	d1,-(sp)		; Mxalloc(size, mode)
	move.l	d0,-(sp)
	move.w	#Mxalloc,-(sp)
	Gemdos
	addq.l	#8,sp
	cmp.l	#EINVFN,d0
	beq.b	.malloc
	addq.l	#4,sp
	rts
.malloc:
	move.w	#Malloc,-(sp)		; Malloc(size): the size is on the stack
	Gemdos
	addq.l	#6,sp
	rts

; ***************************************************************************
; Mem_eintrag -- handle -> its entry in memtab.
;   IN : d0.b = handle (the original carries a byte)
;   OUT: a0 = the entry; Z set if the handle is not in use (0, above
;        MEM_MAX, an empty or a kept entry), a0 is then 0
;   All other registers are preserved.
;
; The entry comes from mem_zeiger, one long per handle byte (T59, Falcon
; Tempo's wish of 2026-12-05): no range check, no mulu.  Handle 0 and every
; byte above MEM_MAX point at mem_leer, an entry that is always empty, so
; the one tst.l MEM_ADR answers for all of them.  Claim_pointer,
; Free_pointer and Block_adresse do the same lines inline, because they run
; 50-100 times a 3D frame each.  Nothing may write to mem_leer: every path
; writes an entry only when Z is clear.
; ***************************************************************************
Mem_eintrag:
	move.l	d1,-(sp)
	moveq	#0,d1
	move.b	d0,d1
	add.w	d1,d1
	add.w	d1,d1
	lea	mem_zeiger,a0
	move.l	(a0,d1.w),a0
	move.l	(sp)+,d1
	tst.l	MEM_ADR(a0)		; in use?  Z if not
	bne.b	me_ok
	sub.l	a0,a0			; suba leaves Z set
me_ok:	rts

; ***************************************************************************
; Claim_pointer -- the address of a handle; counts the claim up.
;   IN : d0.b = handle
;   OUT: d0.l = address, 0 if the handle is not in use
;   All other registers are preserved.
;
; Zaehlt hoch, bei 255 nicht weiter (0:$24B30).
;
; Block_adresse -- dasselbe ohne Zaehlen, fuer unsere eigene Schicht.
; Both find the entry as Mem_eintrag does, inline (T59).
; ***************************************************************************
Claim_pointer:
	STEP_CLAIM			; (ST_STEPS.S)
	move.l	a0,-(sp)
	move.l	d1,-(sp)
	moveq	#0,d1
	move.b	d0,d1
	add.w	d1,d1
	add.w	d1,d1
	lea	mem_zeiger,a0
	move.l	(a0,d1.w),a0
	move.l	(sp)+,d1
	tst.l	MEM_ADR(a0)
	beq.b	cp_nix
	addq.b	#1,MEM_ZAHL(a0)
	bcc.b	cp_zaehlt
	st	MEM_ZAHL(a0)		; uebergelaufen: bei 255 bleiben
cp_zaehlt:
	MEM_ADDRESS			; the ST: its recoloured copy (vorspann.i)
	move.l	(sp)+,a0
	rts
cp_adr:	move.l	MEM_ADR(a0),d0
	move.l	(sp)+,a0
	rts
cp_nix:
	moveq	#0,d0
	move.l	(sp)+,a0
	rts

Block_adresse:
	move.l	a0,-(sp)
	move.l	d1,-(sp)
	moveq	#0,d1
	move.b	d0,d1
	add.w	d1,d1
	add.w	d1,d1
	lea	mem_zeiger,a0
	move.l	(a0,d1.w),a0
	move.l	(sp)+,d1
	tst.l	MEM_ADR(a0)
	beq.b	cp_nix
	bra.b	cp_adr

; ***************************************************************************
; Free_pointer -- let go of a claimed handle; counts the claim down, not
; below zero (0:$24B6E).
;   IN : d0.b = handle
;   All registers are preserved.
; ***************************************************************************
Free_pointer:
	move.l	a0,-(sp)
	move.l	d1,-(sp)
	moveq	#0,d1
	move.b	d0,d1
	add.w	d1,d1
	add.w	d1,d1
	lea	mem_zeiger,a0
	move.l	(a0,d1.w),a0
	move.l	(sp)+,d1
	tst.l	MEM_ADR(a0)
	beq.b	fp_out
	tst.b	MEM_ZAHL(a0)
	beq.b	fp_out
	subq.b	#1,MEM_ZAHL(a0)
fp_out:	move.l	(sp)+,a0
	rts

; ***************************************************************************
; Dateiblock -- mark a handle as a file block holding a file entry.
;   IN : d0 = handle (0 is fine), d1.l = key (Mem_schluessel; 0: none, the
;        block is then never kept)
;   All registers are preserved.
; Load_file, Load_subfile and File_allocate call it for what they give
; Thalion.  In the original the block header holds file type and entry
; (byte 20, word 22; 0:$24136).
; ***************************************************************************
Dateiblock:
	move.l	a0,-(sp)
	bsr	Mem_eintrag
	beq.b	db_out
	bset	#ART_DATEI,MEM_ART(a0)
	move.l	d1,MEM_KEY(a0)
db_out:	move.l	(sp)+,a0
	rts

; ***************************************************************************
; Clear_all_claims -- set every claim counter to zero (0:$23D9E).
; Thalion's Push_Module calls it when the module below is global
; ("safety").
;   All registers are preserved.
; ***************************************************************************
Clear_all_claims:
	movem.l	d0/a0,-(sp)
	lea	memtab,a0
	move.w	#MEM_MAX-1,d0
cac_l:	clr.b	MEM_ZAHL(a0)
	lea	MEM_SZ(a0),a0
	dbf	d0,cac_l
	movem.l	(sp)+,d0/a0
	rts

; ***************************************************************************
; Kill_unclaimed_memory -- jeden Dateiblock freigeben, den niemand festhaelt
; (0:$23D06).  Nur Out_of_memory ruft es, vor dem Sichern der Gruppe.
;
; Das Original geht durch seine Bloecke und gibt die frei, die eine Datei
; tragen (Byte 20) und keinen Zaehler haben (Byte 19).  Bei uns tragen das
; MEM_ART und MEM_ZAHL.  Alle Register bleiben.  (Until 2026-10-21 it also
; emptied our container cache, Cache_verwerfen; Load_subfile has none now.)
; The kept blocks go too, and these blocks really go back (Mem_weg), they
; are not kept.
; ***************************************************************************
Kill_unclaimed_memory:
	movem.l	d0/a0,-(sp)
	MEM_KILL_HOOK			; the ST: its copies go (vorspann.i)
	lea	memtab,a0
	move.w	#MEM_MAX-1,d0
kum_l:	tst.l	MEM_ROH(a0)		; belegt und echt angefordert?
	beq.b	kum_weiter
	tst.l	MEM_ADR(a0)
	beq.b	kum_weg			; kept: goes
	btst	#ART_DATEI,MEM_ART(a0)
	beq.b	kum_weiter
	tst.b	MEM_ZAHL(a0)
	bne.b	kum_weiter
kum_weg:
	bsr	Mem_weg
kum_weiter:
	lea	MEM_SZ(a0),a0
	dbf	d0,kum_l
	movem.l	(sp)+,d0/a0
	rts

; ***************************************************************************
; Create_fake_handle -- wrap memory that is not ours in a handle.
;   IN : a0 = the graphic in memory
;   OUT: d0 = handle, 0 if no slot was free
;   All other registers are preserved.
;
; Das Original wickelt damit rohe Grafikzeiger in Handles, ohne Speicher
; anzufordern: der fliegende Adler (ACTIONS.S) und die Aufloeseffekte
; (EFFECTS.S) haengen so ein festes Bild an einen HDOB, und HDOBS.S kommt an
; die Adresse ueber Claim_pointer wie bei jedem echten Handle.
;
; Der Eintrag traegt MEM_ROH = 0 -- daran erkennen Destroy_fake_handle und
; Free_memory, dass nichts freizugeben ist (Kill_all_memory raeumt beim
; Neustart auch solche Eintraege ab).
; ***************************************************************************
Create_fake_handle:
	movem.l	d1/a0-a1,-(sp)
	move.l	a0,a1			; a1 = the graphic
	bsr	Mem_platz		; a0 = an empty entry, d1 = its place
	bpl.b	cfh_frei
	moveq	#0,d0			; kein Platz
	bra.b	cfh_out
cfh_frei:
	move.l	a1,MEM_ADR(a0)		; die Grafik selbst
	clr.l	MEM_ROH(a0)		; nichts anzufordern -> nichts freizugeben
	clr.l	MEM_LEN(a0)
	clr.w	MEM_ZAHL(a0)
	clr.l	MEM_KEY(a0)
	moveq	#0,d0
	move.w	d1,d0
	addq.w	#1,d0			; Handles zaehlen ab eins
cfh_out:
	movem.l	(sp)+,d1/a0-a1
	rts

; ***************************************************************************
; Destroy_fake_handle -- remove a handle made by Create_fake_handle.
;   IN : d0.b = handle
;   All registers are preserved.
;
; Nur den Eintrag leeren, keinen Speicher freigeben -- die Grafik gehoert
; jemand anderem.  Darum nicht Free_memory.
; ***************************************************************************
Destroy_fake_handle:
	movem.l	d0/a0,-(sp)
	bsr	Mem_eintrag
	beq.b	dfh_out
	clr.l	MEM_ADR(a0)
	clr.l	MEM_ROH(a0)
	clr.l	MEM_LEN(a0)
	clr.w	MEM_ZAHL(a0)
	clr.l	MEM_KEY(a0)
dfh_out:
	movem.l	(sp)+,d0/a0
	rts

; ***************************************************************************
; Free_memory -- give a block back.
;   IN : d0.b = handle (an unused one does nothing)
;   All registers are preserved.
;
; As AM2_CPU (1.21 0:$24068, 1.07 the same):
;   not in use      nothing (also an old handle of a kept block)
;   still claimed   nothing (Claim_pointer without Free_pointer)
;   a valid file block (Dateiblock)  kept (Mem_halten): a later load of
;                   the same entry takes it back without loading
;   else            really back to TOS (Mem_weg)
; Ein vorgetaeuschtes Handle (MEM_ROH = 0, Create_fake_handle) hat nichts
; bei TOS angefordert; dann wird nur der Eintrag geleert.
; ***************************************************************************
Free_memory:
	movem.l	d0-d1/a0,-(sp)
	bsr	Mem_eintrag
	beq.b	fm_out
	tst.b	MEM_ZAHL(a0)
	bne.b	fm_fest
	tst.l	MEM_KEY(a0)
	beq.b	fm_weg			; no file entry
	btst	#ART_UNGUELTIG,MEM_ART(a0)
	bne.b	fm_weg			; no longer like its file
	MEM_KEEP_HOOK			; the ST: its copy goes, the form stays
	bsr	Mem_halten
	bra.b	fm_out
fm_weg:	MEM_FREE_HOOK			; the ST: a copy of it goes (vorspann.i)
	bsr	Mem_weg
fm_out:
	movem.l	(sp)+,d0-d1/a0
	rts
fm_fest:
	MEMZ	mz_frei_fest
	bra.b	fm_out

; ***************************************************************************
; Kill_memory -- drop a block without keeping it (0:$240B0): back to TOS
; at once; a claimed one only becomes invalid and goes with its
; Free_memory.
;   IN : d0.b = handle
;   All registers are preserved.
;
; Thalions OpenedChest_ModExit (EVENTS.S) unterscheidet:
;
;     btst #1,Event_b5(a5) / bne .No      ; zurueckschreiben?
;     ... jsr Save_subfile / jsr Free_pointer / jsr Free_memory
;     .No: move.b Chest_data_handle,d0 / jsr Kill_memory
;
; The chest changed in memory was not written back: it must not stay as
; the file's entry.  Thalion kills what no longer matches its file (the
; saves file, the dialogue portrait, the party's character data after
; Save_subfile).
; ***************************************************************************
Kill_memory:
	movem.l	d0-d1/a0,-(sp)
	bsr	Mem_eintrag
	beq.b	km_out
	tst.b	MEM_ZAHL(a0)
	bne.b	km_fest
	MEM_FREE_HOOK			; the ST: a copy of it goes (vorspann.i)
	bsr	Mem_weg
km_out:	movem.l	(sp)+,d0-d1/a0
	rts
km_fest:
	bset	#ART_UNGUELTIG,MEM_ART(a0)
	MEMZ	mz_kill_fest
	bra.b	km_out

; ***************************************************************************
; Der Dateizwischenspeicher des Originals -- File_allocate,
; Reallocate_memory, Invalidate_memory (docs/02 A4, gelesen in AM2_CPU).
;
; Thalions Speicherverwalter merkt sich im Kopf eines Blocks, welcher
; Dateieintrag darin liegt (Dateiart, Nummer).  Wird der Block freigegeben,
; bleibt der Inhalt liegen, bis der Platz anders gebraucht wird, und
; Reallocate_memory holt ihn ohne Laden zurueck.  3D_MAP.S nutzt das fuer
; die Zoomtabelle (100 KB, Dateiart Zoombuffer_file):
;
;     moveq.l #0,d0 / moveq.l #Zoombuffer_file,d1
;     jsr Reallocate_memory / tst.b d0 / beq.s .Load   ; noch da?
;     .Load: move.l #Max_zoom*(Max_zoom+2),d0 / moveq.l #0,d2
;     jsr File_allocate                                ; nein: neu anlegen
;
; Since 2026-11-17 we keep them too (the head of this file):
;
; File_allocate      d0 = Laenge, d1 = Dateiart, d2 = Eintrag -> d0 = Handle,
;                    marked with its entry (0:$24136).  Haelt an wie
;                    Allocate_CHIP, denn Thalion prueft das Handle nicht.
; Reallocate_memory  d0 = Eintrag, d1 = Dateiart -> d0 = Handle, 0 if the
;                    entry is neither in use nor kept.
; Invalidate_memory  d0 = Handle.  Das Original sperrt den Block gegen
;                    Wiederverwendung, weil er seiner Datei nicht mehr gleicht
;                    (Overlays aufgemalt, Monster umgefaerbt).
; ***************************************************************************

; File_allocate -- memory for a file entry.
;   IN : d0.l = length, d1 = file type, d2 = entry
;   OUT: d0 = handle.  Without memory it does not return (Allocate_FAST).
;   All other registers are preserved.
File_allocate:
	bsr	Allocate_FAST		; Thalion's zoom table (3D_MAP.S): processor
	movem.l	d0-d1,-(sp)
	move.w	d2,d0
	bsr	Mem_schluessel		; d1 = key (0: no file type)
	move.l	(sp),d0			; the handle
	bsr	Dateiblock
	movem.l	(sp)+,d0-d1
	rts

; Reallocate_memory -- is the entry still in memory, in use or kept?
;   IN : d0 = entry, d1 = file type
;   OUT: d0 = its handle (a kept one is in use again), 0 if not there
;   All other registers are preserved.
Reallocate_memory:
	movem.l	d1/a0,-(sp)
	bsr	Mem_schluessel
	beq.b	ram_nix
	bsr	Mem_suchen		; d0 = handle or 0
	bra.b	ram_out
ram_nix:	moveq	#0,d0
ram_out:	movem.l	(sp)+,d1/a0
	rts

; Invalidate_memory -- the block no longer matches its file: it is never
; shared or kept again (on the ST its recoloured copies go).
;   IN : d0.b = handle
;   All registers are preserved.
Invalidate_memory:
	MEM_FREE_HOOK			; the ST: a copy of it goes (vorspann.i)
	move.l	a0,-(sp)
	bsr	Mem_eintrag
	beq.b	im_out
	bset	#ART_UNGUELTIG,MEM_ART(a0)
im_out:	move.l	(sp)+,a0
	rts

; ***************************************************************************
; Clear_memory -- fill a block with zeros.
;   IN : d0.b = handle
;   All registers are preserved.
; ***************************************************************************
Clear_memory:
	movem.l	d0-d1/a0-a1,-(sp)
	bsr	Mem_eintrag
	beq.b	cm_out
	move.l	MEM_ADR(a0),a1
	move.l	MEM_LEN(a0),d1
	lsr.l	#2,d1
	beq.b	cm_out
	subq.l	#1,d1
cm_l:	clr.l	(a1)+
	subq.l	#1,d1
	bpl.b	cm_l
cm_out:
	movem.l	(sp)+,d0-d1/a0-a1
	rts

; ***************************************************************************
; Get_memory_length -- the length of a block.
;   IN : d0.b = handle
;   OUT: d0.l = length in bytes, 0 if the handle is not in use
;   All other registers are preserved.
; ***************************************************************************
Get_memory_length:
	move.l	a0,-(sp)
	bsr	Mem_eintrag
	beq.b	gml_nix
	move.l	MEM_LEN(a0),d0
	move.l	(sp)+,a0
	rts
gml_nix:
	moveq	#0,d0
	move.l	(sp)+,a0
	rts

; ***************************************************************************
; Shrink_memory -- make a block shorter; the address stays.
;   IN : d0.b = handle, d1.l = new length (not longer than now)
;   All registers are preserved.
;
;
; So ruft es Show_layout (DISPLAY.S), nachdem es den entpackten Layoutblock
; nicht mehr in voller Groesse braucht:
;
;     move.b d3,d0 / move.l #(199-Middle_Y)*120,d1 / jsr Shrink_memory
;
; Bei uns verschiebt nichts, die Adresse bleibt also stehen; verkleinert wird
; der Eintrag und der ueberzaehlige Teil geht ans Betriebssystem zurueck.
; Das ist auf einem 4-MB-Falcon kein Beiwerk.  Vergroessern tut es nie -- wer
; das verlangt, bekommt den Block unveraendert.
;
; **Die rohe Adresse liegt bis zu 255 Byte vor der ausgerichteten**
; (Allocate_memory fordert 256 Byte Zugabe an und rundet auf), deshalb geht
; dieser Abstand in die Laenge ein, die Mshrink bekommt.
;
; The zero behind the block (MEM_NULL) moves to the new end, and the two
; bytes stay with the block (Load_file shrinks a block unpacked in place to
; its unpacked size, Packkopf_aufloesen drops the four-byte head).
; ***************************************************************************
Shrink_memory:
	movem.l	d0-d2/a0-a1,-(sp)
	bsr	Mem_eintrag		; a0 = Eintrag, Z wenn das Handle nichts taugt
	beq.b	sm_out
	cmp.l	MEM_LEN(a0),d1
	bcc.b	sm_out			; nicht kleiner: nichts zu tun
	move.l	d1,MEM_LEN(a0)
	move.l	MEM_ADR(a0),a1		; the zero at the new end (MEM_NULL)
	clr.b	0(a1,d1.l)
	clr.b	1(a1,d1.l)
	move.l	MEM_ADR(a0),d2
	sub.l	MEM_ROH(a0),d2		; Ausrichtungsabstand
	add.l	d1,d2			; neue Laenge ab der rohen Adresse
	addq.l	#MEM_NULL,d2		; and the zero behind it
	move.l	d2,-(sp)
	move.l	MEM_ROH(a0),-(sp)
	clr.w	-(sp)
	move.w	#Mshrink,-(sp)
	Gemdos
	lea	12(sp),sp
sm_out:
	movem.l	(sp)+,d0-d2/a0-a1
	rts

; ***************************************************************************
; Alles zurueckgeben, was noch aussteht -- beim Beenden.
; ***************************************************************************
; Every entry goes, in use, claimed or kept, and the memory goes back to
; TOS (Mem_weg); nothing is kept.  The machine's own goes first, all of it
; (MEM_KILL_HOOK; the ST: copies, parks and the central cache's pieces):
; Restart_game comes here on every load of a save game, and what a game
; before had grown must not stay in the middle of memory, outside the
; order of Mem_alt_weg (T47/T50 on the STE, 2026-11-19: after a load, back
; from Spannenberg's tavern the town was loaded again).
Kill_all_memory:
	movem.l	d0/a0,-(sp)
	MEM_KILL_HOOK
	lea	memtab,a0
	moveq	#1,d0			; the handle, for the hook
kam_l:	tst.l	MEM_ADR(a0)
	beq.b	kam_kept
	MEM_FREE_HOOK			; the ST: a copy of it goes (vorspann.i)
	bra.b	kam_weg
kam_kept:
	tst.l	MEM_ROH(a0)
	beq.b	kam_weiter		; empty
kam_weg:
	bsr	Mem_weg
kam_weiter:
	lea	MEM_SZ(a0),a0
	addq.w	#1,d0
	cmp.w	#MEM_MAX,d0
	bls.b	kam_l
	clr.w	mem_hoch
	clr.l	mem_behalten
	movem.l	(sp)+,d0/a0
	rts

	SECTION	Fast_DATA,data
; mem_zeiger -- the entry of every handle byte (Mem_eintrag): 0 and the
; bytes above MEM_MAX lead to mem_leer, 1 to MEM_MAX to their place in
; memtab.
mem_zeiger:
	dc.l	mem_leer
mz_n	set	0
	rept	MEM_MAX
	dc.l	memtab+mz_n*MEM_SZ
mz_n	set	mz_n+1
	endr
	rept	255-MEM_MAX
	dc.l	mem_leer
	endr

	SECTION	Fast_BSS,bss
mem_leer:	ds.b	MEM_SZ		; an entry that is always empty (Mem_eintrag)
	even
Notweg:	ds.b	1			; gesetzt: Out_of_memory steht offen
	even
mem_hoch:	ds.w	1		; places of memtab given out so far
mem_uhr:	ds.l	1		; the clock of the revisit items (MEM_ALTER, E44)
mem_behalten:	ds.l	1		; bytes kept now (MEMZAEHLER's statistics)
	IFD	MEMZAEHLER
; Mem_zaehler -- what the memory list did (MEMZ), in this order, for the
; debugger: m Mem_zaehler 40
Mem_zaehler:
mz_geladen:	ds.l	1		; a load found nothing in memory
mz_geteilt:	ds.l	1		; ... an entry in use: the same handle
mz_zurueck:	ds.l	1		; ... a kept entry: taken back
mz_kopie:	ds.l	1		; Load_unique_subfile copied one in use
mz_frei_fest:	ds.l	1		; Free_memory on a claimed block: left
mz_kill_fest:	ds.l	1		; Kill_memory on a claimed block: invalid
mz_alt_weg:	ds.l	1		; kept blocks given back
mz_kein_speicher: ds.l	1		; no memory even without kept blocks
mz_behalten_max: ds.l	1		; most bytes kept at once
mz_alt_eigen:	ds.l	1		; the machine's revisit items given back
	ENDC
; Data_change_count -- counts what may bring new graphics into memory: a
; new block here, a load or an unpack in FILES_SUP.S, a drawing target in
; ST_LIB.S.  The ST's tile cache (St_kachel) compares it; the Falcon only
; counts.
Data_change_count:	ds.w	1
mem_modus:	ds.w	1		; Mxalloc mode of the next block (0, 3)
mem_chip:	ds.b	1		; Speicher_holen put the memory chip up (Mem_chip_weg)
	even
	IFD	SPEICHERTEST
Speichertest_zaehler:	ds.w	1	; zaehlt die Anforderungen herunter
Speichertest_scharf:	ds.b	1	; gesetzt: schon einmal gestellt
	even
	ENDC
	SECTION	Program,code
