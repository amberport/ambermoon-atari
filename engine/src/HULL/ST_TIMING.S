; HULL/ST_TIMING.S -- Timer B and the sky steps, the 68060 row, the processor, TOS's MFP handlers, the swap check, the video base.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

; ***************************************************************************
; St_raster_vbl -- je Bild: die Register des ersten Bereichs setzen und
; Timer B auf die erste Grenze stellen.  Raster_vbl (RASTER.S) ruft es aus
; der VBL-Warteschlange.  Alle Register bleiben.
;
; **Ein Interrupt je Grenze, nicht je Zeile** (Nutzer, 2026-10-02).  Timer
; B zaehlt im Ereigniszaehlmodus die Bildzeilen von TBDR herunter und loest
; bei null aus; den Zaehler fuer die naechste Grenze setzt St_raster_int.
; Auf der Karte ist das eine Grenze je Bild, im Kampf zwei, im Inventar
; keine.
; ***************************************************************************
St_raster_vbl:
	movem.l	d0/a0-a1,-(sp)
	clr.b	MFP+MFP_TBCR		; anhalten, was vom letzten Bild laeuft
	IFD	ZIEL_MONO
	bra	srv_keine		; mono: no registers, no Timer B
	ENDC
	IFD	MONO_POC
	tst.b	Mono_on			; SM124: bit 0 of register 0 inverts
	bne.b	srv_keine		; the picture, so no registers, no Timer B
	ENDC
	move.l	str_aktiv,d0
	beq.b	srv_out			; noch keine Liste
	move.l	d0,a0
	move.w	(a0)+,d0		; Grenzen
	lea	ST_PALETTE.w,a1
	REPT	8
	move.l	(a0)+,(a1)+		; erster Bereich
	ENDR
	tst.w	d0
	beq.b	srv_keine
	move.w	d0,str_rest
	move.l	a0,str_zeiger
	move.b	1(a0),MFP+MFP_TBDR	; angehalten: laedt auch den Zaehler
	move.b	#$FE,MFP+MFP_IPRA
	bset	#0,MFP+MFP_IERA
	bset	#0,MFP+MFP_IMRA
	move.b	#8,MFP+MFP_TBCR		; Ereigniszaehlmodus: Bildzeilen
	move.l	#St_raster_int,VEC_TIMERB.w	; the last frame may end on a step
	move.b	str_warte,d0		; running: only the reload (T118)
	tst.b	(a0)
	beq.b	srv_reload
	bsr	shi_setzen		; a sky step first
	move.b	3(a0),d0		; its next counter at once
srv_reload:
	move.b	d0,MFP+MFP_TBDR
	bra.b	srv_out
srv_keine:
	bclr	#0,MFP+MFP_IERA
srv_out:
	movem.l	(sp)+,d0/a0-a1
	rts

; ***************************************************************************
; St_raster_int -- Timer B: die 16 Register des naechsten Bereichs.
;
; **Load first, then wait for the border.**  Writing 16 registers takes
; about 300 cycles with everything around it, the border between two lines
; is about 190 cycles long.  So Timer B fires early: the interrupt loads
; the values into registers and waits until the line before the boundary
; has ended (bit 0 in IPRA).  Then everything goes out with one movem,
; about 80 cycles.
;
; **Since T118 the counter restarts by itself** (user, 2026-11-13: a whole
; line flickered at the tactic field and the portrait edge).  Before, the
; interrupt stopped Timer B and loaded one line; came it in late (another
; MFP interrupt on IPL 6 running, the YM player's Timer A or D, TOS's
; Timer C, the keyboard), the restart missed the line end, and the
; palette changed a whole line late.  Now the reload value str_warte is in
; TBDR before Timer B fires (St_raster_vbl and here), so the MFP reloads
; the counter at the very event, however late the interrupt comes.  And
; it fires two lines early (STR_FRUEH): the interrupt may come up to about
; 700 cycles late instead of about 180.  The waiting costs two lines a
; boundary, about 1000 cycles.  Measured 2026-11-15 (loop turns before the
; write, per boundary).
;
; Wartet die Schleife zu lange (keine Bildzeile mehr), gibt sie nach rund
; 15 Zeilen auf und setzt trotzdem.
;
; **A sky step writes one register at once** (user, 2026-11-19; records
; of kind 2*r, st_regs_bauen).  It fires on the line end before its line,
; changes only the sky's colour, and its counter runs on without a stop:
; the record before put the next counter into TBDR, which the MFP reloads
; at the event itself (word 0 of the step).  So a late interrupt changes
; the colour a few points late, never the lines after.  Each handler sets
; the reload for the next event: str_warte before a boundary, the step's
; word 0 before a step.  The steps have a handler of their own,
; St_himmel_int; whoever arms a step sets the vector (shi_setzen).
; ***************************************************************************
St_raster_int:
	movem.l	d0-d7/a0-a2,-(sp)
	move.l	str_zeiger,a0
	addq.l	#2,a0			; hinter den Zaehler
	movem.l	(a0)+,d1-d7/a2		; die 16 Werte
	; The counter already runs on str_warte (reloaded at the event that
	; called us); the acknowledge cleared the pending bit.
	move.w	#300,d0
sri_warte:
	btst	#0,MFP+MFP_IPRA
	dbne	d0,sri_warte
	lea	ST_PALETTE.w,a1
	movem.l	d1-d7/a2,(a1)		; im Rand vor der ersten Zeile
	clr.b	MFP+MFP_TBCR
	move.b	#$FE,MFP+MFP_IPRA
	subq.w	#1,str_rest
	beq.b	sri_ende		; letzte Grenze: Timer bleibt aus
	move.l	a0,str_zeiger
	move.b	1(a0),MFP+MFP_TBDR	; stopped: loads the counter too
	move.b	#8,MFP+MFP_TBCR
	move.b	str_warte,d0		; running: only the reload
	tst.b	(a0)
	beq.b	sri_reload
	bsr	shi_setzen		; before a sky step: its handler
	move.b	3(a0),d0		; and its word 0
sri_reload:
	move.b	d0,MFP+MFP_TBDR
sri_ende:
	move.b	#$FE,MFP+MFP_ISRA	; Timer B quittieren
	movem.l	(sp)+,d0-d7/a0-a2
	rte

; ***************************************************************************
; St_himmel_int -- Timer B on a sky step: one register, at once.
;
; **The write comes first** (user, 2026-11-20: "zeiger auf aktuelle farbe
; holen, farbregister setzen, zeiger [...] weitersetzen und dann raus").
; Timer B fires at the end of the line before the step; the border up to
; the next line's first point is about 190 cycles.  The first handler for
; the steps went through St_raster_int's dispatch and searched the value:
; about 140 cycles to the write, which with the interrupt's entry (about
; 70) landed it at point 73 to 85 of the next line, 40 to 50 points into
; the 3D view, a little further each frame (Hatari, T157 second build,
; EmuTOS and TOS 1.62 alike; the user saw it on the STE).  Here the write
; is the first instruction, about 20 cycles in, and needs no register:
; the pointer to the colour is the instruction's source (word r of the
; record), its target register r.  shi_setzen writes both in before the
; first step of a frame (the sky has one register), and each step moves
; the source on to the next record.  Then the bookkeeping: the next
; record, its counter's reload;
; after the last record Timer B stops for the frame (in 3D cities the
; horizon step is the last: nothing follows the sky in Thalion's C3_RL);
; before a boundary back to St_raster_int.
;
; **Since 2026-12-17 a line early, then wait for the line end** (user:
; "erst messen, dann A und B bauen"; the way back NO_SKYWAIT).  Hatari STE
; 8 MHz, the user's save at Spannenberg, standing, 3000 VBL: the write
; came about 110 cycles after the line end, and 2.0 % of the steps (YM on;
; 0.7 % with MUSIC=OFF; the same with PLAIN_ST=YES, and in 0.9.7) came
; later than point 32, the 3D view's first, up to 188 points into it.
; Interrupted were the 3D's long instructions (Rotate_points,
; put_dpoly_project, make_3dzoom0); the YM's Timer A, which the MFP ranks
; above Timer B, tripled it.  So a step fires at the end of the line two
; before its own (st_regs_bauen: counter one less, word 0 = one line),
; puts the next record's counter into TBDR and waits for the next line end
; (bit 0 in IPRA), as St_raster_int does; then the write, about 30 to 60
; cycles after it.  The first SHI_FREI turns of the wait at IPL 5, so the
; YM's Timer A comes in (the MFP holds the lower channels while Timer B is
; in service); the rest, about 200 cycles, at IPL 6: with IPL 5
; throughout, a Timer A handler at the line end still put 260 of 27,045
; writes up to 28 points into the view, with 7 turns 8, with 4 none.  A
; late entry may now take up to about a line; one more line late, and the
; next counter is cut by a line (shi_t).  Cost: the wait, about 400 cycles
; a step.  Steps are at least two lines apart (srb_himmel_suchen).
; ***************************************************************************
	IFND	NO_SKYWAIT
	IFND	SHI_FREI
SHI_FREI	= 4			; wait turns (about 30 cycles) at IPL 5
	ENDC
St_himmel_int:
	movem.l	d0/a0,-(sp)
	move.l	str_zeiger,a0
	subq.w	#1,str_rest
	beq.b	shi_l			; the last record: nothing follows
	move.b	STR_SATZ+1(a0),d0	; reloaded at the line end below
	btst	#0,MFP+MFP_IPRA
	beq.b	shi_t
	; came in more than a line late: that line end is past and reloaded
	; one line, so the next record a line shorter, or the rest of the
	; frame follows a line late (Hatari: once in 3000 frames, in TOS)
	sub.b	St_zfaktor+1,d0
	bhi.b	shi_t			; (unsigned: counters go to 255)
	moveq	#1,d0
shi_t:	move.b	d0,MFP+MFP_TBDR
shi_l:	move.w	#$2500,sr		; the YM's Timer A may come in
	moveq	#SHI_FREI-1,d0
shi_frei:
	btst	#0,MFP+MFP_IPRA
	dbne	d0,shi_frei
	bne.b	shi_w			; (came in late: the line end is past)
	move.w	#$2600,sr		; the last stretch: Timer A waits
	move.w	#300,d0			; about 15 lines at most
shi_warte:
	btst	#0,MFP+MFP_IPRA
	dbne	d0,shi_warte
shi_w:	move.w	str_puffer,ST_PALETTE.w	; shi_setzen: the colour, register r
	move.b	#$FE,MFP+MFP_IPRA	; that line end's pending bit
	add.l	#STR_SATZ,shi_w+2	; the next step's colour
	tst.b	st_icache
	beq.b	shi_c
	bsr	St_icache_leeren	; 68020+: the changed source is fetched
shi_c:	tst.w	str_rest
	beq.b	shi_aus			; the last record
	lea	STR_SATZ(a0),a0
	move.l	a0,str_zeiger
	tst.b	(a0)
	beq.b	shi_grenze
	move.b	3(a0),MFP+MFP_TBDR	; another step: its word 0, one line
	bra.b	shi_q
shi_grenze:
	move.b	str_warte,MFP+MFP_TBDR	; a boundary next
	move.l	#St_raster_int,VEC_TIMERB.w
	bra.b	shi_q
shi_aus:
	clr.b	MFP+MFP_TBCR
shi_q:	move.b	#$FE,MFP+MFP_ISRA	; Timer B quittieren
	movem.l	(sp)+,d0/a0
	rte
	ELSE				; NO_SKYWAIT: the write at once
St_himmel_int:
shi_w:	move.w	str_puffer,ST_PALETTE.w	; shi_setzen: the colour, register r
	add.l	#STR_SATZ,shi_w+2	; the next step's colour
	tst.b	st_icache
	beq.b	shi_c
	bsr	St_icache_leeren	; 68020+: the changed source is fetched
shi_c:
	move.l	a0,-(sp)
	move.l	str_zeiger,a0
	subq.w	#1,str_rest
	beq.b	shi_aus			; the last record
	lea	STR_SATZ(a0),a0
	move.l	a0,str_zeiger
	tst.b	(a0)
	beq.b	shi_grenze
	move.b	3(a0),MFP+MFP_TBDR	; another step: its word 0
	bra.b	shi_q
shi_grenze:
	move.b	str_warte,MFP+MFP_TBDR	; a boundary next
	move.l	#St_raster_int,VEC_TIMERB.w
	bra.b	shi_q
shi_aus:
	clr.b	MFP+MFP_TBCR
shi_q:	move.b	#$FE,MFP+MFP_ISRA	; Timer B quittieren
	move.l	(sp)+,a0
	rte
	ENDC				; NO_SKYWAIT

; shi_setzen -- the next event is the sky step a0: Timer B's vector to
; St_himmel_int, its write aimed at the record's register (kind = 2*r):
; source a0+2+2r (long absolute), target $FFFF8240+2r (short absolute),
; the instruction's extension words.  Called with Timer B stopped or from
; St_raster_int, so the handler never runs half written.  Changes d0.
shi_setzen:
	moveq	#0,d0
	move.b	(a0),d0			; 2 * r
	addq.w	#2,d0
	move.l	a0,shi_w+2
	add.l	d0,shi_w+2		; the source: word r of the record
	add.w	#$823E,d0		; (ST_PALETTE-2) & $FFFF: register r
	move.w	d0,shi_w+6		; the target, short absolute
	move.l	#St_himmel_int,VEC_TIMERB.w
	tst.b	st_icache
	beq.b	shs_c
	bsr	St_icache_leeren
shs_c:	rts

; ***************************************************************************
; St_movep_zeile_060 -- one row of St_movep_schirm on a 68060, without movep
; (it has none; each one traps).  SMV_HAELFTE gives each half in movep
; order, PLANE_SWAP (D3_SUP.S, the Falcon's way) turns the two into the
; four plane words.  It stands here, not in St_movep_schirm, so that main's
; bsr Platz_setzen in FADE_SUP.S keeps its reach.
;   IN : a0 = buffer, a1 = screen row, d4.w = groups - 1, a2..a6 as in
;        St_movep_schirm.  OUT: a0, a1 behind the row; d0/d1/d3-d7 changed.
; ***************************************************************************
St_movep_zeile_060:
	SMV_HAELFTE
	move.l	d7,d0			; the left eight points, movep order
	SMV_HAELFTE
	move.l	d7,d3			; the right eight
	PLANE_SWAP			; d0 = W0:W2, d3 = W1:W3
	move.w	d0,4(a1)
	move.w	d3,6(a1)
	swap	d0
	swap	d3
	move.w	d0,(a1)
	move.w	d3,2(a1)
	addq.l	#8,a1
	dbf	d4,St_movep_zeile_060
	rts

; ***************************************************************************
; St_cpu_lesen -- the processor from the cookie _CPU, for code that differs
; from the 68000 (an STE or Mega STE with an accelerator, Hatari's STE with
; a 68020/030; user 2026-11-23).  No cookie jar or no _CPU: a 68000, as
; Code_changed assumes.  Sets st_ab_68010 (exception frames carry a format
; word) and st_icache (instruction cache: 0 none, 1 68020/030, 2 68040/060).
; Sets st_ohne_movep on a 68060 (it has no movep; each one traps):
; St_abschrift_zeigen and St_movep_schirm then write plane words.
; Supervisor.  Keeps all registers.
; ***************************************************************************
St_cpu_lesen:
	move.l	d0,-(sp)
	sf	st_ab_68010
	sf	st_icache
	sf	st_ohne_movep
	jsr	Cpu_kennung		; d0 = _CPU, -1 without it
	tst.l	d0
	bmi.b	scl_x
	cmp.l	#10,d0
	scc	st_ab_68010
	cmp.l	#20,d0
	bcs.b	scl_x
	move.b	#1,st_icache
	cmp.l	#40,d0
	bcs.b	scl_x
	move.b	#2,st_icache
	cmp.l	#60,d0
	scc	st_ohne_movep
scl_x:	move.l	(sp)+,d0
	rts

; St_icache_leeren -- the instruction cache cleared after code was changed
; (as Code_changed, from the flag instead of the cookie: also in Timer B).
; Only with st_icache set.  Supervisor.  Keeps all registers.
St_icache_leeren:
	move.l	d0,-(sp)
	cmp.b	#2,st_icache
	beq.b	sil_040
	dc.w	$4E7A,$0002		; movec cacr,d0
	or.w	#$0008,d0		; CI: clear the instruction cache
	dc.w	$4E7B,$0002		; movec d0,cacr
	bra.b	sil_x
sil_040:
	dc.w	$F4F8			; cpusha bc (68040, 68060)
sil_x:	move.l	(sp)+,d0
	rts

; ***************************************************************************
; St_tos_vor_an / St_tos_vor_aus -- TOS's MFP handlers let Timer B in (E45,
; user 2026-11-20: "geh so vor").
;
; Every MFP interrupt runs at IPL 6, so while TOS's Timer C handler (200 Hz)
; or its keyboard/mouse handler (ACIA) runs, Timer B waits, although the MFP
; ranks it higher.  The boundaries survive that (they fire STR_FRUEH lines
; early and wait); a sky step writes at once.  Measured (Hatari STE,
; scratch switch SKYCHECK, Newlake and the user's save VOR BRUNNEN,
; standing): 0.6 to 0.75 % of the sky steps came one or two lines late,
; about one frame in fifteen; with the wrapper on Timer C none of 45,000.
; The wrapper on the ACIA is the same for a moving mouse (assumed, not
; measured: Hatari cannot replay the mouse).
;
; Each wrapper drops the mask to 5 and goes on into TOS's handler.  The
; MFP runs in software end-of-interrupt mode (TOS), so while a handler is
; in service the MFP holds back every lower channel; what can come in is
; Timer B and Timer A (both ours: raster, YM; the RS232 ones are TOS's and
; unused).  Timer C (channel 5) is below the ACIA (6), so in the Timer C
; wrapper the ACIA stays masked (IMRB bit 6) until TOS's handler returns:
; TOS's two handlers still never run inside each other (key repeat and the
; keyboard buffer).  A request of the ACIA meanwhile stays pending and comes
; at the unmask.  For that return the wrapper builds a second frame with
; its own SR (IPL 5, supervisor), so TOS's rte comes back here at IPL 5,
; unmasks the ACIA, and only our own rte drops to the interrupted mask.
; With the interrupted SR in that frame (up to 2026-12-19) TOS's rte
; dropped to IPL 3 before the unmask: a VBL waiting since line 312 came in
; at once and ran 20 to 40 lines with the ACIA masked, longer than one
; byte takes (1.28 ms).  The ACIA overran, TOS lost a mouse byte, took a
; mouse delta of +1 for Esc pressed and repeated it forever after quitting
; (05c; Hatari STE with a wiggling mouse: five overruns in a short run,
; none with the fix).
; From the 68010 on a frame ends in a format word; without it TOS's rte on a
; 68020/030 took the interrupted SR for the format and left the stack wrong
; (bus errors at $484, user 2026-11-23, Hatari STE with a 68030).
;
; Hooked in Open_screen, unhooked in Close_screen (also on the emergency
; exit).  Cost about 100 cycles a Timer C tick, some 400 a frame.  Way back:
; -DTOS_IPL6=1 keeps TOS's vectors.  Keeps all registers.
; ***************************************************************************
MFP_IMRB	= $15			; Interrupt Mask B: ACIA bit 6
VEC_TIMERC	= $114
VEC_ACIA	= $118

St_tos_vor_an:
	bsr	St_cpu_lesen		; before any of our handlers runs
	bsr	St_spur_an
	IFND	TOS_IPL6
	tst.b	stv_da
	bne.b	stva_x
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	VEC_TIMERC.w,stv_tos_tc
	move.l	VEC_ACIA.w,stv_tos_acia
	move.l	#St_tc_vor,VEC_TIMERC.w
	move.l	#St_acia_vor,VEC_ACIA.w
	st	stv_da
	move.w	(sp)+,sr
stva_x:
	ENDC
	rts

St_tos_vor_aus:
	bsr	St_spur_aus
	IFND	TOS_IPL6
	tst.b	stv_da
	beq.b	stvo_x
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	stv_tos_tc,VEC_TIMERC.w
	move.l	stv_tos_acia,VEC_ACIA.w
	bset	#6,MFP+MFP_IMRB		; as TOS had it (only we mask it)
	sf	stv_da
	move.w	(sp)+,sr
stvo_x:
	ENDC
	rts

; ***************************************************************************
; St_acia_nachholen -- on leaving, after the vectors are TOS's again: a byte
; the ACIAs hold whose request the MFP did not take goes to TOS's handler
; now (user, 2026-12-17: "ja, einbauen").
;
; The endless key click after quitting (05c, "Open points"; the user's
; Hatari state, read by main): TOS's keyboard handler was never entered
; again, the keyboard ACIA held a byte with its IRQ bit set, the MFP had no
; request.  Its interrupt input is edge-triggered: once the edge is lost,
; the line stays low while the byte waits, no new edge comes, and TOS never
; hears the release of the last key, so its key repeat clicks forever.
; Where the edge went is not known.  Here TOS's own handler is called with
; an interrupt frame, as the MFP would; it reads the byte (and the MIDI
; ACIA's, the same line), so no release code is lost, the line goes high
; and the next byte gives an edge again.  At most sixteen times, if bytes
; keep coming.  Nothing happens when the MFP has the request (IPRB bit 6:
; TOS takes it when the mask drops) or no ACIA asks.  Supervisor; keeps all
; registers.
; ***************************************************************************
MFP_IPRB	= $0D			; Interrupt Pending B: ACIA bit 6
ACIA_TASTEN	= $FFFFFC00		; keyboard ACIA, status: bit 7 IRQ
ACIA_MIDI	= $FFFFFC04		; MIDI ACIA, the same MFP input

St_acia_nachholen:
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	d0,-(sp)
	moveq	#16-1,d0
san_lauf:
	btst	#6,MFP+MFP_IPRB
	bne.b	san_aus			; the MFP has it
	btst	#7,ACIA_TASTEN.w
	bne.b	san_rufen
	btst	#7,ACIA_MIDI.w
	beq.b	san_aus			; no ACIA asks
san_rufen:
	tst.b	st_ab_68010
	beq.b	san_000
	move.w	#$0118,-(sp)		; 68010+: format 0, the ACIA's vector offset
san_000:
	pea	san_zurueck(pc)
	move.w	sr,-(sp)		; IPL 7, supervisor: TOS's rte comes back
	move.l	VEC_ACIA.w,-(sp)
	rts				; into TOS's ACIA handler
san_zurueck:
	dbf	d0,san_lauf
san_aus:
	move.l	(sp)+,d0
	move.w	(sp)+,sr
	rts

	IFND	TOS_IPL6
St_tc_vor:
	btst	#6,MFP+MFP_IMRB
	beq.b	stc_ohne		; ACIA masked already: nothing to give back
	bclr	#6,MFP+MFP_IMRB		; the ACIA waits for TOS's Timer C
	move.w	#$2500,sr		; Timer B may come in now
	tst.b	st_ab_68010
	bne.b	stc_f8
	pea	stc_zurueck(pc)		; a second frame: TOS's rte comes back
	bra.b	stc_sr
stc_f8:	move.w	#$0114,-(sp)		; 68010+: format 0, Timer C's vector offset
	pea	stc_zurueck(pc)
stc_sr:	move.w	sr,-(sp)		; IPL 5, supervisor: no VBL before the bset
	move.l	stv_tos_tc,-(sp)
	rts				; into TOS's Timer C
stc_zurueck:
	bset	#6,MFP+MFP_IMRB		; the ACIA again
	rte
stc_ohne:
	move.w	#$2500,sr
	move.l	stv_tos_tc,-(sp)
	rts

St_acia_vor:
	move.w	#$2500,sr		; Timer B may come in now
	move.l	stv_tos_acia,-(sp)
	rts				; into TOS's ACIA handler
	ENDC

; ***************************************************************************
; St_spur_an / St_spur_aus -- vector 24 (spurious interrupt) to an rte while
; the game runs (STacy with a 68030 at 40 MHz, bug reports of 2026-11-21).
;
; St_tc_vor masks the ACIA in IMRB and lowers the mask to 5 at once;
; St_raster_vbl turns Timer B off under IPL 4.  If that channel had just
; requested, the MFP still drives IRQ 6 for some of its own clocks after
; the write.  A fast CPU takes the interrupt in that gap, the MFP gives no
; vector for the masked channel, the acknowledge ends in a bus error, and
; the CPU takes vector 24: TOS's handler shows bombs.  The spurious
; interrupt itself is harmless (the request stays pending in the MFP and
; comes at the unmask), so the handler only counts it.  At 8 MHz on the
; 68000 the gap is over before the mask drops.  Hatari does not model it.
; Also with -DTOS_IPL6 (St_raster_vbl has the same race).  Keeps all
; registers.
; ***************************************************************************
VEC_SPURIOUS	= $60

St_spur_an:
	tst.l	stv_tos_spur
	bne.b	ssa_x
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	VEC_SPURIOUS.w,stv_tos_spur
	move.l	#St_spurious,VEC_SPURIOUS.w
	move.w	(sp)+,sr
ssa_x:	rts

St_spur_aus:
	tst.l	stv_tos_spur
	beq.b	sso_x
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	stv_tos_spur,VEC_SPURIOUS.w
	clr.l	stv_tos_spur
	move.w	(sp)+,sr
sso_x:	rts

St_spurious:
	addq.l	#1,st_spurious		; for a savestate or a debugger
	rte

; ***************************************************************************
; Swap_check -- after the swap, is the new screen really shown?  Called from
; Anzeige_setzen (LIBRARY.S) once VBL_counter has changed.
;
; STacy with a 68030 at 40 MHz (hotfix 0.9.5.1i, 2026-11-29): a few times a
; second, standing in 2D, a frame showed the back screen while the game
; redrew it (pointer, HDOBs and the front layer missing).  Assumed: the
; shifter loads the video base at the start of the frame, but our VBL count
; (in TOS's VBL queue) runs later, behind TOS's VBL work and any interrupt at
; IPL 5 or 6.  A base written in that gap counts as taken although it is
; not.  The video counter tells: if it is not inside the new screen (with its
; border lines for the shake), wait one more VBL.  At most two extra VBLs,
; so an unexpected counter cannot hang the game.  Counted for a savestate
; or a debugger:
;   st_swap_late      the counter in the old screen: taken a frame late;
;   st_swap_torn      the counter in neither screen: the shifter reloaded
;                     the base between its high and its middle byte (torn
;                     video base, main's docs/05 "Open: functions"), or an
;                     unexpected counter;
;   st_swap_deferred  (St_base_write_ok) the base left to the VBL; such a
;                     swap is late by design and not counted again here.
; Supervisor.  Keeps all registers.
; ***************************************************************************
VIDEO_CNT_H	= $FFFF8205		; video address counter, high/mid/low
VIDEO_CNT_M	= $FFFF8207
VIDEO_CNT_L	= $FFFF8209

Swap_check:
	IFD	MONO_POC
	tst.b	Mono_on			; the counter runs in the mono picture:
	beq.b	sc_colour		; convert the new front instead (MONO_POC.S)
	jsr	Mono_swap
	sf	st_base_spaeter
	rts
sc_colour:
	ENDC
	movem.l	d0-d3,-(sp)
	moveq	#1,d3			; at most two more VBLs
sc_neu:
	bsr.b	st_videozaehler		; d0 = the counter
	move.l	Schirm_vorn,d1
	beq.b	sc_x
	bsr.b	sc_drin
	bcs.b	sc_x			; inside the new screen
	tst.b	st_base_spaeter
	bne.b	sc_warten_an		; the VBL writes it: counted already
	move.l	Off_screen,d1
	bsr.b	sc_drin
	bcs.b	sc_spaet		; still the old screen
	addq.l	#1,st_swap_torn		; neither screen
	bra.b	sc_warten_an
sc_spaet:
	addq.l	#1,st_swap_late
sc_warten_an:
	move.w	VBL_counter,d0		; the base stays written: next frame
sc_warten:
	cmp.w	VBL_counter,d0
	beq.b	sc_warten
	dbf	d3,sc_neu
sc_x:	sf	st_base_spaeter
	movem.l	(sp)+,d0-d3
	rts

; sc_drin -- is the counter d0 inside the screen at d1, with its border
; lines (the shake, SCHIRM_RAND above and below)?  OUT: C set: inside.
; Changes d1.
sc_drin:
	neg.l	d1
	add.l	d0,d1			; counter - screen
	add.l	#SCHIRM_RAND*SCRROW,d1
	cmp.l	#(SCRH+2*SCHIRM_RAND)*SCRROW,d1
	rts

; st_videozaehler -- d0.l = the video counter ($FF8205/07/09).  It runs
; while it is read byte by byte; a carry between two reads would put it
; 256 bytes or 64 KB off (a false st_swap_torn), so the high and the middle
; byte are read again until they agree.  Changes d1.
st_videozaehler:
	moveq	#0,d0
	move.b	VIDEO_CNT_H.w,d0
	swap	d0
	move.b	VIDEO_CNT_M.w,d0
	lsl.w	#8,d0
	move.b	VIDEO_CNT_L.w,d0
	moveq	#0,d1
	move.b	VIDEO_CNT_H.w,d1
	swap	d1
	move.b	VIDEO_CNT_M.w,d1
	lsl.w	#8,d1			; its low byte 0
	eor.l	d0,d1
	and.l	#$FFFF00,d1
	bne.b	st_videozaehler		; a carry in between: once more
	rts

; ***************************************************************************
; St_base_write_ok -- BASE_WRITE_OK (vorspann.i) for the ST: may
; Base_on_swap (LIBRARY.S) write a new high byte of the video base now?
; The shifter reloads the base from the registers at the start of each
; frame; if that falls between the high and the middle byte, one frame
; shows memory 64 KB away (torn video base).  The reload comes after the
; last line of the shown screen, in the lower border or the blank, and
; there the counter stands still at the screen's end, so how close the
; reload is cannot be seen: from BASE_MARGIN lines before the end on, the
; answer is "not now", and the VBL writes the base right after the reload
; (Basis_setzen), one VBL later.  BASE_MARGIN covers an interrupt between
; the two writes (some thousand cycles; a line is 512 cycles at 8 MHz) and
; the shake: the base written now may lie up to SCHIRM_RAND lines from the
; one the counter runs on.  A counter outside the shown screen is
; unexpected: "not now" too, the safe way.
;   IN : d0.l = the new base, whose high byte differs from the written one
;        (not used: only where the beam is counts).  Outside the VBL,
;        supervisor.
;   OUT: Z clear: write now; Z set: not now (counted in st_swap_deferred,
;        st_base_spaeter tells Swap_check).  All registers stay.
; ***************************************************************************
BASE_MARGIN	= SCHIRM_RAND+8		; lines before the end: "not now"

St_base_write_ok:
	IFD	MONO_POC
	tst.b	Mono_on			; mono: the base is the picture's, which
	beq.b	sbw_colour		; Mono_vbl writes (MONO_POC.S)
	ori.b	#4,ccr			; Z set: not now
	rts
sbw_colour:
	ENDC
	movem.l	d0-d2,-(sp)
	bsr.b	st_videozaehler		; d0 = the counter
	moveq	#0,d1			; the base written now, the one shown
	move.b	VIDEO_BASE_H.w,d1
	swap	d1
	move.b	VIDEO_BASE_M.w,d1
	lsl.w	#8,d1
	tst.b	Feinbasis
	beq.b	sbw_grob
	move.b	VIDEO_BASE_L.w,d1	; the low byte from the STE on
sbw_grob:
	sub.l	d1,d0			; counter - base
	add.l	#SCHIRM_RAND*SCRROW,d0
	cmp.l	#(SCHIRM_RAND+SCRH-BASE_MARGIN)*SCRROW,d0
	scs	d2			; set: now
	bcs.b	sbw_x
	addq.l	#1,st_swap_deferred
	st	st_base_spaeter
sbw_x:	tst.b	d2			; Z set: not now
	movem.l	(sp)+,d0-d2		; (movem leaves the flags)
	rts

	IFND	NO_SKYGATE
; ***************************************************************************
; st_himmel_frei -- may Box_fuellen's blitter fill now (B, 2026-12-17, the
; user's idea: heavy work not while the sky steps run; the way back
; NO_SKYGATE)?  The blitter runs in bursts of 64 bus accesses, and while it
; holds the bus the CPU waits, St_himmel_int's wait for the line end too:
; up to about 256 cycles, which puts the sky's write into the 3D view
; (Hatari STE: Timer B up to 262 cycles late with the blitter, 126 without,
; options window, 2026-12-13).  So in 3D cities (sky steps in the list on
; screen, skf_an) a fill that would run while they do goes to the CPU
; (St_cpu_box, about 1.4 to 2 times slower for that box).  Where the beam
; is, says the video counter against the shown screen or the one before
; (sc_drin, with the shake's border lines); neither: not known, the CPU.
; The time is guessed generously: rows * (blocks + 2) * 10 bytes of
; counter, about twice a blit of four planes.  The counter stands at the
; screen's end in the lower border and the blank: a fill starting there is
; taken only when short, so it ends before the next frame's window.
; Assumed, not measured: the shifter reloads the counter at the frame's
; start, so a counter at the screen's start may lie earlier, never later.
;   IN : d3.w = rows - 1, d7.w = full blocks.
;   OUT: C set: not now (the CPU fills).  All registers stay.
; ***************************************************************************
st_himmel_frei:
	tst.b	skf_an
	beq.b	shf_ja			; (tst clears C)
	IFD	MONO_POC
	tst.b	Mono_on			; mono: no sky steps run
	bne.b	shf_ja			; (tst clears C)
	ENDC
	movem.l	d0-d2,-(sp)
	bsr	st_videozaehler		; d0 = the counter, changes d1
	move.l	Schirm_vorn,d1
	beq.b	shf_nein
	bsr	sc_drin			; d1 = (line + shake + SCHIRM_RAND) * SCRROW
	bcs.b	shf_da
	move.l	Off_screen,d1
	beq.b	shf_nein
	bsr	sc_drin
	bcc.b	shf_nein		; in neither screen
shf_da:	move.w	d7,d0
	addq.w	#2,d0
	move.w	d3,d2
	addq.w	#1,d2
	mulu.w	d2,d0			; at most 200 * 22
	mulu.w	#10,d0			; the guessed time, in counter bytes
	cmp.l	skf_hi,d1
	bhi.b	shf_nach		; it starts behind the window
	add.l	d0,d1
	cmp.l	skf_lo,d1
	bcs.b	shf_ja2			; it ends before the window
	bra.b	shf_nein
shf_nach:
	cmp.l	#100*SCRROW,d0
	bcs.b	shf_ja2			; short: done before the next frame's
shf_nein:
	movem.l	(sp)+,d0-d2
	ori.b	#1,ccr			; C: not now
	rts
shf_ja2:
	movem.l	(sp)+,d0-d2
	andi.b	#$FE,ccr
shf_ja:	rts
	ENDC				; NO_SKYGATE

