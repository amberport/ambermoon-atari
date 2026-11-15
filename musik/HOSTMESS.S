; ***************************************************************************
; HOSTMESS.S -- T73HOST.TOS (test build T73, tools/d3mess_build.sh, docs/05b):
; how fast do words cross the DSP host port on the real Falcon?  The number
; decides what floor and ceiling on the DSP would cost the processor (E16,
; way D in docs/05b).
;
; Runs under the game's conditions: 8 planes, 40 columns (FALCON.S), caches on
; with write-allocate, interrupts of TOS running, words into memory.  The
; screen shows noise meanwhile.  Each of the four ways runs two seconds by
; TOS's clock (_hz_200), in blocks of 1296 words (36 words a row, 36 rows);
; then 32 blocks are checked word by word.  Cycles are 16 MHz cycles.
; Result on the screen and in HOSTMESS.TXT, in the program's folder.
; No music runs; the mixer is not in this program.
; ***************************************************************************

Cconws		equ	9
Crawcin		equ	7
Super		equ	$20
Pterm0		equ	0
Fcreate		equ	$3C
Fclose		equ	$3E
Fwrite		equ	$40
Mxalloc		equ	$44
Mfree		equ	$49
Physbase	equ	2
Logbase		equ	3
Setscreen	equ	5
Vsync		equ	37
VsetMode	equ	88
Dsp_Lock	equ	104
Dsp_Unlock	equ	105
Dsp_ExecBoot	equ	110
Dsp_ReqAbil	equ	113

BPS8		equ	3		; as in engine/src/FALCON_OFF.S
MD_PAL		equ	$020
MODEMASK	equ	$170
SCREEN_BYTES	equ	320*480+4

HOST_ISR	equ	$FFFFA202	; bit 0 RXDF, 1 TXDE
HOST_LONG	equ	$FFFFA204	; unused, high, middle, low
HOST_WORD	equ	$FFFFA206	; middle, low
HZ200		equ	$4BA

BLOCK		equ	1296		; words per block
RUN_TICKS	equ	400		; 2 seconds
CHECK_BLOCKS	equ	32
ANSWER_TICKS	equ	200		; waiting for the DSP at the start

	SECTION	Host_code,code
start:
	move.l	4(sp),a0		; give back what the program does not use
	move.l	$C(a0),d0
	add.l	$14(a0),d0
	add.l	$1C(a0),d0
	add.l	#$100,d0
	lea	stack_top,sp
	move.l	d0,-(sp)
	move.l	a0,-(sp)
	clr.w	-(sp)
	move.w	#$4A,-(sp)		; Mshrink
	trap	#1
	lea	12(sp),sp

	clr.l	-(sp)
	move.w	#Super,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,old_ssp

	move.w	#Dsp_Lock,-(sp)
	trap	#14
	addq.l	#2,sp
	tst.w	d0
	bne	dsp_taken
	move.w	#Dsp_ReqAbil,-(sp)
	trap	#14
	addq.l	#2,sp
	move.w	d0,-(sp)
	move.l	#(dsp_code_end-dsp_code)/3,-(sp)
	pea	dsp_code
	move.w	#Dsp_ExecBoot,-(sp)
	trap	#14
	lea	12(sp),sp

	bsr	Dsp_answers
	tst.w	d0
	beq	dsp_silent

	bsr	Screen_on
	dc.w	$4E7A,$0002		; movec cacr,d0
	move.l	d0,old_cacr
	or.w	#$2909,d0		; as Cache030_ein in D3_SUP.S
	dc.w	$4E7B,$0002		; movec d0,cacr

	lea	result_read16,a6
	lea	Read16,a5
	bsr	Run_reading
	lea	result_unpolled,a6
	lea	Read16_unpolled,a5
	bsr	Run_reading
	lea	result_read24,a6
	lea	Read24,a5
	bsr	Run_reading
	lea	result_write16,a6
	bsr	Run_writing

	move.l	old_cacr,d0
	or.w	#$0808,d0
	dc.w	$4E7B,$0002
	bsr	Screen_off

	move.w	#Dsp_Unlock,-(sp)
	trap	#14
	addq.l	#2,sp
	bsr	Report
	lea	text,a0
	bra	Show_and_end

dsp_taken:
	lea	text_taken,a0
	bra	Show_and_end
dsp_silent:
	move.w	#Dsp_Unlock,-(sp)
	trap	#14
	addq.l	#2,sp
	lea	text_silent,a0
Show_and_end:
	move.l	a0,-(sp)
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	move.w	#Crawcin,-(sp)
	trap	#1
	addq.l	#2,sp
	move.l	old_ssp,-(sp)
	move.w	#Super,-(sp)
	trap	#1
	addq.l	#6,sp
	move.w	#Pterm0,-(sp)
	trap	#1

; Dsp_answers -- does the DSP send?  d0.w = 1 yes, 0 no.  With a timeout: only
; here, the measured loops poll without one.
Dsp_answers:
.drain:	btst	#0,HOST_ISR.w		; nothing left from the boot
	beq.b	.empty
	move.l	HOST_LONG.w,d0
	bra.b	.drain
.empty:	moveq	#0,d0
	moveq	#16,d1
	bsr	Command
	moveq	#16-1,d1
.word:	move.l	HZ200.w,d2
.wait:	btst	#0,HOST_ISR.w
	bne.b	.there
	move.l	HZ200.w,d0
	sub.l	d2,d0
	cmp.l	#ANSWER_TICKS,d0
	blo.b	.wait
	moveq	#0,d0
	rts
.there:	move.l	HOST_LONG.w,d0
	dbf	d1,.word
	moveq	#1,d0
	rts

; Command -- d0.l = mode, d1.l = N to the DSP.  Changes nothing else.
Command:
.w1:	btst	#1,HOST_ISR.w
	beq.b	.w1
	move.l	d0,HOST_LONG.w
.w2:	btst	#1,HOST_ISR.w
	beq.b	.w2
	move.l	d1,HOST_LONG.w
	rts

; Run_reading -- a5 = routine that reads BLOCK words to a0, a6 = result:
; words.l, ticks.l, errors.l.  Runs RUN_TICKS, then checks CHECK_BLOCKS.
Run_reading:
	clr.l	(a6)
	clr.l	8(a6)
	move.l	HZ200.w,d3		; the next tick
.sync:	cmp.l	HZ200.w,d3
	beq.b	.sync
	move.l	HZ200.w,d3
.block:	moveq	#0,d0
	move.l	#BLOCK,d1
	bsr	Command
	lea	buffer,a0
	jsr	(a5)
	add.l	#BLOCK,(a6)
	move.l	HZ200.w,d0
	sub.l	d3,d0
	cmp.l	#RUN_TICKS,d0
	blo.b	.block
	move.l	d0,4(a6)
	moveq	#CHECK_BLOCKS-1,d4
.check:	moveq	#0,d0
	move.l	#BLOCK,d1
	bsr	Command
	lea	buffer,a0
	jsr	(a5)
	lea	buffer,a0
	moveq	#0,d1
	move.w	#BLOCK-1,d2
	cmp.l	#Read24,a5
	beq.b	.long
.w:	cmp.w	(a0)+,d1
	beq.b	.w_ok
	addq.l	#1,8(a6)
.w_ok:	addq.w	#1,d1
	dbf	d2,.w
	bra.b	.next
.long:	move.l	(a0)+,d0
	and.l	#$FFFFFF,d0
	cmp.l	d0,d1
	beq.b	.l_ok
	addq.l	#1,8(a6)
.l_ok:	addq.l	#1,d1
	dbf	d2,.long
.next:	dbf	d4,.check
	rts

Read16:
	move.w	#BLOCK-1,d2
.w:	btst	#0,HOST_ISR.w
	beq.b	.w
	move.w	HOST_WORD.w,(a0)+
	dbf	d2,.w
	rts

; One look at the flag, then 16 words without one.  Wrong words here mean the
; DSP does not keep up; the check counts them.
Read16_unpolled:
	move.w	#BLOCK/16-1,d2
.w:	btst	#0,HOST_ISR.w
	beq.b	.w
	REPT	16
	move.w	HOST_WORD.w,(a0)+
	ENDR
	dbf	d2,.w
	rts

Read24:
	move.w	#BLOCK-1,d2
.w:	btst	#0,HOST_ISR.w
	beq.b	.w
	move.l	HOST_LONG.w,(a0)+
	dbf	d2,.w
	rts

; Run_writing -- BLOCK words to the DSP, polled, then its answer.  Result like
; Run_reading; an error is a wrong sum.
Run_writing:
	clr.l	(a6)
	clr.l	8(a6)
	move.l	HZ200.w,d3
.sync:	cmp.l	HZ200.w,d3
	beq.b	.sync
	move.l	HZ200.w,d3
.block:	bsr.b	Write_block
	add.l	#BLOCK,(a6)
	move.l	HZ200.w,d0
	sub.l	d3,d0
	cmp.l	#RUN_TICKS,d0
	blo.b	.block
	move.l	d0,4(a6)
	moveq	#CHECK_BLOCKS-1,d4
.check:	bsr.b	Write_block
	cmp.w	#((BLOCK*(BLOCK-1))/2)&$FFFF,d0
	beq.b	.ok
	addq.l	#1,8(a6)
.ok:	dbf	d4,.check
	rts

; d0.w = the DSP's sum
Write_block:
	moveq	#1,d0
	move.l	#BLOCK,d1
	bsr	Command
	moveq	#0,d1
	move.w	#BLOCK-1,d2
.w:	btst	#1,HOST_ISR.w
	beq.b	.w
	move.w	d1,HOST_WORD.w
	addq.w	#1,d1
	dbf	d2,.w
.a:	btst	#0,HOST_ISR.w
	beq.b	.a
	move.l	HOST_LONG.w,d0
	rts

; Screen_on -- the game's mode (FALCON.S) on a black screen of our own.
Screen_on:
	move.w	#Physbase,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	d0,old_phys
	move.w	#Logbase,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	d0,old_log
	move.w	#-1,-(sp)
	move.w	#VsetMode,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	d0,old_mode
	clr.w	-(sp)			; ST RAM: the Videl reads only that
	move.l	#SCREEN_BYTES,-(sp)
	move.w	#Mxalloc,-(sp)
	trap	#1
	addq.l	#8,sp
	move.l	d0,screen_block
	addq.l	#3,d0
	and.w	#$FFFC,d0
	move.l	d0,screen
	move.l	d0,a0
	move.l	#SCREEN_BYTES/4-2,d1
.clear:	clr.l	(a0)+
	subq.l	#1,d1
	bpl.b	.clear
	move.w	old_mode,d0
	and.w	#MODEMASK,d0
	or.w	#BPS8,d0
	btst	#4,d0			; MD_VGA
	bne.b	.vga
	or.w	#MD_PAL,d0
.vga:	move.w	d0,-(sp)
	move.w	#VsetMode,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	#-1,-(sp)
	move.l	screen,-(sp)
	move.l	screen,-(sp)
	move.w	#Setscreen,-(sp)
	trap	#14
	lea	12(sp),sp
	move.w	#Vsync,-(sp)
	trap	#14
	addq.l	#2,sp
	rts

Screen_off:
	move.w	#-1,-(sp)
	move.l	old_phys,-(sp)
	move.l	old_log,-(sp)
	move.w	#Setscreen,-(sp)
	trap	#14
	lea	12(sp),sp
	move.w	old_mode,-(sp)
	move.w	#VsetMode,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	#Vsync,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	screen_block,-(sp)
	move.w	#Mfree,-(sp)
	trap	#1
	addq.l	#6,sp
	rts

; Report -- the table into `text` and into HOSTMESS.TXT.
Report:
	lea	text,a1
	lea	text_head,a0
	bsr	Append
	lea	text_read16,a0
	lea	result_read16,a6
	bsr	Line
	lea	text_unpolled,a0
	lea	result_unpolled,a6
	bsr	Line
	lea	text_read24,a0
	lea	result_read24,a6
	bsr	Line
	lea	text_write16,a0
	lea	result_write16,a6
	bsr	Line
	clr.b	(a1)
	move.l	a1,a3			; length
	sub.l	#text,a3
	clr.w	-(sp)
	pea	file_name
	move.w	#Fcreate,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,d3
	bmi.b	.out
	pea	text
	move.l	a3,-(sp)
	move.w	d3,-(sp)
	move.w	#Fwrite,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d3,-(sp)
	move.w	#Fclose,-(sp)
	trap	#1
	addq.l	#4,sp
.out:	rts

; Line -- a0 = name, a6 = result; one line to a1.
Line:
	bsr	Append
	move.l	(a6),d0
	bsr	Number
	move.b	#' ',(a1)+
	move.l	4(a6),d0
	bsr	Number
	move.b	#' ',(a1)+
	move.l	(a6),d0			; words per second = words * 200 / ticks
	mulu.l	#200,d1:d0
	divu.l	4(a6),d1:d0
	bsr	Number
	move.b	#' ',(a1)+
	move.l	4(a6),d0		; 100 * cycles per word
	mulu.l	#8000000,d1:d0		; 80000 cycles per tick, * 100
	divu.l	(a6),d1:d0
	divul.l	#100,d3:d0		; d0 = cycles, d3 = hundredths
	bsr	Number
	move.b	#'.',(a1)+
	move.l	d3,d0
	divu.w	#10,d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	swap	d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	move.b	#' ',(a1)+
	move.l	8(a6),d0
	bsr	Number
	move.b	#13,(a1)+
	move.b	#10,(a1)+
	rts

Append:
	move.b	(a0)+,(a1)+
	bne.b	Append
	subq.l	#1,a1
	rts

; Number -- d0.l in decimal to a1.  Changes d0-d2.
Number:
	moveq	#0,d2
.div:	moveq	#0,d1
	divul.l	#10,d1:d0
	move.w	d1,-(sp)
	addq.w	#1,d2
	tst.l	d0
	bne.b	.div
	subq.w	#1,d2
.put:	move.w	(sp)+,d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	dbf	d2,.put
	rts

	SECTION	Host_data,data
dsp_code:
	incbin	"hostmess.dsp"
dsp_code_end:
	even
file_name:	dc.b	"HOSTMESS.TXT",0
text_head:	dc.b	13,10,"T73 host port, 8 planes, caches on, 16 MHz cycles",13,10
		dc.b	"way, words, ticks (200/s), words/s, cycles/word, wrong words",13,10,0
text_read16:	dc.b	"read 16 bit, polled: ",0
text_unpolled:	dc.b	"read 16 bit, flag per 16: ",0
text_read24:	dc.b	"read 24 bit, polled: ",0
text_write16:	dc.b	"write 16 bit, polled: ",0
text_taken:	dc.b	"The DSP is taken (Dsp_Lock).",13,10,0
text_silent:	dc.b	"The DSP does not answer.",13,10,0
	even

	SECTION	Host_bss,bss
old_ssp:	ds.l	1
old_cacr:	ds.l	1
old_phys:	ds.l	1
old_log:	ds.l	1
old_mode:	ds.w	1
screen_block:	ds.l	1
screen:		ds.l	1
result_read16:	ds.l	3
result_unpolled: ds.l	3
result_read24:	ds.l	3
result_write16:	ds.l	3
buffer:		ds.l	BLOCK
text:		ds.b	1024
		ds.l	4096
stack_top:	ds.l	1
