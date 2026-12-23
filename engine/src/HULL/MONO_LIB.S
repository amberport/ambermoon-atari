; HULL/MONO_LIB.S -- ENGINEMO.TOS, the SM124 in ST high: the ST's drawing library in layout M
;
; engine.s takes this file in place of ST_LIB.S under ZIEL_MONO (main
; f25f047; E48, docs/12a section 10).  The drawing library is ST_LIB.S;
; where the layout differs it asks ZIEL_MONO in a block of its own or takes
; the layout's constants (ST_HALB, ST_SCHRITT, ST_GRUPPE).  Behind it the
; mono target's own parts.
; ***************************************************************************

	INCLUDE	"src/HULL/ST_LIB.S"
	SECTION	Program,code
	INCLUDE	"src/HULL/MONO_SETS.S"	; colours to values and 2x2 patterns
	INCLUDE	"src/HULL/MONO_DRAW.S"	; masks, fills, rows in layout M
	INCLUDE	"src/HULL/MONO_FLOOR.S"	; floor, ceiling and sky of the 3D view
	INCLUDE	"src/HULL/MONO_LEAVES.S"	; LIBRARY.S's layout leaves (LAYOUT_LEAF)
