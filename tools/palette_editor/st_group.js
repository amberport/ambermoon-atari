// st_group.js -- the ST grouping of tools/st_palettes.py in the browser
//
// The palette editor (palette_sheet.py) inlines this file into its page, so
// that a click recomputes a palette at once; palette_sheet.py also runs it
// through node against st_palettes.py for every palette and method and stops
// on the first difference (check_js).  So whoever changes the grouping in
// st_palettes.py changes it here the same way, step by step: the same order
// of sums, the same ties (the first wins), Python's round() (half to even),
// integer arithmetic where Python has it, and py_sum (CPython's sum():
// integers exactly until the first float, then compensated), for which a
// value has to say whether Python holds it as a float (p.countsFloat).  The
// OKLab points come from st_palettes.py (p.ok), so no pow() of two
// languages has to agree.
//
// Also reads tools/st_palettes.txt like st_palettes.py's Corrections.
"use strict";
const STG = (() => {
  const RAMP0 = 26, RAMP_REGS = 5, PENALTY = 1, DEFAULT_METHOD = "unweighted";
  const SKY_COLOUR = 9;   // C3_raster_colour: the sky gradient of 3D cities
  const DIMMED_LAST = 15; // Set_D3/C3_light_level dim 1..15 and leave 16..31
  const PROMPT_COLOUR = 17; // the input prompt's ink, seen over a 3D map

  const quarter = w => [((w >> 8) & 15) * 4, ((w >> 4) & 15) * 4, (w & 15) * 4];
  // Python's round(): half to even
  function pyRound(x) {
    const f = Math.floor(x), d = x - f;
    if (d > 0.5) return f + 1;
    if (d < 0.5) return f;
    return f % 2 === 0 ? f : f + 1;
  }
  const floorDiv = (a, b) => Math.floor(a / b);
  // py_sum of st_palettes.py; items [[value, is a Python float]]
  function pySum(items) {
    let total = 0, k = 0;
    for (; k < items.length && !items[k][1]; k++) total += items[k][0];
    if (k === items.length) return total;
    let hi = total + items[k][0], lo = 0;
    for (k++; k < items.length; k++) {
      const x = items[k][0], t = hi + x;
      if (Math.abs(hi) >= Math.abs(x)) lo += (hi - t) + x;
      else lo += (x - t) + hi;
      hi = t;
    }
    return lo && isFinite(lo) ? hi + lo : hi;
  }

  // p.point(w): the point of a colour value in the method's space
  function distance(p, w, m) {
    const a = p.point(w);
    if (p.rgb) return (a[0] - m[0]) ** 2 + (a[1] - m[1]) ** 2 + (a[2] - m[2]) ** 2;
    return pySum([0, 1, 2].map(k => [(a[k] - m[k]) ** 2, true]));
  }
  function nearest(p, w, centres, nfixed, penalty) {
    let bd = null, bj = 0;
    for (let j = 0; j < centres.length; j++) {
      const d = distance(p, w, centres[j]) * (1 << (j < nfixed ? penalty : 0));
      if (bd === null || d < bd) { bd = d; bj = j; }
    }
    return [bd, bj];
  }
  function kmeans(p, points, n, fixed, penalty) {
    fixed = fixed.slice();
    if (points.length <= n) return fixed.concat(points.map(w => p.point(w)));
    const centres = fixed.slice();
    if (!centres.length) centres.push(p.point(points[0]));
    while (centres.length < fixed.length + n) {
      let bd = -1, bp = 0;
      for (const w of points) {
        const d = nearest(p, w, centres, fixed.length, penalty)[0];
        if (d > bd) { bd = d; bp = w; }
      }
      centres.push(p.point(bp));
    }
    for (let round = 0; round < 8; round++) {
      const total = centres.map(() => [0, 0, 0, 0]);
      for (const w of points) {
        const j = nearest(p, w, centres, fixed.length, penalty)[1], q = p.point(w);
        for (let k = 0; k < 3; k++) total[j][k] += q[k];
        total[j][3] += 1;
      }
      for (let j = fixed.length; j < centres.length; j++) {
        const a = total[j][3];
        if (a && p.rgb) centres[j] = [0, 1, 2].map(k => floorDiv(total[j][k] + floorDiv(a, 2), a));
        else if (a) centres[j] = [0, 1, 2].map(k => total[j][k] / a);
      }
    }
    return centres;
  }
  function wkmeans(p, points, weights, n, fixed, penalty) {
    fixed = fixed.slice();
    if (points.length <= n) return fixed.concat(points.map(w => p.point(w)));
    const first = arr => {           // max(points, key=...): the first maximum
      let best = null, bw = 0;
      for (const w of points) { const v = arr(w); if (best === null || v > best) { best = v; bw = w; } }
      return bw;
    };
    const centres = fixed.length ? fixed.slice() : [p.point(first(w => weights.get(w)))];
    while (centres.length < fixed.length + n)
      centres.push(p.point(first(w => nearest(p, w, centres, fixed.length, penalty)[0] * weights.get(w))));
    for (let round = 0; round < 20; round++) {
      const total = centres.map(() => [0, 0, 0, 0]);
      for (const w of points) {
        const j = nearest(p, w, centres, fixed.length, penalty)[1], q = p.point(w);
        for (let k = 0; k < 3; k++) total[j][k] += q[k] * weights.get(w);
        total[j][3] += weights.get(w);
      }
      for (let j = fixed.length; j < centres.length; j++) {
        const a = total[j][3];
        if (a && p.rgb) centres[j] = [0, 1, 2].map(k => pyRound(total[j][k] / a));
        else if (a) centres[j] = [0, 1, 2].map(k => total[j][k] / a);
      }
    }
    return centres;
  }
  const rounded = cs => cs.map(m => m.map(c => Math.min(15, floorDiv(c + 2, 4)) * 4));

  // {w: weight per colour, f: is it a Python float} or null
  function floored(counts, isFloat, floor) {
    const items = [];
    for (let i = 1; i < 32; i++) items.push([counts[i] || 0, !!isFloat[i]]);
    const total = pySum(items);
    if (!total) return null;
    const w = [], f = [];
    for (let i = 0; i < 32; i++) {
      const c = counts[i] || 0, m = floor * total;
      if (m > c) { w.push(m); f.push(true); } else { w.push(c); f.push(!!isFloat[i]); }
    }
    return {w, f};
  }
  function registers(pal, tab, counts, weights) {
    const regs = [pal[0] & 0xFFF];
    for (let r = 1; r < 16; r++) {
      const g = [];
      for (let i = 1; i < 32; i++) if (tab[i] === r && counts(i, r)) g.push(i);
      if (!g.length) { regs.push(0); continue; }
      let v = 0;
      for (const s of [8, 4, 0]) {
        if (weights === null) {
          const a = g.length;
          let t = 0;
          for (const i of g) t += (pal[i] >> s) & 15;
          v = (v << 4) | floorDiv(t + floorDiv(a, 2), a);
        } else {
          const a = pySum(g.map(i => [weights.w[i], weights.f[i]]));
          const t = pySum(g.map(i => [((pal[i] >> s) & 15) * weights.w[i], weights.f[i]]));
          v = (v << 4) | Math.min(15, Math.floor(t / a + 0.5));
        }
      }
      regs.push(v);
    }
    return regs;
  }
  // ign: the colours of the ignore lines (a Set), which count nowhere
  function rampRegisters(pal, tab, weights, ign) {
    const mask = new Set();
    for (let i = RAMP0; i < 32; i++) mask.add(tab[i]);
    return registers(pal, tab, (i, r) => (!mask.has(r) || i >= RAMP0) && !ign.has(i), weights);
  }
  function unique(pal, from, to, without, ign) {
    const out = [];
    for (let i = from; i < to; i++) {
      if (ign && ign.has(i)) continue;
      const w = pal[i] & 0xFFF;
      if (!out.includes(w) && !without.includes(w)) out.push(w);
    }
    return out;
  }

  // st_ramp of st_palettes.py; p = {pal, ok}, returns {tab} or {error}.
  // fixed (a combat palette, st_palettes.tactic_ramp): [[colours, STE, ST]] of
  // tactic's ramp in register order; its groups take registers 1, 2, ... and
  // no map colour joins them (only one of a ramp colour's value).
  function stRamp(p, k, weights, space, own, ign, fixed) {
    const pal = p.pal, ok = new Map();
    for (let i = 0; i < 32; i++) ok.set(pal[i] & 0xFFF, p.ok[i]);
    const sp = space === "rgb" ? {rgb: true, point: quarter} : {rgb: false, point: w => ok.get(w)};
    const keep = sp.rgb ? rounded : cs => cs;
    const ramp = unique(pal, RAMP0, 32, []);
    const groupRamp = {}, byValue = new Map();
    let rm, nr;
    if (fixed) {
      rm = [];
      fixed.forEach(([cs], g) => cs.forEach(c => { groupRamp[c] = g + 1; }));
      for (let c = RAMP0; c < 32; c++) if (!byValue.has(pal[c] & 0xFFF)) byValue.set(pal[c] & 0xFFF, groupRamp[c]);
      nr = fixed.length;
    } else {
      rm = keep(kmeans(sp, ramp, Math.min(k, ramp.length), [], 0));
      nr = rm.length;
    }
    const groupOf = new Map();
    own.forEach((cs, g) => cs.forEach(c => groupOf.set(pal[c] & 0xFFF, g)));
    const rest = unique(pal, 1, RAMP0, ramp.concat([...groupOf.keys()]), ign);
    const n = 15 - nr - own.length;
    if (n < 0 || (rest.length && n < 1))
      return {error: nr + " ramp registers and " + own.length +
                     " own groups leave no register for the other colours"};
    let centres;
    if (weights === null) centres = keep(kmeans(sp, rest, n, rm, PENALTY));
    else {
      const wv = new Map();
      for (let i = 1; i < RAMP0; i++) {
        if (ign.has(i)) continue;
        const w = pal[i] & 0xFFF;
        wv.set(w, (wv.get(w) || 0) + weights.w[i]);
      }
      centres = keep(wkmeans(sp, rest, wv, n, rm, PENALTY));
    }
    const tab = [0];
    for (let i = 1; i < 32; i++) {
      const w = pal[i] & 0xFFF;
      if (i < RAMP0 && groupOf.has(w)) tab.push(nr + groupOf.get(w) + 1);
      else if (fixed && i >= RAMP0) tab.push(groupRamp[i]);
      else if (fixed && ramp.includes(w)) tab.push(byValue.get(w));
      else if (ramp.includes(w)) tab.push(nearest(sp, w, rm, 0, 0)[1] + 1);
      else {
        const j = nearest(sp, w, centres, rm.length, PENALTY)[1];
        tab.push(j < rm.length ? j + 1 : j + 1 + own.length + (fixed ? nr : 0));
      }
    }
    return {tab};
  }

  // st_split of st_palettes.py, the grouping of a 3D map's palette: Thalion
  // dims colours 1..15 by the light level and leaves 16..31, so no register
  // holds one of each.  The ramp 26..31 as in stRamp; 16..25 one register
  // around the prompt's ink (colour 17) or the nearest ramp register (none of
  // their own if that colour has a ramp value); 1..15 the own groups (only of
  // 1..15), then the registers left, grouped among themselves.
  function stSplit(p, k, weights, space, own, ign) {
    const pal = p.pal, ok = new Map();
    for (let i = 0; i < 32; i++) ok.set(pal[i] & 0xFFF, p.ok[i]);
    const sp = space === "rgb" ? {rgb: true, point: quarter} : {rgb: false, point: w => ok.get(w)};
    const keep = sp.rgb ? rounded : cs => cs;
    const ramp = unique(pal, RAMP0, 32, []);
    const rm = keep(kmeans(sp, ramp, Math.min(k, ramp.length), [], 0));
    for (const g of own)
      if (g.some(c => c < 1 || c > DIMMED_LAST))
        return {error: "own group " + g.join(" ") + ": on a 3D map only colours 1.." + DIMMED_LAST};
    const groupOf = new Map();
    own.forEach((cs, g) => cs.forEach(c => groupOf.set(pal[c] & 0xFFF, g)));
    const prompt = pal[PROMPT_COLOUR] & 0xFFF;
    const uc = rm.concat(ramp.includes(prompt) || ign.has(PROMPT_COLOUR) ? [] : keep([sp.point(prompt)]));
    const rest = unique(pal, 1, DIMMED_LAST + 1, [...groupOf.keys()], ign);
    const n = 15 - uc.length - own.length;
    if (n < 0 || (rest.length && n < 1))
      return {error: uc.length + " registers of 16..31 and " + own.length +
                     " own groups leave no register for the colours 1.." + DIMMED_LAST};
    let mc;
    if (weights === null) mc = keep(kmeans(sp, rest, n, [], 0));
    else {
      const wv = new Map();
      for (let i = 1; i <= DIMMED_LAST; i++) {
        if (ign.has(i)) continue;
        const w = pal[i] & 0xFFF;
        wv.set(w, (wv.get(w) || 0) + weights.w[i]);
      }
      mc = keep(wkmeans(sp, rest, wv, n, [], 0));
    }
    const first = uc.length + own.length + 1, tab = [0];
    for (let i = 1; i < 32; i++) {
      const w = pal[i] & 0xFFF;
      if (i <= DIMMED_LAST)
        tab.push(groupOf.has(w) ? uc.length + groupOf.get(w) + 1 : first + nearest(sp, w, mc, 0, 0)[1]);
      else if (i >= RAMP0) tab.push(nearest(sp, w, rm, 0, 0)[1] + 1);
      else tab.push(nearest(sp, w, uc, 0, 0)[1] + 1);
    }
    return {tab};
  }
  // A register that holds a colour of 1..15 and one of 16..31, or 0.
  function mixedRegister(tab) {
    const low = new Set(tab.slice(1, DIMMED_LAST + 1)), high = tab.slice(DIMMED_LAST + 1).filter(r => low.has(r));
    return high.length ? Math.min(...high) : 0;
  }

  // The two OKLab methods are solved by contrast.js (st_contrast.py); here they
  // only have to be read, and they have no floor of their own.
  const CONTRAST_METHODS = ["weighted oklab contrast", "weighted oklab contrast accent"];
  function methodKey(w) {
    if (CONTRAST_METHODS.includes(w.join(" "))) return w.join(" ");
    let suffix = "";
    if (w.length && w[w.length - 1] === "oklab") { w = w.slice(0, -1); suffix = " oklab"; }
    if (w.length === 1 && w[0] === "unweighted") return "unweighted" + suffix;
    if (w.length >= 1 && w.length <= 2 && w[0] === "weighted") {
      const n = w.length === 2 ? Number(w[1]) : 1;
      if (/^\d+$/.test(w.length === 2 ? w[1] : "1") && n >= 1 && n <= 20)
        return "weighted " + n + suffix;
    }
    return null;
  }
  const methodFloor = m => m.split(" ")[0] === "unweighted" || CONTRAST_METHODS.includes(m)
    ? null : Number(m.split(" ")[1]) / 100;
  const methodSpace = m => m.endsWith(" oklab") ? "oklab" : "rgb";

  // st_nearest of st_palettes.py: the plain ST's value of a register is the one
  // of its 512 colours (ascending; a tie keeps the lower) with the least weighted
  // OKLab distance to the Thalion colours it shows, members [[$0RGB, weight]].
  // The points come from CAL_LAB (st_contrast.lab_tables, the same as
  // st_palettes.grid_lab), so no cbrt() of two languages has to agree.
  let stIds = null;
  const stCache = new Map();
  function stNearest(members) {
    const key = members.map(([c, w]) => (c & 0xFFF) + ":" + w).join(",");
    if (stCache.has(key)) return stCache.get(key);
    if (!stIds) stIds = [...CAL_LAB.st.keys()].filter(i => CAL_LAB.st[i]);
    const pts = members.map(([c, w]) => [CAL_LAB.ste[c & 0xFFF], w]);
    let best = null, bv = 0;
    for (const v of stIds) {
      const q = CAL_LAB.st[v];
      const d = pySum(pts.map(([p, w]) =>
        [w * pySum([0, 1, 2].map(k => [(p[k] - q[k]) * (p[k] - q[k]), true])), true]));
      if (best === null || d < best) { best = d; bv = v; }
    }
    if (stCache.size > 20000) stCache.clear();
    stCache.set(key, bv);
    return bv;
  }
  // st_registers of st_palettes.py: each register from the same colours and
  // weights as the STE mean (a ramp register only from ramp colours); one with a
  // hand STE value takes the ST colour nearest to that value; an empty one 0,
  // register 0 colour 0's.
  function stRegisters(pal, tab, weights, handSte, ign) {
    const mask = new Set();
    for (let i = RAMP0; i < 32; i++) mask.add(tab[i]);
    const out = [stNearest([[pal[0], 1]])];
    for (let r = 1; r < 16; r++) {
      if (r in handSte) { out.push(stNearest([[handSte[r], 1]])); continue; }
      const g = [];
      for (let i = 1; i < 32; i++) if (tab[i] === r && (!mask.has(r) || i >= RAMP0) && !ign.has(i)) g.push(i);
      if (!g.length) { out.push(0); continue; }
      out.push(stNearest(g.map(i => [pal[i], weights === null ? 1 : weights.w[i]])));
    }
    return out;
  }

  // place_ignored of st_contrast.py: each colour of the ignore lines (but those
  // a colour line places, fixed) into the register whose STE value is nearest
  // in OKLab (CAL_LAB.ste; a tie keeps the lower register), of the registers
  // that hold a colour not ignored, not the sky's (sky, -1 for none), on a 3D
  // map's palette one of its own side.  Changes tab.
  function placeIgnored(pal, tab, ste, ign, d3, sky, fixed) {
    const used = new Set(), low = new Set();
    for (let i = 1; i < 32; i++)
      if (!ign.has(i)) { used.add(tab[i]); if (i <= DIMMED_LAST) low.add(tab[i]); }
    for (const c of [...ign].sort((a, b) => a - b)) {
      if (fixed[c] !== undefined) continue;
      const x = CAL_LAB.ste[pal[c] & 0xFFF];
      let best = Infinity, at = null;
      for (let q = 1; q < 16; q++) {
        if (!used.has(q) || q === sky || (d3 && low.has(q) !== (c <= DIMMED_LAST))) continue;
        const y = CAL_LAB.ste[ste[q] & 0xFFF];
        const d = (y[0] - x[0]) * (y[0] - x[0]) + (y[1] - x[1]) * (y[1] - x[1]) +
                  (y[2] - x[2]) * (y[2] - x[2]);
        if (d < best) { best = d; at = q; }
      }
      if (at !== null) tab[c] = at;
    }
  }
  // Entry.representatives: register -> its first colour, one not ignored if it
  // has one, 1 for an empty register.
  function representatives(tab, ign) {
    const rep = [0];
    for (let reg = 1; reg < 16; reg++) {
      const cs = [];
      for (let i = 1; i < 32; i++) if (tab[i] === reg) cs.push(i);
      const f = cs.find(i => !ign.has(i));
      rep.push(f !== undefined ? f : cs.length ? cs[0] : 1);
    }
    return rep;
  }

  // Entry of st_palettes.py.  p = {pal, ok, counts|null, countsFloat, city, d3, fixedRamp}; c = {method,
  // own, ramp, ignore: [c..], hand: {colours: {c: r}, ste: {r: v}, st: {r: v}}, reference}.  The result's
  // own is c.own plus, for a 3D city's palette (p.city), the sky colour's group of its own
  // when no group holds it, as Entry appends it.  A 3D map's palette (p.d3) is grouped
  // by stSplit, as Entry does with SPLIT_3D.  c.reference: as the hand-tuned file was
  // built when it was tested on the hardware (SPLIT_3D = False, and the plain ST took
  // the upper three bits of each STE value).
  function compute(p, c) {
    const floor = methodFloor(c.method);
    const weights = floor !== null && p.counts ? floored(p.counts, p.countsFloat, floor) : null;
    const own = c.own.map(g => g.slice());
    if (p.city && !own.some(g => g.includes(SKY_COLOUR))) own.push([SKY_COLOUR]);
    const ign = new Set(c.ignore || []);
    const both = own.flat().filter(i => ign.has(i)).sort((a, b) => a - b);
    if (both.length)
      return {error: "colour " + both[0] + " is in an own (or the city's sky) and an ignore line"};
    const values = [];
    own.forEach(g => g.forEach(i => values.push(p.pal[i] & 0xFFF)));
    if (new Set(values).size < values.length)
      return {error: "two own groups hold the same colour value"};
    const d3 = !!p.d3 && !c.reference;
    // a combat palette: tactic's ramp (p.fixedRamp), held like hand values;
    // not for the reference, built before the rule
    const fixed = (!c.reference && p.fixedRamp) || null, nr = fixed ? fixed.length : 0;
    if (fixed && c.ramp !== RAMP_REGS)
      return {error: "a combat palette takes the UI ramp of tactic; no ramp line"};
    if (fixed && d3) return {error: "a 3D map's palette cannot take tactic's ramp"};
    const fixedVal = {ste: {}, st: {}};
    if (fixed) fixed.forEach(([, e, s], k) => { fixedVal.ste[k + 1] = e; fixedVal.st[k + 1] = s; });
    const r = d3 ? stSplit(p, c.ramp, weights, methodSpace(c.method), own, ign)
                 : stRamp(p, c.ramp, weights, methodSpace(c.method), own, ign, fixed);
    if (r.error) return r;
    const tab = r.tab.slice(), auto = r.tab;
    const given = c.hand || {colours: {}, ste: {}, st: {}};
    const moves = placeColours(auto, c.colourList || colourList(given), ign, nr);
    for (const [i, reg] of Object.entries(moves.colours)) tab[i] = reg;
    const placed = placeHand(tab, c.handList || handList(given), ign, nr);
    const hand = {colours: moves.colours, ste: placed.ste, st: placed.st};
    const mean = rampRegisters(p.pal, tab, weights, ign);
    const ste = mean.slice();
    for (const [reg, v] of Object.entries(hand.ste)) ste[reg] = v;
    for (const [reg, v] of Object.entries(fixedVal.ste)) ste[reg] = v;
    // the ignored colours, by the values the others gave
    placeIgnored(p.pal, tab, ste, ign, d3, p.city ? tab[SKY_COLOUR] : -1, moves.colours);
    const mixed = d3 ? mixedRegister(tab) : 0;
    if (mixed)
      return {error: "a 3D map's palette; register " + mixed + " holds colours of 1..15 and of " +
                     "16..31 (a colour line?)"};
    const st = c.reference ? ste.map(v => (v >> 1) & 0x777)
                           : stRegisters(p.pal, tab, weights, Object.assign({}, hand.ste, fixedVal.ste), ign);
    for (const [reg, v] of Object.entries(hand.st)) st[reg] = v;
    for (const [reg, v] of Object.entries(fixedVal.st)) st[reg] = v;
    const rep = representatives(tab, ign);
    return {tab, auto, mean, ste, st, rep, own, d3, ignore: [...ign].sort((a, b) => a - b), weighted: weights !== null,
            fixed: fixedVal, fixedRegs: nr,
            hand, handList: placed.list, handLost: placed.lost,
            colourList: moves.list, colourLost: moves.lost};
  }

  // The colour lines ("colour C R": Thalion's colour C into register R) name
  // a register number too.  The page hands over [{c, reg, anchor, key}]:
  // anchor are the colours register R held beside C when the line was set
  // (without colours that have a line of their own), null = keep the number.
  // C goes to the register the method now puts all its anchor colours in;
  // split anchors: the line is not used here (lost), C stays where the
  // method puts it.  Without c.colourList every line keeps its number, as in
  // st_palettes.py.
  function colourList(hand) {
    return Object.entries(hand.colours || {}).map(([c, reg]) => ({c: Number(c), reg: Number(reg), anchor: null}));
  }
  // An ignored colour moves at the end (placeIgnored), so it is no anchor and
  // not counted with the colours of a hand value (ign).  nr: a combat palette's
  // ramp registers 1..nr (tactic's); a line for a ramp colour or into one of
  // them is not used (st_palettes.ramp_hand).
  function placeColours(auto, list, ign, nr) {
    const colours = {}, lost = [], out = [];
    for (const e of list) {
      let reg = e.reg;
      const anchor = e.anchor && e.anchor.filter(i => !ign.has(i));
      if (anchor && anchor.length) {
        const regs = new Set(anchor.map(i => auto[i]));
        reg = regs.size === 1 ? [...regs][0] : -1;
      }
      if (reg < 1 || (nr && (e.c >= RAMP0 || reg <= nr))) { lost.push(e); out.push(e); continue; }
      colours[e.c] = reg;
      out.push(Object.assign({}, e, {reg}));
    }
    return {colours, list: out, lost};
  }

  // Hand register values (ste and st lines) name a register number, and the
  // number means the colours that register held when the value was set.
  // Another method, ramp or own line can put other colours under that
  // number.  The palette editor therefore hands over a list
  // [{kind, reg, v, colours, key}] (colours: the colour numbers the value
  // was set for, null = keep the number) and a value goes to the register
  // that now holds exactly these colours.  Colours split over several
  // registers, joined by others, or a register already taken by an earlier
  // value of the same kind: the value is not used for this grouping (lost)
  // and stays in the list, so it comes back when its colours are alone
  // together again.  st_palettes.py has no
  // such list; there every value keeps its number (colours null), as here
  // without c.handList.
  function handList(hand) {
    const out = [];
    for (const kind of ["ste", "st"])
      for (const [reg, v] of Object.entries(hand[kind] || {}))
        out.push({kind, reg: Number(reg), v, colours: null});
    return out;
  }
  function placeHand(tab, list, ign, nr) {
    const placed = {ste: {}, st: {}}, lost = [], out = [];
    for (const e of list) {
      let reg = e.reg;
      const cs = e.colours && e.colours.filter(i => !ign.has(i));
      if (cs && cs.length) {
        const regs = new Set(cs.map(i => tab[i]));
        reg = regs.size === 1 ? [...regs][0] : -1;
        let n = 0;
        for (let i = 1; i < 32; i++) if (tab[i] === reg && !ign.has(i)) n++;
        if (n !== cs.length) reg = -1;
      }
      if (reg < 1 || reg <= (nr || 0) || placed[e.kind][reg] !== undefined) { lost.push(e); out.push(e); continue; }
      placed[e.kind][reg] = e.v;
      out.push(Object.assign({}, e, {reg}));
    }
    return {ste: placed.ste, st: placed.st, list: out, lost};
  }

  // Corrections of st_palettes.py: {names: {name: {method, note, own: [[c..]],
  // ownNotes, ignore: [c..], ignoreNote, ramp, rampNote, hand}}, keep: the file
  // without method, own, ignore and ramp lines, bad: [line numbers]}
  function readFile(text) {
    const names = {}, keep = [], bad = [];
    const of = n => names[n] || (names[n] = {own: [], ownNotes: [], ignore: [], ignoreNote: "",
                                              hand: {colours: {}, ste: {}, st: {}}});
    const isInt = s => /^-?\d+$/.test(s);
    text.replace(/\r\n/g, "\n").split(/^/m).forEach((line, nr) => {
      const t = line.split("#")[0].trim().split(/\s+/).filter(Boolean);
      const note = line.includes("#") ? line.split("#").slice(1).join("#").trim() : "";
      if (!t.length) { keep.push(line); return; }
      let name, rest;
      if (t[0] === "pal" || t[0] === "combat") {
        if (!isInt(t[1] || "")) { bad.push(nr + 1); keep.push(line); return; }
        name = t[0] + " " + parseInt(t[1], 10); rest = t.slice(2);
      } else { name = t[0]; rest = t.slice(1); }
      const e = of(name);
      if (rest[0] === "method") {
        const m = methodKey(rest.slice(1));
        if (!m) { bad.push(nr + 1); keep.push(line); return; }
        e.method = m; e.note = note;
        return;
      }
      if (rest[0] === "own") {
        const cs = rest.slice(1);
        const taken = new Set(e.own.flat());
        const nums = cs.map(Number);
        if (!cs.length || !cs.every(isInt) || new Set(nums).size < nums.length ||
            nums.some(c => taken.has(c) || c < 1 || c >= RAMP0)) {
          bad.push(nr + 1); keep.push(line); return;
        }
        e.own.push(nums); e.ownNotes.push(note);
        return;
      }
      if (rest[0] === "ignore") {
        const cs = rest.slice(1), nums = cs.map(Number);
        if (!cs.length || !cs.every(isInt) || new Set(nums).size < nums.length ||
            nums.some(c => e.ignore.includes(c) || c < 1 || c >= RAMP0)) {
          bad.push(nr + 1); keep.push(line); return;
        }
        e.ignore = e.ignore.concat(nums).sort((a, b) => a - b);
        if (!e.ignoreNote) e.ignoreNote = note;
        return;
      }
      if (rest[0] === "ramp") {
        const n = Number(rest[1]);
        if (rest.length !== 2 || !isInt(rest[1]) || "ramp" in e || n < 1 || n > RAMP_REGS) {
          bad.push(nr + 1); keep.push(line); return;
        }
        e.ramp = n; e.rampNote = note;
        return;
      }
      keep.push(line);
      if (rest.length !== 3) { bad.push(nr + 1); return; }
      const [kind, a, b] = rest;
      if (kind === "colour" && isInt(a) && isInt(b) && +a >= 1 && +a <= 31 && +b >= 1 && +b <= 15)
        e.hand.colours[+a] = +b;
      else if ((kind === "ste" || kind === "st") && isInt(a) && +a >= 1 && +a <= 15 &&
               /^[0-9A-Fa-f]{3}$/.test(b) &&
               (kind === "ste" || [8, 4, 0].every(s => ((parseInt(b, 16) >> s) & 15) <= 7)))
        e.hand[kind][+a] = parseInt(b, 16);
      else bad.push(nr + 1);
    });
    return {names, keep: keep.join(""), bad};
  }

  // tactic_ramp of st_palettes.py: what a combat palette takes of tactic's result r
  function tacticRamp(r) {
    const out = [];
    for (let reg = 1; reg < 16; reg++) {
      const cs = [];
      for (let i = RAMP0; i < 32; i++) if (r.tab[i] === reg) cs.push(i);
      if (cs.length) out.push([cs, r.ste[reg], r.st[reg]]);
    }
    return out;
  }

  return {compute, readFile, methodKey, methodFloor, placeIgnored, representatives, tacticRamp, CONTRAST_METHODS,
          RAMP0, RAMP_REGS, DEFAULT_METHOD, SKY_COLOUR, DIMMED_LAST, pyRound};
})();
if (typeof module !== "undefined") module.exports = STG;
