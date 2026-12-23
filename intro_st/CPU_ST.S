; CPU_ST.S -- the processor for the three ST intros (FANTASY_ST.S,
; INTRO_ST.S, EXTRO_ST.S include it into their code; main's wish of
; 2026-12-17, user: "Ja zu deinem cookie vorschlag").
;
; The cookie _CPU says it where there is one (TOS 1.06 and up make it,
; so do the drivers of most accelerators).  An ST with TOS 1.00-1.04 has
; no cookie jar; with a 68020/030 card and no driver of its own nothing
; says that exception frames carry a format word, and Exec_supervisor's
; frame for Thalion's rte would be two bytes short (the address error of
; 2026-11-23).  So without the cookie the processor is tried out.  The
; engine does the same in Cpu_kennung (D3_SUP.S).

; Cpu_value -- d0.l = the processor: the cookie _CPU (0, 10, 20, 30, 40,
; 60); without the cookie or without a cookie jar tried out (Cpu_probe).
; The diagnostic switch NO_CPU_COOKIE always tries it out (Hatari runs
; TOS 1.0x only with a 68000).  Supervisor.  Changes d0 only.
Cpu_value:
	move.l	a0,-(sp)
	IFD	NO_CPU_COOKIE		; diagnostic: as if there were no _CPU
	bra.b	.probe
	ENDC
	move.l	COOKIES.w,d0		; 0: no cookie jar
	beq.b	.probe
	move.l	d0,a0
.find:	move.l	(a0),d0
	beq.b	.probe			; the end of the jar, no _CPU
	addq.l	#8,a0
	cmp.l	#'_CPU',d0
	bne.b	.find
	move.l	-4(a0),d0
	move.l	(sp)+,a0
	rts
.probe:	move.l	(sp)+,a0
	; on into Cpu_probe

; Cpu_probe -- d0.l = the processor tried out: 0 a 68000 (the exception
; frame has six bytes), 10 a 68010 (a format word, but no CACR), 20 a
; 68020 or 68030 (CACR there; both clear their instruction cache the same
; way).  The caches stay as they are.  For the moment the illegal
; instruction vector is ours, at IPL 7; it is taken at $10, as with VBR 0
; (TOS 1.0x never moves the VBR).  A 68040/060 without the cookie would
; count as 20 (no such ST card known).  Supervisor.  Changes d0 only.
Cpu_probe:
	movem.l	d1/a0-a2,-(sp)
	move.w	sr,-(sp)
	move.w	#$2700,sr
	move.l	$10.w,a0		; the illegal instruction vector as it was
	lea	.trap(pc),a1
	move.l	a1,$10.w
	moveq	#0,d0
	move.l	sp,a1			; the stack before the exception
	lea	.frame(pc),a2		; where .trap goes on
	illegal
.frame:	subq.l	#6,d1			; d1 = the frame's size
	beq.b	.out			; six bytes: a 68000
	moveq	#10,d0
	lea	.out(pc),a2
	dc.w	$4E7A,$1002		; movec cacr,d1: an exception on a 68010
	moveq	#20,d0
.out:	move.l	a0,$10.w
	move.w	(sp)+,sr
	movem.l	(sp)+,d1/a0-a2
	rts
; The borrowed vector: d1 = the size of the frame, the stack as before
; the instruction, on at a2.
.trap:	move.l	a1,d1
	sub.l	sp,d1
	move.l	a1,sp
	jmp	(a2)
