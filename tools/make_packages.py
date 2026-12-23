#!/usr/bin/env python3
"""make_packages.py -- the release packages: the programs, without the game.

One zip per game version, for every language of it (user, 2026-12-10): the
engines fit every language of a version (finding 283), only Thalion's intro
and extro are the language's.  Each game file named is built in a clean
clone of one commit, so BUILD.TXT names that commit; the builds are grouped
by version and date.  A package holds README.TXT (tools/package_readme.txt),
install.py, what install.py needs of tools/, of ATARI/ the files named in
PROGRAMS but the intros and extros, those under languages/<code>/ for every
language that has its own, and PACKAGE.TXT, which install.py reads: the
version, the SHA-256 of AM2_CPU and each language with the intro it gets.
A language whose intro and extro are not Thalion's (Pyrdacor's Czech and
Polish 1.22; the build makes none) gets the English ones.  Game files and
the YM music (MUSIK_YM.BIN) stay out; the player brings them (docs/14 F).

The build runs without TESTBUILDS, diagnostic switches and the YM SNDH.  Each
zip is then unpacked and installed once per language from that language's
game files, as a player would.  It stops if
- the commit in BUILD.TXT carries a "+": the build changed a tracked file;
- the languages of a version differ in a program other than intro and extro,
  or in AM2_CPU;
- a language has no intro and extro and the version has no English ones;
- the installed folder is not, byte for byte, the folder the build delivered
  (with the English intro and extro, where the build made none): a new file
  of the build ends here until it is named in PROGRAMS or in
  tools/game_names.py;
- a program file equals a game file.

The packages never go into the repository, and publishing is a step of its own.

Usage: make_packages.py GAME_FILES... [--repo DIR] [--ref REF] [--out DIR]
       GAME_FILES   as for tools/build_all.sh, one package per version
       --repo       the repository to clone, default this one
       --ref        the commit, default HEAD
       --out        default ambermoon_gamedata/packages
"""
import argparse
import datetime
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

import paths                                       # noqa: E402
import install                                     # noqa: E402

PROGRAMS = (
    "AMBER.TOS", "AMBERCFG.PRG", "CREDITS.TXT",
    "AMBFILES/ENGINE.TOS", "AMBFILES/ENGINEST.TOS", "AMBFILES/ENGINETT.TOS",
    "AMBFILES/ENGINEMO.TOS",
    "AMBFILES/FANTASY.TOS", "AMBFILES/FANTSYST.TOS", "AMBFILES/FANTSYTT.TOS",
    "AMBFILES/FANTSYMO.TOS",
    "AMBFILES/INTRO.TOS", "AMBFILES/INTROST.TOS", "AMBFILES/INTROTT.TOS",
    "AMBFILES/INTROMO.TOS",
    "AMBFILES/EXTRO.TOS", "AMBFILES/EXTROST.TOS", "AMBFILES/EXTROTT.TOS",
    "AMBFILES/EXTROMO.TOS",
    "AMBFILES/STPAL.DAT", "AMBFILES/MUSIK_YM.INF",
    "AMBFILES/AMBER.INF", "AMBFILES/BUILD.TXT", "AMBFILES/BUGREPRT.TOS",
)
# what install.py imports and calls, directly or not
TOOLS = (
    "adf_read.py", "am2cpu_extract.py", "am2cpu_old.py", "am2cpu_old_maps.py",
    "am2cpu_places.py", "am2cpu_read.py", "ambtool.py", "build_name.py",
    "dms_to_adf.py", "game_files.py", "game_names.py", "imploder_exe.py",
    "ipf_to_adf.py", "paths.py", "text_labels.py", "thalion_prepare.py",
    "ym_extract.py",
)
# the language's own programs, under languages/<code>/ in the package
LANGUAGE_PROGRAMS = (
    "AMBFILES/INTRO.TOS", "AMBFILES/INTROST.TOS", "AMBFILES/INTROTT.TOS",
    "AMBFILES/INTROMO.TOS",
    "AMBFILES/EXTRO.TOS", "AMBFILES/EXTROST.TOS", "AMBFILES/EXTROTT.TOS",
    "AMBFILES/EXTROMO.TOS",
)
# the name after " / " in Text.amb's second version line -> its code
LANGUAGES = {"Deutsch": "de", "English": "en", "French": "fr",
             "Czech": "cz", "Polish": "pl"}


class Error(SystemExit):
    def __init__(self, text):
        super().__init__("ERROR: " + text)


def git(repo, *args):
    r = subprocess.run(["git", "-C", repo] + list(args),
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if r.returncode:
        raise Error("git %s: %s" % (" ".join(args), r.stderr.decode().strip()))
    return r.stdout.decode().strip()


def build_env():
    """Only what the clone cannot find itself: there is no build.cfg and no
    ambermoon_gamedata/ next to it, so no YM SNDH either."""
    env = {k: v for k, v in os.environ.items()
           if not k.startswith("AMBER_")
           and k not in ("TESTBUILDS", "VASM_EXTRA", "VERBOSE")}
    env["AMBER_DOWNLOAD"] = "NO"
    env["AMBER_URCODE"] = paths.urcode()
    if paths.value("AMBER_OBJDUMP"):
        env["AMBER_OBJDUMP"] = paths.value("AMBER_OBJDUMP")
    env["PATH"] = os.pathsep.join(os.path.join(paths.gamedata(), d)
                                  for d in ("vbcc/bin", "bin")) + os.pathsep + env["PATH"]
    return env


def build(clone, game, log):
    git(clone, "clean", "-fdxq")
    with open(log, "wb") as f:
        r = subprocess.run(["sh", "tools/build_all.sh", game], cwd=clone, env=build_env(),
                           stdout=f, stderr=subprocess.STDOUT)
    if r.returncode:
        with open(log, encoding="latin1") as f:
            raise Error("the build of %s failed:\n%s" % (game, "".join(f.readlines()[-25:])))


def build_lines(atari):
    """BUILD.TXT's lines, and the game files it is for."""
    with open(os.path.join(atari, "AMBFILES", "BUILD.TXT"), encoding="latin1") as f:
        lines = [line.strip() for line in f]
    game = [line[len("for the game files "):] for line in lines
            if line.startswith("for the game files ")]
    if not game:
        raise Error("BUILD.TXT does not name the game files")
    if "+" in lines[0]:
        raise Error("the build changed a tracked file: %s" % lines[0])
    return lines, game[0]


def split_game(game):
    """'Ambermoon v1.22 13-10-2026 / Deutsch' -> (version and date, language)."""
    found = re.match(r"(Ambermoon v\d+\.\d+ \S+) / (\w+)$", game)
    if not found or found.group(2) not in LANGUAGES:
        raise Error("no version and known language in %r" % game)
    return found.group(1), found.group(2)


def package_name(built, version):
    ours = re.match(r"Ambermoon Atari (\S+) ", built)
    theirs = re.match(r"Ambermoon v(\d+\.\d+) ", version)
    if not ours or not theirs:
        raise Error("no package name from %r and %r" % (built, version))
    return "ambermoon-atari-%s-for-%s" % (ours.group(1), theirs.group(1))


def language_text(languages):
    """'German, English, French, Czech or Polish' and the note on those with
    the English intro."""
    english = {"Deutsch": "German"}
    names = [english.get(n, n) for n, _ in languages]
    text = names[0] if len(names) == 1 else ", ".join(names[:-1]) + " or " + names[-1]
    borrowed = [english.get(n, n) for n, code in languages if code != LANGUAGES[n]]
    if borrowed:
        text += ("\n%s: the intro and the ending come in English; the game files'\n"
                 "own are programs of their own, which this port does not run."
                 % " and ".join(borrowed))
    return text


def readme(clone, built, version, languages):
    with open(os.path.join(clone, "tools", "package_readme.txt"), encoding="ascii") as f:
        text = f.read()
    text = text.replace("@BUILD@", built).replace("@GAME@", version)
    text = text.replace("@LANGUAGES@", language_text(languages))
    return text.replace("\n", "\r\n").encode("ascii")


def package_txt(version, am2cpu, languages):
    """What install.py checks (install.read_package)."""
    lines = ["Ambermoon Atari release package: what install.py checks.",
             "version %s" % version, "AM2_CPU %s" % am2cpu]
    lines += ["language %s %s" % (n, code) for n, code in languages]
    return ("\r\n".join(lines) + "\r\n").encode("ascii")


def write_zip(path, clone, name, version, group, languages, am2cpu, stamp):
    """group: language -> (BUILD.TXT lines, ATARI folder kept for it).
    ATARI/AMBFILES/BUILD.TXT names the version without a language;
    install.py writes the player's in."""
    first = group[languages[0][0]]
    lines = first[0]
    built = lines[0]
    neutral = "\r\n".join(lines[:2] + ["for the game files %s" % version]) + "\r\n"
    entries = [("README.TXT", readme(clone, built, version, languages)),
               ("PACKAGE.TXT", package_txt(version, am2cpu, languages)),
               ("ATARI/AMBFILES/BUILD.TXT", neutral.encode("latin1"))]
    sources = [("install.py", os.path.join(clone, "tools", "install.py"))]
    sources += [("tools/" + t, os.path.join(clone, "tools", t)) for t in TOOLS]
    sources += [("ATARI/" + p, os.path.join(first[1], p)) for p in PROGRAMS
                if p not in LANGUAGE_PROGRAMS and p != "AMBFILES/BUILD.TXT"]
    for n, code in languages:
        if code == LANGUAGES[n]:
            sources += [("languages/%s/%s" % (code, os.path.basename(p)),
                         os.path.join(group[n][1], p)) for p in LANGUAGE_PROGRAMS]
    for inside, source in sources:
        with open(source, "rb") as f:
            entries.append((inside, f.read()))
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for inside, data in entries:
            info = zipfile.ZipInfo(name + "/" + inside, stamp)
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, data)


def tree(folder):
    """Every file below folder: path with / -> SHA-256."""
    sums = {}
    for d, _, files in os.walk(folder):
        for f in files:
            p = os.path.join(d, f)
            with open(p, "rb") as h:
                sums[os.path.relpath(p, folder).replace(os.sep, "/")] = \
                    hashlib.sha256(h.read()).hexdigest()
    return sums


def verify(path, name, game, expected):
    """As a player would; the tools run from the unpacked package alone.
    expected: path -> SHA-256 of the folder the build delivered."""
    with tempfile.TemporaryDirectory() as temp:
        with zipfile.ZipFile(path) as z:
            z.extractall(temp)
        package = os.path.join(temp, name)
        r = subprocess.run([sys.executable, "install.py", game], cwd=package,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if r.returncode:
            raise Error("install.py from %s failed:\n%s" % (path, r.stdout.decode("latin1")))
        installed = tree(os.path.join(package, "ATARI"))
    wrong = sorted(k for k in set(installed) | set(expected)
                   if installed.get(k) != expected.get(k))
    if wrong:
        raise Error("%s with %s: %d files differ from the build, the first is %s"
                    % (path, game, len(wrong), wrong[0]))
    programs = {expected[p] for p in PROGRAMS}
    same = sorted(k for k in expected if k not in PROGRAMS and expected[k] in programs)
    if same:
        raise Error("%s: a program equals the game file %s" % (path, same[0]))
    return len(installed)


def am2cpu_hash(game, temp):
    """SHA-256 of AM2_CPU as install.py finds it in these game files."""
    with tempfile.TemporaryDirectory(dir=temp) as t:
        source = install.prepare_old(install.find_amberfiles(game, t), t)
        return install.am2cpu_hash(source)


def make_package(out, clone, temp, group, stamp):
    """group: language -> dict(game, lines, atari, tree, am2cpu)."""
    order = sorted(group, key=lambda n: list(LANGUAGES).index(n))
    first = group[order[0]]
    version = split_game(first["lines"][2][len("for the game files "):])[0]
    for n in order[1:]:
        g = group[n]
        if g["lines"][:2] != first["lines"][:2]:
            raise Error("%s: built as %r, %s as %r" % (n, g["lines"][:2], order[0],
                                                        first["lines"][:2]))
        if g["am2cpu"] != first["am2cpu"]:
            raise Error("%s: AM2_CPU of %s differs from %s's" % (version, n, order[0]))
        differ = [p for p in PROGRAMS if p not in LANGUAGE_PROGRAMS
                  and p != "AMBFILES/BUILD.TXT" and g["tree"].get(p) != first["tree"].get(p)]
        if differ:
            raise Error("%s: %s of %s differs from %s's; one package cannot hold both"
                        % (version, differ[0], n, order[0]))
    languages = []
    for n in order:
        have = [p for p in LANGUAGE_PROGRAMS if p in group[n]["tree"]]
        if len(have) == len(LANGUAGE_PROGRAMS):
            languages.append((n, LANGUAGES[n]))
        elif have:
            raise Error("%s %s: only %s of the intros and extros" % (version, n, have))
        elif "English" in group and all(p in group["English"]["tree"]
                                        for p in LANGUAGE_PROGRAMS):
            languages.append((n, "en"))
        else:
            raise Error("%s %s: no intro and extro, and no English ones" % (version, n))
    name = package_name(first["lines"][0], version)
    path = os.path.join(out, name + ".zip")
    write_zip(path, clone, name, version,
              {n: (group[n]["lines"], group[n]["atari"]) for n in order},
              languages, first["am2cpu"], stamp)
    for n, code in languages:
        expected = dict(group[n]["tree"])
        if code != LANGUAGES[n]:
            expected.update({p: group["English"]["tree"][p] for p in LANGUAGE_PROGRAMS})
        count = verify(path, name, group[n]["game"], expected)
        print("%s: %s installs %d files, same as its build%s"
              % (os.path.basename(path), n, count,
                 "" if code == LANGUAGES[n] else " with the English intro and extro"),
              flush=True)
    print("%s: %d KB (%s)" % (os.path.basename(path), os.path.getsize(path) // 1024,
                              first["lines"][0]), flush=True)


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("game_files", nargs="+")
    p.add_argument("--repo", default=ROOT)
    p.add_argument("--ref", default="HEAD")
    p.add_argument("--out", default=os.path.join(paths.gamedata(), "packages"))
    a = p.parse_args()

    repo, out = os.path.abspath(a.repo), os.path.abspath(a.out)
    if os.path.commonpath([repo, out]) == repo:
        raise Error("%s lies in the repository; packages never go there" % out)
    games = []
    for g in a.game_files:
        for candidate in (g, os.path.join(paths.gamedata(), g)):
            if os.path.exists(candidate):
                games.append(os.path.abspath(candidate))
                break
        else:
            raise Error("game files not found: %s" % g)
    commit = git(repo, "rev-parse", a.ref + "^{commit}")
    if git(repo, "status", "--porcelain", "--untracked-files=no"):
        print("Note: %s has changes that are not committed; they are not in the "
              "packages." % repo)
    stamp = datetime.datetime.strptime(
        git(repo, "log", "-1", "--format=%cd", "--date=format:%Y-%m-%d %H:%M:%S", commit),
        "%Y-%m-%d %H:%M:%S").timetuple()[:6]

    os.makedirs(out, exist_ok=True)
    with tempfile.TemporaryDirectory() as temp:
        clone = os.path.join(temp, "clone")
        subprocess.run(["git", "clone", "-q", "--no-hardlinks", repo, clone], check=True)
        git(clone, "checkout", "-q", "--detach", commit)
        groups = {}
        for i, g in enumerate(games):
            print("%s: building" % os.path.basename(g), flush=True)
            build(clone, g, os.path.join(temp, "build.log"))
            atari = os.path.join(clone, "ATARI")
            lines, game = build_lines(atari)
            version, language = split_game(game)
            if language in groups.get(version, {}):
                raise Error("%s %s named twice" % (version, language))
            kept = os.path.join(temp, "atari%d" % i)     # the next build empties ATARI/
            shutil.copytree(atari, kept)
            groups.setdefault(version, {})[language] = dict(
                game=g, lines=lines, atari=kept, tree=tree(kept),
                am2cpu=am2cpu_hash(g, temp))
        for version in groups:
            make_package(out, clone, temp, groups[version], stamp)


if __name__ == "__main__":
    main()
