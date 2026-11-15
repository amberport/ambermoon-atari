// editor.js -- the save game editor's page code (tools/save_editor/).
//
// What it reads: PARTYCHR.AMB (Amiga: Party_char.amb) of one save game, an
// AMBR container with one entry per character, plain as in Thalion's
// Save.00-Save.10 or JH-encrypted as the game writes it.  PARTYDAT.SAV
// (Party_data.sav) only for who is in the party, SAVES for the slot names.
//
// The layout is Thalion's GAME_OFF.S ("PARTY character data", "character
// data", "object packets", "object data"); offsets below.
//
// What it writes: PARTYCHR.AMB only, in the form it came (the same JH key),
// with the same name.  Loading and writing back without a change gives the
// same bytes; the page checks that before it allows writing.  With write
// access to the folder (Chrome, Edge) it first copies the file to
// PARTYCHR.BAK, once per loaded save game; without (Firefox) it downloads
// the file.
//
// What a change does besides the value itself, as Thalion's code does it:
//   gold, food, item quantity   Weight_normal by Gold_weight 5, Food_weight
//                               250, the item's Weight (MAIN.S, EVENTS.S)
//   item into the backpack      the packet of EVENTS.S Dia_give: charges,
//                               enchantment, dynamic bits from the item
//   body item to the backpack   INVENTOR.S Remove_item (hands, fingers,
//                               magic bonuses, skill tax, boni; the cursed
//                               case too), then Auto_move_to_backpack
// Race, class, level, portrait are numbers only: the page sets them and
// derives nothing (the game does not either, it reads them).
//
// Which game version: a save game does not say.  The item numbers are the
// same in all versions, but Thalion changed 20 items between 1.0x and 1.2x
// (weapon bonuses, hands, a weight), and the names follow the language.
//   1. Opened through AMBFILES (or Amberfiles), the page reads the version
//      from the game files there: BUILD.TXT of our build, else the version
//      line of Text.amb, else (Thalion's 1.0x disks) AM2_CPU and the name
//      of Dictionary.<language>.
//   2. Every save game is then checked against the item tables: Thalion
//      keeps Weight_normal, Hands_occupied and Fingers_occupied as running
//      sums, so with the right table they add up from the inventory, gold
//      and food.  If the version in use does not fit and another does, the
//      page takes that one (the same language first) and says so; if the
//      game files named one that does not fit, or none fits, it warns.
//      Most save games carry none of the 20 items and fit every version:
//      then the choice changes only the names.
"use strict";

var SaveEditor = (function () {
  // ---- Thalion's offsets ---------------------------------------------
  var C = {
    sex: 1, race: 2, cls: 3, spellClasses: 4, level: 5, hands: 6, rings: 7,
    languages: 8, portrait: 10, slp: 20, tp: 22, gold: 24, food: 26,
    conditions: 30, attributes: 42, skills: 122, lp: 202, sp: 208,
    protMagic: 216, dmgMagic: 220, mbWeapon: 222, mbArmour: 224,
    exp: 238, spells: 242, weight: 270, name: 274, nameLength: 15,
    inventory: 290, size: 290 + 33 * 6
  };
  var NORMAL = 0, MAXIMUM = 2, MAGIC = 4;       // Attr/Skill/LP words
  var BODY = 9, BACKPACK = 24, PACKET = 6;
  var GOLD_WEIGHT = 5, FOOD_WEIGHT = 250, STACK = 99;
  var CURSED = 0, MULTIPLE = 2;                 // Item_bits_STATIC
  var MEMBER_NRS = 46;                          // Party_data
  var SLOT_NAME = 39, SLOTS = 10;               // Saves
  // GAME_OFF.S labels, for names a version leaves empty
  var CONDITIONS = ["Irritated", "Mad", "Asleep", "Panicked", "Blind", "Stoned",
    "Exhausted", "Fleeing", "Lamed", "Poisoned", "Petrified", "Diseased",
    "Aging", "Dead", "Ashes", "Dust"];
  var BODY_SLOTS = ["Neck", "Head", "Chest", "Right hand", "Body", "Left hand",
    "Right finger", "Feet", "Left finger"];
  var CHAR_FILES = ["PARTYCHR.AMB", "PARTY_CHAR.AMB"];
  var PARTY_FILES = ["PARTYDAT.SAV", "PARTY_DATA.SAV"];

  var versions = {}, order = [], graphics = {}, version = null;
  var save = null;        // {name, kind, key, raw, plain, entries, dir, handle, backedUp}
  var current = 0;        // index into save.entries
  var picCache = {};

  // ---- small things --------------------------------------------------
  function $(id) { return document.getElementById(id); }
  function el(tag, attrs, kids) {
    var e = document.createElement(tag);
    for (var k in attrs || {}) {
      if (k === "text") e.textContent = attrs[k];
      else if (k.slice(0, 2) === "on") e.addEventListener(k.slice(2), attrs[k]);
      else e.setAttribute(k, attrs[k]);
    }
    (kids || []).forEach(function (c) { if (c) e.appendChild(c); });
    return e;
  }
  function status(t, bad) {
    var s = $("status"); s.textContent = t; s.className = bad ? "bad" : "";
  }
  function store(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* none */ } }
  function stored(k) { try { return localStorage.getItem(k); } catch (e) { return null; } }

  // The game's characters: code page 437 (Thalion's font), $9E is sz.
  var CP437 = "ÇüéâäàåçêëèïîìÄÅ" +
    "ÉæÆôöòûùÿÖÜ¢£¥ßƒ";
  function decode(bytes) {
    var s = "";
    for (var i = 0; i < bytes.length && bytes[i]; i++) {
      var b = bytes[i];
      s += b < 128 ? String.fromCharCode(b) : b < 160 ? CP437[b - 128] : "?";
    }
    return s;
  }
  function encode(s) {
    var out = [];
    for (var i = 0; i < s.length; i++) {
      var ch = s[i], b = ch.charCodeAt(0);
      if (b >= 32 && b < 127) out.push(b);
      else if (CP437.indexOf(ch) >= 0) out.push(128 + CP437.indexOf(ch));
      else return null;
    }
    return out;
  }

  // ---- JH and AMBR ---------------------------------------------------
  function jh(data, key) {                      // XOR stream; its own inverse
    var out = new Uint8Array(data.length), k = key & 0xFFFF;
    var n = data.length & ~1;
    for (var i = 0; i < n; i += 2) {
      out[i] = data[i] ^ (k >> 8);
      out[i + 1] = data[i + 1] ^ (k & 0xFF);
      k = (k * 17 + 87) & 0xFFFF;
    }
    if (data.length & 1) out[n] = data[n] ^ (k >> 8);   // Crypt_block rounds up
    return out;
  }
  function word(d, o) { return d[o] << 8 | d[o + 1]; }
  function long(d, o) { return (d[o] << 24 >>> 0) + (d[o + 1] << 16) + (d[o + 2] << 8) + d[o + 3]; }
  function setWord(d, o, v) { v &= 0xFFFF; d[o] = v >> 8; d[o + 1] = v & 0xFF; }
  function setLong(d, o, v) { v >>>= 0; setWord(d, o, v >>> 16); setWord(d, o + 2, v & 0xFFFF); }
  function signedByte(b) { return b > 127 ? b - 256 : b; }
  function isMagic(d, s) {
    for (var i = 0; i < s.length; i++) if (d[i] !== s.charCodeAt(i)) return false;
    return true;
  }

  // -> {kind, key, plain}; plain is the AMBR file
  function unwrap(raw) {
    if (raw.length >= 4 && isMagic(raw, "JH")) {
      var key = word(raw, 0) ^ word(raw, 2);
      return { kind: "JH", key: key, plain: jh(raw.subarray(4), key) };
    }
    return { kind: "plain", key: 0, plain: raw.slice() };
  }
  function wrap(s) {
    if (s.kind !== "JH") return s.plain.slice();
    var out = new Uint8Array(s.plain.length + 4);
    out.set(s.raw.subarray(0, 4));
    out.set(jh(s.plain, s.key), 4);
    return out;
  }
  function entriesOf(plain) {
    if (!isMagic(plain, "AMBR")) throw new Error("not an AMBR container (" +
      decode(plain.subarray(0, 4)) + ")");
    var n = word(plain, 4), o = 6 + 4 * n, out = [];
    for (var i = 0; i < n; i++) {
      var size = long(plain, 6 + 4 * i);
      out.push({ nr: i + 1, offset: o, size: size });
      o += size;
    }
    if (o !== plain.length) throw new Error("the container's sizes do not add up");
    return out;
  }

  // ---- version data --------------------------------------------------
  // save_editor.py writes one addGraphics per set of pictures and one
  // addVersion per version; an item comes as an array in item_fields order.
  function addGraphics(g) {
    g.portraitPix = atob(g.portraits.data);
    g.iconPix = atob(g.icons.data);
    graphics[g.id] = g;
  }
  function addVersion(v) {
    var g = graphics[v.graphics];
    ["palette", "portrait_range", "portraits", "icons", "portraitPix", "iconPix"].forEach(function (k) {
      v[k] = g[k];
    });
    v.items = v.items.map(function (r) {
      var o = {};
      v.item_fields.forEach(function (k, i) { o[k] = r[i]; });
      return o;
    });
    versions[v.id] = v;
    order.push(v);
    if (!version || v.id === stored("save_editor.version")) version = v;
  }
  function setVersion(v) {
    version = v; picCache = {};
    var s = $("version");
    if (s) s.value = v.id;
  }

  // ---- which version -------------------------------------------------
  function lob(b) {                     // Thalion's LOB, as tools/ambtool.py
    var size = long(b, 4) & 0xFFFFFF, si = 8, di = 0, out = new Uint8Array(size);
    if (b.length >= 12 && long(b, 8) === b.length - 12) si = 12;
    while (di < size) {
      if (si >= b.length) throw new Error("LOB: cut off");
      var head = b[si++];
      for (var k = 0; k < 8 && di < size; k++, head <<= 1) {
        if (head & 0x80) { out[di++] = b[si++]; continue; }
        var b0 = b[si++], n = (b0 & 15) + 3, m = di - ((b0 << 4 & 0xFF00) | b[si++]);
        if (m < 0) throw new Error("LOB: reference before the start");
        while (n-- && di < size) out[di++] = out[m++];
      }
    }
    return b[0] > 1 && isLob(out) ? lob(out) : out;
  }
  function isLob(d) { return d.length > 8 && d[0] && d[1] === 76 && d[2] === 79 && d[3] === 66; }
  function latin1(d) {
    var s = "";
    for (var i = 0; i < d.length; i += 8192) s += String.fromCharCode.apply(null, d.subarray(i, i + 8192));
    return s;
  }
  function byVersion(number, language, how) {
    var l = language.toLowerCase();
    var v = order.filter(function (v) {
      return v.language.toLowerCase() === l &&
        v.numbers.some(function (n) { return n === number || number === "1.0x" && n.slice(0, 3) === "1.0"; });
    })[0];
    return v ? { v: v, how: how } : { missing: number + " " + language, how: how };
  }
  var DICTIONARY = { german: "Deutsch", english: "English", french: "French" };
  // the game files of a folder -> Promise of {v, how}, {missing, how} or null
  function detect(files) {
    var build = findIn(files, ["BUILD.TXT"]), text = findIn(files, ["TEXT.AMB"]);
    var cpu = findIn(files, ["AM2_CPU"]);
    var dict = Object.keys(files).map(function (n) { return /^dictionary\.(\w+)$/i.exec(n); }).filter(Boolean)[0];
    var fromText = function () {
      if (!text) return null;
      return text.read().then(function (raw) {
        var d = unwrap(raw).plain;
        if (isLob(d)) d = lob(d);
        var m = /Ambermoon v(\d\.\d\d)\0[^\0]*\/ *([^\0]+?) *\0/.exec(latin1(d));
        return m ? byVersion(m[1], m[2], text.name) : null;
      });
    };
    var fromDisks = function () {
      if (!cpu || !dict || !DICTIONARY[dict[1].toLowerCase()]) return null;
      return byVersion("1.0x", DICTIONARY[dict[1].toLowerCase()], "AM2_CPU, " + dict[0]);
    };
    var steps = [];
    if (build) {
      steps.push(function () {
        return build.read().then(function (raw) {
          var m = /for the game files [^\n]*v(\d\.\d\d)[^\n]*\/ *([^\s\/]+)/.exec(latin1(raw));
          return m ? byVersion(m[1], m[2], build.name) : null;
        });
      });
    }
    steps.push(fromText, fromDisks);
    return steps.reduce(function (p, step) {
      return p.then(function (r) { return r || step(); });
    }, Promise.resolve(null)).catch(function () { return null; });
  }

  // Do weight, hands and fingers of every character add up from v's items?
  function fits(v, s) {
    return s.entries.every(function (e) {
      if (e.size < C.size) return true;
      var d = s.original.subarray(e.offset, e.offset + e.size);
      if (!d[C.name]) return true;
      var w = word(d, C.gold) * GOLD_WEIGHT + word(d, C.food) * FOOD_WEIGHT, h = 0, r = 0;
      for (var slot = 0; slot < BODY + BACKPACK; slot++) {
        var p = packetAt(d, slot);
        if (!p.index) continue;
        var it = v.items[p.index - 1];
        if (!it) return false;
        w += p.qty * it.weight;
        if (slot < BODY) { h += it.hands; r += it.rings; }
      }
      return w === long(d, C.weight) && h === d[C.hands] && r === d[C.rings];
    });
  }
  function labels(list) { return list.map(function (v) { return v.label; }).join(", "); }
  // found: what detect() said of the folder, or null -> {text, bad}
  function checkVersion(s, found) {
    var fit = order.filter(function (v) { return fits(v, s); });
    if (found && found.missing) {
      return { text: "the game files there are " + found.missing + " (" + found.how +
               "), which this page does not have; using " + version.label, bad: true };
    }
    var named = found && found.v === version ? version.label + " (from " + found.how + ")" : "";
    if (fit.indexOf(version) >= 0) {
      return { text: named ? "version " + named : fit.length < order.length ?
               "version " + version.label + ": the weights fit it" : "", bad: false };
    }
    if (!fit.length) {
      return { text: "the weights fit the items of no version: check the version " +
               "(was the save game changed by another tool?)", bad: true };
    }
    if (named) {
      return { text: "version " + named + ", but the weights fit only " + labels(fit), bad: true };
    }
    var was = version;
    setVersion(fit.filter(function (v) { return v.language === was.language; })[0] || fit[0]);
    return { text: "version " + version.label + ": the weights fit its items, not those of " +
             was.label, bad: false };
  }

  // A picture as a data URL; colour 0 of an icon is transparent.
  function picture(kind, n) {
    var key = kind + n;
    if (picCache[key]) return picCache[key];
    var g = kind === "p" ? version.portraits : version.icons;
    var pix = kind === "p" ? version.portraitPix : version.iconPix;
    if (n < 0 || n >= g.count) return "";
    var cv = document.createElement("canvas");
    cv.width = g.w; cv.height = g.h;
    var cx = cv.getContext("2d"), img = cx.createImageData(g.w, g.h);
    var base = n * g.w * g.h;
    for (var y = 0; y < g.h; y++) {
      for (var x = 0; x < g.w; x++) {
        var c = pix.charCodeAt(base + y * g.w + x), o = 4 * (y * g.w + x);
        if (kind === "i" && c === 0) continue;
        var hex = kind === "p" && c === 25 ? version.portrait_range[y + 1] : version.palette[c];
        img.data[o] = parseInt(hex.substr(1, 2), 16);
        img.data[o + 1] = parseInt(hex.substr(3, 2), 16);
        img.data[o + 2] = parseInt(hex.substr(5, 2), 16);
        img.data[o + 3] = 255;
      }
    }
    cx.putImageData(img, 0, 0);
    return (picCache[key] = cv.toDataURL());
  }
  function item(index) { return version.items[index - 1]; }
  function nameOr(list, i, fallback) {
    var n = (version.names[list] || [])[i];
    return n ? n : fallback !== undefined ? fallback : "#" + i;
  }

  // ---- a character ---------------------------------------------------
  function bytesOf(e) { return save.plain.subarray(e.offset, e.offset + e.size); }
  function packetAt(d, slot) {          // slot 0..32
    var o = C.inventory + slot * PACKET;
    return { o: o, qty: d[o], charges: d[o + 1], ench: d[o + 2], dyn: d[o + 3],
             index: word(d, o + 4) };
  }
  function addWeight(d, delta) { setLong(d, C.weight, long(d, C.weight) + delta); }

  // INVENTOR.S Positive_boni / Negative_boni, byte for byte
  function boni(d, it, sign) {
    var pos = sign > 0;
    var lp = pos ? signedByte(it.lp) : it.lp, sp = pos ? signedByte(it.sp) : it.sp;
    setWord(d, C.lp + MAGIC, word(d, C.lp + MAGIC) + sign * lp);
    setWord(d, C.sp + MAGIC, word(d, C.sp + MAGIC) + sign * sp);
    if (it.attr_v) {
      var a = C.attributes + (signedByte(it.attr) & 0xFFFF) * 8 + MAGIC;
      setWord(d, a, word(d, a) + sign * it.attr_v);
    }
    if (it.skill_v) {
      var s = C.skills + (signedByte(it.skill) & 0xFFFF) * 8 + MAGIC;
      setWord(d, s, word(d, s) + sign * it.skill_v);
    }
    setWord(d, C.protMagic, word(d, C.protMagic) + sign * it.prot);
    setWord(d, C.dmgMagic, word(d, C.dmgMagic) + sign * it.dmg);
  }
  // INVENTOR.S Remove_item for a body slot (0..8)
  function removeFromBody(d, slot) {
    var p = packetAt(d, slot), it = item(p.index);
    d[C.hands] = (d[C.hands] - it.hands) & 0xFF;
    d[C.rings] = (d[C.rings] - it.rings) & 0xFF;
    setWord(d, C.mbWeapon, word(d, C.mbWeapon) - it.weapon_mb);
    setWord(d, C.mbArmour, word(d, C.mbArmour) - it.armour_mb);
    // the skill tax: Thalion steps by 6 here, not by Skill_data_size
    if (it.skill1) {
      var t1 = C.skills + MAGIC + (it.skill1 - 1) * 6;
      setWord(d, t1, word(d, t1) + it.malus1);
    }
    if (it.skill2) {
      var t2 = C.skills + MAGIC + (it.skill2 - 1) * 6;
      setWord(d, t2, word(d, t2) + it.malus2);
    }
    boni(d, it, it.bits & 1 << CURSED ? 1 : -1);
    addWeight(d, -it.weight);
    setWord(d, p.o + 4, 0);
    return p;
  }
  // Where a packet of qty items would go: INVENTOR.S Auto_move_to_backpack
  function backpackPlan(d, index, qty) {
    var it = item(index), plan = [], left = qty;
    if (it.bits & 1 << MULTIPLE) {
      for (var s = BODY; s < BODY + BACKPACK && left; s++) {
        var p = packetAt(d, s);
        if (p.index === index && p.qty <= STACK) {
          var n = Math.min(left, STACK - p.qty);
          if (n > 0) { plan.push([s, n]); left -= n; }
        }
      }
    }
    for (var f = BODY; f < BODY + BACKPACK && left; f++) {
      if (!packetAt(d, f).index && !plan.some(function (x) { return x[0] === f; })) {
        plan.push([f, left]); left = 0;
      }
    }
    return left ? null : plan;
  }
  function putPacket(d, slot, src, qty) {
    var o = C.inventory + slot * PACKET;
    if (word(d, o + 4) === src.index) d[o] += qty;
    else {
      d[o] = qty; d[o + 1] = src.charges; d[o + 2] = src.ench; d[o + 3] = src.dyn;
      setWord(d, o + 4, src.index);
    }
    addWeight(d, item(src.index).weight * qty);
  }
  function newPacket(index) {            // EVENTS.S Dia_give
    var it = item(index);
    return { index: index, charges: it.charges, ench: it.ench, dyn: it.dyn };
  }

  // ---- loading -------------------------------------------------------
  function findIn(files, names) {
    for (var k in files) if (names.indexOf(k.toUpperCase()) >= 0) return files[k];
    return null;
  }
  // files: {name: {read: () => Promise<Uint8Array>, handle?}}; dir: a
  // FileSystemDirectoryHandle with this folder, or null
  function openSlot(files, dir, label, found) {
    var f = findIn(files, CHAR_FILES);
    if (!f) { status("no PARTYCHR.AMB in " + label, true); return; }
    var party = findIn(files, PARTY_FILES);
    Promise.all([f.read(), party ? party.read() : null]).then(function (r) {
      var raw = r[0], s = unwrap(raw);
      s.raw = raw; s.name = f.name; s.dir = dir; s.label = label;
      s.entries = entriesOf(s.plain);
      s.original = s.plain.slice();
      s.writable = equal(wrap(s), raw);
      s.members = [];
      if (r[1]) {
        var pd = unwrap(r[1]).plain;
        for (var i = 0; i < 6; i++) s.members.push(word(pd, MEMBER_NRS + 2 * i));
      }
      save = s;
      var note = checkVersion(s, found || null);
      var first = s.entries.filter(function (e) { return e.size >= C.size; })[0];
      current = s.members[0] ? s.members[0] - 1 : first ? first.nr - 1 : 0;
      status(label + ": " + s.name + ", " + (s.kind === "JH" ? "JH-encrypted" : "plain") +
             (s.writable ? "" : " -- cannot be written back the same, read only") +
             (note.text ? "; " + note.text : ""), !s.writable || note.bad);
      render();
    }).catch(function (e) { status(label + ": " + e.message, true); });
  }
  function equal(a, b) {
    if (a.length !== b.length) return false;
    for (var i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
    return true;
  }
  // a folder: AMBFILES with SAVES and SAVE.nn (also when it holds the
  // game's working PARTYCHR.AMB), or one save game (SAVE.nn)
  function openFolder(files, dirs, dir, label) {
    detect(files).then(function (found) {
      if (found && found.v) setVersion(found.v);
      var slots = Object.keys(dirs).filter(function (n) { return /^save\.\d\d$/i.test(n); }).sort();
      if (!slots.length) {
        if (findIn(files, CHAR_FILES)) openSlot(files, dir, label, found);
        else status(label + ": no save game here (PARTYCHR.AMB or SAVE.nn)", true);
        return;
      }
      var names = findIn(files, ["SAVES"]);
      return (names ? names.read() : Promise.resolve(null)).then(function (d) {
        var box = $("slots"); box.innerHTML = "";
        box.appendChild(el("span", { text: "Save game: " }));
        slots.forEach(function (n) {
          var nr = parseInt(n.slice(5), 10), title = nr ? "" : "new game";
          if (d && nr >= 1 && nr <= SLOTS) {
            title = decode(d.subarray(2 + (nr - 1) * SLOT_NAME, 2 + nr * SLOT_NAME));
          }
          box.appendChild(el("button", {
            text: n.toUpperCase() + (title ? " " + title : ""),
            onclick: function () {
              dirs[n]().then(function (r) { openSlot(r.files, r.dir, n.toUpperCase(), found); });
            }
          }));
        });
        box.hidden = false;
        status(label + ": choose a save game" + (found && found.v ? " (version " + found.v.label +
               ", from " + found.how + ")" : found ? " (" + found.missing + " is not in this page)" : ""),
               !!(found && found.missing));
      });
    }).catch(function (e) { status(label + ": " + e.message, true); });
  }

  // File System Access API: a handle we may write to
  function fromHandle(dir) {
    var files = {}, dirs = {}, todo = [];
    return (async function () {
      for await (var entry of dir.values()) {
        if (entry.kind === "file") {
          (function (h) {
            files[h.name] = { name: h.name, handle: h,
              read: function () { return h.getFile().then(fileBytes); } };
          })(entry);
        } else {
          (function (h) { dirs[h.name] = function () { return fromHandle(h); }; })(entry);
        }
      }
      return { files: files, dirs: dirs, dir: dir };
    })();
  }
  function fileBytes(file) {
    return file.arrayBuffer().then(function (b) { return new Uint8Array(b); });
  }
  function pickFolder() {
    window.showDirectoryPicker({ mode: "readwrite", id: "ambermoon-saves" }).then(function (dir) {
      return fromHandle(dir).then(function (r) { openFolder(r.files, r.dirs, r.dir, dir.name); });
    }).catch(function (e) { if (e.name !== "AbortError") status(e.message, true); });
  }
  // <input type=file webkitdirectory> or a dropped folder: read only
  function fromFileList(list) {
    var tree = {};
    Array.prototype.forEach.call(list, function (f) {
      var parts = (f.webkitRelativePath || f.name).split("/");
      var node = tree;
      for (var i = 1; i < parts.length - 1; i++) node = node[parts[i]] = node[parts[i]] || {};
      node["\u0000" + parts[parts.length - 1]] = f;
    });
    return tree;
  }
  function treeToFolder(tree) {
    var files = {}, dirs = {};
    Object.keys(tree).forEach(function (k) {
      if (k[0] === "\u0000") {
        var f = tree[k];
        files[f.name] = { name: f.name, read: function () { return fileBytes(f); } };
      } else {
        dirs[k] = function () { return Promise.resolve(treeToFolder(tree[k])); };
      }
    });
    return { files: files, dirs: dirs, dir: null };
  }
  function chooseFiles(input) {
    var list = input.files;
    if (!list.length) return;
    var root = (list[0].webkitRelativePath || "").split("/")[0];
    if (root) {
      var r = treeToFolder(fromFileList(list));
      openFolder(r.files, r.dirs, null, root);
    } else {
      var files = {};
      Array.prototype.forEach.call(list, function (f) {
        files[f.name] = { name: f.name, read: function () { return fileBytes(f); } };
      });
      openSlot(files, null, list[0].name);
    }
    input.value = "";
  }
  function dropped(ev) {
    ev.preventDefault();
    document.body.classList.remove("drag");
    var items = Array.prototype.slice.call(ev.dataTransfer.items || []);
    var first = items[0];
    if (first && first.getAsFileSystemHandle) {
      Promise.all(items.map(function (i) { return i.getAsFileSystemHandle(); })).then(function (hs) {
        if (hs[0] && hs[0].kind === "directory") {
          return hs[0].requestPermission({ mode: "readwrite" }).then(function () {
            return fromHandle(hs[0]).then(function (r) { openFolder(r.files, r.dirs, r.dir, hs[0].name); });
          });
        }
        var files = {};
        hs.forEach(function (h) {
          files[h.name] = { name: h.name, read: function () { return h.getFile().then(fileBytes); } };
        });
        openSlot(files, null, hs[0].name);
      }).catch(function (e) { status(e.message, true); });
      return;
    }
    var entry = first && first.webkitGetAsEntry && first.webkitGetAsEntry();
    if (entry && entry.isDirectory) {
      readEntry(entry).then(function (tree) {
        var r = treeToFolder(tree);
        openFolder(r.files, r.dirs, null, entry.name);
      });
      return;
    }
    var fs = {};
    Array.prototype.forEach.call(ev.dataTransfer.files, function (f) {
      fs[f.name] = { name: f.name, read: function () { return fileBytes(f); } };
    });
    if (Object.keys(fs).length) openSlot(fs, null, Object.keys(fs)[0]);
  }
  function readEntry(entry) {          // a dropped folder without handles
    return new Promise(function (done) {
      var tree = {}, reader = entry.createReader(), all = [];
      (function more() {
        reader.readEntries(function (batch) {
          if (batch.length) { all = all.concat(batch); more(); return; }
          Promise.all(all.map(function (e) {
            if (e.isDirectory) return readEntry(e).then(function (t) { tree[e.name] = t; });
            return new Promise(function (ok) {
              e.file(function (f) { tree["\u0000" + f.name] = f; ok(); });
            });
          })).then(function () { done(tree); });
        });
      })();
    });
  }

  // ---- writing -------------------------------------------------------
  function changed() { return save && !equal(save.plain, save.original); }
  function write() {
    if (!save || !save.writable) return;
    var data = wrap(save);
    if (save.dir) {
      var base = save.name.replace(/\.[^.]*$/, "");
      var bak = base + (save.name === save.name.toUpperCase() ? ".BAK" : ".bak");
      var steps = save.backedUp ? Promise.resolve() : writeFile(save.dir, bak, save.raw);
      steps.then(function () {
        save.backedUp = true;
        return writeFile(save.dir, save.name, data);
      }).then(function () {
        save.raw = data; save.original = save.plain.slice();
        status("written: " + save.label + "/" + save.name + " (the old one in " + bak + ")");
        render();
      }).catch(function (e) { status("not written: " + e.message, true); });
      return;
    }
    var a = el("a", { href: URL.createObjectURL(new Blob([data])), download: save.name });
    document.body.appendChild(a); a.click(); a.remove();
    status("downloaded " + save.name + ": put it into " + save.label +
           " in place of the old one (keep a copy of that)");
  }
  function writeFile(dir, name, data) {
    return dir.getFileHandle(name, { create: true }).then(function (h) {
      return h.createWritable();
    }).then(function (w) {
      return w.write(data).then(function () { return w.close(); });
    });
  }
  function revert() {
    if (!save) return;
    save.plain = save.original.slice();
    render();
    status("changes undone");
  }

  // ---- the page ------------------------------------------------------
  function render() {
    $("save").disabled = !changed() || !save.writable;
    $("revert").disabled = !changed();
    var list = $("chars"); list.innerHTML = "";
    $("main").hidden = !save;
    if (!save) return;
    var order = save.members.filter(Boolean).map(function (n) { return n - 1; });
    save.entries.forEach(function (e, i) { if (order.indexOf(i) < 0) order.push(i); });
    order.forEach(function (i) {
      var e = save.entries[i];
      if (e.size < C.size) return;
      var d = bytesOf(e), name = decode(d.subarray(C.name, C.name + C.nameLength));
      if (!name) return;
      var inParty = save.members.indexOf(e.nr) >= 0;
      list.appendChild(el("button", {
        "class": "char" + (i === current ? " on" : ""), title: "character " + e.nr,
        onclick: function () { current = i; render(); }
      }, [el("img", { src: picture("p", d[C.portrait] - 1), alt: "" }),
          el("span", { text: name }),
          inParty ? el("small", { text: "party" }) : null]));
    });
    renderCharacter();
  }

  function field(label, get, set, opts) {
    opts = opts || {};
    var input = el("input", { type: "number", min: opts.min || 0, max: opts.max || 65535,
                              value: get() });
    input.addEventListener("change", function () {
      var v = Math.max(+input.min, Math.min(+input.max, Math.floor(+input.value || 0)));
      set(v); render();
    });
    return el("label", { "class": "f" + (opts.warn ? " warn" : ""), title: opts.title || "" },
              [el("span", { text: label }), input]);
  }
  function select(label, list, value, set, opts) {
    opts = opts || {};
    var s = el("select");
    list.forEach(function (n, i) {
      if (!n && i !== value) return;
      var o = el("option", { value: i, text: n || "#" + i });
      if (i === value) o.selected = true;
      s.appendChild(o);
    });
    s.addEventListener("change", function () { set(+s.value); render(); });
    return el("label", { "class": "f" + (opts.warn ? " warn" : ""), title: opts.title || "" },
              [el("span", { text: label }), s]);
  }
  function bits(title, names, value, count, set, fallback) {
    var box = el("div", { "class": "bits" }, [el("h3", { text: title })]);
    for (var b = 0; b < count; b++) {
      (function (b) {
        var name = names[b] || (fallback ? fallback[b] : "");
        if (!name && !(value & 1 << b)) return;
        var c = el("input", { type: "checkbox" });
        c.checked = !!(value & 1 << b);
        c.addEventListener("change", function () { set(c.checked ? value | 1 << b : value & ~(1 << b)); render(); });
        var extra = fallback && fallback[b] && names[b] && names.indexOf(names[b]) !== b ? " (" + fallback[b] + ")" : "";
        box.appendChild(el("label", { "class": "bit" }, [c, el("span", { text: (name || "bit " + b) + extra })]));
      })(b);
    }
    return box;
  }
  function section(title, kids) {
    return el("section", {}, [el("h2", { text: title })].concat(kids));
  }

  function renderCharacter() {
    var box = $("char"); box.innerHTML = "";
    var e = save.entries[current];
    if (!e || e.size < C.size) return;
    var d = bytesOf(e), N = version.names;
    var w = function (o) { return function () { return word(d, o); }; };
    var sw = function (o) { return function (v) { setWord(d, o, v); }; };

    // identity
    var nameIn = el("input", { type: "text", maxlength: C.nameLength,
                               value: decode(d.subarray(C.name, C.name + C.nameLength)) });
    nameIn.addEventListener("change", function () {
      var b = encode(nameIn.value.toUpperCase().trim());
      if (!b || !b.length) { status("the name takes A-Z, digits and the game's umlauts", true); render(); return; }
      for (var i = 0; i < C.nameLength + 1; i++) d[C.name + i] = i < b.length && i < C.nameLength ? b[i] : 0;
      render();
    });
    var portrait = el("button", { "class": "portrait", title: "choose another portrait",
                                  onclick: function () { pickPortrait(d); } },
                      [el("img", { src: picture("p", d[C.portrait] - 1), alt: "portrait" })]);
    box.appendChild(section("Character " + e.nr, [
      el("div", { "class": "who" }, [portrait, el("div", { "class": "grid" }, [
        el("label", { "class": "f wide" }, [el("span", { text: "Name" }), nameIn]),
        select("Sex", ["male", "female"], d[C.sex], function (v) { d[C.sex] = v; }),
        select("Race", N.races, d[C.race], function (v) { d[C.race] = v; },
               { warn: true, title: "only the number changes; maxima and age stay" }),
        select("Class", N.classes, d[C.cls], function (v) { d[C.cls] = v; },
               { warn: true, title: "only the number changes; spell classes, levels and points stay" }),
        field("Level", function () { return d[C.level]; }, function (v) { d[C.level] = v; },
              { max: 255, warn: true, title: "only the number; LP, SP and points do not grow with it" }),
        field("Experience", function () { return long(d, C.exp); },
              function (v) { setLong(d, C.exp, v); }, { max: 2147483647 })
      ])])
    ]));

    // resources
    box.appendChild(section("Resources", [el("div", { "class": "grid" }, [
      field("Gold", w(C.gold), function (v) {
        addWeight(d, (v - word(d, C.gold)) * GOLD_WEIGHT); setWord(d, C.gold, v);
      }, { max: 32767 }),
      field("Food", w(C.food), function (v) {
        addWeight(d, (v - word(d, C.food)) * FOOD_WEIGHT); setWord(d, C.food, v);
      }, { max: 32767 }),
      field("Training points", w(C.tp), sw(C.tp), { max: 32767 }),
      field("Spell learn points", w(C.slp), sw(C.slp), { max: 32767 }),
      field("LP", w(C.lp + NORMAL), sw(C.lp + NORMAL), { max: 32767 }),
      field("LP maximum", w(C.lp + MAXIMUM), sw(C.lp + MAXIMUM),
            { max: 32767, title: "without the bonus of items: +" + word(d, C.lp + MAGIC) }),
      field("SP", w(C.sp + NORMAL), sw(C.sp + NORMAL), { max: 32767 }),
      field("SP maximum", w(C.sp + MAXIMUM), sw(C.sp + MAXIMUM),
            { max: 32767, title: "without the bonus of items: +" + word(d, C.sp + MAGIC) }),
      el("div", { "class": "f ro" }, [el("span", { text: "Weight" }),
        el("b", { text: (long(d, C.weight) / 1000).toFixed(3) + " kg" })])
    ])]));

    // attributes and skills
    function table(title, names, base, count) {
      var t = el("table", {}, [el("tr", {}, [el("th", { text: title }), el("th", { text: "value" }),
        el("th", { text: "maximum" }), el("th", { text: "items" })])]);
      for (var i = 0; i < count; i++) {
        var o = base + 8 * i;
        t.appendChild(el("tr", {}, [el("td", { text: names[i] || "#" + i }),
          el("td", {}, [field("", w(o + NORMAL), sw(o + NORMAL), { max: 999 })]),
          el("td", {}, [field("", w(o + MAXIMUM), sw(o + MAXIMUM), { max: 999 })]),
          el("td", { "class": "ro", text: (word(d, o + MAGIC) << 16 >> 16).toString() })]));
      }
      return t;
    }
    box.appendChild(section("Attributes and skills", [el("div", { "class": "two" }, [
      table("Attribute", N.attributes, C.attributes, 9),
      table("Skill", N.skills, C.skills, 10)])]));

    // conditions, languages
    box.appendChild(section("Conditions and languages", [el("div", { "class": "two" }, [
      bits("Conditions", N.conditions, word(d, C.conditions), 16,
           function (v) { setWord(d, C.conditions, v); }, CONDITIONS),
      bits("Languages", N.languages, d[C.languages], 8, function (v) { d[C.languages] = v; })])]));

    // spells
    var spells = [bits("Spell classes it may learn", N.spell_classes, d[C.spellClasses], 8,
                       function (v) { d[C.spellClasses] = v; })];
    for (var k = 0; k < 7; k++) {
      if (!N.spell_classes[k]) continue;
      (function (k) {
        var o = C.spells + 4 * k, v = long(d, o), names = [""];
        for (var n = 0; n < 30; n++) names.push(N.spells[k * 30 + n] || "");
        var b = bits(N.spell_classes[k], names, v, 31, function (nv) { setLong(d, o, nv); });
        b.classList.add("spells");
        spells.push(b);
      })(k);
    }
    box.appendChild(section("Spells", [el("div", { "class": "spellbox" }, spells)]));

    // inventory
    var body = el("div", { "class": "body" }), pack = el("div", { "class": "pack" });
    for (var s = 0; s < BODY + BACKPACK; s++) {
      (function (s) {
        var p = packetAt(d, s), it = p.index ? item(p.index) : null;
        var cell = el("button", { "class": "slot" + (it ? "" : " empty"),
          title: it ? it.name + (p.qty > 1 ? " x" + p.qty : "") : s < BODY ? BODY_SLOTS[s] : "empty: add an item",
          onclick: function () { slotDetails(d, s); } },
          [it ? el("img", { src: picture("i", it.pic), alt: it.name }) : null,
           it && p.qty > 1 ? el("small", { text: p.qty }) : null]);
        (s < BODY ? body : pack).appendChild(cell);
      })(s);
    }
    box.appendChild(section("Inventory", [el("div", { "class": "inv" }, [
      el("div", {}, [el("h3", { text: "Body" }), body]),
      el("div", {}, [el("h3", { text: "Backpack" }), pack]),
      el("div", { id: "slotinfo", "class": "slotinfo" },
         [el("p", { text: "Click a slot. An empty backpack slot takes a new item; " +
                          "what the body wears goes back to the backpack, as in the game." })])])]));
  }

  function slotDetails(d, s) {
    var info = $("slotinfo"); info.innerHTML = "";
    var p = packetAt(d, s), it = p.index ? item(p.index) : null;
    if (!it) {
      if (s < BODY) { info.appendChild(el("p", { text: BODY_SLOTS[s] + ": empty. Items are put on in the game." })); return; }
      pickItem(d, s);
      return;
    }
    var kids = [el("div", { "class": "it" }, [el("img", { src: picture("i", it.pic), alt: "" }),
      el("div", {}, [el("b", { text: it.name }),
        el("div", { text: nameOr("item_types", it.type - 1, "") + ", " + it.weight + " g" +
                     (it.bits & 1 << CURSED ? ", cursed" : "") })])])];
    if (s >= BODY) {
      if (it.bits & 1 << MULTIPLE) {
        kids.push(field("Quantity", function () { return p.qty; }, function (v) {
          addWeight(d, (v - p.qty) * it.weight); d[p.o] = v;
        }, { min: 1, max: STACK }));
      }
      kids.push(el("button", { text: "Remove from the backpack", onclick: function () {
        addWeight(d, -it.weight * p.qty);
        for (var i = 0; i < PACKET; i++) d[p.o + i] = 0;
        render();
      } }));
    } else {
      kids.push(el("p", { text: BODY_SLOTS[s] }));
      kids.push(el("button", { text: "Take off, into the backpack", onclick: function () {
        if (!backpackPlan(d, p.index, 1)) { status("the backpack is full", true); return; }
        var src = removeFromBody(d, s);
        backpackPlan(d, src.index, 1).forEach(function (x) { putPacket(d, x[0], src, x[1]); });
        render();
      } }));
    }
    kids.forEach(function (k) { info.appendChild(k); });
  }

  // ---- pickers -------------------------------------------------------
  function dialog(title, build) {
    var dlg = $("dialog");
    dlg.innerHTML = "";
    dlg.appendChild(el("div", { "class": "dhead" }, [el("b", { text: title }),
      el("button", { text: "Close", onclick: function () { dlg.close(); } })]));
    build(dlg);
    dlg.showModal();
  }
  function pickPortrait(d) {
    dialog("Portrait", function (dlg) {
      var g = el("div", { "class": "pgrid" });
      for (var n = 1; n <= version.portraits.count; n++) {
        (function (n) {
          g.appendChild(el("button", { "class": n === d[C.portrait] ? "on" : "", title: "portrait " + n,
            onclick: function () { d[C.portrait] = n; dlg.close(); render(); } },
            [el("img", { src: picture("p", n - 1), alt: n })]));
        })(n);
      }
      dlg.appendChild(g);
    });
  }
  function pickItem(d, slot) {
    dialog("Item for backpack slot " + (slot - BODY + 1), function (dlg) {
      var search = el("input", { type: "search", placeholder: "name" });
      var type = el("select", {}, [el("option", { value: "", text: "all types" })]);
      version.names.item_types.forEach(function (n, i) {
        if (n) type.appendChild(el("option", { value: i + 1, text: n }));
      });
      var qty = el("input", { type: "number", min: 1, max: STACK, value: 1, title: "quantity" });
      var list = el("div", { "class": "ilist" });
      function fill() {
        list.innerHTML = "";
        var q = search.value.trim().toUpperCase();
        version.items.forEach(function (it, i) {
          if (!it.name || q && it.name.toUpperCase().indexOf(q) < 0) return;
          if (type.value && it.type !== +type.value) return;
          list.appendChild(el("button", { title: "item " + (i + 1),
            onclick: function () {
              var n = it.bits & 1 << MULTIPLE ? Math.max(1, Math.min(STACK, +qty.value || 1)) : 1;
              putPacket(d, slot, newPacket(i + 1), n);
              dlg.close(); render();
            } },
            [el("img", { src: picture("i", it.pic), alt: "" }), el("span", { text: it.name }),
             el("small", { text: nameOr("item_types", it.type - 1, "") })]));
        });
      }
      search.addEventListener("input", fill);
      type.addEventListener("change", fill);
      dlg.appendChild(el("div", { "class": "dtools" }, [search, type,
        el("label", {}, [el("span", { text: " quantity (stackable items) " }), qty])]));
      dlg.appendChild(list);
      fill();
      setTimeout(function () { search.focus(); }, 0);
    });
  }

  // ---- start ---------------------------------------------------------
  function start() {
    var vs = $("version");
    order.forEach(function (v) { vs.appendChild(el("option", { value: v.id, text: v.label })); });
    if (version) vs.value = version.id;
    vs.addEventListener("change", function () {
      store("save_editor.version", vs.value);
      setVersion(versions[vs.value]);
      if (save && !fits(version, save)) {
        status("the weights of this save game do not fit the items of " + version.label, true);
      }
      render();
    });
    if (window.showDirectoryPicker) {
      $("open").addEventListener("click", pickFolder);
    } else {
      $("open").addEventListener("click", function () { $("folder").click(); });
      $("hint").textContent = "This browser cannot write into a folder: the changed " +
        "PARTYCHR.AMB comes as a download.";
    }
    $("folder").addEventListener("change", function () { chooseFiles(this); });
    $("file").addEventListener("change", function () { chooseFiles(this); });
    $("openfile").addEventListener("click", function () { $("file").click(); });
    $("save").addEventListener("click", write);
    $("revert").addEventListener("click", revert);
    document.addEventListener("dragover", function (e) { e.preventDefault(); document.body.classList.add("drag"); });
    document.addEventListener("dragleave", function (e) { if (!e.relatedTarget) document.body.classList.remove("drag"); });
    document.addEventListener("drop", dropped);
    window.addEventListener("beforeunload", function (e) {
      if (changed()) { e.preventDefault(); e.returnValue = ""; }
    });
  }

  return { addGraphics: addGraphics, addVersion: addVersion, start: start,
           // for tools/save_editor/check.mjs
           _test: { jh: jh, unwrap: unwrap, wrap: wrap, entriesOf: entriesOf, C: C,
                    removeFromBody: removeFromBody, backpackPlan: backpackPlan,
                    putPacket: putPacket, newPacket: newPacket, packetAt: packetAt,
                    openSlot: openSlot, fits: fits, detect: detect, lob: lob,
                    versions: function () { return order; },
                    setVersion: function (v) { version = v; } } };
})();
