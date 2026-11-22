#!/usr/bin/env python3
"""am2cpu_3d.py -- the 3D renderer's entries and names in Thalion's AM2_CPU.

Falcon Tempo's file (E31, user 2026-11-16: one 3D renderer with one owner;
cut out of main's tools/am2cpu_code.py, which reads these tables and merges
them into its own).  Only data, no code: am2cpu_code.py does the work and
its checks, am2cpu_places.py moves the places to other game versions.

The rule (E31 phase 2, user 2026-11-18): where we touch one of Thalion's
AM2_CPU routines, ours replaces it whole and takes its name; Thalion's piece
is emitted unchanged under <name>_thalion, the way back and the other half
of D3CHECK.  No byte of Thalion's code is changed (EINGRIFFE stays empty).
Ours uses Thalion's pieces only at the entries named below.

Places are 1.20 offsets, (hunk, offset).
"""

# DEVIATION (goal 1), docs/17-deviations.md D8, D9, D12: our put_dpoly,
# draw_zoomshape, Draw_ceiling and Draw_floor (D3_WALLS.S, D3_ZOOM.S,
# D3_FLOOR.S) carry Thalion's names; Thalion's pieces get these instead.
UMBENENNEN = {
    "put_dpoly": "put_dpoly_thalion",
    "draw_zoomshape": "draw_zoomshape_thalion",
    "Draw_ceiling": "Draw_ceiling_thalion",
}

# Entries inside a piece: (hunk, offset) -> name.
EINSPRUENGE = {
    # Draw_ceiling sets its values and jumps into Draw_floor: the second
    # entry of that piece.
    (0, 0x2A774): "Draw_floor_thalion",
    # put_dpoly: Thalion's column loops, opaque (D8's loops stand in its
    # place; named for the map) and see-through (our put_dpoly goes on
    # there), D3_WALLS.S.
    (0, 0x29B56): "put_dpoly_opaque",
    (0, 0x29D1E): "put_dpoly_seethru",
    # put_dpoly: the three subroutines of its head, each ending in rts; our
    # put_dpoly calls them, and so does the floor behind the walls (E16 step
    # 3, D9; contracts in docs/02 "put_dpoly").
    #   project:   a0 = dpoly_koos3d -> x, top, bottom of both ends at
    #              9:$0E6D8, and the four flags "outside cy1/cy2".
    #   nearclip:  a0 = dpoly_koos3d, cuts the edge at z = 0;
    #              d0 = 0 visible, -1 both ends behind the viewer.
    #   edges:     from 9:$0E6D8 the top and bottom row per column into
    #              9:$0E6E8, cut at cx1/cx2.  Saves no register.
    (0, 0x29E72): "put_dpoly_project",
    (0, 0x29F20): "put_dpoly_nearclip",
    (0, 0x29F7C): "put_dpoly_edges",
    # draw_zoomshape: an object smaller than its source, from behind the
    # head's last branch to its rts (our draw_zoomshape goes on there); the
    # subroutine of the step tables (ours calls it for an enlarged object).
    (0, 0x2A13E): "draw_zoomshape_small",
    (0, 0x2A608): "draw_zoomshape_steps",
    # draw_zoomshape: Thalion's horizontal scaling of an enlarged object and
    # the vertical copy behind its call, the places of our Zoom_columns and
    # Zoom_copy (D3_ZOOM.S, D12; named for the map).
    (0, 0x2A2C8): "draw_zoomshape_hscale",
    (0, 0x2A3CE): "draw_zoomshape_hdone",
    # Draw_floor: Thalion's texel loop behind "movea.l MPB_ptr,a3", the
    # place of ours (D3_FLOOR.S, D9; named for the map).
    (0, 0x2A8EA): "Floor_texels_thalion",
}

# Hooks: an instruction of 6 bytes becomes "jmp <ours>".  None since E31
# phase 2: ours replaces Thalion's routines by name (UMBENENNEN).
EINGRIFFE = {
}
