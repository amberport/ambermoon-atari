; amiga_tt.i -- constants of the TT build (-DZIEL_TT=1, AMIGA_TT.S): the
; fantasy intro (FANTSYTT.TOS), the intro (INTROTT.TOS), the extro
; (EXTROTT.TOS).  Included by amiga_vorspann.i and fantasy/fee_vorspann.i;
; needs FALCON_ZEILE from there.
EsetShift	equ	80		; XBIOS: TT shifter mode, returns the old
EgetShift	equ	81
EsetPalette	equ	84		; XBIOS: TT colours (start, count, address)
EgetPalette	equ	85
TT_LOW		equ	$0700		; 320 x 480, 256 colours (mode bits 10-8)
TT_HIGH		equ	$0600		; 1280 x 960 mono: no colours there
TT_MODUS	equ	$0700		; the mode bits
TT_PAL		equ	$FFFF8400	; 256 words $0RGB
TT_ZEILEN	equ	480		; TT low shows 480 lines, none doubled
TT_BILD		equ	TT_ZEILEN*FALCON_ZEILE	; one picture
TT_ROLL		equ	16		; lines a VBL copies besides the marks
