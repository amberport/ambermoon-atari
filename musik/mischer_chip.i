; mischer_chip.i -- the DMA ring of the mixer (MISCHER.S, MS_RING) for the intros; no SECTION, include it where memory is ST-RAM (DMA reads nothing else). The engine takes a block from Mxalloc mode 0 instead (MUSIK_SUP.S).
	even
Musik_ring:
	ds.b	MUSIK_RING_B
	even
