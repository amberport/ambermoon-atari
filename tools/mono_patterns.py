#!/usr/bin/env python3
"""
mono_patterns.py -- the SM124's hand patterns (ENGINEMO.TOS, docs/12a 10)

The mono build shows each of Thalion's colours as a 2x2 pattern, computed
from its brightness when a palette is set (MONO_SETS.S).  The hand lines in
tools/mono_patterns.txt replace that pattern for one colour of one palette,
or of every palette.  `st_palettes.py build` appends them behind the
entries of STPAL.DAT (DEVIATION (goal 2) D1): "MON1", .w entries, .w 32,
then one row of 32 bytes per entry, colour -> pattern, $FF for the
computed one.  The colour ST reads no further than its entries; ENGINEMO
takes a row only for a palette exactly as the file holds it (full light).
Without an active line nothing is appended and STPAL.DAT stays as it was.

    mono_patterns.py check      read the file and list the active lines
"""
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PATH = os.path.join(HERE, "mono_patterns.txt")
MAGIC = b"MON1"
ROW = 32                # STM_ZEILE in ST_SETS.S


def read(path=PATH):
    """name -> {colour: pattern}; name is as in st_palettes.txt, or "all"."""
    hand = {}
    if not os.path.exists(path):
        return hand
    for nr, line in enumerate(open(path), 1):
        t = line.split("#")[0].split()
        if not t:
            continue
        where = "%s:%d" % (os.path.basename(path), nr)
        try:
            if t[0] in ("pal", "combat"):
                name, rest = "%s %d" % (t[0], int(t[1])), t[2:]
            else:
                name, rest = t[0], t[1:]
            kind, c, p = rest
            c, p = int(c), int(p)
            if kind != "pattern" or not 1 <= c <= 31 or not 0 <= p <= 15:
                raise ValueError
        except ValueError:
            raise SystemExit("mono_patterns: %s: not understood: %s" % (where, line.strip()))
        if c in hand.setdefault(name, {}):
            raise SystemExit("mono_patterns: %s: colour %d of %s twice" % (where, c, name))
        hand[name][c] = p
    return hand


def section(es, names, path=PATH):
    """The bytes behind the entries es (st_palettes.entries) of STPAL.DAT;
    b"" without an active line.  names: the palette names of the game."""
    hand = read(path)
    if not hand:
        return b""
    unknown = set(hand) - set(names) - {"all"}
    if unknown:
        raise SystemExit("mono_patterns: %s names palettes the game does not have: %s"
                         % (os.path.basename(path), ", ".join(sorted(unknown))))
    rows = []
    for e in es:
        row = [0xFF] * ROW
        for c, p in hand.get("all", {}).items():
            row[c] = p
        named = [n for n in e.names if n in hand]
        if len(named) > 1:
            raise SystemExit("mono_patterns: %s are the same palette; give its patterns "
                             "under one name only" % " and ".join(named))
        for n in named:
            for c, p in hand[n].items():
                row[c] = p
        rows.append(bytes(row))
    return MAGIC + struct.pack(">HH", len(es), ROW) + b"".join(rows)


def main():
    if sys.argv[1:] != ["check"]:
        raise SystemExit(__doc__)
    hand = read()
    if not hand:
        print("mono_patterns: no active line")
    for name in sorted(hand):
        for c, p in sorted(hand[name].items()):
            print("%-10s colour %2d -> pattern %2d" % (name, c, p))


if __name__ == "__main__":
    main()
