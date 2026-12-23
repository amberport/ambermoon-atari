#!/usr/bin/env python3
"""install.py -- put your own game files next to the ready-built programs.

A release package holds the programs of one game version, never the game
files.  This tool copies them from your copy into ATARI/AMBFILES/, under the
8.3 names the programs ask for.  Your copy stays as it is.  Run it on the PC,
before anything goes onto the Atari's disk: many Amiga names do not fit a FAT
file system.

    python3 install.py GAME_FILES [--ym ambermon.snd] [--saves OLD_ATARI]

GAME_FILES is what you have: the Amiga folder Amberfiles, a folder above it, a
zip as downloaded, or the disk images (a folder with the ADF, DMS or IPF
files, or one of them).

Without any name (a double click) the tool looks for the game files itself,
beside install.py and in the current folder: a folder Amberfiles (also one
folder further down), a zip that holds AM2_CPU or disk images, or the disk
images themselves.  It takes them if it finds exactly one; otherwise it lists
what it found and asks you to name one.  Started without any name from a
terminal, it waits for Enter at the end, so that a window opened by a double
click stays until you have read it.

--ym takes Big Alec's YM music, which the package does not hold either (the
file big_alec/ambermon.snd of the SNDH archive, README.TXT).  Without it the ST
has no music.  It can come later, on its own: install.py --ym ambermon.snd
Without --ym the tool looks for it itself: any *.snd or *.sndh beside
install.py, in the current folder and beside the game files, whose SNDH header
names Ambermoon.

--saves takes the save games and settings (AMBER.INF, MUSIK_YM.BIN) of an
older installation, for a new release: unpack the new package, run install.py
with the same game files and --saves naming the old ATARI folder.

Then copy the folder ATARI/ to the Atari and start AMBER.TOS.

Checks first, copies afterwards:
- the files are all there;
- their version is the one the programs were built for.  A release package
  serves every language of a version (PACKAGE.TXT beside this file): version
  and date as ENGINE.TOS compares them at the start, AM2_CPU byte for byte
  (its SHA-256), and the language must be one of the package's; then the
  intro and extro of the language go into place (Czech and Polish get the
  English ones) and BUILD.TXT names the language.  Without PACKAGE.TXT (a
  build from the repository) the version line of AMBFILES/BUILD.TXT, with
  the language;
- save games and settings in the target that would change: it asks, and on
  yes copies them to a folder saves-DATE-TIME beside ATARI/ first.  Without a
  terminal it stops; --force replaces them without the question, after the
  same copy.  Programs and game files are replaced without a question: every
  version has the same names.

Thalion's disks (1.01, 1.07) lack files of 1.2x; tools/thalion_prepare.py
makes them in a temporary folder, as in the build (DEVIATION (goal 2) D7).

Usage: install.py [GAME_FILES] [--ym FILE] [--saves OLD_ATARI]
                  [--target ATARI/AMBFILES] [--force]
"""
import argparse
import contextlib
import filecmp
import hashlib
import io
import os
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
# in a package the tools lie in tools/ below this file, in the repository
# beside it
TOOLS = os.path.join(HERE, "tools")
if not os.path.isdir(TOOLS):
    TOOLS = HERE
sys.path.insert(0, TOOLS)

import game_files                                  # noqa: E402
import game_names                                  # noqa: E402
from build_name import game_files_version          # noqa: E402


# the name after " / " in Text.amb -> the folder of its own intro and
# extro in a package (tools/make_packages.py, LANGUAGES)
LANGUAGE_CODES = {"Deutsch": "de", "English": "en", "French": "fr",
                  "Czech": "cz", "Polish": "pl"}


class Error(Exception):
    """A check failed; main() reports it as FAIL, nothing has changed then."""


# The report: one line per step, a status word in a fixed column.  Colour
# only for the word, and only on a terminal without NO_COLOR; the word stays,
# so the colour never carries the meaning alone.
COLOURS = {"ok": "32", "missing": "33", "kept": "33", "backup": "33", "FAIL": "31"}


def use_colour():
    if not sys.stdout.isatty() or os.environ.get("NO_COLOR"):
        return False
    if os.name != "nt":
        return True
    try:                            # Windows: switch the console to VT mode
        import ctypes
        k = ctypes.windll.kernel32
        h = k.GetStdHandle(-11)
        mode = ctypes.c_uint32()
        return bool(k.GetConsoleMode(h, ctypes.byref(mode))
                    and k.SetConsoleMode(h, mode.value | 4))
    except (AttributeError, OSError):
        return False


class Report:
    def __init__(self):
        self.colour = use_colour()
        self.step = "Start"

    def line(self, status, what, text=""):
        word = "%-8s" % status
        if self.colour and status in COLOURS:
            word = "\033[%sm%s\033[0m%s" % (COLOURS[status], status, word[len(status):])
        lines = text.split("\n")
        print("  %s %-12s %s" % (word, what, lines[0]))
        for more in lines[1:]:
            print("  %-8s %-12s %s" % ("", "", more) if more else "")
        sys.stdout.flush()


def find_amberfiles(path, temp):
    """The Amberfiles folder in what the user names; zips and disk images are
    read into temp."""
    # any name will do; game_files.py would make a link for it, which Windows
    # may refuse
    if os.path.isfile(os.path.join(path, "AM2_CPU")):
        return path
    try:
        above, _ = game_files.resolve(os.path.abspath(path), os.path.join(temp, "read"))
    except (game_files.Error, OSError) as e:
        raise Error(str(e))
    return os.path.join(above, "Amberfiles")


def prepare_old(amberfiles, temp):
    """Thalion's 1.0x laid out as 1.2x; for 1.2x the folder itself."""
    r = subprocess.run([sys.executable, os.path.join(TOOLS, "thalion_prepare.py"),
                        "--amberfiles", amberfiles, "--out", os.path.join(temp, "laid_out")],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode:
        raise Error("the files of %s could not be laid out:\n%s"
                    % (amberfiles, r.stderr.decode("latin1")))
    made = r.stdout.decode().strip()
    return os.path.join(made, "Amberfiles") if made else amberfiles


def plan(amberfiles, target):
    """Every copy as (source, target); stops if a source is missing."""
    copies = [(os.path.join(amberfiles, a), os.path.join(target, b))
              for a, b in game_names.GAME_FILES]
    for slot in range(game_names.SAVE_SLOTS):
        for a, b in game_names.SAVE_FILES:
            copies.append((os.path.join(amberfiles, "Save.%02d" % slot, a),
                           os.path.join(target, "SAVE.%02d" % slot, b)))
    for a, b in game_names.SAVE_FILES:
        copies.append((os.path.join(amberfiles, "Save.00", a),
                       os.path.join(target, b)))
    missing = [q for q, _ in copies if not os.path.isfile(q)]
    if missing:
        raise Error("files missing: %d, the first is %s" % (len(missing), missing[0]))
    return copies


def built_for(target):
    """The game files named in BUILD.TXT, or None."""
    try:
        with open(os.path.join(target, "BUILD.TXT"), encoding="latin1") as f:
            for line in f:
                if line.startswith("for the game files "):
                    return line[len("for the game files "):].strip()
    except OSError:
        pass
    return None


def read_package():
    """PACKAGE.TXT of a release package (tools/make_packages.py), or None:
    dict(version, am2_cpu, languages = {name in Text.amb: folder below
    languages/})."""
    try:
        with open(os.path.join(HERE, "PACKAGE.TXT"), encoding="ascii") as f:
            lines = [line.split(None, 1) for line in f.read().splitlines()[1:] if line]
    except OSError:
        return None
    package = dict(languages={})
    for key, value in lines:
        if key == "language":
            name, code = value.split()
            package["languages"][name] = code
        else:
            package[key.lower()] = value
    return package


def write_build_txt(target, version):
    """BUILD.TXT as the build of this language writes it: the package's
    names the version only (tools/build_name.py)."""
    path = os.path.join(target, "BUILD.TXT")
    with open(path, encoding="latin1") as f:
        lines = f.read().splitlines()[:2]
    with open(path, "w", encoding="latin1", newline="\r\n") as f:
        f.write("%s\n%s\nfor the game files %s\n" % (lines[0], lines[1], version))


def am2cpu_hash(amberfiles):
    with open(os.path.join(amberfiles, "AM2_CPU"), "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def check_version(amberfiles, target, package):
    """-> the game files' version lines as tools/build_name.py writes them
    into BUILD.TXT, and the folder of the language's intro and extro (None
    without a package)."""
    with contextlib.redirect_stderr(io.StringIO()):     # its notes
        lines = game_files_version(amberfiles)
    found = " ".join(bytes(c for c in v if c >= 32).decode("latin1") for v in lines)
    if package is None:
        built = built_for(target)
        if built is None:
            raise Error("BUILD.TXT does not name the game files")
        if found != built:
            raise Error("these programs are for\n  %s\nbut your game files are\n  %s\n"
                        "Take the package of your version, or build from the source "
                        "(README.TXT)." % (built, found))
        return found, None
    version, _, language = found.partition(" / ")
    names = ", ".join(package["languages"])
    if version != package["version"]:
        raise Error("these programs are for\n  %s (%s)\nbut your game files are\n  %s\n"
                    "Take the package of your version, or build from the source "
                    "(README.TXT)." % (package["version"], names, found))
    if language not in package["languages"]:
        raise Error("these programs are for\n  %s (%s)\nbut your game files are in %s.\n"
                    "Build from the source (README.TXT)."
                    % (package["version"], names, language or "no language named"))
    if am2cpu_hash(amberfiles) != package["am2_cpu"]:
        raise Error("your game files are %s, but their AM2_CPU is not the one\n"
                    "these programs were built from.  Build from the source (README.TXT)."
                    % found)
    return found, package["languages"][language]


def kept_names():
    """What belongs to the player, not to the package, below AMBFILES: the
    save games and the settings."""
    names = ["SAVES", "AMBER.INF", "MUSIK_YM.BIN"] + [b for _, b in game_names.SAVE_FILES]
    for slot in range(game_names.SAVE_SLOTS):
        names += [os.path.join("SAVE.%02d" % slot, b) for _, b in game_names.SAVE_FILES]
    return names


def ask(question):
    """True on y/yes/j/ja; False on anything else and without a terminal."""
    if not sys.stdin.isatty():
        return False
    try:
        answer = input(question + " [y/N] ")
    except EOFError:
        return False
    return answer.strip().lower() in ("y", "yes", "j", "ja")


def old_saves(path, copies, target, force):
    """--saves: the copies, with the player's files from the old AMBFILES in
    place of the fresh ones."""
    for old in (path, os.path.join(path, "AMBFILES"), os.path.join(path, "ATARI", "AMBFILES")):
        if os.path.isfile(os.path.join(old, "SAVES")):
            break
    else:
        raise Error("no save games in %s: name the old ATARI folder" % path)
    if os.path.samefile(old, target):
        raise Error("%s is this installation itself; name the old one" % path)
    was, now = built_for(old), built_for(target)
    text = ("the save games in %s are from\n  %s\nbut these programs are for\n  %s"
            % (old, was or "an unknown version", now))
    if was != now and not force and not ask(text[0].upper() + text[1:] + "\nTake them anyway?"):
        raise Error("%s\nTo take them anyway, add --force." % text)
    names = [n for n in kept_names() if os.path.isfile(os.path.join(old, n))]
    replaced = {os.path.join(target, n) for n in names}
    copies = [(q, z) for q, z in copies if z not in replaced]
    copies += [(os.path.join(old, n), os.path.join(target, n)) for n in names]
    inf = os.path.join(old, "MUSIK_YM.INF")
    inf_differs = os.path.isfile(inf) and not filecmp.cmp(
        inf, os.path.join(target, "MUSIK_YM.INF"), shallow=False)
    return copies, old, names, inf_differs


def replaced_kept(copies, target):
    """The player's files in the target that the copies would change.  Before
    the first installation there are none: AMBER.INF is then the package's."""
    if not os.path.isfile(os.path.join(target, "SAVES")):
        return []
    kept = {os.path.join(target, n) for n in kept_names()}
    return [z for q, z in copies
            if z in kept and os.path.isfile(z) and not filecmp.cmp(q, z, shallow=False)]


def back_up(files, target):
    """Copies files to a new folder saves-DATE-TIME beside ATARI/; -> folder."""
    above = os.path.dirname(os.path.dirname(os.path.abspath(target)))
    name = time.strftime("saves-%Y-%m-%d-%H%M")
    folder, n = os.path.join(above, name), 1
    while os.path.exists(folder):
        n += 1
        folder = os.path.join(above, "%s-%d" % (name, n))
    for z in files:
        to = os.path.join(folder, os.path.relpath(z, target))
        os.makedirs(os.path.dirname(to), exist_ok=True)
        shutil.copy2(z, to)
    return folder


DISK_IMAGES = (".adf", ".dms", ".ipf")


def holds_game(zip_path):
    """True if the zip holds AM2_CPU or disk images (not a release package)."""
    try:
        with zipfile.ZipFile(zip_path) as z:
            names = [n.rstrip("/").split("/")[-1].lower() for n in z.namelist()]
    except (zipfile.BadZipFile, OSError):
        return False
    return any(n == "am2_cpu" or n.endswith(DISK_IMAGES) for n in names)


def find_game_files():
    """Without a name: -> (the one place found or None, every place found,
    folders searched)."""
    folders = []
    for d in (HERE, os.getcwd()):
        d = os.path.abspath(d)
        if d not in folders:
            folders.append(d)
    found = []

    def add(path):
        path = os.path.abspath(path)
        if path not in found:
            found.append(path)

    for d in folders:
        entries = sorted(os.listdir(d))
        if any(n.lower().endswith(DISK_IMAGES) for n in entries):
            add(d)
        for n in entries:
            f = os.path.join(d, n)
            if os.path.isfile(f) and n.lower().endswith(".zip") and holds_game(f):
                add(f)
            elif os.path.isdir(f):
                if n.lower() == "amberfiles" and os.path.isfile(os.path.join(f, "AM2_CPU")):
                    add(f)
                    continue
                with contextlib.suppress(OSError):
                    for m in sorted(os.listdir(f)):
                        g = os.path.join(f, m)
                        if m.lower() == "amberfiles" and os.path.isfile(os.path.join(g, "AM2_CPU")):
                            add(g)
    return (found[0] if len(found) == 1 else None), found, folders


def find_ym(game_files):
    """-> (Big Alec's SNDH or None, packed SNDH files seen, folders searched)."""
    folders = []
    for d in (HERE, os.getcwd(), game_files):
        if d and os.path.isfile(d):
            d = os.path.dirname(d)
        d = os.path.abspath(d) if d else None
        if d and os.path.isdir(d) and d not in folders:
            folders.append(d)
    packed = []
    for d in folders:
        for n in sorted(os.listdir(d)):
            f = os.path.join(d, n)
            if os.path.splitext(n)[1].lower() not in (".snd", ".sndh") or not os.path.isfile(f):
                continue
            with open(f, "rb") as h:
                head = h.read(256)
            if head[:4] == b"ICE!":
                packed.append(f)
            elif head[12:16] == b"SNDH" and b"TITLAmbermoon" in head:
                return f, packed, folders
    return None, packed, folders


def extract_ym(sndh, temp):
    """Big Alec's block from the SNDH; tools/ym_extract.py checks every place."""
    if not os.path.isfile(sndh):
        raise Error("%s: no such file" % sndh)
    out = os.path.join(temp, "ym")
    r = subprocess.run([sys.executable, os.path.join(TOOLS, "ym_extract.py"),
                        "--sndh", sndh, "--out", out],
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode:
        raise Error("%s: %s" % (sndh, r.stderr.decode("latin1").strip()))
    return os.path.join(out, "AMBERYM.BIN")


ENGINES = (("Falcon", "ENGINE.TOS"), ("TT", "ENGINETT.TOS"), ("ST", "ENGINEST.TOS"),
           ("ST mono", "ENGINEMO.TOS"))


def settings(target):
    """VARIANT and MUSIC of AMBER.INF, upper case; missing keys absent."""
    found = {}
    try:
        with open(os.path.join(target, "AMBER.INF"), encoding="latin1") as f:
            for line in f:
                key, _, value = line.split(";")[0].partition("=")
                if value.strip():
                    found[key.strip().upper()] = value.strip().upper()
    except OSError:
        pass
    return found


def machines(target, ym):
    """What each machine plays now, for the closing summary."""
    inf = settings(target)
    music = inf.get("MUSIC", "DSP")
    ym_text = "YM music" if ym else "YM music: missing"
    off = "music off (MUSIC=OFF in AMBER.INF)"
    rows = []
    for name, engine in ENGINES:
        if not os.path.isfile(os.path.join(target, engine)):
            continue
        if name in ("Falcon", "TT") and inf.get("VARIANT") == "ST":
            text = "the ST's game and intros (VARIANT=ST), " + (off if music == "OFF" else ym_text)
        elif name == "Falcon":
            text = "game and intros, " + {
                "OFF": off, "CPU": "Thalion's music (CPU)",
                "YM": "YM music (MUSIC=YM)" if ym else "MUSIC=YM, but YM music: missing",
            }.get(music, "Thalion's music (DSP)")
        elif name == "TT":
            text = "game and intros, " + {
                "OFF": off,
                "YM": "YM music (MUSIC=YM)" if ym else "MUSIC=YM, but YM music: missing",
            }.get(music, "Thalion's music")
        else:
            text = "game and intros, " + (off if music == "OFF" else ym_text)
        rows.append((name, text))
    return rows


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("game_files", nargs="?", help="Amberfiles folder, zip or disk images")
    p.add_argument("--ym", help="ambermon.snd, Big Alec's YM music")
    p.add_argument("--saves", help="the old ATARI folder, to keep its save games")
    p.add_argument("--target", default=os.path.join(HERE, "ATARI", "AMBFILES"))
    p.add_argument("--force", action="store_true",
                   help="replace save games without asking (they are copied first)")
    double_click = len(sys.argv) == 1 and sys.stdin.isatty()
    a = p.parse_args()
    r = Report()
    code = 0
    try:
        if not a.game_files and not a.ym and not a.saves:
            r.step = "Game files"
            a.game_files = look_for_game_files(r)
            a.searched = True
        install(a, r)
    except Error as e:
        r.line("FAIL", r.step, str(e))
        print("Nothing changed.")
        code = 1
    if double_click:
        with contextlib.suppress(EOFError, KeyboardInterrupt):
            input("\nPress Enter to close.")
    sys.exit(code)


def look_for_game_files(r):
    """No name given: the game files found beside install.py, or Error."""
    one, found, searched = find_game_files()
    if one:
        return one
    where = "\n".join("  " + d for d in searched)
    if not found:
        raise Error("no game files found in:\n%s\n"
                    "Put the zip, the disk images or the folder Amberfiles\n"
                    "beside install.py, or name them:\n"
                    "  python3 install.py GAME_FILES" % where)
    raise Error("more than one set of game files found:\n%s\n"
                "Name the one to install:\n"
                "  python3 install.py GAME_FILES"
                % "\n".join("  " + f for f in found))


def install(a, r):
    target = a.target
    package = read_package()
    version = None
    r.step = "Programs"
    build = os.path.join(target, "BUILD.TXT")
    if not os.path.isfile(build):
        raise Error("no programs in %s: run this from the unpacked package" % target)
    with open(build, encoding="latin1") as f:
        title = f.readline().strip()
    print("%s: installing into %s" % (title, target))
    print("  for the game files %s" % built_for(target))
    present = [n for n, e in ENGINES if os.path.isfile(os.path.join(target, e))]
    r.line("ok", "Programs", ", ".join(present))
    first = not os.path.isfile(os.path.join(target, "SAVES"))
    had_ym = os.path.exists(os.path.join(target, "MUSIK_YM.BIN"))
    if not a.game_files and a.saves and first:
        r.step = "Game files"
        raise Error("no game files in %s yet: name them too" % target)
    with tempfile.TemporaryDirectory() as temp:
        copies = []
        if a.game_files:
            r.step = "Game files"
            source = prepare_old(find_amberfiles(a.game_files, temp), temp)
            copies = plan(source, target)
            r.line("ok", "Game files", os.path.normpath(a.game_files)
                   if getattr(a, "searched", False)
                   else os.path.basename(os.path.normpath(a.game_files)))
            r.step = "Version"
            version, intro = check_version(source, target, package)
            if intro is None:
                r.line("ok", "Version", "matches the programs")
            else:
                language = version.partition(" / ")[2]
                r.line("ok", "Version", "matches the programs, %s%s" % (
                    language, "" if intro == LANGUAGE_CODES.get(language)
                    else ", the intro and the ending in English"))
                folder_in = os.path.join(HERE, "languages", intro)
                copies += [(os.path.join(folder_in, f), os.path.join(target, f))
                           for f in sorted(os.listdir(folder_in))]
        else:
            r.line("kept", "Game files", "already installed")
        games = len(copies)

        r.step = "YM music"
        sndh, packed, searched = a.ym, [], []
        if not sndh and not had_ym:
            sndh, packed, searched = find_ym(a.game_files)
        ym = extract_ym(sndh, temp) if sndh else None

        taken = []
        inf_differs = False
        if a.saves:
            r.step = "Save games"
            copies, old, taken, inf_differs = old_saves(a.saves, copies, target, a.force)
        if ym:
            copies.append((ym, os.path.join(target, "MUSIK_YM.BIN")))
        r.step = "Old saves"
        changed = replaced_kept(copies, target)
        folder = None
        if changed:
            files = "%d file%s" % (len(changed), "s" * (len(changed) > 1))
            question = ("%s holds save games or settings that would be replaced "
                        "(%s).\nThey are copied beside the folder ATARI first.\n"
                        "Replace them?" % (target, files))
            if not a.force and not ask(question):
                raise Error("%s of save games or settings would be replaced.\n"
                            "To replace them without the question, add --force "
                            "(they are copied first)." % files)
            folder = back_up(changed, target)
        r.step = "Copy"
        for q, z in copies:
            os.makedirs(os.path.dirname(z), exist_ok=True)
            shutil.copyfile(q, z)
        if package is not None and version is not None:
            write_build_txt(target, version)

    # the report of what was done, in the order of the summary
    if ym:
        r.line("ok", "YM music", "from %s" % sndh)
        have_ym = True
    elif "MUSIK_YM.BIN" in taken:
        r.line("taken", "YM music", "MUSIK_YM.BIN from %s" % old)
        have_ym = True
    elif had_ym:
        r.line("kept", "YM music", "MUSIK_YM.BIN from an earlier run")
        have_ym = True
    else:
        text = "no ambermon.snd found in:\n" + "\n".join("  " + d for d in searched)
        for f in packed:
            text += "\n%s is packed (ICE); this tool does not read packed files." % f
        text += ("\nREADME.TXT says where to get it; put it beside install.py\n"
                 "and run install.py again.  The game runs without it.")
        r.line("missing", "YM music", text)
        have_ym = False
    saves_taken = "SAVES" in taken
    if saves_taken:
        r.line("taken", "Save games", "from %s" % a.saves)
        saves = "taken from %s" % a.saves
    elif games and (first or changed):
        r.line("new", "Save games", "Thalion's start: the game begins in the character editor")
        saves = "Thalion's start (character editor)"
    elif games:
        r.line("kept", "Save games", "yours, unchanged")
        saves = "yours, unchanged"
    else:
        r.line("kept", "Save games", "left as they were")
        saves = "yours, unchanged"
    if inf_differs:
        r.line("kept", "MUSIK_YM.INF", "the new one; the old one differs.\n"
               "If you changed the old one yourself, copy it over by hand.")
    if folder:
        r.line("backup", "Old saves", "%d file%s to %s"
               % (len(changed), "s" * (len(changed) > 1), folder))
    if "AMBER.INF" in taken:
        settings_text = "AMBER.INF taken from %s" % a.saves
    elif first:
        settings_text = "AMBER.INF new (defaults)"
    else:
        settings_text = "AMBER.INF kept"
    if games:
        r.line("ok", "Copy", "%d files" % games)

    print()
    print("What you have now")
    for name, text in machines(target, have_ym):
        print("  %-11s %s" % (name, text))
    print("  %-11s %s" % ("Save games", saves))
    print("  %-11s %s" % ("Settings", settings_text))
    print("Next: copy the folder ATARI to the Atari and start AMBER.TOS.")


if __name__ == "__main__":
    main()
