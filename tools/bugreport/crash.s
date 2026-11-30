; crash.s -- test helper: a bus error in user mode (low memory is protected)
	SECTION	text,code
	move.l	#$11111111,d1
	move.l	#$22222222,a3
	move.l	$8.w,d0
	clr.w	-(sp)
	trap	#1
