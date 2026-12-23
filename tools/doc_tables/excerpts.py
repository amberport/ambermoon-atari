#!/usr/bin/env python3
"""excerpts.py -- pieces of our own code in the developer documentation.

A chapter shows a piece of our source as a marker with a code block:

    <!-- excerpt engine/src/MAIN.S Main_loop 5 -->
    ```
    ...
    ```

The tool fills the block with the 5 lines from the label Main_loop on,
without comments and empty lines, so an excerpt cannot go stale unnoticed.
Only files of this repository can be named: Thalion's source is not in it,
and a piece of it does not belong into the documentation.

    python3 tools/doc_tables/excerpts.py            # fill all excerpts
    python3 tools/doc_tables/excerpts.py --check    # compare only
"""
import argparse
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BLOCK = re.compile(r"(<!-- excerpt (\S+) (\S+) (\d+) -->\n)```\n(.*?)```\n", re.S)
MARKER = re.compile(r"^<!-- excerpt ", re.M)


def statement(line):
    """The line without its comment; a ; inside quotes is none."""
    quote = None
    for i, c in enumerate(line):
        if quote:
            quote = None if c == quote else quote
        elif c in "'\"":
            quote = c
        elif c == ";" or (c == "*" and i == 0):
            return line[:i].rstrip()
    return line.rstrip()


def excerpt(rel, label, count):
    path = os.path.realpath(os.path.join(ROOT, rel))
    if not path.startswith(os.path.realpath(ROOT) + os.sep):
        sys.exit(f"excerpts: {rel} is outside the repository")
    lines = open(path, encoding="latin-1").read().splitlines()
    start = [i for i, z in enumerate(lines) if re.match(rf"{re.escape(label)}:", z)]
    if len(start) != 1:
        sys.exit(f"excerpts: label {label} found {len(start)} times in {rel}")
    out = [s for s in map(statement, lines[start[0]:]) if s][:count]
    return "".join(s.expandtabs(8) + "\n" for s in out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true",
                    help="write nothing, stop when an excerpt is out of date")
    a = ap.parse_args()
    count, stale = 0, []
    for path in sorted(glob.glob(os.path.join(ROOT, "docs/developer/*.md"))):
        old = open(path, encoding="utf-8").read()
        new, n = BLOCK.subn(lambda m: m.group(1) + "```\n" + excerpt(
            m.group(2), m.group(3), int(m.group(4))) + "```\n", old)
        rel = os.path.relpath(path, ROOT)
        if n != len(MARKER.findall(old)):
            sys.exit(f"excerpts: {rel}: a marker without its code block")
        count += n
        if new != old:
            stale.append(rel)
            if not a.check:
                with open(path, "w", encoding="utf-8") as f:
                    f.write(new)
    if a.check and stale:
        sys.exit("excerpts: out of date: " + ", ".join(stale))
    print(f"excerpts: {count} current" +
          (f", rewritten: {', '.join(stale)}" if stale else ""))


if __name__ == "__main__":
    main()
