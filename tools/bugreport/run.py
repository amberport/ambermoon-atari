#!/usr/bin/env python3
"""Try BUGREPRT.TOS in Hatari: CRASH.TOS crashes first, then BUGREPRT reports.

run.py NAME MACHINE CPULEVEL CLOCK TOS [extra hatari args...]
  e.g. run.py st000 st 0 8 etos192uk.img
       run.py st030 st 3 32 etos256uk.img
       CRASH=0 run.py st030nc st 3 32 etos256uk.img --compat

Needs tools/bugreport/baue.sh first (programs in build/bugreport/).
The run lands in build/bugreport/runs/NAME/: AUTO/1CRASH.PRG and
AUTO/2BUGREP.PRG, a fake AMBFILES/START.TXT, BUGREPRT.TXT, the console
output, Hatari's log and a screenshot.  Keys go through --cmd-fifo:
space past EmuTOS's panic screen, then space to end BUGREPRT.
CRASH=0 leaves out the crash (BUGREPRT alone, no record at $380).
"""
import os, sys, shutil, subprocess, time

HERE = os.path.dirname(os.path.abspath(__file__))
BUILD = os.path.normpath(os.path.join(HERE, "..", "..", "build", "bugreport"))

if len(sys.argv) < 6:
    sys.exit(__doc__)
name, mach, cpu, clk, tos = sys.argv[1:6]
extra = sys.argv[6:]
tos = os.path.abspath(tos)
crash = os.environ.get("CRASH", "1") == "1"
for prog in ("BUGREPRT.TOS", "CRASH.TOS"):
    if not os.path.exists(os.path.join(BUILD, prog)):
        sys.exit(f"{BUILD}/{prog} missing: run tools/bugreport/baue.sh first")

D = os.path.join(BUILD, "runs", name)
shutil.rmtree(D, ignore_errors=True)
for sub in ("AUTO", "AMBFILES", "shots"):
    os.makedirs(os.path.join(D, sub))
if crash:
    shutil.copy(os.path.join(BUILD, "CRASH.TOS"), f"{D}/AUTO/1CRASH.PRG")
shutil.copy(os.path.join(BUILD, "BUGREPRT.TOS"), f"{D}/AUTO/2BUGREP.PRG")
open(f"{D}/AMBFILES/START.TXT", "wb").write(
    b" Ambermoon Atari 0.9.5.1 (test)\r\n Program at $0002E604 (ST-RAM)\r\n")

fifo = f"{D}/fifo"
env = dict(os.environ, SDL_VIDEODRIVER="dummy", SDL_AUDIODRIVER="dummy")
cmd = ["hatari", "--configfile", "/dev/null", "--machine", mach, "--cpulevel", cpu,
       "--cpuclock", clk, "--tos", tos, "--harddrive", D, "--gemdos-drive", "C",
       "--memsize", "4", "--sound", "off", "--conout", "2",
       "--screenshot-dir", f"{D}/shots", "--cmd-fifo", fifo] + extra
p = subprocess.Popen(cmd, cwd=D, env=env, stdout=open(f"{D}/console.txt", "wb"),
                     stderr=open(f"{D}/hatari.log", "wb"))

def send(m):
    with open(fifo, "w") as f:
        f.write(m + "\n")

for _ in range(50):
    if os.path.exists(fifo):
        break
    time.sleep(0.2)
time.sleep(8)
if crash:
    send("hatari-event keypress 57")   # past EmuTOS's panic screen
    time.sleep(8)
send("hatari-shortcut screenshot")
time.sleep(1)
send("hatari-event keypress 57")       # BUGREPRT: a key ends it
time.sleep(3)
send("hatari-shortcut quit")
try:
    p.wait(10)
except subprocess.TimeoutExpired:
    p.kill()
print("exit", p.returncode, "->", D)
