; HULL/ST_CACHE.S -- the central block cache (St_block_cache, sbc_slot, sbc_part), its pieces from TOS, St_cache_take.
; Part of ST_LIB.S, which includes the ST_*.S files in a fixed order;
; ST's file, only in the ST build.

; ***************************************************************************
; St_block_cache -- a larger block of Thalion's (Amiga format) from the
; block cache.  From Pub_zeilen's live path, with its inputs:
;   IN : a0 = source at the first visible block, a1 = target, a2.w = screen
;        line, d3.w = visible blocks, d4.w = offset bits, d5.w = planes,
;        d6.w = width of the source in blocks, d7 = offset bits<<16 +
;        lines-1
;   OUT: Z set: drawn.  Z clear: nothing drawn, the caller converts.
;        All registers stay.
;
; **Tempo (combat, 2026-11-13):** Thalion draws the tactic field's
; background (`Draw_tactic_window`, COMBAT/TACTIC.S: 96 x 67, three planes)
; in every frame of a combat round, always the same.  Only a single symbol
; came from St_kachel; this block went through St_zeile_amiga row by row,
; 554 k cycles a frame, 58 % of the input phase (profile of the user's
; savestate, 5.95 VBL a frame).  Our layer only (goal 1: the hardware layer
; may cache at run time); Thalion's code and data stay as they are.
;
; A slot holds the key (source address, planes, width, offset bits, lines,
; blocks), the set and its build (ST_GEN) of every line, **a full copy of
; the source** and the converted lines.  It holds only for the same content
; (finding 271): Get_block stores backgrounds again and again at the same
; address, and Thalion writes memory without a library call too, so the
; source is compared in full, not by a checksum or Data_change_count.  A
; block too big for a slot goes the old way.
;
; **One central cache** (user, 2026-11-13: "einen zentralen Cache ...
; groß genug dimensionieren"), for St_block_cache here and for
; Quelle_aufweiten, the masked blocks.  T116 had two caches of fixed
; slots (4 x 15 KB, 8 x 3.7 KB); the combat background (320 x 96, five
; planes, 19200 source bytes) fitted neither and went through
; St_zeile_amiga in every frame of a monster zoom, 2.0 M cycles, 42 % of a
; 30-VBL frame (profile of the user's savestate, T118ST, 2026-11-13).  Now
; one pool (CC_BASE in BSS plus pieces from TOS, below) holds each block in exactly the room it needs
; (sets, source copy, converted lines), filled as a ring; a directory of
; CC_N entries holds the keys.  A new block takes the room behind the last
; one (from the start again at the end) and pushes out whatever lay there;
; a block found again stays where it is.  So what comes every frame
; (tactic field, combat background, the two symbols) stays, and one-off
; blocks only pass through.
;
; Switch NO_BLOCKCACHE: the way back, for both; BLOCKCHECK: on a hit
; convert as well and count differences (bchk_hits, bchk_diffs, read in the
; debugger).
; ***************************************************************************
; the directory entry of a block
CE_ADR		= 0			; .l source (0: entry empty)
CE_D7		= 4			; .l offset bits<<16 + lines-1
CE_PLANES	= 8			; .w d5
CE_WIDTH	= 10			; .w d6
CE_BLOCKS	= 12			; .w d3
CE_SETS		= 14			; .l its room in the pool: per line .l set, .w its ST_GEN
CE_SRC		= 18			; .l then the copy of the source
CE_RES		= 22			; .l then the converted lines
CE_END		= 26			; .l behind its room
CE_HIT		= 30			; .b found again in this round of the ring ($FF; St_cache_take: 1 the round before, cc_runde)
CE_NEXT		= 32			; .l the next entry in its hash chain (cc_hash), 0: none
CE_VER		= 36			; .l st_zs_ver when its sets were last found equal
CE_SEEN		= 40			; .l cc_epoch when its source was last found equal
CE_LINE		= 44			; .w the first screen line then (sbc_slot's a2)
CE_FILL		= 48			; .l cc_fills at its last fill: its copy since then
CE_TWIN		= 52			; .l St_cache_take: an entry with an equal copy, 0: none
CE_TWFILL	= 56			; .l the twin's CE_FILL then
CE_SIZE		= 60
; **Faster lookups (2026-12-10, user: "los").**  Profile of the imps' combat
; (Hatari STE 8 MHz, VBL 4050-5250, 192 M cycles): the linear search through
; the CC_N entries took 5.9 M, building and comparing the sets of the lines
; 10.9 M, the full source compares 31 M.  Three shortcuts, each keeping
; finding 271's rule that a hit needs the same content:
;  A. Hash chains: an entry with a source lies in the chain of cc_hash
;     its address hashes to (CC_HASH); sbc_slot and St_cache_take walk only
;     that chain.  Linked in sbc_fill/sct_fill, unlinked wherever CE_ADR is
;     cleared (cc_raus, cc_stueck_weg).
;  B. The sets of the lines are a function of the first line and of what
;     st_zsatz and the sets' builds hold; st_zs_ver counts every change of
;     those (st_zeilen_bauen, both places that write ST_GEN).  An entry
;     whose sets were found equal at the same line and st_zs_ver needs no
;     compare, and sbc_now is built only when needed (sbc_sets).
;  C. cc_epoch counts frames, fades (Frame_stamp less VBL_counter) and
;     changes of Data_change_count (memory, files, unpacking,
;     Get_block_orig): cc_epoche.  A source found equal in this epoch is not compared
;     again in it, nor a part of it (sbc_part).  This rests on Thalion not
;     writing a cached source within one epoch without a library call;
;     POOLCHECK compares anyway and counts where B or C would have been
;     wrong (pchk_*, read in the debugger).
;     Twins (St_cache_take only): the zoom takes the same source rows
;     under other keys (other sizes, several monsters of one kind); 60 % of
;     its compared bytes had an entry of the same source and length found
;     equal in the same epoch (PC3, imps' combat), none in sbc_slot.  Two
;     entries found equal in one epoch hold equal copies; they stay equal
;     while neither is filled again (CE_FILL, from every fill).  So an entry
;     whose twin was found equal in this epoch is equal too (sct_zwilling).
CC_HN		= 64			; hash chains, a power of two
; CC_HASH Dn,Dm -- Dn = an address in, the offset of its chain in cc_hash
; out (.w, a multiple of 4); Dm is destroyed.
CC_HASH	macro
	move.w	\1,\2
	lsr.w	#7,\2
	eor.w	\2,\1
	and.w	#(CC_HN-1)<<2,\1
	endm
; CCMESS (measuring, Hatari): per caller (ccm_wer: 0 St_block_cache, 24
; Quelle_aufweiten, 48 St_cache_take, 72 Get_block_orig) longs +0 hits, +4 part hits, +8
; misses, +12 fills, +16 bytes allocated, +20 misses whose key was pushed
; out lately (ccm_hist); ccm_ev the blocks pushed out, ccm_wrap the rounds,
; ccm_grow and ccm_shrink the pieces taken (cc_wachsen) and given back (cc_runde).
CCM	macro
	IFD	CCMESS
	move.l	a0,-(sp)
	lea	ccm_z,a0
	adda.w	ccm_wer,a0
	addq.l	#1,\1(a0)
	move.l	(sp)+,a0
	ENDC
	endm
CC_N		= 128			; directory entries, a power of two (cc_hand);
				; 128 since the user's word, 2026-11-14 (64 held 46
				; entries in forward7, 362 KB)
; The pool's size: T118 found 128 KB too small (six animation frames of the
; lizards' zoom, 11 KB each, pushed the combat background, 35 KB, out);
; 512 KB (user 2026-11-14) held the zoom's word rows, about 22 KB a shape,
; eleven shapes at once in forward5; 768 KB since the evening of that day.
; **Elastic since 2026-11-17** (E43, user: "los"): CC_BASE in BSS, and up
; to CC_STUECKE pieces of CC_STUECK bytes from TOS above it, so the most is
; still 768 KB.  A piece is taken only when a block in use is in the
; ring's way (since 2026-11-19, below) and the
; largest free block keeps MEM_RESERVE behind it (cc_wachsen, Mem_make_room
; in MEMORY.S); pieces go back,
; the last first, when Thalion's memory runs short (St_speicher_abgeben,
; MEM_FULL_HOOK in vorspann.i) and in Kill_unclaimed_memory.  A block lies
; whole in one segment; the largest is below 64 KB (CC_SRC_MAX + CC_RES_MAX
; + the sets), so it fits a piece.
; **E44 (user, 2026-11-19):** the reserve is MEM_RESERVE (vorspann.i), the
; same for the parks and main's kept file blocks.  To grow, the pool may
; push out revisit items, kept file blocks and parks, the oldest first
; (Mem_alt_weg, MEMORY.S); they never push out the pool.  The pool goes
; last because it speeds up the map the party stands on, every frame.
; **By use since 2026-11-19** (user: "nutzung, anstatt erstellung"): the
; size follows the blocks found again, not the blocks made.  Main's cycle
; on a 4 MB STE (Spannenberg, Lyramion, tavern, eight times) took a piece
; on every fifth visit and never gave it back: each map entry draws the
; layout picture once (320 x 163, three planes, 46 KB, a new source address
; or new content each time), found again almost never, and it alone drove
; the ring round; the blocks found again were 13, 7 KB.  Now each entry
; carries CE_HIT (found again in this round, a clock of one round of the
; ring).  When cc_alloc would push out such a block, it takes a piece
; instead and goes on there (cc_wachsen); the block stays.  At the end of
; a round cc_runde gives the last piece back if no block of it was found
; again and no block in use had to go.  The order of pushing out stays the
; ring's (by creation, no copying).  Measured (Hatari STE 4 MB, CCMESS):
; main's cycle 0 to 1 piece instead of up to 7; the imps' combat on map
; 449 (main's T47 save, rounds until the hero falls) 0 to 1 piece instead
; of 7, no block in use pushed out, every frame change at the same VBL as
; with the old ring.  Growing only at the end of a round (the first try)
; let a new combat round push out 13 blocks in use (105 KB), about 50 VBL
; later there.
CC_BASE		= 256*1024		; bytes of the pool in BSS (segment 0)
CC_STUECK	= 64*1024		; a piece from TOS
CC_STUECKE	= 8			; pieces at most: 256 + 512 = 768 KB
CC_SRC_MAX	= 32000			; source bytes of a block at most (.w, sbc_len)
CC_RES_MAX	= 32000			; result bytes of St_cache_take at most (.w)
CC_TAG_MIN	= $100			; St_cache_take's tags: never the planes of a block
CC_TAG_ZOOM	= $100			; the ST monster zoom (COMBAT_SUP.S)
	IFNE	SCRROW-160
	FAIL	"ST_LIB.S: sbc_copy assumes 20 blocks a line"
	ENDC

St_block_cache:
	movem.l	d0-d7/a0-a5,-(sp)
	IFD	CCMESS
	clr.w	ccm_wer
	ENDC
	bsr	sbc_slot
	bne	sbc_no
	; ---- draw: the converted lines to the target, unrolled (no dbf per
	; block); d3 <= 20 blocks, a line of the screen ----
	move.l	9*4(sp),a1		; the target, as saved
	move.w	d3,d1
	IFD	ZIEL_MONO
	mulu.w	#6,d1			; moves of 2 and 4 bytes a block
	ELSE
	add.w	d1,d1
	add.w	d1,d1			; 2 moves of 2 bytes a block
	ENDC
	lea	sbc_cp_end,a4
	sub.w	d1,a4			; the entry for d3 blocks
	move.w	d7,d0			; lines-1
	move.w	sbc_skip,d2		; behind each line (a part of a bigger block)
sbc_dzeile:
	move.l	a1,a2
	jmp	(a4)
	IFD	ZIEL_MONO
	REPT	SCRROW/8		; layout M: the upper row, then the lower
	move.l	(a3)+,(a2)+
	move.l	(a3)+,ST_HALB-4(a2)
	ENDR
	ELSE
	REPT	2*SCRROW/8
	move.l	(a3)+,(a2)+
	ENDR
	ENDC
sbc_cp_end:
	adda.w	d2,a3
	lea	SCRROW(a1),a1
	dbf	d0,sbc_dzeile
	moveq	#0,d0			; Z: drawn
	movem.l	(sp)+,d0-d7/a0-a5	; movem keeps the flags
	rts
sbc_no:
	moveq	#1,d0			; not Z: the caller converts
	movem.l	(sp)+,d0-d7/a0-a5
	rts

; ***************************************************************************
; sbc_slot -- find a block in the central cache, or build it there.  Only
; after St_zeilen_pruefen.
;   IN : a0 = source, a2.w = first screen line, d3.w = blocks a line in the
;        result, d4.w = offset bits, d5.w = planes, d6.w = width of the
;        source in blocks, d7 = offset bits<<16 + lines-1
;   OUT: Z set: a3 = the converted lines, d3*8 bytes a line, then
;        sbc_skip bytes to the next line (0, unless the block came as a
;        part of a bigger one, sbc_part).
;        Z clear: the block is too big for the cache.
;   Destroys d0-d2, a1, a3, a4.
; ***************************************************************************
sbc_slot:
	; ---- does the block fit? ----
	cmp.w	#ST_ZEILEN,d7
	bcc	sbc_s_no		; lines-1 >= 200, unsigned: also negative
	cmp.w	#SCRROW/8,d3
	bhi	sbc_s_no		; wider than a line of the screen
	moveq	#0,d1
	move.w	d7,d1
	addq.w	#1,d1			; lines
	moveq	#0,d0
	move.w	d3,d0
	lsl.w	#3,d0			; converted bytes a line
	mulu.w	d1,d0
	move.l	d0,sbc_res		; at most 20*8*200 = 32000
	moveq	#0,d2
	move.w	d5,d2
	mulu.w	d6,d2			; source words a line
	mulu.w	d1,d2
	moveq	#0,d0
	move.w	d6,d0
	sub.w	d3,d0			; the invisible words of the last line
	sub.l	d0,d2
	add.l	d2,d2			; source bytes from a0 on
	cmp.l	#CC_SRC_MAX,d2
	bhi	sbc_s_no
	move.w	d2,sbc_len
	sf	sbc_now_da		; B: sbc_now only when needed (sbc_sets)
	bsr	cc_epoche		; C: cc_epoch up to date
	; ---- find the block by its key, in its hash chain (A) ----
	move.l	a0,d0
	CC_HASH	d0,d1
	lea	cc_hash,a4
	move.l	0(a4,d0.w),d0
sbc_find:
	beq.b	sbc_miss		; the end of the chain
	move.l	d0,a4
	cmpa.l	CE_ADR(a4),a0
	beq.b	sbc_key
sbc_next:
	move.l	CE_NEXT(a4),d0
	bra.b	sbc_find
sbc_miss:
	bsr	sbc_sets
	bsr	sbc_part		; a part of a bigger block?
	beq.b	sbc_part_ok
	bra	sbc_alloc
sbc_part_ok:
	rts				; Z: a3, sbc_skip
sbc_refill:				; same key, other sets or source
	bsr	sbc_sets
	bsr	sbc_part
	beq.b	sbc_part_ok
	bra	sbc_fill		; build it anew in the same room
sbc_key:
	cmp.l	CE_D7(a4),d7
	bne.b	sbc_next
	cmp.w	CE_PLANES(a4),d5
	bne.b	sbc_next
	cmp.w	CE_WIDTH(a4),d6
	bne.b	sbc_next
	cmp.w	CE_BLOCKS(a4),d3
	bne.b	sbc_next
	IFD	POOLCHECK
	sf	pchk_wb
	sf	pchk_wc
	ENDC
	; ---- same sets, same builds?  B: nothing of them changed since they
	; were found equal at this first line ----
	move.l	st_zs_ver,d0
	cmp.l	CE_VER(a4),d0
	bne.b	sbc_sets_vgl
	move.w	a2,d0
	cmp.w	CE_LINE(a4),d0
	bne.b	sbc_sets_vgl
	IFD	POOLCHECK
	addq.l	#1,pchk_b
	st	pchk_wb			; compare anyway, count a difference
	ELSE
	bra.b	sbc_src
	ENDC
sbc_sets_vgl:
	bsr	sbc_sets
	lea	sbc_now,a3
	move.l	CE_SETS(a4),a1
	move.w	d7,d1
	mulu.w	#3,d1
	addq.w	#2,d1			; 3 words a line, minus one
sbc_cmps:
	cmpm.w	(a3)+,(a1)+
	dbne	d1,sbc_cmps
	bne	sbc_sets_anders		; same key, same room: build it anew there
	move.l	st_zs_ver,CE_VER(a4)
	move.w	a2,CE_LINE(a4)
sbc_src:
	; ---- the same source, in full (finding 271); C: not again in the
	; epoch it was found equal in ----
	move.l	cc_epoch,d0
	cmp.l	CE_SEEN(a4),d0
	bne.b	sbc_src_vgl
	IFD	POOLCHECK
	addq.l	#1,pchk_c
	st	pchk_wc			; compare anyway, count a difference
	ELSE
	bra.b	sbc_hit
	ENDC
sbc_src_vgl:
	IFD	POOLCHECK
	pea	pchk_zb
	bsr	pchk_zwilling
	ENDC
	move.l	a0,a1
	move.l	CE_SRC(a4),a3
	move.w	sbc_len,d1
	lsr.w	#2,d1
	subq.w	#1,d1
	bmi.b	sbc_cmpw
sbc_cmpl:
	cmpm.l	(a1)+,(a3)+
	dbne	d1,sbc_cmpl
	bne	sbc_src_anders
sbc_cmpw:
	btst	#1,sbc_len+1
	beq.b	sbc_gleich
	cmpm.w	(a1)+,(a3)+
	bne	sbc_src_anders
sbc_gleich:
	move.l	cc_epoch,CE_SEEN(a4)
sbc_hit:
	st	CE_HIT(a4)
	CCM	0
	IFD	BLOCKCHECK
	addq.l	#1,bchk_hits
	bsr	sbc_sets
	movem.l	a0/a2,-(sp)
	lea	bchk_buf,a1
	bsr	sbc_convert
	movem.l	(sp)+,a0/a2
	lea	bchk_buf,a1
	move.l	CE_RES(a4),a3
	move.l	sbc_res,d1
	lsr.l	#2,d1
	subq.l	#1,d1
sbc_chk:
	cmpm.l	(a1)+,(a3)+
	beq.b	sbc_chk1
	addq.l	#1,bchk_diffs
sbc_chk1:
	dbf	d1,sbc_chk
	ENDC
	bra	sbc_s_ja
sbc_sets_anders:
	IFD	POOLCHECK
	tst.b	pchk_wb
	beq.b	sbc_sa_x
	addq.l	#1,pchk_bd		; B would have kept the wrong lines
sbc_sa_x:
	ENDC
	bra	sbc_refill
sbc_src_anders:
	IFD	POOLCHECK
	tst.b	pchk_wc
	beq.b	sbc_qa_x
	addq.l	#1,pchk_cd		; C would have kept the wrong lines
sbc_qa_x:
	ENDC
	bra	sbc_refill
	; ---- a new block: its room behind the last one in the pool ----
sbc_alloc:
	IFD	CCMESS
	move.l	d7,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	ccm_zurueck
	ENDC
	CCM	8
	move.w	d7,d0
	addq.w	#1,d0
	mulu.w	#6,d0			; the sets
	moveq	#0,d1
	move.w	sbc_len,d1
	add.l	d1,d0			; the source
	add.l	sbc_res,d0		; the converted lines: d0 = its room
	bsr	cc_alloc		; a4, its room from CE_SETS
	move.l	CE_SETS(a4),d1
	move.w	d7,d0
	addq.w	#1,d0
	mulu.w	#6,d0
	add.l	d1,d0
	move.l	d0,CE_SRC(a4)
	moveq	#0,d1
	move.w	sbc_len,d1
	add.l	d1,d0
	move.l	d0,CE_RES(a4)
	; ---- build: key, sets, source, converted lines ----
sbc_fill:
	CCM	12
	sf	CE_HIT(a4)		; new content: not yet found again
	tst.l	CE_ADR(a4)
	bne.b	sbc_f_drin		; built anew in its room: in its chain already
	move.l	a0,CE_ADR(a4)
	bsr	cc_link
sbc_f_drin:
	move.l	d7,CE_D7(a4)
	move.w	d5,CE_PLANES(a4)
	move.w	d6,CE_WIDTH(a4)
	move.w	d3,CE_BLOCKS(a4)
	move.l	st_zs_ver,CE_VER(a4)	; B: these sets, at this line
	move.w	a2,CE_LINE(a4)
	move.l	cc_epoch,CE_SEEN(a4)	; C: the copy is the source now
	addq.l	#1,cc_fills
	move.l	cc_fills,CE_FILL(a4)	; a new copy (a twin of St_cache_take?)
	lea	sbc_now,a3
	move.l	CE_SETS(a4),a1
	move.w	d7,d1
	mulu.w	#3,d1
	addq.w	#2,d1
sbc_cpys:
	move.w	(a3)+,(a1)+
	dbf	d1,sbc_cpys
	move.l	a0,a3
	move.l	CE_SRC(a4),a1
	move.w	sbc_len,d1
	lsr.w	#2,d1
	subq.w	#1,d1
	bmi.b	sbc_cpyw
sbc_cpyl:
	move.l	(a3)+,(a1)+
	dbf	d1,sbc_cpyl
sbc_cpyw:
	btst	#1,sbc_len+1
	beq.b	sbc_cpyd
	move.w	(a3)+,(a1)+
sbc_cpyd:
	movem.l	a0/a2,-(sp)
	move.l	CE_RES(a4),a1
	tst.l	sbc_schirm
	bne.b	sbc_vom_schirm
	bsr	sbc_convert
sbc_conv_x:
	movem.l	(sp)+,a0/a2
sbc_s_ja:
	move.l	CE_RES(a4),a3
	clr.w	sbc_skip		; gapless
	moveq	#0,d0			; Z: a3 holds the lines
	rts
sbc_s_no:
	moveq	#1,d0			; not Z
	rts
; Get_block_orig's entry: the converted lines are the screen lines it read
; (sbc_schirm), since every set gives each register back.
sbc_vom_schirm:
	move.l	sbc_schirm,a0
	move.w	d7,d0			; lines-1
sbc_vs_z:
	move.l	a0,a2
	move.w	d3,d1
	IFD	ZIEL_MONO
	subq.w	#1,d1
sbc_vs_l:
	move.l	(a2)+,(a1)+		; layout M: the upper row's long
	move.l	ST_HALB-4(a2),(a1)+	; and the lower's
	ELSE
	add.w	d1,d1
	subq.w	#1,d1			; 2 longs a block
sbc_vs_l:
	move.l	(a2)+,(a1)+
	ENDC
	dbf	d1,sbc_vs_l
	lea	SCRROW(a0),a0
	dbf	d0,sbc_vs_z
	bra.b	sbc_conv_x

; sbc_sets -- B: sbc_now, the set and its build of every line of the block,
; from st_zsatz (the build read again only where the set changes); once a
; call of sbc_slot (sbc_now_da).  IN: as sbc_slot.  Destroys d0-d2, a1, a3.
sbc_sets:
	tst.b	sbc_now_da
	bne.b	sbs_rts
	st	sbc_now_da
	movem.l	d4/a4,-(sp)
	lea	sbc_now,a3
	sub.l	a4,a4			; the set of the line before: none
	move.w	d7,d1			; lines-1
	move.w	a2,d0
	bmi.b	sbc_set_k		; lines outside 0..199: clamp each
	move.w	d0,d2
	add.w	d1,d2
	cmp.w	#ST_ZEILEN,d2
	bcc.b	sbc_set_k
	add.w	d0,d0
	add.w	d0,d0
	lea	st_zsatz,a1
	add.w	d0,a1
sbc_set_f:
	move.l	(a1)+,d2
	cmp.l	a4,d2
	beq.b	sbc_set_fg
	move.l	d2,a4
	move.w	ST_GEN(a4),d4
sbc_set_fg:
	move.l	d2,(a3)+
	move.w	d4,(a3)+
	dbf	d1,sbc_set_f
	bra.b	sbc_set_aus
sbc_set_k:
	move.l	a0,-(sp)
sbc_set_kl:
	bsr	St_zeilensatz_schnell	; a0 = set of line d0, clamped
	move.l	a0,(a3)+
	move.w	ST_GEN(a0),(a3)+
	addq.w	#1,d0
	dbf	d1,sbc_set_kl
	move.l	(sp)+,a0
sbc_set_aus:
	movem.l	(sp)+,d4/a4
sbs_rts:
	rts

; ***************************************************************************
; sbc_part -- after a miss: is the block a part of a bigger cached one?
; Thalion puts the combat background back only where the monsters stood,
; as rectangles out of the same picture (Put_unmasked_block with the source
; inside it); while a monster grows, the rectangle changes from frame to
; frame, and each new one was converted in full (0.9 M cycles on average,
; user's Hatari savestate, lizards zooming in, 2026-11-14), though the whole
; background lay converted in the cache.  St_zeile_amiga converts every
; block of 16 points on its own, so a part of the converted lines is the
; part converted.
;   A cached block (not a St_cache_take result: those have tags as planes)
;   holds this one when it has the same planes, source width and offset
;   bits, this source lies inside its source on whole blocks of plane 0,
;   and its lines and blocks reach far enough.  Then the sets of the lines
;   and the source words of the part are compared (finding 271), and only
;   those.
;   IN : as sbc_slot, with sbc_now built.
;   OUT: Z: a3 = the part's first converted line, sbc_skip = bytes behind
;        each line.  Not Z: none.  Destroys d0-d2, a1, a3; keeps a4.
; ***************************************************************************
sbc_part:
	movem.l	d4/a2/a4-a5,-(sp)
	tst.w	d3
	beq	sbp_none
	lea	st_cdir,a4
	moveq	#CC_N-1,d4
sbp_entry:
	tst.l	CE_ADR(a4)
	beq	sbp_next
	cmp.w	CE_PLANES(a4),d5
	bne	sbp_next
	cmp.w	CE_WIDTH(a4),d6
	bne	sbp_next
	move.l	CE_D7(a4),d0
	eor.l	d7,d0
	swap	d0
	tst.w	d0
	bne	sbp_next		; other offset bits
	move.l	a0,d1
	sub.l	CE_ADR(a4),d1
	bcs	sbp_next		; before its source
	move.l	CE_RES(a4),d0
	sub.l	CE_SRC(a4),d0		; its source bytes
	cmp.l	d0,d1
	bcc	sbp_next		; behind it
	move.l	CE_SRC(a4),a5
	add.l	d1,a5			; the part in its copy of the source
	move.w	d5,d0
	mulu.w	d6,d0
	add.w	d0,d0			; source bytes a line (all planes)
	divu.w	d0,d1			; d1.w = first line in it, high: byte in the line
	move.l	d1,d0
	swap	d0
	btst	#0,d0
	bne	sbp_next
	lsr.w	#1,d0			; first block in it
	cmp.w	d6,d0
	bcc	sbp_next		; not in plane 0
	add.w	d3,d0
	cmp.w	CE_BLOCKS(a4),d0
	bhi	sbp_next		; wider than its converted lines
	sub.w	d3,d0
	move.w	d1,d2
	add.w	d7,d2
	cmp.w	CE_D7+2(a4),d2
	bhi	sbp_next		; longer than it
	; ---- the sets of the part's lines ----
	move.l	CE_SETS(a4),a1
	move.w	d1,d2
	mulu.w	#6,d2
	add.l	d2,a1
	lea	sbc_now,a3
	move.w	d7,d2
	mulu.w	#3,d2
	addq.w	#2,d2			; 3 words a line, minus one
sbp_sets:
	cmpm.w	(a3)+,(a1)+
	dbne	d2,sbp_sets
	bne	sbp_next
	; ---- where the part's lines are ----
	mulu.w	CE_BLOCKS(a4),d1
	add.w	d0,d1
	lsl.l	#3,d1
	add.l	CE_RES(a4),d1
	move.l	d1,a2
	; ---- C: the bigger block's source was found equal in this epoch ----
	IFD	POOLCHECK
	sf	pchk_wc
	ENDC
	move.l	cc_epoch,d0
	cmp.l	CE_SEEN(a4),d0
	bne.b	sbp_vgl
	IFD	POOLCHECK
	addq.l	#1,pchk_p
	st	pchk_wc			; compare anyway, count a difference
	ELSE
	bra.b	sbp_found
	ENDC
sbp_vgl:
	; ---- the part's source words, plane row by plane row ----
	move.l	a0,a1
	move.l	a5,a3
	move.w	d6,d0
	sub.w	d3,d0
	add.w	d0,d0
	move.w	d0,a5			; behind the d3 words of a plane row
	move.w	d7,d2
	addq.w	#1,d2
	mulu.w	d5,d2
	subq.w	#1,d2			; plane rows - 1
sbp_row:
	move.w	d3,d1
	subq.w	#1,d1
sbp_word:
	cmpm.w	(a1)+,(a3)+
	dbne	d1,sbp_word
	bne	sbp_anders
	adda.w	a5,a1
	adda.w	a5,a3
	dbf	d2,sbp_row
	; ---- found ----
sbp_found:
	st	CE_HIT(a4)		; the bigger block is used again
	CCM	4
	move.w	CE_BLOCKS(a4),d0
	sub.w	d3,d0
	lsl.w	#3,d0
	move.w	d0,sbc_skip
	IFD	BLOCKCHECK
	addq.l	#1,bchk_hits
	addq.l	#1,bchk_parts
	movem.l	a0/a2,-(sp)
	lea	bchk_buf,a1
	bsr	sbc_convert
	movem.l	(sp)+,a0/a2
	lea	bchk_buf,a1
	move.l	a2,a3
	move.w	d7,d2
sbp_chk_line:
	move.w	d3,d1
	add.w	d1,d1
	subq.w	#1,d1			; 2 longs a block
sbp_chk:
	cmpm.l	(a1)+,(a3)+
	beq.b	sbp_chk1
	addq.l	#1,bchk_diffs
sbp_chk1:
	dbf	d1,sbp_chk
	adda.w	sbc_skip,a3
	dbf	d2,sbp_chk_line
	ENDC
	move.l	a2,a3
	moveq	#0,d0			; Z
	movem.l	(sp)+,d4/a2/a4-a5	; movem keeps the flags
	rts
sbp_anders:
	IFD	POOLCHECK
	tst.b	pchk_wc
	beq.b	sbp_next
	addq.l	#1,pchk_pd		; C would have taken a wrong part
	ENDC
sbp_next:
	lea	CE_SIZE(a4),a4
	dbf	d4,sbp_entry
sbp_none:
	moveq	#1,d0			; not Z
	movem.l	(sp)+,d4/a2/a4-a5
	rts

; ***************************************************************************
; cc_alloc -- room of d0.l bytes behind the last block in the pool (from the
; start again at the end), and a directory entry for it.  Whatever lay in
; that room is pushed out; a free entry is taken, or, the directory being
; full, the hand takes one in turn.  A block found again in this round
; (CE_HIT) is not pushed out while a new piece may be had (cc_wachsen);
; the ring goes on in that piece.  The ring runs through the segments in
; order (cc_seg: 0 the BSS part, 1..cc_n_st the pieces); behind the last
; cc_runde starts it at segment 0 again.
;   OUT: a4 = the entry, CE_SETS(a4) = its room, CE_END(a4) = behind it,
;        CE_ADR(a4) = 0 until the caller fills it.  Destroys d0-d2, a1.
; ***************************************************************************
cc_alloc:
	movem.l	d3-d4,-(sp)
	move.l	d0,d3			; the bytes
	IFD	CCMESS
	move.l	a0,-(sp)
	lea	ccm_z+16,a0
	adda.w	ccm_wer,a0
	add.l	d0,(a0)
	move.l	(sp)+,a0
	ENDC
cca_seg:
	move.w	cc_seg,d0
	bsr	cc_grenzen		; d1 = start, d4 = end of segment d0
	move.l	cc_next,d0
	beq.b	cca_0			; 0: its start
	move.l	d0,d1
cca_0:	move.l	d1,d2
	add.l	d3,d2			; behind it
	cmp.l	d4,d2
	bls.b	cca_1
	; ---- it does not fit: the next segment ----
	clr.l	cc_next
	move.w	cc_seg,d0
	addq.w	#1,d0
	cmp.w	cc_n_st,d0
	bls.b	cca_next
	bsr	cc_runde		; behind the last: d0 = where the next round starts
cca_next:
	move.w	d0,cc_seg
	bra.b	cca_seg
cca_1:
	; ---- a block in the way that was found again in this round: one
	; piece more instead, if there may be one, and on there; the block
	; stays (by use: the pool grows only for what is used) ----
	lea	st_cdir,a1
	moveq	#CC_N-1,d0
cca_hit:
	tst.l	CE_ADR(a1)
	beq.b	cca_hit_n
	tst.b	CE_HIT(a1)
	beq.b	cca_hit_n
	cmp.l	CE_END(a1),d1
	bcc.b	cca_hit_n		; it ends before d1
	cmp.l	CE_SETS(a1),d2
	bls.b	cca_hit_n		; it starts behind d2
	movem.l	d1-d2,-(sp)
	bsr	cc_wachsen		; Z: d0.w = the new piece
	movem.l	(sp)+,d1-d2		; (movem keeps the flags)
	bne.b	cca_frei		; no piece: it goes after all
	clr.l	cc_next
	bra	cca_next
cca_hit_n:
	lea	CE_SIZE(a1),a1
	dbf	d0,cca_hit
cca_frei:
	move.l	d2,cc_next
	movem.l	(sp)+,d3-d4
	; ---- push out what lies in [d1, d2); a free entry to a4 ----
	lea	st_cdir,a1
	sub.l	a4,a4
	moveq	#CC_N-1,d0
cca_ev:
	tst.l	CE_ADR(a1)
	beq.b	cca_ev_frei
	cmp.l	CE_END(a1),d1
	bcc.b	cca_ev_next		; it ends before d1
	cmp.l	CE_SETS(a1),d2
	bls.b	cca_ev_next		; it starts behind d2
	bsr	cc_raus			; overlaps: out
cca_ev_frei:
	cmpa.w	#0,a4
	bne.b	cca_ev_next
	move.l	a1,a4
cca_ev_next:
	lea	CE_SIZE(a1),a1
	dbf	d0,cca_ev
	cmpa.w	#0,a4
	bne.b	cca_room
	; the directory is full: the hand takes an entry in turn
	move.w	cc_hand,d0
	addq.w	#1,d0
	and.w	#CC_N-1,d0
	move.w	d0,cc_hand
	mulu.w	#CE_SIZE,d0
	lea	st_cdir,a4
	add.l	d0,a4
	tst.l	CE_ADR(a4)
	beq.b	cca_room
	exg	a1,a4
	bsr	cc_raus			; the hand's entry: out
	exg	a1,a4
cca_room:
	sf	CE_HIT(a4)
	move.l	d1,CE_SETS(a4)
	move.l	d2,CE_END(a4)
	clr.l	CE_ADR(a4)		; found only once filled
	rts

; cc_raus -- entry a1 leaves the directory, its room is overwritten.  A
; block found again in this round counts for cc_runde (cc_treffer).
; Keeps all registers.
cc_raus:
	tst.b	CE_HIT(a1)
	beq.b	ccr_0
	addq.w	#1,cc_treffer
ccr_0:
	IFD	CCMESS
	movem.l	d0/a0,-(sp)
	move.l	CE_END(a1),d0
	sub.l	CE_SETS(a1),d0
	lea	ccm_ev,a0
	tst.b	CE_HIT(a1)
	beq.b	ccmr_0
	addq.l	#8,a0
ccmr_0:	addq.l	#1,(a0)+
	add.l	d0,(a0)
	move.w	ccm_hpos,d0
	addq.w	#1,d0
	and.w	#CCM_HN-1,d0
	move.w	d0,ccm_hpos
	mulu.w	#12,d0
	lea	ccm_hist,a0
	add.l	d0,a0
	move.l	CE_ADR(a1),(a0)+
	move.l	CE_D7(a1),(a0)+
	move.w	CE_PLANES(a1),(a0)+
	move.w	CE_WIDTH(a1),(a0)+
	movem.l	(sp)+,d0/a0
	ENDC
	bsr	cc_unlink
	clr.l	CE_ADR(a1)
	rts

; cc_link -- A: entry a4 (CE_ADR set) into the chain of its address.
; cc_unlink -- entry a1 (CE_ADR still set) out of its chain.  Both keep
; all registers.
cc_link:
	movem.l	d0-d1/a1,-(sp)
	move.l	CE_ADR(a4),d0
	CC_HASH	d0,d1
	lea	cc_hash,a1
	add.w	d0,a1
	move.l	(a1),CE_NEXT(a4)
	move.l	a4,(a1)
	movem.l	(sp)+,d0-d1/a1
	rts
cc_unlink:
	movem.l	d0-d1/a0/a2,-(sp)
	move.l	CE_ADR(a1),d0
	CC_HASH	d0,d1
	lea	cc_hash,a0
	add.w	d0,a0			; a0: the link that may point to it
ccu_l:	move.l	(a0),d0
	beq.b	ccu_x			; not in it (never)
	move.l	d0,a2
	cmpa.l	a2,a1
	beq.b	ccu_da
	lea	CE_NEXT(a2),a0
	bra.b	ccu_l
ccu_da:	move.l	CE_NEXT(a1),(a0)
	clr.l	CE_NEXT(a1)
ccu_x:	movem.l	(sp)+,d0-d1/a0/a2
	rts

; cc_runde -- the ring has gone round its last segment: its size follows
; what is used (user, 2026-11-19: by use, not by creation).  Pieces are
; taken in cc_alloc, when a block in use is in the way.  A round in which
; no block in use had to go (cc_treffer counts those, when no piece could
; be had) gives the last piece back, unless a block in it was found again
; in this round; then the next round starts at segment 0.  Every entry's
; CE_HIT is cleared for the next round, so a block counts only while it
; is used (a clock: one round of the ring).
; **St_cache_take's entries keep two rounds** (2026-12-13, user: "Los"):
; their CE_HIT goes $FF -> 1 -> 0, so a zoom result found in the round
; before still makes cc_alloc take a piece instead of pushing it out.  In a
; long imps' fight (Hatari STE, six runs with shifted clicks, 05c) 15 of 90
; fills rebuilt a key pushed out lately with the same content (6 row
; conversions at about 0.47 M cycles each, 9 shapes); none had been found
; in the round it was pushed out in.  A hit still needs the same content
; (finding 271); only the time an entry stays changes.
; One-off blocks (the layout picture drawn once per map, 46 KB, measured
; 2026-11-19) only pass through and no longer make it grow.
;   OUT: d0.w = the segment the next round starts in.  Changes d1-d2/a1,
;        keeps a0.
cc_runde:
	move.l	a0,-(sp)
	IFD	CCMESS
	addq.l	#1,ccm_wrap
	ENDC
	tst.w	cc_treffer
	bne.b	ccrd_0			; used blocks went (no piece): keep all
	move.w	cc_n_st,d0
	beq.b	ccrd_0			; no piece to give
	move.l	d4,-(sp)
	bsr	cc_grenzen		; d1 = start, d4 = end of the last piece
	lea	st_cdir,a1
	moveq	#CC_N-1,d2
ccrd_l:	tst.l	CE_ADR(a1)
	beq.b	ccrd_w
	tst.b	CE_HIT(a1)
	beq.b	ccrd_w
	cmp.l	CE_SETS(a1),d1
	bhi.b	ccrd_w			; it lies before the piece
	cmp.l	CE_SETS(a1),d4
	bhi.b	ccrd_hat		; in the piece and used: it stays
ccrd_w:	lea	CE_SIZE(a1),a1
	dbf	d2,ccrd_l
	move.l	(sp)+,d4
	bsr	cc_stueck_weg
	IFD	CCMESS
	addq.l	#1,ccm_shrink
	ENDC
	bra.b	ccrd_0
ccrd_hat:
	move.l	(sp)+,d4
ccrd_0:	moveq	#0,d0			; from the start
ccrd_neu:
	clr.w	cc_treffer
	lea	st_cdir,a1
	moveq	#CC_N-1,d2
ccrd_c:	cmp.w	#CC_TAG_MIN,CE_PLANES(a1)
	bcc.b	ccrd_zwei
	sf	CE_HIT(a1)
	bra.b	ccrd_cw
ccrd_zwei:
	move.b	CE_HIT(a1),d1		; St_cache_take's: two rounds, $FF -> 1 -> 0
	lsr.b	#7,d1
	move.b	d1,CE_HIT(a1)
ccrd_cw:
	lea	CE_SIZE(a1),a1
	dbf	d2,ccrd_c
	move.l	(sp)+,a0
	rts

	IFD	CCMESS
; ccm_zurueck -- measuring: a miss; was its key pushed out lately?  IN a0,
; d0.l = D7 field, d1.w = planes field, d2.w = width field.  Keeps all.
ccm_zurueck:
	movem.l	d3/a1,-(sp)
	lea	ccm_hist,a1
	move.w	#CCM_HN-1,d3
ccmz_l:	cmpa.l	(a1),a0
	bne.b	ccmz_n
	cmp.l	4(a1),d0
	bne.b	ccmz_n
	cmp.w	8(a1),d1
	bne.b	ccmz_n
	cmp.w	10(a1),d2
	bne.b	ccmz_n
	clr.l	(a1)
	CCM	20
	bra.b	ccmz_x
ccmz_n:	lea	12(a1),a1
	dbf	d3,ccmz_l
ccmz_x:	movem.l	(sp)+,d3/a1
	rts
CCM_HN		= 256
	ENDC

	IFD	POOLCHECK
; pchk_zwilling -- measuring: before a full compare of entry a4, is there
; another entry with the same source address and length whose source was
; found equal in this epoch?  Counts (4(sp)): +0 compares, +4 their bytes,
; +8 such twins, +12 their bytes.  Pops its argument; keeps all registers.
pchk_zwilling:
	movem.l	d0-d2/a1-a2,-(sp)
	move.l	5*4+4(sp),a2		; the counters
	move.l	CE_RES(a4),d1
	sub.l	CE_SRC(a4),d1		; source bytes
	addq.l	#1,(a2)
	add.l	d1,4(a2)
	move.l	CE_ADR(a4),d0
	CC_HASH	d0,d2
	lea	cc_hash,a1
	move.l	0(a1,d0.w),d0
pz_l:	beq.b	pz_x
	move.l	d0,a1
	cmpa.l	a1,a4
	beq.b	pz_n
	move.l	CE_ADR(a1),d0
	cmp.l	CE_ADR(a4),d0
	bne.b	pz_n
	move.l	CE_RES(a1),d0
	sub.l	CE_SRC(a1),d0
	cmp.l	d1,d0
	bne.b	pz_n
	move.l	CE_SEEN(a1),d0
	cmp.l	cc_epoch,d0
	bne.b	pz_n
	addq.l	#1,8(a2)
	add.l	d1,12(a2)
	bra.b	pz_x
pz_n:	move.l	CE_NEXT(a1),d0
	bra.b	pz_l
pz_x:	movem.l	(sp)+,d0-d2/a1-a2
	move.l	(sp)+,(sp)		; the return over the argument
	rts
	ENDC

; cc_epoche -- C: cc_epoch counts on when a frame, a fade or new data came
; since the last call: Frame_stamp less VBL_counter (Bibliothek_vbl bumps
; both, so the rest are Schirmwechsel, Set_fade, Palette_anfang) or
; Data_change_count.  The VBLs alone do not count: a combat frame takes
; about three, and the zoom asks for the same rows in each (first try with
; them: 1 C hit of 355 in St_cache_take).  The pair is read again if a VBL
; came between.  All registers are preserved.
cc_epoche:
	movem.l	d0-d1,-(sp)
cce_l:	move.w	VBL_counter,d1
	move.w	Frame_stamp,d0
	cmp.w	VBL_counter,d1
	bne.b	cce_l			; a VBL between the two
	sub.w	d1,d0
	swap	d0
	move.w	Data_change_count,d0
	cmp.l	cc_ep_stand,d0
	beq.b	cce_x
	move.l	d0,cc_ep_stand
	addq.l	#1,cc_epoch
cce_x:	movem.l	(sp)+,d0-d1
	rts

; cc_grenzen -- segment d0.w of the pool: d1 = its start, d4 = its end.
; Changes nothing else.
cc_grenzen:
	tst.w	d0
	bne.b	ccg_stueck
	move.l	#st_cpool,d1
	move.l	#st_cpool+CC_BASE,d4
	rts
ccg_stueck:
	move.l	a0,-(sp)
	lea	cc_stuecke-4,a0
	move.w	d0,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	0(a0,d1.w),d1
	move.l	d1,d4
	add.l	#CC_STUECK,d4
	move.l	(sp)+,a0
	rts

; cc_wachsen -- one more piece for the pool, if there may be one: fewer
; than CC_STUECKE, not in an interrupt (GEMDOS), and the largest free block
; keeps MEM_RESERVE behind it; for that the oldest revisit items go first,
; kept file blocks and parks (Mem_make_room in MEMORY.S, E44).  OUT: Z set and d0.w = its
; segment number; else Z clear.  Changes d0-d2/a1.
cc_wachsen:
	move.w	cc_n_st,d0
	cmp.w	#CC_STUECKE,d0
	bcc	ccw_nein
	move.w	sr,d0
	and.w	#$0700,d0
	cmp.w	#$0300,d0
	bhi.b	ccw_nein		; an interrupt: no GEMDOS
	move.l	#CC_STUECK,d0		; the piece, beyond the reserve
	moveq	#3,d1			; its mode: TT-RAM first (Malloc on TOS 1.0x)
	jsr	Mem_make_room		; MEMORY.S, E44; Z: no room
	beq.b	ccw_nein
	move.l	#CC_STUECK,d0
	moveq	#3,d1
	jsr	Mxalloc_or_Malloc
	tst.l	d0
	beq.b	ccw_nein
	lea	cc_stuecke,a1
	move.w	cc_n_st,d1
	add.w	d1,d1
	add.w	d1,d1
	move.l	d0,0(a1,d1.w)
	addq.w	#1,cc_n_st
	moveq	#0,d0
	IFD	CCMESS
	addq.l	#1,ccm_grow
	ENDC
	move.w	cc_n_st,d0		; its number; not 0, so test it apart
	cmp.w	d0,d0			; Z
	rts
ccw_nein:
	moveq	#1,d0			; not Z
	rts

; cc_stueck_weg -- the last piece of the pool back to TOS; the blocks in it
; leave the directory, and a ring standing in it starts again at segment 0.
; OUT: d0.l = 1 if a piece went, 0 (Z) if there was none.  Changes d1-d2/a0-a1.
cc_stueck_weg:
	move.w	cc_n_st,d0
	beq.b	csw_nix
	bsr	cc_grenzen		; d1 = start, d4 = end: d4 is saved here
	move.l	d4,-(sp)
	lea	st_cdir,a1
	moveq	#CC_N-1,d2
csw_l:	tst.l	CE_ADR(a1)
	beq.b	csw_w
	cmp.l	CE_SETS(a1),d1
	bhi.b	csw_w			; it starts before the piece
	cmp.l	CE_SETS(a1),d4
	bls.b	csw_w			; or behind it
	bsr	cc_unlink
	clr.l	CE_ADR(a1)		; in the piece: out
csw_w:	lea	CE_SIZE(a1),a1
	dbf	d2,csw_l
	move.l	(sp)+,d4
	move.w	cc_seg,d0
	cmp.w	cc_n_st,d0
	bne.b	csw_frei
	clr.w	cc_seg			; the ring stood in it
	clr.l	cc_next
csw_frei:
	subq.w	#1,cc_n_st
	move.l	d1,-(sp)
	move.w	#Mfree,-(sp)
	Gemdos
	addq.l	#6,sp
	moveq	#1,d0
	rts
csw_nix:
	moveq	#0,d0
	rts

; ***************************************************************************
; St_speicher_abgeben -- MEM_FULL_HOOK (vorspann.i): Speicher_holen got no
; memory, after every revisit item went back, kept blocks and parks
; (Mem_alt_weg, E44).  Gives back one working cache's memory a call: the
; last piece of the central cache, then one of the 3D renderer's wall forms
; (E33, D3_tex_give: the last form made; never inside a frame).  The cache before the forms: it grows again by itself,
; while a form given back is not made again before the map's lists change.
; Last the copies of the running 3D map (sab_weg, given back, not parked):
; the next 3D frame makes them again.  Without this step a 2 MB STE with
; MUSIC=OFF ran out of memory at the imps' combat on map 449 while 216 KB
; of copies stood (Hatari, 2026-12-05).  Never the BSS.
;   IN : d2.l = the length asked for (not used: what one piece gives back is
;        not known before, as TOS places blocks itself; Speicher_holen calls
;        again until it gets its memory or d0 = 0).
;   OUT: d0.l = 0 if nothing was left to give, else 1.
;   All other registers are preserved.  It never asks the memory list.
; ***************************************************************************
St_speicher_abgeben:
	bsr.b	ssa_caches		; d0 = 1: a cache gave something
	bne.b	ssa_rts
	tst.l	sab_block
	beq.b	ssa_rts			; no copies: d0 = 0
	movem.l	d1-d7/a0-a6,-(sp)
	sf	d7			; given back, not parked
	bsr	sab_weg
	movem.l	(sp)+,d1-d7/a0-a6
	moveq	#1,d0
ssa_rts:
	rts

; ssa_caches -- the working caches only (St_speicher_abgeben without the
; copies), for sab_malloc, which makes the copies.  IN, OUT and registers
; as St_speicher_abgeben.
ssa_caches:
	movem.l	d1-d7/a0-a6,-(sp)
	bsr	cc_stueck_weg		; d0 = 1: a piece went
	bne.b	ssa_aus
	move.l	4(sp),d2		; the length asked for
	jsr	D3_tex_give		; E33: one form of the renderer, d0 = 0: none
ssa_aus:
	movem.l	(sp)+,d1-d7/a0-a6
	rts

; ***************************************************************************
; St_cache_take -- the central cache for another user in our layer (T118:
; offered to the ST monster zoom in COMBAT_SUP.S, which converts the same
; source rows again in every frame).  A result computed from a source is
; kept in the pool and found again while the key and the source are the
; same; the source is compared in full on every call (finding 271), so
; whatever wrote it in between, the result holds.
;   IN : a0 = source (even), d0.w = its bytes (even, 2..CC_SRC_MAX),
;        d1.w = result bytes (even, 2..CC_RES_MAX), d2.l = the caller's key
;        (all that decides the result besides the source), d3.w = the
;        caller's tag (CC_TAG_*, >= $100: never the planes of a block),
;        a1 = the caller's converter.
;   OUT: d0.l = 0, Z: a3 = the result, d1 bytes.  It holds until the next
;        call of the cache (St_cache_take, St_block_cache, Quelle_aufweiten),
;        so take it and draw before calling Put_unmasked_block & co.
;        d0.l = -1, N: not cached (too big, bad call, NO_BLOCKCACHE); the
;        caller goes its own way.  All other registers stay.
;   The converter is called on a miss with a3 = the room for the result and
;   d1-d7/a0-a2/a4-a6 as the caller passed them (d0 undefined); it writes
;   the d1 bytes and may destroy all registers.
;   BLOCKCHECK: on a hit the converter runs into bchk_buf as well, and the
;   longs that differ are counted with the blocks' (bchk_hits, bchk_diffs).
; ***************************************************************************
St_cache_take:
	movem.l	d1-d7/a0-a2/a4-a6,-(sp)
	IFD	CCMESS
	move.w	#48,ccm_wer
	ENDC
	IFD	NO_BLOCKCACHE
	bra	sct_no
	ELSE
	; ---- a fitting call? ----
	cmp.w	#CC_TAG_MIN,d3
	bcs	sct_no
	move.w	d0,d4
	or.w	d1,d4
	btst	#0,d4
	bne	sct_no			; odd
	move.w	d0,d4
	subq.w	#2,d4
	cmp.w	#CC_SRC_MAX-2,d4
	bhi	sct_no			; 0, or too big (unsigned)
	move.w	d1,d4
	subq.w	#2,d4
	cmp.w	#CC_RES_MAX-2,d4
	bhi	sct_no
	; ---- find it by its key, in its hash chain (A) ----
	bsr	cc_epoche		; C: cc_epoch up to date
	move.l	a0,d4
	CC_HASH	d4,d5
	lea	cc_hash,a4
	move.l	0(a4,d4.w),d4
sct_find:
	beq	sct_alloc		; the end of the chain
	move.l	d4,a4
	cmpa.l	CE_ADR(a4),a0
	beq.b	sct_key
sct_next:
	move.l	CE_NEXT(a4),d4
	bra.b	sct_find
sct_key:
	cmp.w	CE_PLANES(a4),d3
	bne.b	sct_next
	cmp.l	CE_D7(a4),d2
	bne.b	sct_next
	cmp.w	CE_WIDTH(a4),d0
	bne.b	sct_next
	cmp.w	CE_BLOCKS(a4),d1
	bne.b	sct_next
	; ---- the same source, in full (finding 271); C: not again in the
	; epoch it was found equal in ----
	IFD	POOLCHECK
	sf	pchk_wc
	ENDC
	move.l	cc_epoch,d4
	cmp.l	CE_SEEN(a4),d4
	beq.b	sct_c
	; ---- its twin found equal in this epoch, neither filled since ----
	move.l	CE_TWIN(a4),d5
	beq.b	sct_vgl
	move.l	d5,a5
	move.l	CE_FILL(a5),d5
	cmp.l	CE_TWFILL(a4),d5
	bne.b	sct_vgl
	cmp.l	CE_SEEN(a5),d4
	bne.b	sct_vgl
	IFD	POOLCHECK
	addq.l	#1,pchk_w
	st	pchk_wc			; compare anyway, count a difference
	bra.b	sct_vgl
	ELSE
	move.l	d4,CE_SEEN(a4)
	bra.b	sct_hit
	ENDC
sct_c:
	IFD	POOLCHECK
	addq.l	#1,pchk_t
	st	pchk_wc			; compare anyway, count a difference
	ELSE
	bra.b	sct_hit
	ENDC
sct_vgl:
	IFD	POOLCHECK
	pea	pchk_zt
	bsr	pchk_zwilling
	ENDC
	move.l	a0,a5
	move.l	CE_SRC(a4),a3
	move.w	d0,d4
	lsr.w	#2,d4
	subq.w	#1,d4
	bmi.b	sct_cmpw
sct_cmpl:
	cmpm.l	(a5)+,(a3)+
	dbne	d4,sct_cmpl
	bne	sct_anders		; same key, same room: build it anew there
sct_cmpw:
	btst	#1,d0
	beq.b	sct_gleich
	cmpm.w	(a5)+,(a3)+
	bne	sct_anders
sct_gleich:
	move.l	cc_epoch,CE_SEEN(a4)
	bsr	sct_zwilling
sct_hit:
	st	CE_HIT(a4)
	CCM	0
	IFD	BLOCKCHECK
	addq.l	#1,bchk_hits
	lea	bchk_buf,a3
	bsr	sct_call
	lea	bchk_buf,a5
	move.l	CE_RES(a4),a3
	move.w	2(sp),d4		; d1 as passed: the result bytes
	lsr.w	#1,d4
	subq.w	#1,d4
sct_chk:
	cmpm.w	(a5)+,(a3)+
	beq.b	sct_chk1
	addq.l	#1,bchk_diffs
sct_chk1:
	dbf	d4,sct_chk
	ENDC
	bra	sct_ja
sct_anders:
	IFD	POOLCHECK
	tst.b	pchk_wc
	beq.b	sct_an_x
	addq.l	#1,pchk_td		; C would have kept a wrong result
sct_an_x:
	ENDC
	bra	sct_fill
	; ---- a new result: its room behind the last block ----
sct_alloc:
	IFD	CCMESS
	movem.l	d0-d2,-(sp)
	exg	d0,d2			; D7 field: the key; width field: source bytes
	move.w	d3,d1			; planes field: the tag
	bsr	ccm_zurueck
	movem.l	(sp)+,d0-d2
	ENDC
	CCM	8
	moveq	#0,d4
	move.w	d0,d4
	moveq	#0,d5
	move.w	d1,d5
	move.l	d4,d0
	add.l	d5,d0			; source copy and result
	bsr	cc_alloc		; destroys d0-d2, a1
	move.l	CE_SETS(a4),d0		; no sets: the copy comes first
	move.l	d0,CE_SRC(a4)
	add.l	d4,d0
	move.l	d0,CE_RES(a4)
	movem.l	(sp),d1-d2		; as passed
	move.w	d4,d0
	; ---- build: key, source copy, result ----
sct_fill:
	CCM	12
	sf	CE_HIT(a4)
	tst.l	CE_ADR(a4)
	bne.b	sct_f_drin		; built anew in its room: in its chain already
	move.l	a0,CE_ADR(a4)
	bsr	cc_link
sct_f_drin:
	move.l	cc_epoch,CE_SEEN(a4)	; C: the copy is the source now
	addq.l	#1,cc_fills
	move.l	cc_fills,CE_FILL(a4)	; a new copy: twins of the old one go
	clr.l	CE_TWIN(a4)
	move.l	d2,CE_D7(a4)
	move.w	d3,CE_PLANES(a4)
	move.w	d0,CE_WIDTH(a4)
	move.w	d1,CE_BLOCKS(a4)
	move.l	a0,a5
	move.l	CE_SRC(a4),a3
	move.w	d0,d4
	lsr.w	#2,d4
	subq.w	#1,d4
	bmi.b	sct_cpyw
sct_cpyl:
	move.l	(a5)+,(a3)+
	dbf	d4,sct_cpyl
sct_cpyw:
	btst	#1,d0
	beq.b	sct_cpyd
	move.w	(a5)+,(a3)+
sct_cpyd:
	bsr	sct_zwilling
	move.l	CE_RES(a4),a3
	bsr	sct_call
sct_ja:
	move.l	CE_RES(a4),a3
	moveq	#0,d0			; Z: a3 holds the result
	bra.b	sct_aus
	ENDC	; NO_BLOCKCACHE
sct_no:
	moveq	#-1,d0			; N: not cached
sct_aus:
	movem.l	(sp)+,d1-d7/a0-a2/a4-a6
	tst.l	d0
	rts

	IFND	NO_BLOCKCACHE
; sct_zwilling -- entry a4 (St_cache_take's) was found equal or filled in
; this epoch: a twin for it, another entry of St_cache_take with the same
; source address and length found equal in this epoch; both are linked to
; each other.  Keeps all registers.
sct_zwilling:
	movem.l	d0-d2/a1,-(sp)
	move.l	CE_RES(a4),d1
	sub.l	CE_SRC(a4),d1		; its source bytes
	move.l	CE_ADR(a4),d0
	CC_HASH	d0,d2
	lea	cc_hash,a1
	move.l	0(a1,d0.w),d0
szw_l:	beq.b	szw_x
	move.l	d0,a1
	cmpa.l	a1,a4
	beq.b	szw_n
	move.l	CE_ADR(a1),d0
	cmp.l	CE_ADR(a4),d0
	bne.b	szw_n
	cmp.w	#CC_TAG_MIN,CE_PLANES(a1)
	bcs.b	szw_n			; a block of sbc_slot
	move.l	CE_RES(a1),d0
	sub.l	CE_SRC(a1),d0
	cmp.l	d1,d0
	bne.b	szw_n
	move.l	CE_SEEN(a1),d0
	cmp.l	cc_epoch,d0
	bne.b	szw_n
	move.l	a1,CE_TWIN(a4)
	move.l	CE_FILL(a1),CE_TWFILL(a4)
	move.l	a4,CE_TWIN(a1)
	move.l	CE_FILL(a4),CE_TWFILL(a1)
	bra.b	szw_x
szw_n:	move.l	CE_NEXT(a1),d0
	bra.b	szw_l
szw_x:	movem.l	(sp)+,d0-d2/a1
	rts

; sct_call -- the caller's converter into a3, with the caller's registers.
; Keeps a4.
sct_call:
	move.l	a4,-(sp)
	move.l	a3,-(sp)
	movem.l	3*4(sp),d1-d7/a0-a2/a4-a6 ; as passed (a3, a4, return above)
	move.l	(sp)+,a3
	jsr	(a1)
	move.l	(sp)+,a4
	rts
	ENDC

; sbc_convert -- the lines of a block into a buffer, gapless (d3*8 bytes a
; line), with the sets in sbc_now.  IN: a0 = source, a1 = buffer, d3..d7 as
; sbc_slot.  Destroys d0-d2, a0-a3.
sbc_convert:
	move.l	a0,a3
	lea	sbc_now,a0
	move.w	d5,d2
	mulu.w	d6,d2
	add.w	d2,d2			; next source line: d5 plane lines
	move.w	d3,d1
	lsl.w	#3,d1			; next buffer line
	move.w	d7,d0
sbc_czeile:
	move.l	(a0),a2
	addq.l	#6,a0
	lea	ST_TAB2(a2),a2
	bsr	St_zeile_amiga
	add.w	d2,a3
	add.w	d1,a1
	dbf	d0,sbc_czeile
	rts

