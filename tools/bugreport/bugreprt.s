; ***************************************************************************
; bugreprt.s -- BUGREPRT.TOS: one program for a bug report on an ST, STE,
; Mega STE or an ST with an accelerator (68020/030).  Standalone, without
; Thalion's source.  Build: baue.sh beside this file.
;
; Start it from the desktop right after a crash (bombs).  When the desktop
; hangs, a warm reset (reset button) keeps the crash record at $380.
; It writes BUGREPRT.TXT beside itself and shows a short version on screen.
;
; What it gathers, in this order:
;  1. Read only (supervisor, nothing changed except the record's magic):
;     the crash record TOS left at $380 (magic, d0-d7, a0-a7, exception
;     number, USP, 16 words of the supervisor stack) with the frame read
;     for a 68000 or, when _longframe ($59E) is set, for a 68010 and up
;     (format word; format $A/$B: SSW and fault address of a 68030 bus
;     error), 64 bytes around the PC (only for a new record); the magic
;     is cleared afterwards, so a record shows only once.  TOS header, system variables, the whole
;     cookie jar, MFP registers, vectors.  Then (user mode, TOS) GEMDOS
;     version, free memory, resolution, blitter, and AMBFILES\START.TXT or
;     START.TXT, which the game writes at every start.
;  2. BUGREPRT.TXT written at once: whatever follows, this part is saved.
;  3. Probes with interrupts off and our own catchers in the vectors for
;     bus error, address error, illegal instruction, privilege violation,
;     line A and line F (at 0 and, if moved, at the VBR): VBR and CACR
;     (from _CPU 10 / 20 on), TC, TT0 and TT1 of the 68030's MMU (_CPU 30
;     only), and three reads of STE/Mega STE registers that a plain ST
;     answers with a bus error.  A catcher does not return with rte: it
;     sets the stack back and goes on behind the probe, so the frame format
;     of the processor does not matter.  The vectors are put back at once.
;  4. BUGREPRT.TXT written again with the probes.  A key ends it.
;
; TOS destroys d0-d2/a0-a2: the text pointer a1 is never live across a
; TOS call.
; ***************************************************************************

Pterm0		equ	0
Crawcin		equ	7
Cconws		equ	9
Super		equ	$20
Sversion	equ	$30
Fcreate		equ	$3C
Fopen		equ	$3D
Fclose		equ	$3E
Fread		equ	$3F
Fwrite		equ	$40
Mxalloc		equ	$44
Malloc		equ	$48
Mshrink		equ	$4A
Getrez		equ	4
Blitmode	equ	64

CRASH		equ	$380		; magic, d0-d7, a0-a7, enum, usp, 16 words
CRASH_LEN	equ	$6C
MAGIC		equ	$12345678
PHYSTOP		equ	$42E
MEMBOT		equ	$432
MEMTOP		equ	$436
V_BAS_AD	equ	$44E
SYSBASE		equ	$4F2
LONGFRAME	equ	$59E
P_COOKIES	equ	$5A0
RAMTOP		equ	$5A4
RAMVALID	equ	$5A8
RAMMAGIC	equ	$1357BD13

MAX_COOKIES	equ	64
START_MAX	equ	2000
TEXT_MAX	equ	14000
SCR_MAX		equ	3000

	SECTION	text,code

start:
	move.l	4(sp),a5		; basepage
	move.l	a5,Own_from
	move.l	$C(a5),d0		; text + data + bss + basepage
	add.l	$14(a5),d0
	add.l	$1C(a5),d0
	add.l	#$100,d0
	move.l	a5,d1
	add.l	d0,d1
	move.l	d1,Own_to
	lea	Stack_top,sp
	move.l	d0,-(sp)		; give the rest back, so free memory counts
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#Mshrink,-(sp)
	trap	#1
	lea	12(sp),sp

	; ---- 1. read only ----
	bsr	super_on
	bsr	read_crash
	bsr	read_system
	bsr	super_off
	bsr	read_tos		; GEMDOS, XBIOS, START.TXT

	lea	Text,a1
	bsr	text_head
	bsr	text_start
	bsr	text_crash
	bsr	text_system
	move.l	a1,Text_end
	lea	T_part1,a0		; marks a file that ends before the probes
	bsr	puts
	move.l	a1,d0
	sub.l	#Text,d0
	move.l	d0,Text_len
	bsr	write_file		; 2. saved before anything is touched

	; ---- 3. probes ----
	bsr	super_on
	bsr	probes
	bsr	super_off

	move.l	Text_end,a1		; 4. the probes in place of the mark
	bsr	text_probes
	lea	T_end,a0
	bsr	puts
	move.l	a1,d0
	sub.l	#Text,d0
	move.l	d0,Text_len
	bsr	write_file

	; ---- the screen ----
	bsr	screen_text
	pea	Scr
	move.w	#Cconws,-(sp)
	trap	#1
	addq.l	#6,sp
	move.w	#Crawcin,-(sp)
	trap	#1
	addq.l	#2,sp
	move.w	#Pterm0,-(sp)
	trap	#1

; ---------------------------------------------------------------------------
; super_on / super_off -- into supervisor mode and back.  TOS registers.
; ---------------------------------------------------------------------------
super_on:
	clr.l	-(sp)
	move.w	#Super,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,Old_ssp
	rts

super_off:
	move.l	Old_ssp,-(sp)
	move.w	#Super,-(sp)
	trap	#1
	addq.l	#6,sp
	rts

; ---------------------------------------------------------------------------
; read_crash -- the record at $380, its frame and 64 bytes around the PC.
; Supervisor.
; ---------------------------------------------------------------------------
read_crash:
	move.w	LONGFRAME.w,Longframe
	move.l	PHYSTOP.w,Phys
	move.l	RAMTOP.w,Ramtop
	move.l	RAMVALID.w,Ramvalid
	lea	CRASH.w,a0
	lea	Save,a1
	moveq	#CRASH_LEN/4-1,d0
.copy:	move.l	(a0)+,(a1)+
	dbf	d0,.copy
	clr.l	CRASH.w			; read once: a later start sees no old record

	lea	Save+$4C,a2		; the frame on the supervisor stack
	tst.w	Longframe
	beq.b	.m68000
	move.w	(a2),Sr_v		; 68010 and up: SR, PC, format word
	move.l	2(a2),Pc_v
	move.w	6(a2),Fmt_v
	move.w	Fmt_v,d0
	rol.w	#4,d0
	and.w	#15,d0
	cmp.w	#$A,d0
	beq.b	.buserr
	cmp.w	#$B,d0
	bne.b	.mem
.buserr:
	st	Bus030
	move.w	10(a2),Ssw_v
	move.l	16(a2),Access_v
	bra.b	.mem
.m68000:
	move.b	Save+$44,d0		; bus and address error: status first
	cmp.b	#2,d0
	beq.b	.group0
	cmp.b	#3,d0
	beq.b	.group0
	move.w	(a2),Sr_v
	move.l	2(a2),Pc_v
	bra.b	.mem
.group0:
	st	Group0
	move.w	(a2),Status_v
	move.l	2(a2),Access_v
	move.w	6(a2),Ir_v
	move.w	8(a2),Sr_v
	move.l	10(a2),Pc_v

	; 64 bytes around the PC: in ST-RAM above the system area, or TT-RAM.
	; Only for a new record: an old one's PC may point anywhere, and
	; reading there can end in a bus error of our own.
.mem:	cmp.l	#MAGIC,Save
	bne	.out
	move.l	Pc_v,d0
	tst.w	Longframe
	bne.b	.full
	and.l	#$00FFFFFF,d0		; a 68000 has 24 address lines
.full:	and.w	#$FFFE,d0
	sub.l	#32,d0
	bcs.b	.out			; PC below 32: the range would wrap
	move.l	d0,Mem_from
	move.l	d0,d1
	add.l	#64,d1
	bcs.b	.out			; wraps past $FFFFFFFF
	cmp.l	#$800,d0
	bcs.b	.tt
	cmp.l	Phys,d1
	bls.b	.dump
.tt:	cmp.l	#RAMMAGIC,Ramvalid
	bne.b	.out
	cmp.l	#$01000000,d0
	bcs.b	.out
	cmp.l	Ramtop,d1
	bhi.b	.out
.dump:	move.l	d0,a0
	lea	Mem,a1
	moveq	#63,d1
.mb:	move.b	(a0)+,(a1)+
	dbf	d1,.mb
	st	Mem_ok
	cmp.l	Own_to,d0		; TOS loads us where the crashed program
	bcc.b	.out			; was: there the bytes are ours
	add.l	#64,d0
	cmp.l	Own_from,d0
	bls.b	.out
	st	Mem_own
.out:	rts

; ---------------------------------------------------------------------------
; read_system -- TOS header, system variables, cookies, MFP, vectors,
; video.  Supervisor; reads only.
; ---------------------------------------------------------------------------
read_system:
	move.l	SYSBASE.w,a0
	move.l	8(a0),a0		; os_beg: the header in ROM
	move.w	2(a0),Tos_ver
	move.l	$18(a0),Tos_date
	move.w	$1C(a0),Tos_conf
	move.l	MEMBOT.w,Membot
	move.l	MEMTOP.w,Memtop
	move.l	V_BAS_AD.w,Vbas

	moveq	#-1,d0
	move.l	d0,Cpu_v		; -1: no cookie
	move.l	d0,Mch_v
	clr.w	Ncook
	move.l	P_COOKIES.w,d0
	move.l	d0,Jar
	beq.b	.nojar
	move.l	d0,a0
	lea	Cookies,a1
	moveq	#MAX_COOKIES-1,d2
.ck:	move.l	(a0)+,d0
	beq.b	.nojar
	move.l	(a0)+,d1
	move.l	d0,(a1)+
	move.l	d1,(a1)+
	addq.w	#1,Ncook
	cmp.l	#'_CPU',d0
	bne.b	.ck2
	move.l	d1,Cpu_v
.ck2:	cmp.l	#'_MCH',d0
	bne.b	.ck3
	move.l	d1,Mch_v
.ck3:	dbf	d2,.ck
.nojar:
	lea	$FFFFFA01.w,a0		; MFP: the 15 registers up to TCDCR
	lea	Mfp,a1
	moveq	#14,d0
.mfp:	move.b	(a0),(a1)+
	addq.l	#2,a0
	dbf	d0,.mfp

	lea	Vec_list,a0		; vectors and system hooks, from 0
	lea	Vec_val,a1
.vec:	move.w	(a0),d0
	bmi.b	.vecx
	movea.w	d0,a2			; all below $8000
	move.l	(a2),(a1)+
	addq.l	#4,a0
	bra.b	.vec
.vecx:
	move.b	$FFFF820A.w,Sync_v
	move.b	$FFFF8260.w,Shift_v
	rts

; ---------------------------------------------------------------------------
; read_tos -- user mode: GEMDOS version, free memory, resolution, blitter,
; START.TXT.
; ---------------------------------------------------------------------------
read_tos:
	move.w	#Sversion,-(sp)
	trap	#1
	addq.l	#2,sp
	move.w	d0,Gemdos_v

	sf	Have_mx
	clr.w	-(sp)			; Mxalloc(-1, ST-RAM)
	moveq	#-1,d0
	move.l	d0,-(sp)
	move.w	#Mxalloc,-(sp)
	trap	#1
	addq.l	#8,sp
	cmp.l	#-32,d0			; EINVFN: no Mxalloc (TOS 1.x)
	beq.b	.malloc
	move.l	d0,Free_st
	st	Have_mx
	move.w	#1,-(sp)		; Mxalloc(-1, TT-RAM)
	moveq	#-1,d0
	move.l	d0,-(sp)
	move.w	#Mxalloc,-(sp)
	trap	#1
	addq.l	#8,sp
	move.l	d0,Free_tt
	bra.b	.res
.malloc:
	moveq	#-1,d0
	move.l	d0,-(sp)
	move.w	#Malloc,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,Free_st

.res:	move.w	#Getrez,-(sp)
	trap	#14
	addq.l	#2,sp
	move.w	d0,Rez_v

	move.w	#-1,Blit_v		; -1: not asked (TOS 1.00)
	cmp.w	#$0102,Tos_ver		; XBIOS 64 from TOS 1.02 on
	bcs.b	.start
	move.w	#-1,-(sp)
	move.w	#Blitmode,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	d0,Blit_v

.start:	clr.l	Start_len
	lea	T_startpath1,a0		; AMBFILES\START.TXT, then START.TXT
	bsr	.open
	bpl.b	.read
	lea	T_startpath2,a0
	bsr	.open
	bmi.b	.done
.read:	move.w	d0,Handle
	pea	Start_buf
	move.l	#START_MAX,-(sp)
	move.w	Handle,-(sp)
	move.w	#Fread,-(sp)
	trap	#1
	lea	12(sp),sp
	tst.l	d0
	bmi.b	.close
	move.l	d0,Start_len
.close:	move.w	Handle,-(sp)
	move.w	#Fclose,-(sp)
	trap	#1
	addq.l	#4,sp
.done:	rts
; a0 = name -> d0 = handle or error, flags set
.open:	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#Fopen,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	rts

; ---------------------------------------------------------------------------
; write_file -- Text, Text_len bytes, into BUGREPRT.TXT.  Sets File_ok.
; ---------------------------------------------------------------------------
write_file:
	sf	File_ok
	clr.w	-(sp)
	pea	T_file
	move.w	#Fcreate,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.b	.x
	move.w	d0,Handle
	pea	Text
	move.l	Text_len,-(sp)
	move.w	Handle,-(sp)
	move.w	#Fwrite,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	Text_len,d0
	bne.b	.cl
	st	File_ok
.cl:	move.w	Handle,-(sp)
	move.w	#Fclose,-(sp)
	trap	#1
	addq.l	#4,sp
.x:	rts

; ---------------------------------------------------------------------------
; probes -- supervisor, interrupts off, our catchers in the vectors.
; ---------------------------------------------------------------------------
probes:
	move.w	sr,-(sp)
	or.w	#$0700,sr
	sub.l	a3,a3			; first the vectors at 0
	lea	Old_vec0,a4
	bsr	hook

	moveq	#-1,d0			; VBR, from the 68010 on
	move.l	d0,Vbr_s
	clr.l	Vbr_v
	cmp.l	#10,Cpu_v
	blt.b	.cacr
	lea	pr_vbr,a0
	bsr	probe
	move.l	d0,Vbr_v
	moveq	#0,d1
	move.b	Fault,d1
	move.l	d1,Vbr_s		; 0 read, else trapped
	tst.b	Fault
	bne.b	.cacr
	tst.l	d0
	beq.b	.cacr
	move.l	d0,a3			; moved: catchers there as well
	lea	Old_vecv,a4
	bsr	hook

.cacr:	moveq	#-1,d0
	move.l	d0,Cacr_s
	cmp.l	#20,Cpu_v
	blt.b	.mmu
	lea	pr_cacr,a0
	bsr	probe
	move.l	d0,Cacr_v
	moveq	#0,d1
	move.b	Fault,d1
	move.l	d1,Cacr_s

.mmu:	moveq	#-1,d0
	move.l	d0,Mmu_s
	cmp.l	#30,Cpu_v
	bne.b	.hw
	lea	pr_mmu,a0
	bsr	probe
	moveq	#0,d1
	move.b	Fault,d1
	move.l	d1,Mmu_s

.hw:	lea	Hw_list,a2		; reads a plain ST answers with a bus error
	lea	Hw_val,a5
.hwl:	move.l	(a2)+,d0
	beq.b	.unhook
	move.l	d0,Probe_addr
	move.l	a2,-(sp)
	lea	pr_byte,a0
	bsr	probe
	move.l	(sp)+,a2
	move.b	d0,(a5)+
	move.b	Fault,(a5)+
	bra.b	.hwl

.unhook:
	move.l	Vbr_v,d0		; back in reverse order
	beq.b	.u0
	tst.l	Vbr_s
	bne.b	.u0
	move.l	d0,a3
	lea	Old_vecv,a4
	bsr	unhook
.u0:	sub.l	a3,a3
	lea	Old_vec0,a4
	bsr	unhook
	move.w	(sp)+,sr
	rts

; hook -- our catcher into the vectors of Catch_list at base a3; the old
; ones to a4.  unhook puts them back.
hook:	lea	Catch_list,a0
	move.l	a4,a1
.h:	move.w	(a0)+,d0
	bmi.b	.hx
	move.l	(a3,d0.w),(a1)+
	move.l	#catch,(a3,d0.w)
	bra.b	.h
.hx:	rts

unhook:	lea	Catch_list,a0
	move.l	a4,a1
.u:	move.w	(a0)+,d0
	bmi.b	.ux
	move.l	(a1)+,(a3,d0.w)
	bra.b	.u
.ux:	rts

; probe -- runs the routine at a0.  OUT: d0 its result, Fault set if it
; trapped.  The catcher sets the stack back to the probe's entry and
; returns to its caller; the exception frame is simply dropped.
probe:	sf	Fault
	moveq	#0,d0
	move.l	sp,Probe_sp
	jsr	(a0)
probe_back:
	rts

catch:	st	Fault
	move.l	Probe_sp,sp
	bra.b	probe_back

pr_vbr:	dc.w	$4E7A,$0801		; movec vbr,d0
	rts
pr_cacr:
	dc.w	$4E7A,$0002		; movec cacr,d0
	rts
pr_mmu:	lea	Mmu_tc,a2
	dc.w	$F012,$4200		; pmove tc,(a2)
	lea	Mmu_tt0,a2
	dc.w	$F012,$0A00		; pmove tt0,(a2)
	lea	Mmu_tt1,a2
	dc.w	$F012,$0E00		; pmove tt1,(a2)
	rts
pr_byte:
	move.l	Probe_addr,a2
	move.b	(a2),d0
	rts

; ---------------------------------------------------------------------------
; The text.  a1 = output pointer throughout.
; ---------------------------------------------------------------------------
text_head:
	lea	T_head,a0
	bra	puts

text_start:
	lea	T_sec_start,a0
	bsr	puts
	move.l	Start_len,d2
	bne.b	.has
	lea	T_nostart,a0
	bra	puts
.has:	lea	Start_buf,a0
	subq.w	#1,d2
.c:	move.b	(a0)+,d0
	beq.b	.n
	move.b	d0,(a1)+
.n:	dbf	d2,.c
	cmp.b	#10,-1(a1)
	beq.b	.x
	bsr	crlf
.x:	rts

text_crash:
	lea	T_sec_crash,a0
	bsr	puts
	cmp.l	#MAGIC,Save
	beq.b	.magic
	lea	T_nomagic,a0
	bsr	puts
.magic:	lea	T_exc,a0
	bsr	puts
	moveq	#0,d0
	move.b	Save+$44,d0
	move.l	d0,-(sp)
	bsr	decl
	move.b	#' ',(a1)+
	move.l	(sp)+,d0
	bsr	exc_name
	bsr	crlf

	lea	T_d,a0
	bsr	puts
	lea	Save+4,a2
	bsr	regs
	lea	T_a,a0
	bsr	puts
	lea	Save+$24,a2
	bsr	regs
	lea	T_usp,a0
	bsr	puts
	move.l	Save+$48,d0
	bsr	hexl
	bsr	crlf

	lea	T_stk,a0
	bsr	puts
	lea	Save+$4C,a2
	moveq	#15,d2
.stk:	move.w	(a2)+,d0
	bsr	hexw
	move.b	#' ',(a1)+
	cmp.w	#8,d2
	bne.b	.stk2
	bsr	crlf
	lea	T_ind,a0
	bsr	puts
.stk2:	dbf	d2,.stk
	bsr	crlf

	tst.w	Longframe
	beq.b	.f68000
	lea	T_frame10,a0
	bsr	puts
	move.w	Fmt_v,d0
	bsr	hexw
	tst.b	Bus030
	beq.b	.sr
	lea	T_ssw,a0
	bsr	puts
	move.w	Ssw_v,d0
	bsr	hexw
	lea	T_access,a0
	bsr	puts
	move.l	Access_v,d0
	bsr	hexl
	bra.b	.sr0
.f68000:
	lea	T_frame00,a0
	bsr	puts
	tst.b	Group0
	beq.b	.sr
	lea	T_status,a0
	bsr	puts
	move.w	Status_v,d0
	bsr	hexw
	lea	T_access,a0
	bsr	puts
	move.l	Access_v,d0
	bsr	hexl
	lea	T_ir,a0
	bsr	puts
	move.w	Ir_v,d0
	bsr	hexw
.sr0:
.sr:	bsr	crlf
	lea	T_sr,a0
	bsr	puts
	move.w	Sr_v,d0
	bsr	hexw
	lea	T_pc,a0
	bsr	puts
	move.l	Pc_v,d0
	bsr	hexl
	bsr	crlf

	tst.b	Mem_ok
	bne.b	.dump
	lea	T_nomem,a0
	cmp.l	#MAGIC,Save
	beq	puts
	lea	T_nodump,a0
	bra	puts
.dump:	tst.b	Mem_own
	beq.b	.dump2
	lea	T_own,a0
	bsr	puts
.dump2:	lea	Mem,a2
	move.l	Mem_from,d3
	moveq	#3,d4
.row:	move.l	d3,d0
	bsr	hexl
	move.b	#':',(a1)+
	moveq	#15,d2
.col:	move.b	#' ',(a1)+
	move.b	(a2)+,d0
	bsr	hexb
	dbf	d2,.col
	bsr	crlf
	add.l	#16,d3
	dbf	d4,.row
	rts

text_system:
	lea	T_sec_sys,a0
	bsr	puts
	lea	T_tos,a0
	bsr	puts
	move.w	Tos_ver,d0
	bsr	hexw
	lea	T_date,a0
	bsr	puts
	move.l	Tos_date,d0
	bsr	hexl
	lea	T_conf,a0
	bsr	puts
	move.w	Tos_conf,d0
	bsr	hexw
	lea	T_gemdos,a0
	bsr	puts
	move.w	Gemdos_v,d0
	bsr	hexw
	bsr	crlf
	lea	T_longf,a0
	bsr	puts
	move.w	Longframe,d0
	bsr	hexw
	bsr	crlf
	lea	T_rez,a0
	bsr	puts
	move.w	Rez_v,d0
	bsr	hexw
	lea	T_sync,a0
	bsr	puts
	move.b	Sync_v,d0
	bsr	hexb
	lea	T_shift,a0
	bsr	puts
	move.b	Shift_v,d0
	bsr	hexb
	lea	T_screen,a0
	bsr	puts
	move.l	Vbas,d0
	bsr	hexl
	bsr	crlf
	lea	T_blit,a0
	bsr	puts
	move.w	Blit_v,d0
	bsr	hexw
	lea	T_blit2,a0
	bsr	puts

	lea	T_sec_mem,a0
	bsr	puts
	lea	T_phys,a0
	bsr	puts
	move.l	Phys,d0
	bsr	hexl
	lea	T_membot,a0
	bsr	puts
	move.l	Membot,d0
	bsr	hexl
	lea	T_memtop,a0
	bsr	puts
	move.l	Memtop,d0
	bsr	hexl
	bsr	crlf
	lea	T_ttram,a0
	bsr	puts
	cmp.l	#RAMMAGIC,Ramvalid
	beq.b	.tt
	lea	T_none,a0
	bsr	puts
	bra.b	.free
.tt:	move.l	Ramtop,d0
	bsr	hexl
	bsr	crlf
.free:	lea	T_freest,a0
	bsr	puts
	move.l	Free_st,d0
	bsr	kb
	tst.b	Have_mx
	bne.b	.mx
	lea	T_malloc,a0
	bsr	puts
	bra.b	.cook
.mx:	lea	T_freett,a0
	bsr	puts
	move.l	Free_tt,d0
	bsr	kb
	bsr	crlf

.cook:	lea	T_sec_cook,a0
	bsr	puts
	move.l	Jar,d0
	bsr	hexl
	lea	T_count,a0
	bsr	puts
	moveq	#0,d0
	move.w	Ncook,d0
	bsr	decl
	bsr	crlf
	move.w	Ncook,d3
	beq.b	.mfp
	subq.w	#1,d3
	lea	Cookies,a2
.cl:	move.l	(a2)+,d0
	bsr	name4
	move.b	#' ',(a1)+
	move.l	(a2)+,d0
	bsr	hexl
	bsr	crlf
	dbf	d3,.cl

.mfp:	lea	T_sec_mfp,a0
	bsr	puts
	lea	Mfp,a2
	moveq	#14,d2
.mr:	move.b	#' ',(a1)+
	move.b	#' ',(a1)+
	move.b	(a2)+,d0
	bsr	hexb
	dbf	d2,.mr
	bsr	crlf

	lea	T_sec_vec,a0
	bsr	puts
	lea	Vec_list,a2
	lea	Vec_val,a3
.vl:	move.w	(a2)+,d0
	bmi.b	.vx
	bsr	hexw
	move.b	#' ',(a1)+
	move.w	(a2)+,d0		; offset of its name in Vec_names
	lea	Vec_names,a0
	add.w	d0,a0
	bsr	puts
	move.l	(a3)+,d0
	bsr	hexl
	bsr	crlf
	bra.b	.vl
.vx:	rts

text_probes:
	lea	T_sec_probe,a0
	bsr	puts
	lea	T_vbr,a0
	bsr	puts
	move.l	Vbr_s,d0
	bsr	status
	bne.b	.cacr
	move.l	Vbr_v,d0
	bsr	hexl
	bsr	crlf
.cacr:	lea	T_cacr,a0
	bsr	puts
	move.l	Cacr_s,d0
	bsr	status
	bne.b	.mmu
	move.l	Cacr_v,d0
	bsr	hexl
	bsr	crlf
.mmu:	lea	T_mmu,a0
	bsr	puts
	move.l	Mmu_s,d0
	bsr	status
	bne.b	.hw
	move.l	Mmu_tc,d0
	bsr	hexl
	lea	T_tt0,a0
	bsr	puts
	move.l	Mmu_tt0,d0
	bsr	hexl
	lea	T_tt1,a0
	bsr	puts
	move.l	Mmu_tt1,d0
	bsr	hexl
	bsr	crlf
.hw:	lea	Hw_list,a2
	lea	Hw_names,a3
	lea	Hw_val,a4
.hl:	move.l	(a2)+,d0
	beq.b	.x
	bsr	hexl
	move.b	#' ',(a1)+
	move.l	a3,a0
	bsr	puts
	move.l	a0,a3			; next name
	move.b	(a4)+,d2		; value
	tst.b	(a4)+			; fault?
	beq.b	.there
	lea	T_buserr,a0
	bsr	puts
	bra.b	.hl
.there:	lea	T_reads,a0
	bsr	puts
	move.b	d2,d0
	bsr	hexb
	bsr	crlf
	bra.b	.hl
.x:	rts

; status -- d0 = probe status: -1 not asked (puts "not asked"), 0 read
; (Z set, caller prints the value), else trapped (puts "trapped").
status:	tst.l	d0
	beq.b	.ok
	bmi.b	.na
	lea	T_trapped,a0
	bsr	puts
	moveq	#1,d0
	rts
.na:	lea	T_notasked,a0
	bsr	puts
	moveq	#1,d0
	rts
.ok:	rts

; ---------------------------------------------------------------------------
; screen_text -- the short version for the screen, into Scr.
; ---------------------------------------------------------------------------
screen_text:
	lea	Scr,a1
	lea	T_cls,a0
	bsr	puts
	lea	T_head,a0
	bsr	puts
	move.l	Start_len,d2		; START.TXT, at most 1200 bytes
	beq.b	.nostart
	cmp.l	#1200,d2
	bls.b	.sl
	move.l	#1200,d2
.sl:	lea	Start_buf,a0
	subq.w	#1,d2
.c:	move.b	(a0)+,d0
	beq.b	.n
	move.b	d0,(a1)+
.n:	dbf	d2,.c
	cmp.b	#10,-1(a1)
	beq.b	.crash
	bsr	crlf
	bra.b	.crash
.nostart:
	lea	T_nostart,a0
	bsr	puts

.crash:	cmp.l	#MAGIC,Save
	beq.b	.rec
	lea	T_s_norec,a0
	bsr	puts
	bra.b	.mach
.rec:	lea	T_s_crash,a0
	bsr	puts
	moveq	#0,d0
	move.b	Save+$44,d0
	bsr	decl
	lea	T_pc,a0
	bsr	puts
	move.l	Pc_v,d0
	bsr	hexl
	bsr	crlf

.mach:	lea	T_s_tos,a0
	bsr	puts
	move.w	Tos_ver,d0
	bsr	hexw
	lea	T_s_mch,a0
	bsr	puts
	move.l	Mch_v,d0
	bsr	hexl
	bsr	crlf
	lea	T_s_cpu,a0
	bsr	puts
	move.l	Cpu_v,d0
	bsr	hexl
	lea	T_s_lf,a0
	bsr	puts
	move.w	Longframe,d0
	bsr	hexw
	bsr	crlf
	tst.l	Mmu_s
	bne.b	.ste
	lea	T_s_mmu,a0
	bsr	puts
	move.l	Mmu_tc,d0
	bsr	hexl
	bsr	crlf
.ste:	lea	T_s_hw,a0
	bsr	puts
	lea	Hw_val+1,a2
	moveq	#2,d2
.hv:	lea	T_s_yes,a0
	tst.b	(a2)
	beq.b	.hv2
	lea	T_s_no,a0
.hv2:	bsr	puts
	addq.l	#2,a2
	dbf	d2,.hv
	bsr	crlf

	lea	T_s_written,a0
	tst.b	File_ok
	bne.b	.wr
	lea	T_s_nofile,a0
.wr:	bsr	puts
	clr.b	(a1)
	rts

; ---------------------------------------------------------------------------
; Little helpers.  All keep a1 as the output pointer.
; ---------------------------------------------------------------------------
; exc_name -- the name of exception d0.l
exc_name:
	lea	Exc_names,a0
.f:	move.b	(a0)+,d1
	beq.b	.other
	cmp.b	d0,d1
	beq.b	puts
.skip:	tst.b	(a0)+
	bne.b	.skip
	bra.b	.f
.other:	lea	T_ex_auto,a0
	cmp.b	#24,d0
	bcs.b	.unk
	cmp.b	#32,d0
	bcs.b	puts			; 24 spurious, 25-31 autovectors
	lea	T_ex_trap,a0
	cmp.b	#48,d0
	bcs.b	puts
	lea	T_ex_mfp,a0
	cmp.b	#64,d0
	bcs.b	.unk
	cmp.b	#80,d0
	bcs.b	puts
.unk:	lea	T_ex_unk,a0
	bra.b	puts

; regs -- eight longs from a2, a line break after four.
regs:	moveq	#7,d2
.r:	move.l	(a2)+,d0
	bsr	hexl
	move.b	#' ',(a1)+
	cmp.w	#4,d2
	bne.b	.r2
	bsr	crlf
	lea	T_ind,a0
	bsr	puts
.r2:	dbf	d2,.r
	bra.b	crlf

; puts -- the string at a0 to a1, without its null; a0 behind the null.
puts:	move.b	(a0)+,d0
	beq.b	.e
	move.b	d0,(a1)+
	bra.b	puts
.e:	rts

crlf:	move.b	#13,(a1)+
	move.b	#10,(a1)+
	rts

; name4 -- d0.l as four characters, '.' for one that does not print.
name4:	moveq	#3,d5
.n:	rol.l	#8,d0
	move.b	d0,d1
	cmp.b	#32,d1
	bcs.b	.dot
	cmp.b	#126,d1
	bls.b	.put
.dot:	moveq	#'.',d1
.put:	move.b	d1,(a1)+
	dbf	d5,.n
	rts

; kb -- d0.l bytes as "n KB"; a negative value (an error) as hex.
kb:	tst.l	d0
	bpl.b	.k
	bra	hexl
.k:	lsr.l	#8,d0
	lsr.l	#2,d0
	bsr	decl
	lea	T_kb,a0
	bra	puts

; decl -- d0.l unsigned as decimal.  Uses d0-d3.
decl:	movem.l	d1-d3/a2,-(sp)
	lea	Pow10,a2
	moveq	#0,d3			; set once a digit is out
.p:	move.l	(a2)+,d1
	cmp.l	#1,d1
	beq.b	.one
	moveq	#'0',d2
.sub:	cmp.l	d1,d0
	bcs.b	.dig
	sub.l	d1,d0
	addq.b	#1,d2
	bra.b	.sub
.dig:	cmp.b	#'0',d2
	bne.b	.put
	tst.b	d3
	beq.b	.p
.put:	move.b	d2,(a1)+
	st	d3
	bra.b	.p
.one:	add.b	#'0',d0
	move.b	d0,(a1)+
	movem.l	(sp)+,d1-d3/a2
	rts

; hexl, hexw, hexb -- d0 as 8, 4 or 2 hex digits.  Uses d1, d5.
hexl:	moveq	#7,d5
	bra.b	hex
hexw:	swap	d0
	moveq	#3,d5
	bra.b	hex
hexb:	ror.l	#8,d0
	moveq	#1,d5
hex:	rol.l	#4,d0
	move.b	d0,d1
	and.b	#15,d1
	add.b	#'0',d1
	cmp.b	#'9',d1
	bls.b	.d
	addq.b	#7,d1
.d:	move.b	d1,(a1)+
	dbf	d5,hex
	rts

	SECTION	data,data
Pow10:		dc.l	1000000000,100000000,10000000,1000000,100000
		dc.l	10000,1000,100,10,1

; vectors and hooks read in step 1: address, offset of the name
Vec_list:	dc.w	$008,Vn_bus-Vec_names
		dc.w	$00C,Vn_addr-Vec_names
		dc.w	$010,Vn_ill-Vec_names
		dc.w	$020,Vn_priv-Vec_names
		dc.w	$02C,Vn_linef-Vec_names
		dc.w	$068,Vn_hbl-Vec_names
		dc.w	$070,Vn_vbl-Vec_names
		dc.w	$084,Vn_gemdos-Vec_names
		dc.w	$088,Vn_aes-Vec_names
		dc.w	$0B4,Vn_bios-Vec_names
		dc.w	$0B8,Vn_xbios-Vec_names
		dc.w	$110,Vn_td-Vec_names
		dc.w	$114,Vn_tc-Vec_names
		dc.w	$118,Vn_acia-Vec_names
		dc.w	$120,Vn_tb-Vec_names
		dc.w	$134,Vn_ta-Vec_names
		dc.w	$400,Vn_etimer-Vec_names
		dc.w	$404,Vn_ecrit-Vec_names
		dc.w	$408,Vn_eterm-Vec_names
		dc.w	$456,Vn_vblq-Vec_names
		dc.w	-1
VEC_N		equ	20
Vec_names:
Vn_bus:		dc.b	"bus error      ",0
Vn_addr:	dc.b	"address error  ",0
Vn_ill:		dc.b	"illegal instr. ",0
Vn_priv:	dc.b	"privilege      ",0
Vn_linef:	dc.b	"line F         ",0
Vn_hbl:		dc.b	"HBL            ",0
Vn_vbl:		dc.b	"VBL            ",0
Vn_gemdos:	dc.b	"trap 1 GEMDOS  ",0
Vn_aes:		dc.b	"trap 2 AES/VDI ",0
Vn_bios:	dc.b	"trap 13 BIOS   ",0
Vn_xbios:	dc.b	"trap 14 XBIOS  ",0
Vn_td:		dc.b	"MFP Timer D    ",0
Vn_tc:		dc.b	"MFP Timer C    ",0
Vn_acia:	dc.b	"MFP ACIA       ",0
Vn_tb:		dc.b	"MFP Timer B    ",0
Vn_ta:		dc.b	"MFP Timer A    ",0
Vn_etimer:	dc.b	"etv_timer      ",0
Vn_ecrit:	dc.b	"etv_critic     ",0
Vn_eterm:	dc.b	"etv_term       ",0
Vn_vblq:	dc.b	"_vblqueue      ",0
	even
; the vectors our catcher takes during the probes (offsets from the base)
Catch_list:	dc.w	$008,$00C,$010,$020,$028,$02C,-1
CATCH_N		equ	6
; the hardware reads of step 3, then their names
Hw_list:	dc.l	$FFFF820D,$FFFF8901,$FFFF8E21,0
Hw_names:	dc.b	"STE video base low  ",0
		dc.b	"STE DMA sound ctrl  ",0
		dc.b	"Mega STE speed/cache",0
Exc_names:	dc.b	2,"bus error",0
		dc.b	3,"address error",0
		dc.b	4,"illegal instruction",0
		dc.b	5,"division by zero",0
		dc.b	6,"CHK",0
		dc.b	7,"TRAPV",0
		dc.b	8,"privilege violation",0
		dc.b	9,"trace",0
		dc.b	10,"line A",0
		dc.b	11,"line F",0
		dc.b	13,"coprocessor protocol",0
		dc.b	14,"format error",0
		dc.b	15,"uninitialised interrupt",0
		dc.b	0
T_ex_auto:	dc.b	"spurious interrupt or autovector",0
T_ex_trap:	dc.b	"TRAP instruction",0
T_ex_mfp:	dc.b	"MFP interrupt",0
T_ex_unk:	dc.b	"other",0

T_head:		dc.b	"BUGREPRT 1.0 - Ambermoon Atari",13,10,0
T_part1:	dc.b	"-- the probes did not finish --",13,10,0
T_end:		dc.b	"-- end --",13,10,0
T_sec_start:	dc.b	13,10,"== START.TXT ==",13,10,0
T_nostart:	dc.b	"START.TXT not found (AMBFILES\START.TXT or START.TXT)",13,10,0
T_startpath1:	dc.b	"AMBFILES\START.TXT",0
T_startpath2:	dc.b	"START.TXT",0
T_sec_crash:	dc.b	13,10,"== Crash record at $380 ==",13,10,0
T_nomagic:	dc.b	"no new record: values below are old",13,10,0
T_exc:		dc.b	"exception ",0
T_d:		dc.b	"D0-D7 ",0
T_a:		dc.b	"A0-A7 ",0
T_ind:		dc.b	"      ",0
T_usp:		dc.b	"USP   ",0
T_stk:		dc.b	"stack ",0
T_frame10:	dc.b	"frame 68010+, format/vector ",0
T_frame00:	dc.b	"frame 68000",0
T_ssw:		dc.b	" SSW ",0
T_status:	dc.b	" status ",0
T_access:	dc.b	" address ",0
T_ir:		dc.b	" IR ",0
T_sr:		dc.b	"SR ",0
T_pc:		dc.b	" PC ",0
T_nomem:	dc.b	"PC outside RAM, no dump",13,10,0
T_nodump:	dc.b	"no new record, no dump",13,10,0
T_own:		dc.b	"(BUGREPRT.TOS now lies there: these bytes are its own)",13,10,0
T_sec_sys:	dc.b	13,10,"== System ==",13,10,0
T_tos:		dc.b	"TOS ",0
T_date:		dc.b	" date ",0
T_conf:		dc.b	" conf ",0
T_gemdos:	dc.b	" GEMDOS ",0
T_longf:	dc.b	"_longframe ",0
T_rez:		dc.b	"Getrez ",0
T_sync:		dc.b	" sync ",0
T_shift:	dc.b	" shifter ",0
T_screen:	dc.b	" screen ",0
T_blit:		dc.b	"Blitmode ",0
T_blit2:	dc.b	" (bit 1: blitter there; FFFF: not asked)",13,10,0
T_sec_mem:	dc.b	13,10,"== Memory ==",13,10,0
T_phys:		dc.b	"phystop ",0
T_membot:	dc.b	" membot ",0
T_memtop:	dc.b	" memtop ",0
T_ttram:	dc.b	"TT-RAM top ",0
T_none:		dc.b	"none",13,10,0
T_freest:	dc.b	"largest free block ST-RAM ",0
T_freett:	dc.b	", TT-RAM ",0
T_malloc:	dc.b	" (Malloc, no Mxalloc)",13,10,0
T_kb:		dc.b	" KB",0
T_sec_cook:	dc.b	13,10,"== Cookie jar at ",0
T_count:	dc.b	", entries ",0
T_sec_mfp:	dc.b	13,10,"== MFP $FFFA01-$FFFA1D ==",13,10
		dc.b	"GPIP AER  DDR IERA IERB IPRA IPRB ISRA ISRB IMRA IMRB  VR TACR TBCR TCDCR",13,10,0
T_sec_vec:	dc.b	13,10,"== Vectors ==",13,10,0
T_sec_probe:	dc.b	13,10,"== Probes ==",13,10,0
T_vbr:		dc.b	"VBR  ",0
T_cacr:		dc.b	"CACR ",0
T_mmu:		dc.b	"MMU TC ",0
T_tt0:		dc.b	" TT0 ",0
T_tt1:		dc.b	" TT1 ",0
T_notasked:	dc.b	"not asked (CPU)",13,10,0
T_trapped:	dc.b	"trapped",13,10,0
T_buserr:	dc.b	" bus error",13,10,0
T_reads:	dc.b	" reads ",0
T_file:		dc.b	"BUGREPRT.TXT",0
T_cls:		dc.b	27,"E",0
T_s_norec:	dc.b	"No new crash record.",13,10,0
T_s_crash:	dc.b	"Crash: exception ",0
T_s_tos:	dc.b	"TOS ",0
T_s_mch:	dc.b	"  _MCH ",0
T_s_cpu:	dc.b	"_CPU ",0
T_s_lf:		dc.b	"  longframe ",0
T_s_mmu:	dc.b	"MMU TC ",0
T_s_hw:		dc.b	"820D/8901/8E21 there:",0
T_s_yes:	dc.b	" yes",0
T_s_no:		dc.b	" no",0
T_s_written:	dc.b	"BUGREPRT.TXT written. Key ends.",13,10,0
T_s_nofile:	dc.b	"BUGREPRT.TXT NOT written! Key ends.",13,10,0
	even

	SECTION	bss,bss
Old_ssp:	ds.l	1
Own_from:	ds.l	1
Own_to:		ds.l	1
Phys:		ds.l	1
Ramtop:		ds.l	1
Ramvalid:	ds.l	1
Membot:		ds.l	1
Memtop:		ds.l	1
Vbas:		ds.l	1
Tos_date:	ds.l	1
Jar:		ds.l	1
Cpu_v:		ds.l	1
Mch_v:		ds.l	1
Free_st:	ds.l	1
Free_tt:	ds.l	1
Start_len:	ds.l	1
Text_end:	ds.l	1
Text_len:	ds.l	1
Pc_v:		ds.l	1
Access_v:	ds.l	1
Mem_from:	ds.l	1
Vbr_v:		ds.l	1
Vbr_s:		ds.l	1
Cacr_v:		ds.l	1
Cacr_s:		ds.l	1
Mmu_s:		ds.l	1
Mmu_tc:		ds.l	1
Mmu_tt0:	ds.l	1
Mmu_tt1:	ds.l	1
Probe_sp:	ds.l	1
Probe_addr:	ds.l	1
Save:		ds.b	CRASH_LEN
Cookies:	ds.l	2*MAX_COOKIES
Vec_val:	ds.l	VEC_N
Old_vec0:	ds.l	CATCH_N
Old_vecv:	ds.l	CATCH_N
Tos_ver:	ds.w	1
Tos_conf:	ds.w	1
Longframe:	ds.w	1
Gemdos_v:	ds.w	1
Rez_v:		ds.w	1
Blit_v:		ds.w	1
Ncook:		ds.w	1
Handle:		ds.w	1
Sr_v:		ds.w	1
Fmt_v:		ds.w	1
Ssw_v:		ds.w	1
Status_v:	ds.w	1
Ir_v:		ds.w	1
Mfp:		ds.b	16
Hw_val:		ds.b	8
Mem:		ds.b	64
Sync_v:		ds.b	1
Shift_v:	ds.b	1
Group0:		ds.b	1
Bus030:		ds.b	1
Mem_ok:		ds.b	1
Mem_own:	ds.b	1
Have_mx:	ds.b	1
File_ok:	ds.b	1
Fault:		ds.b	1
	even
Start_buf:	ds.b	START_MAX+2
	even
Text:		ds.b	TEXT_MAX
Scr:		ds.b	SCR_MAX
	even
		ds.b	4096
Stack_top:
