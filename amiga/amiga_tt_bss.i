; amiga_tt_bss.i -- variables of AMIGA_TT.S (the TT builds only).  No
; SECTION: stands in the BSS of the program that includes it.
Tt_vorn:		ds.l	1	; the shown picture, line 0 of its 480
Tt_hinten:		ds.l	1	; the other one
Tt_quelle:		ds.l	1	; the source the shown picture copies (0: none)
	IFD	TT_ZAEHLEN
Tt_ganz_zahl:		ds.l	1	; whole copies
Tt_band_zeilen:		ds.l	1	; lines copied into the shown picture
	ENDC
Tt_oben:		ds.w	1	; marked: first line ($7FFF: none)
Tt_unten:		ds.w	1	; behind the last
Tt_oben_vorher:		ds.w	1	; the marks of the VBL before
Tt_unten_vorher:	ds.w	1
Tt_roll:		ds.w	1	; the next of the TT_ROLL lines
Alte_tt_farben:		ds.w	256	; the desktop's colours
	even
Tt_speicher:		ds.b	2*TT_BILD+256	; the two pictures (ST-RAM)
