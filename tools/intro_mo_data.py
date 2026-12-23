#!/usr/bin/env python3
"""
intro_mo_data.py -- the graphics of the mono intro (INTROMO.TOS, the SM124),
at build time (docs/12a 11.4).

Reads Thalion's `Ambermoon_intro` and writes to build/mo_intro/, never into
the repository.  intro_st_program.py runs first; of the data hunks it wrote
there, this tool changes the pictures drawn as they are, in place and in
the same size:

    intro_h2.bin   the six city pictures (2:$8E6E, 160 x 128)
    intro_h4.bin   the flames (4:$E338, 30 of 64 x 47 with mask) and the two
                   clouds (4:$1BF88, 112 x 128 with mask) are only read,
                   for intro_clouds.bin and .i (tools/intro_clouds.py)
    intro_h3.bin   Twinlake's animation, in Thalion's container ($165E): a
                   long a row, one bit per 8 pixels; a set bit takes a long to
                   eor, upper dots and lower dots
    intro_mo_pictures.bin   Twinlake's frame, the menu picture
    intro_mo_data.i         the tables of the zoom, the fades, the pointer
    look_*.png              to look at

What the zoom draws stays colour numbers in hunk 4 and becomes dots while it
is drawn (Zoom_dots_*): 4x4 Bayer, fixed to the screen.  Pictures that stand
still take the material hatching (mono_hatch.py).

DEVIATION (goals 1 and 2) D3: precomputed graphics, black and white.
"""

import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import amiga_programm as ap             # noqa: E402
import amiga_places                     # noqa: E402
import imploder                         # noqa: E402
import intro_clouds                     # noqa: E402
import mono_hatch as mh                 # noqa: E402

OUT = os.path.join(ap.BUILD, "mo_intro")
ROWS = 248                      # ST_LINES: rows of a screen of ours
SHARPEN = 0.8

# places in 1.20 (the same in every version so far; amiga_places moves them)
PAL_THALION, PAL_AMBERMOON, PAL_SPACE, PAL_CITY = 0x00, 0x40, 0xC0, 0x100
PAL_TWINLAKE, PAL_CLOUDS, PAL_MENU, PAL_POINTER = 0x120, 0x160, 0x180, 0x1E0
TWINLAKE, MENU, CITIES, CITY = 0x0, 0x1954, 0x8E6E, 10240
FLAMES, FLAME, FLAME_COUNT, FLAME_ROWS, FLAME_Y = 0xE338, 1880, 30, 47, 153
CLOUDS, CLOUD_ROWS, CLOUD_WORDS = (0x1BF88, 0x1E288), 128, 7
POINTER = 0x20588
ANIM_ROWS, ANIM_Y, ANIM_X = 177, 7, 32      # Twinlake: rows 7-183, x 32-287


def planar(d, o, bytes_row, rows, gap=0, planes=4):
    """Rows of colour numbers from row-interleaved planes."""
    out = []
    step = bytes_row * planes + gap
    for y in range(rows):
        b = o + y * step + gap
        out.append([sum((d[b + p * bytes_row + x // 8] >> (7 - x % 8) & 1) << p
                        for p in range(planes)) for x in range(bytes_row * 8)])
    return out


def lights(pal, tone=mh.tone):
    return [tone(mh.brightness(w)) for w in pal]


def hatched(pal, amount=SHARPEN, tone=mh.tone):
    """(rows) -> rows of dots, hatched."""
    return lambda rows: mh.hatch(rows, pal, amount, tone)


def ordered(rows, light, y0=0, x0=0):
    """Rows of colour numbers -> rows of dots, 4x4 Bayer as the zoom's."""
    out = []
    for y, row in enumerate(rows):
        for j in (0, 1):
            t = mh.BAYER4[(2 * (y + y0) + j) & 3]
            out.append([int(t[(2 * (x + x0) + i) & 3] < int(light[c] * 16 + .5))
                        for x, c in enumerate(row) for i in (0, 1)])
    return out


def screen_rows(dots):
    """Two dot rows after another = a line of ours (160 bytes)."""
    return mh.packed(dots)


def tone_of(low, span, gamma):
    """A tone curve: black up to low, white from low + span on."""
    return lambda v: min(1, max(0, (v - low) / span)) ** gamma


# the zoom's tones, looked at in Python (2026-12-22): the logos light, the
# meteor strong before the hatched city
ZOOM_TONES = (("thalion", PAL_THALION, tone_of(0, .9, 1.1)),
              ("ambermoon", PAL_AMBERMOON, tone_of(0, .85, .6)),
              ("space", PAL_SPACE, tone_of(.1, .78, 1.05)),
              ("meteor", PAL_CITY, tone_of(.08, .54, 1)))


def zoom_table(pal, tone):
    """Zoom_shifted for mono (ZOOM_ST.S): even rows, then odd rows; each
    eight tables of 16 longs, table s for pixel 7-s of a half; high word the
    upper dots, low word the lower dots."""
    light = lights(pal, tone)
    out = []
    for y in (0, 1):
        for s in range(8):
            i = 7 - s
            for c in range(16):
                n = int(light[c] * 16 + .5) if c else 0
                v = 0
                for j in (0, 1):
                    for k in (0, 1):
                        if mh.BAYER4[2 * y + j][(2 * i + k) & 3] < n:
                            v |= 1 << (31 - 16 * j - 2 * i - k)
                out.append(v)
    return out


def packed_runs(b):
    """Thalion's run lengths ($165E): n >= 0: n+1 bytes follow; n < 0: the
    next byte -n times."""
    out = bytearray(struct.pack(">H", len(b)))
    i, lit = 0, bytearray()

    def flush():
        while lit:
            part = lit[:128]
            out.append(len(part) - 1)
            out.extend(part)
            del lit[:128]

    while i < len(b):
        n = 1
        while i + n < len(b) and n < 128 and b[i + n] == b[i]:
            n += 1
        if n >= 3:
            flush()
            out.extend((256 - n, b[i]))
        else:
            lit += b[i:i + n]
        i += n
    flush()
    if len(out) & 1:
        out.append(0)
    return bytes(out)


def animation(d, picture, pal):
    """Twinlake's frames (hunk 3) as dots.  A pixel's dots depend on its
    colour and place only: the sharpening takes the surroundings of the whole
    picture (after the first frame), so nothing flickers."""
    light = lights(pal)
    # fire keeps its flames: Thalion's yellow and orange a little darker
    light = [v * .82 if w >> 8 > 12 and w & 15 < 6 else v for v, w in zip(light, pal)]
    fam = [mh.family(w) for w in pal]
    screen = [r[:] for r in picture]        # x 16 .. 303
    left = ANIM_X - 16

    def frames():
        o = 0
        while o + 2 <= len(d):
            n = struct.unpack_from(">H", d, o)[0]
            o += 2
            b = bytearray()
            if not n:
                return
            while len(b) < n:
                c = d[o]
                o += 1
                if c & 0x80:
                    b += bytes([d[o]]) * (256 - c)
                    o += 1
                else:
                    b += d[o:o + c + 1]
                    o += c + 1
            o += o & 1
            yield bytes(b)

    def changes(b):
        o = 0
        for y in range(ANIM_ROWS):
            mask = struct.unpack_from(">I", b, o)[0]
            o += 4
            for k in range(32):
                if mask >> (31 - k) & 1:
                    yield y, k, b[o:o + 4]
                    o += 4

    def apply(q, y, k):
        row = screen[ANIM_Y + y]
        for x in range(8):
            row[left + 8 * k + x] ^= sum((q[p] >> (7 - x) & 1) << p for p in range(4))

    def dots(y, k):
        """The long of 8 pixels: upper dots, lower dots."""
        up = low = 0
        row, near = screen[ANIM_Y + y], soft[ANIM_Y + y]
        for x in range(left + 8 * k, left + 8 * k + 8):
            c = row[x]
            v = light[c] + min(.12, max(-.3, SHARPEN * (light[c] - near[x])))
            n = int(min(1, max(0, v)) * 4 + .5)
            p = mh.BLACK if n <= 0 else mh.WHITE if n >= 4 else fam[c][n]
            up = up << 2 | p[0] << 1 | p[1]
            low = low << 2 | p[2] << 1 | p[3]
        return up << 16 | low

    all_frames = list(frames())
    first = [r[:] for r in screen]
    for y, k, q in changes(all_frames[0]):
        apply(q, y, k)
    soft = mh.blurred([[light[c] for c in row] for row in screen])
    base = mh.hatch(first, pal, SHARPEN)    # the frame round it
    screen[:] = first
    # what the screen shows inside the animated rows before the first frame:
    # the frame picture is black there; the shown dots are kept per 8 pixels
    shown = {}
    for y in range(ANIM_ROWS):
        for k in range(32):
            up = low = 0
            for x in range(2 * (left + 8 * k), 2 * (left + 8 * k) + 16):
                up = up << 1 | base[2 * (ANIM_Y + y)][x]
                low = low << 1 | base[2 * (ANIM_Y + y) + 1][x]
            shown[y, k] = up << 16 | low
    out, looks, raw = bytearray(), [], 0
    for number, b in enumerate(all_frames):
        masks, data = [0] * ANIM_ROWS, [bytearray() for _ in range(ANIM_ROWS)]
        for y, k, q in changes(b):
            apply(q, y, k)
            new = dots(y, k)
            if new != shown[y, k]:
                masks[y] |= 1 << (31 - k)
                data[y] += struct.pack(">I", new ^ shown[y, k])
                shown[y, k] = new
        b = b"".join(struct.pack(">I", m) + r for m, r in zip(masks, data))
        raw = max(raw, len(b))
        out += packed_runs(b)
        if number in (0, 24, 80, 94):
            looks.append((number, dict(shown)))
    return bytes(out), base, looks, len(all_frames), raw


def masked(d, o, words, rows, pal, make, mask_first):
    """A picture with mask (words a plane row): Thalion's rows -> mask, upper
    dots, lower dots, the same size."""
    line = 10 * words
    p0, m0 = (2 * words, 0) if mask_first else (0, 8 * words)
    colours, masks = [], []
    for y in range(rows):
        b = o + y * line
        m = int.from_bytes(d[b + m0:b + m0 + 2 * words], "big")
        n = 16 * words
        masks.append(m)
        colours.append([sum((d[b + p0 + p * 2 * words + x // 8] >> (7 - x % 8) & 1) << p
                            for p in range(4)) if m >> (n - 1 - x) & 1 else 0
                        for x in range(n)])
    dots = make(colours)
    # nothing outside the mask
    for y, m in enumerate(masks):
        for j in (0, 1):
            row = dots[2 * y + j]
            for x in range(16 * words):
                if not m >> (16 * words - 1 - x) & 1:
                    row[2 * x] = row[2 * x + 1] = 0
    out = bytearray()
    for y, m in enumerate(masks):
        out += m.to_bytes(2 * words, "big") + mh.packed(dots[2 * y:2 * y + 2])
    assert len(out) == rows * line
    return bytes(out), dots


def pointer(d, o, pal):
    """The two attached sprites (a sword, 16 x 16) -> per dot row (32) a mask
    and the dots: the blade white, a black rim of three dots."""
    lit = []
    for y in range(16):
        a = struct.unpack_from(">HH", d, o + 4 + 4 * y)
        b = struct.unpack_from(">HH", d, o + 72 + 4 + 4 * y)
        value = [sum((w >> (15 - x) & 1) << i for i, w in enumerate(a + b))
                 for x in range(16)]
        lit += [[bool(v) and mh.brightness(pal[v]) > .33 for v in value for _ in (0, 1)]] * 2
    rows = []
    for y in range(32):
        mask = dots = 0
        for x in range(32):
            near = any(lit[j][i] for j in range(max(0, y - 3), min(32, y + 4))
                       for i in range(max(0, x - 3), min(32, x + 4)))
            mask = mask << 1 | near
            dots = dots << 1 | lit[y][x]
        rows.append((mask, dots))
    return rows


def longs(f, values, per=8):
    for i in range(0, len(values), per):
        f.write("\tdc.l\t" + ",".join(f"${v:08x}" for v in values[i:i + per]) + "\n")


def main():
    p = ap.PROGRAMME["intro"]
    try:
        d = open(os.path.join(ap.AMBERFILES, p["datei"]), "rb").read()
        hunks = ap.hunks_lesen(d)
        p = amiga_places.for_version("intro", d, hunks, p)
        ap.aufbau_pruefen(p, hunks)
        pl = p["places"]
        h1 = hunks[1]["daten"]
        h2, h4 = bytearray(hunks[2]["daten"]), bytearray(hunks[4]["daten"])
        at = lambda h, o, n: pl.piece_range(h, o, o + n)[0]     # noqa: E731
        pals = {o: [w & 0xFFF for w in struct.unpack_from(">16H", h1, at(1, o, 32))]
                for o in (PAL_THALION, PAL_AMBERMOON, PAL_SPACE, PAL_CITY,
                          PAL_TWINLAKE, PAL_CLOUDS, PAL_MENU)}
        cities = at(2, CITIES, 6 * CITY)
        flames = at(4, FLAMES, FLAME * FLAME_COUNT)
        clouds = [at(4, o, CLOUD_ROWS * 10 * CLOUD_WORDS) for o in CLOUDS]
        sword = at(4, POINTER, 144)
        frame = imploder.decompress(h2, at(2, TWINLAKE, 12))
        menu = imploder.decompress(h2, at(2, MENU, 12))
        pal_pointer = [w & 0xFFF for w in
                       struct.unpack_from(">16H", h1, at(1, PAL_POINTER, 32))]
    except (ap.Fehler, amiga_places.PlacesError, ValueError) as e:
        sys.exit(f"intro_mo_data: {p['datei']}: {e}")
    os.makedirs(OUT, exist_ok=True)
    look = lambda n, dots: mh.save_png(os.path.join(OUT, f"look_{n}.png"), dots)  # noqa: E731

    # the cities, in place
    make = hatched(pals[PAL_CITY], 0.3, tone_of(.12, .72, .9))
    for i in range(6):
        o = cities + i * CITY
        dots = make(planar(h2, o, 20, 128))
        look(f"city{i}", dots)
        h2[o:o + CITY] = mh.packed(dots)
    # the flames, in place: on the screen from row FLAME_Y on, x on 16
    glow = lights(pals[PAL_SPACE], lambda v: min(1, mh.tone(v) * 1.35))
    for i in range(FLAME_COUNT):
        o = flames + i * FLAME
        b, dots = masked(h4, o, 4, FLAME_ROWS, None,
                         lambda rows: ordered(rows, glow, FLAME_Y), True)
        h4[o:o + FLAME] = b
        if i in (9, 24):
            look(f"flame{i}", dots)
    # the clouds: they open from Thalion's dark palette to the menu's
    pal = [tuple(max(a, b) for a, b in zip(mh.channels(v), mh.channels(w)))
           for v, w in zip(pals[PAL_CLOUDS], pals[PAL_MENU])]
    pal = [sum(int(c * 15 + .5) << s for c, s in zip(w, (8, 4, 0))) for w in pal]
    pal[15] = 0
    cloud_rows = []
    for i, o in enumerate(clouds):
        b, dots = masked(h4, o, CLOUD_WORDS, CLOUD_ROWS, None, hatched(pal), False)
        look(f"cloud{i}", dots)
        w, line = 2 * CLOUD_WORDS, 10 * CLOUD_WORDS
        big = lambda y, a, n: int.from_bytes(b[y * line + a:y * line + a + n], "big")  # noqa: E731,B023
        cloud_rows.append([(big(y, 0, w), [big(y, w, 2 * w), big(y, 3 * w, 2 * w)])
                           for y in range(CLOUD_ROWS)])
    print("  " + intro_clouds.write(OUT, cloud_rows, True))
    # Twinlake
    picture = planar(frame, 0, 36, 200)
    anim, base, looks, count, raw = animation(hunks[3]["daten"], picture, pals[PAL_TWINLAKE])
    for number, shown in looks:
        dots = [r[:] for r in base]
        for (y, k), v in shown.items():
            for x in range(16):
                dots[2 * (ANIM_Y + y)][2 * (ANIM_X - 16) + 16 * k + x] = v >> (31 - x) & 1
                dots[2 * (ANIM_Y + y) + 1][2 * (ANIM_X - 16) + 16 * k + x] = v >> (15 - x) & 1
        look(f"twinlake{number}", dots)
    edge = [0] * 32
    pictures = mh.packed([edge + r + edge for r in base])
    assert len(pictures) == 200 * 160
    dots = hatched(pals[PAL_MENU])(planar(menu, 0, 40, ROWS))
    look("menu", dots)
    pictures += mh.packed(dots)
    for n, b in ((2, h2), (3, anim), (4, h4)):
        with open(os.path.join(OUT, f"intro_h{n}.bin"), "wb") as f:
            f.write(b)
    with open(os.path.join(OUT, "intro_mo_pictures.bin"), "wb") as f:
        f.write(pictures)

    with open(os.path.join(OUT, "intro_mo_data.i"), "w") as f:
        f.write("; build/mo_intro/intro_mo_data.i -- written by "
                "tools/intro_mo_data.py\n; from Ambermoon_intro (Thalion); "
                "do not edit, not for the repository.\n\n")
        f.write(f"ANIM_FRAMES\tequ\t{count}\nANIM_MOST\tequ\t{raw}\t; bytes of the "
                "longest frame unpacked\n\n\tSECTION\tIntro_data,data\n\tcnop\t0,4\n")
        for name, o, zoom_tone in ZOOM_TONES:
            f.write(f"; colour -> dots for the zoom, even rows, odd rows\nZoom_dots_{name}:\n")
            longs(f, zoom_table(pals[o], zoom_tone))
            light = lights(pals[o], zoom_tone)
            light[0] = 0
            src = {PAL_THALION: (0, 16, 82), PAL_AMBERMOON: (0x1480, 34, 87),
                   PAL_SPACE: (0xA2B8, 16, 128), PAL_CITY: (0xD2B8, 12, 88)}[o]
            look(f"zoom_{name}", ordered(planar(h4, *src), light))
        f.write("; per fade level 0..16 the dots that show, for row & 3\nFade_masks:\n")
        longs(f, [v for m in mh.fade_masks() for v in m], 4)
        f.write("; per grey 0..16 the white dots of 16 (4x4 Bayer), for the dot row & 3\n"
                "Grey_dots:\n")
        longs(f, [sum(1 << (31 - x) for x in range(32) if mh.BAYER4[y][x & 3] < n)
                  for n in range(17) for y in range(4)], 4)
        f.write("; the pointer: per dot row its mask, its dots\nPointer_dots:\n")
        longs(f, [v for r in pointer(h4, sword, pal_pointer) for v in r])
        f.write("; byte -> each bit twice\nDouble_table:\n")
        for i in range(0, 256, 8):
            f.write("\tdc.w\t" + ",".join(
                f"${sum(3 << 2 * b for b in range(8) if v >> b & 1):04x}"
                for v in range(i, i + 8)) + "\n")
        f.write("Twinlake_picture:\n\tincbin\t\"intro_mo_pictures.bin\",0,32000\n"
                "Menu_picture:\n\tincbin\t\"intro_mo_pictures.bin\",32000\n")
    print(f"  Mono intro: {count} frames of Twinlake ({len(anim)} bytes, unpacked at "
          f"most {raw}), cities, flames, clouds, menu, zoom tables")


if __name__ == "__main__":
    main()
