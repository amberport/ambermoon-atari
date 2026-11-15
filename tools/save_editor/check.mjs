// check.mjs -- checks the save editor's code on real save games and game files.
//
//   node tools/save_editor/check.mjs PAGE PATH...
//   gjs -m tools/save_editor/check.mjs PAGE PATH...   (GNOME's JS)
//
// PAGE: the ambermoon_save_editor.html that save_editor.py wrote; its
// scripts (editor.js and the data of every version) are run here.
// A PATH that is a file is a PARTYCHR.AMB (or Party_char.amb):
//   1. read and written back without a change, it gives the same bytes
//      (plain and JH-encrypted);
//   2. with the items of every version in the page, taking off everything
//      the body wears (Thalion's Remove_item, then Auto_move_to_backpack,
//      as the page does) leaves the weight as it was, and hands and fingers
//      at zero when the backpack takes it all;
//   3. it says which versions' items the save game fits (weight, hands and
//      fingers add up); a save game that fits none counts as a difference.
// A PATH that is a folder is a game folder (AMBFILES, Amberfiles): it says
// which version the page reads from the game files there.  Written as
// FOLDER=LABEL, the label must come out (e.g. "=1.20/1.21 Deutsch").
// Exit 1 on any difference.
"use strict";

let read, readText, args, exit, isDir, listDir;
if (typeof process !== "undefined" && process.versions && process.versions.node) {
  const fs = await import("fs");
  read = (p) => new Uint8Array(fs.readFileSync(p));
  readText = (p) => fs.readFileSync(p, "utf8");
  args = process.argv.slice(2);
  exit = (c) => process.exit(c);
  isDir = (p) => fs.statSync(p).isDirectory();
  listDir = (p) => fs.readdirSync(p);
} else {                                  // gjs
  const GLib = (await import("gi://GLib")).default;
  const System = (await import("system")).default;
  read = (p) => GLib.file_get_contents(p)[1];
  readText = (p) => new TextDecoder().decode(read(p));
  args = ARGV;
  exit = (c) => System.exit(c);
  isDir = (p) => GLib.file_test(p, GLib.FileTest.IS_DIR);
  listDir = (p) => {
    const d = GLib.Dir.open(p, 0), out = [];
    for (let n = d.read_name(); n; n = d.read_name()) out.push(n);
    return out;
  };
  if (typeof globalThis.atob === "undefined") {
    globalThis.atob = (s) => {
      const b = GLib.base64_decode(s);
      let t = "";
      for (let i = 0; i < b.length; i += 8192) t += String.fromCharCode.apply(null, b.subarray(i, i + 8192));
      return t;
    };
  }
}
const page = readText(args[0]);
const scripts = [...page.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1])
  .filter((s) => s.indexOf("SaveEditor.start(") < 0);
(0, eval)(scripts.join("\n;\n") + "\nglobalThis.SaveEditor = SaveEditor;");
const T = globalThis.SaveEditor._test, C = T.C, versions = T.versions();
print(versions.length + " versions in the page: " + versions.map((v) => v.label).join(", "));

const long = (d, o) => (d[o] << 24 >>> 0) + (d[o + 1] << 16) + (d[o + 2] << 8) + d[o + 3];
let bad = 0, files = 0, moved = 0, folders = 0;
for (const arg of args.slice(1)) {
  const [path, want] = arg.split("=");
  if (isDir(path)) {
    const files = {};
    for (const n of listDir(path)) {
      files[n] = { name: n, read: () => Promise.resolve(read(path + "/" + n)) };
    }
    const r = await T.detect(files);
    const got = r ? r.v ? r.v.label + " (from " + r.how + ")" : "missing: " + r.missing : "nothing";
    const ok = want === undefined || (r && r.v && r.v.label === want);
    print((ok ? "" : "WRONG ") + path + ": " + got + (ok || want === undefined ? "" : ", wanted " + want));
    if (!ok) bad++;
    folders++;
    continue;
  }
  const raw = read(path), s = T.unwrap(raw);
  s.raw = raw;
  const back = T.wrap(s);
  if (back.length !== raw.length || back.some((x, i) => x !== raw[i])) {
    print("DIFFERENT after writing back: " + path); bad++; continue;
  }
  files++;
  s.entries = T.entriesOf(s.plain);
  s.original = s.plain.slice();
  const fit = versions.filter((v) => T.fits(v, s));
  if (!fit.length) { print(path + ": fits no version's items"); bad++; }
  else if (fit.length < versions.length) print(path + ": fits only " + fit.map((v) => v.label).join(", "));
  for (const v of versions) {
    T.setVersion(v);
    const plain = s.original.slice();
    for (const e of s.entries) {
      if (e.size < C.size) continue;
      const d = plain.subarray(e.offset, e.offset + e.size), w = long(d, C.weight);
      let all = true, any = false;
      for (let slot = 0; slot < 9; slot++) {
        const p = T.packetAt(d, slot);
        if (!p.index) continue;
        any = true;
        if (!T.backpackPlan(d, p.index, 1)) { all = false; continue; }
        const taken = T.removeFromBody(d, slot);
        for (const x of T.backpackPlan(d, taken.index, 1)) T.putPacket(d, x[0], taken, x[1]);
        moved++;
      }
      if (fit.indexOf(v) >= 0 && long(d, C.weight) !== w) {
        print(path + " character " + e.nr + " (" + v.label + "): weight " + w + " -> " + long(d, C.weight)); bad++;
      }
      if (fit.indexOf(v) >= 0 && any && all && (d[C.hands] || d[C.rings])) {
        print(path + " character " + e.nr + " (" + v.label + "): hands " + d[C.hands] + ", fingers " +
              d[C.rings] + " left after taking all off"); bad++;
      }
    }
  }
}
print(files + " files the same after writing back, " + moved + " body items taken off (all versions), " +
      folders + " folders, " + (bad ? bad + " differences" : "no difference"));
exit(bad ? 1 : 0);

function print(t) { console.log(t); }
