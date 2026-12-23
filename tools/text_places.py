#!/usr/bin/env python3
"""text_places.py -- the places in the engine that hold a text name's address.

Thalion's code addresses the texts of Text.amb through fixed labels
(``lea.l Race_names,a0``).  Where a name lies in the file depends on the
language, so ``tools/text_labels.py`` gives each name a slot of
``TEXT_SCHRITT`` bytes in ``Textdaten`` and ``Lade_texte`` (HULL/WORDS_SUP.S)
writes the real address into every place at run time.  This tool makes the
list of places, after the link, from the program itself:

- every longword in the TOS relocation table whose value lies in a slot is a
  place: (offset from the start of the text, slot, offset in the slot);
- a second link with another ``TEXT_SCHRITT`` must give the same list, and
  the two programs may differ in these longwords only.  That proves the list
  complete: a name used in any other way (a difference of two names as a
  constant, a pc-relative access) would differ elsewhere, and an offset
  beyond the slot width would land in another slot.

    text_places.py PROGRAM.TOS OTHER_WIDTH.TOS --out build/textstellen.i
    text_places.py --check PROGRAM.TOS

The list goes into the program behind ``Text_stellen`` (a header with the
mark ``TXST``, the address of Textdaten, the width, the number of slots, the
room for places).  ``--check`` reads the list back from the program built
with it and compares it with the places found in that program.
"""
import argparse
import struct
import sys

MARK = b"TXST"
HEADER = 16             # 'TXST', Textdaten, width, slots, room, count


def error(text):
    sys.exit("text_places.py: " + text)


def read_tos(path):
    """-> (text+data bytes, list of relocated offsets)."""
    d = open(path, "rb").read()
    magic, tlen, dlen, blen, slen = struct.unpack(">HIIII", d[:18])
    if magic != 0x601A:
        error("%s is no TOS program" % path)
    image = d[28:28 + tlen + dlen]
    o = 28 + tlen + dlen + slen
    first = struct.unpack(">I", d[o:o + 4])[0]
    o += 4
    relocs = []
    if first:
        at = first
        relocs.append(at)
        while True:
            b = d[o]
            o += 1
            if b == 0:
                break
            if b == 1:
                at += 254
                continue
            at += b
            relocs.append(at)
    return image, relocs


def header(image, path):
    at = image.find(MARK)
    if at < 0 or image.find(MARK, at + 1) >= 0:
        error("%s: the mark TXST is not there exactly once" % path)
    base, width, slots, room, count = struct.unpack(">IHHHH", image[at + 4:at + HEADER])
    return at, base, width, slots, room, count


def places(path):
    """-> (image, header, {offset: (slot, delta)})."""
    image, relocs = read_tos(path)
    h = header(image, path)
    at, base, width, slots, room, count = h
    low, high = base + width, base + (slots + 1) * width
    found = {}
    for r in relocs:
        v = struct.unpack(">I", image[r:r + 4])[0]
        if low <= v < high:
            if r & 1:
                error("%s: place $%X is odd" % (path, r))
            found[r] = divmod(v - low, width)
    return image, h, found


def make(a):
    image, h, found = places(a.program)
    other, ho, found_o = places(a.other)
    if h[0] != ho[0] or len(image) != len(other):
        error("the two programs are laid out differently")
    if h[2] == ho[2]:
        error("both programs have the slot width %d" % h[2])
    if found != found_o:
        error("the places differ between slot widths %d and %d: %s" % (
            h[2], ho[2], sorted(set(found.items()) ^ set(found_o.items()))[:4]))
    covered = set(range(h[0] + 8, h[0] + 10))     # the header's slot width
    for r in found:
        covered.update(range(r, r + 4))
    for i in range(len(image)):
        if image[i] != other[i] and i not in covered:
            error("$%X differs between the slot widths but is no place: a text "
                  "name used otherwise than as an address" % i)
    room = h[4]
    if len(found) > room:
        error("%d places, room for %d (TEXT_STELLEN_MAX in WORDS_SUP.S)"
              % (len(found), room))
    z = ["; build/textstellen.i -- written by tools/text_places.py.  Do not edit.",
         "; The places that hold a text name's address: offset from the start of",
         "; the program text, slot, offset in the slot.  Lade_texte writes there.",
         "TEXT_STELLEN_ZAHL\tequ\t%d" % len(found),
         "\tdc.w\tTEXT_STELLEN_ZAHL"]
    for r in sorted(found):
        slot, delta = found[r]
        z.append("\tdc.l\t$%X\n\tdc.b\t%d,%d" % (r, slot, delta))
    open(a.out, "w").write("\n".join(z) + "\n")
    print("  text names: %d places in %d slots" %
          (len(found), len({s for s, _ in found.values()})))


def check(a):
    image, h, found = places(a.check)
    at, count = h[0], h[5]
    listed = {}
    o = at + HEADER
    for _ in range(count):
        r, slot, delta = struct.unpack(">IBB", image[o:o + 6])
        listed[r] = (slot, delta)
        o += 6
    if listed != found:
        error("%s: the list in the program (%d) does not match its places (%d)"
              % (a.check, len(listed), len(found)))
    if not found:
        error("%s: no place found" % a.check)


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("program", nargs="?")
    p.add_argument("other", nargs="?")
    p.add_argument("--out")
    p.add_argument("--check")
    a = p.parse_args()
    if a.check:
        check(a)
    elif a.program and a.other and a.out:
        make(a)
    else:
        p.error("PROGRAM OTHER --out FILE, or --check PROGRAM")


if __name__ == "__main__":
    main()
