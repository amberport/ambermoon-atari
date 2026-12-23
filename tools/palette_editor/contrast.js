// contrast.js -- the two OKLab calibration methods of tools/st_contrast.py in the browser
//
// "weighted oklab contrast" and "weighted oklab contrast accent": the search
// of st_contrast.py (see there for what it does), for the palette editor
// page.  CAL.solve(slug, p, c) takes what STG.compute takes (p = {pal, ok,
// counts, countsFloat, city, d3}, c = {method, own, ramp, hand}) and the page's
// STG, CAL_STATS (slug -> [hist, edges], from palette_sheet.picture_statistics)
// and CAL_LAB ({ste, st}: the OKLab points of the two grids, from
// st_contrast.py), which palette_sheet.py writes beside the page as
// calibration.js.
// Any other method goes to STG.compute.  CAL.shown(slug, p, c) is what the page
// shows: the result of the lines it writes into the file (see there).
//
// st_contrast.py is a line by line port of this file; palette_sheet.py runs
// both through node for every palette and method and stops on the first
// difference (check_js).  So a change here is made there the same way, in the
// same order of sums and with the same ties.
const CAL=(()=>{
 const methods=['weighted oklab contrast','weighted oklab contrast accent'], cache=new Map();
 // The OKLab points of both grids come from st_contrast.py (CAL_LAB, written by
 // palette_sheet.py): pow() and cbrt() of two languages may differ in the last
 // digit, and a tie between two candidates would go the other way.  What is
 // left (+ - * / and sqrt) is exact in both.
 const lab=w=>CAL_LAB.ste[w];
 const grids=[CAL_LAB.ste,CAL_LAB.st].map(a=>({a,ids:[...a.keys()].filter(i=>a[i])}));
 function solve(slug,p,c){
  if(!methods.includes(c.method))return STG.compute(p,c);
  const key=JSON.stringify([slug,c.method,c.ramp,c.own,c.ignore||[],c.hand,c.handList,c.colourList,!!c.reference,(!c.reference&&p.fixedRamp)||null]);
  if(cache.has(key))return cache.get(key);
  const accent=c.method===methods[1], [hist,edges]=CAL_STATS[slug], X=p.pal.map(v=>lab(v&4095));
  // the colours of the ignore lines weigh nothing, touch nothing and never move;
  // STG.compute puts them into the nearest register at the end
  const ign=new Set(c.ignore||[]);
  const counts=p.counts||[],sum=counts.slice(1).reduce((a,b)=>a+b,0)||1;
  const w=X.map(([l,a,b],i)=>{
    const freq=(counts[i]||0)/sum, chroma=Math.min(1,Math.sqrt(a*a+b*b)/40);
    return i&&!ign.has(i)?(.52*freq+.38*hist[i]+.10/31)*(i>=26?1.5:1)*(accent?1+chroma*(.35+.8/(1+60*(freq+hist[i]))):1):0;
  });
  const adj=X.map(()=>[]);for(const [i,j,v] of edges){if(ign.has(i)||ign.has(j))continue;adj[i].push([j,.72*v]);adj[j].push([i,.72*v])}
  let best=null,loss=Infinity,fail;
  for(const seed of ['weighted 1 oklab','weighted 1','unweighted oklab','unweighted','weighted 3']){
   const r=STG.compute(p,{...c,method:seed});
   if(r.error){fail=r;continue}
   // the hand register values as this start placed them (STG.compute: they
   // follow their colours when the page hands over c.handList; without it,
   // as in st_contrast.py, they keep their numbers); a combat palette's ramp
   // registers (r.fixed, tactic's) are held like them
   const hand={colours:r.hand.colours,ste:{...r.hand.ste,...r.fixed.ste},st:{...r.hand.st,...r.fixed.st}};
   const t=r.tab,ui=new Set(t.slice(26)),lock=new Set([0,...ui,...r.own.flat().map(i=>t[i]),...Object.values(hand.colours),...Object.keys(hand.ste).map(Number),...Object.keys(hand.st).map(Number)]);
   const protectedAccents=new Set();
   if(accent)for(const g of r.own){
    if(g.some(i=>Math.sqrt(X[i][1]*X[i][1]+X[i][2]*X[i][2])>=23)){
     const q=t[g[0]];protectedAccents.add(q);
     const mean=[8,4,0].reduce((a,b)=>a*16+Math.round(g.reduce((v,i)=>v+((p.pal[i]>>b)&15),0)/g.length),0);
     if(!p.city||q!==t[9]){
      r.ste[q]=hand.ste[q]??mean;
      r.st[q]=hand.st[q]??((r.ste[q]>>1)&0x777);
     }
    }
   }
   const sky=p.city?t[9]:-1;
   const groups=new Map();
   for(let i=1;i<32;i++){if(ign.has(i))continue;const x=p.pal[i]&4095;if(!groups.has(x))groups.set(x,[]);groups.get(x).push(i)}
   const movable=[...groups.values()].filter(g=>g.every(i=>i<26&&!lock.has(t[i])&&t[i]===t[g[0]]));
   // a 3D map's palette (STG.compute's stSplit): a colour of 1..15 never joins a
   // register of 16..31 or the other way round
   const low=q=>t.indexOf(q)<=STG.DIMMED_LAST;
   const hw=['ste','st'].map((k,h)=>({k,V:r[k],...grids[h]}));
   function fit(){
    for(const {k,V,a,ids} of hw){
     for(let q=1;q<=15;q++){
      if(q===sky||protectedAccents.has(q)||hand[k][q]!==undefined)continue;
      let den=0,center=[0,0,0];
      for(let i=1;i<32;i++)if(t[i]===q){
       den+=w[i];for(let z=0;z<3;z++)center[z]+=w[i]*X[i][z];
       for(const [j,v] of adj[i])if(t[j]!==q){
        den+=v;const y=a[V[t[j]]];for(let z=0;z<3;z++)center[z]+=v*(X[i][z]+y[z]-X[j][z]);
       }
      }
      if(!den)continue;
      const [x,y,z]=center.map(v=>v/den);
      let lo=-1,hi=101,dist=Infinity;
      if(ui.has(q)){
       const light=reg=>{let s=0,n=0;for(let i=26;i<32;i++)if(t[i]===reg){s+=X[i][0];n++}return s/n};
       for(const j of ui)if(j!==q){const delta=light(q)-light(j),l=a[V[j]][0];if(delta>3)lo=Math.max(lo,l+1);if(delta< -3)hi=Math.min(hi,l-1)}
      }
      for(const id of ids){const pt=a[id];if(pt[0]<lo||pt[0]>hi)continue;
       const d=(pt[0]-x)*(pt[0]-x)+(pt[1]-y)*(pt[1]-y)+(pt[2]-z)*(pt[2]-z);
       if(d<dist){dist=d;V[q]=id}
      }
     }
    }
   }
   function cost(indices,q){
    let total=0;
    for(const {V,a} of hw)for(const i of indices){
     const y=a[V[q??t[i]]];
     for(let z=0;z<3;z++){
      const e=y[z]-X[i][z];total+=w[i]*e*e;
      for(const [j,v] of adj[i]){
       if(q!==undefined&&indices.includes(j))continue;
       const d=e-a[V[t[j]]][z]+X[j][z];total+=(q===undefined?.5:1)*v*d*d;
      }
     }
    }
    return total;
   }
   fit();fit();
   for(let pass=0;pass<4;pass++){
    let changed=false;const sizes=Array(16).fill(0);t.forEach((q,i)=>{if(!ign.has(i))sizes[q]++});
    for(const g of movable){
     const old=t[g[0]];if(sizes[old]===g.length)continue;
     let value=cost(g,old),target=old;
     for(let q=1;q<16;q++)if(q!==old&&!lock.has(q)&&sizes[q]&&(!r.d3||low(q)===low(old))){
      const e=cost(g,q);if(e<value-1e-8){value=e;target=q}
     }
     if(target!==old){for(const i of g)t[i]=target;sizes[old]-=g.length;sizes[target]+=g.length;changed=true}
    }
    fit();if(!changed)break;
   }
   STG.placeIgnored(p.pal,t,r.ste,ign,r.d3,sky,hand.colours);
   const e=cost(X.map((_,i)=>i));
   if(e<loss){loss=e;best=r;r.seed=seed;r.weighted=true;r.rep=STG.representatives(t,ign);r.auto=t.slice()}
  }
  if(cache.size>450)cache.clear();cache.set(key,best||fail);return best||fail;
 }
 // What the page shows and saves.  The page hands over its hand lines as lists
 // that follow their colours (c.handList, c.colourList; STG.compute, placeHand
 // and placeColours); a line whose colours this grouping splits is not used
 // (handLost, colourLost) and not saved.  The file the page writes holds the
 // others under the registers they got (written), and st_palettes.py builds that
 // file with every line on its number, in every start of the contrast search.
 // So the result shown is solve() of exactly these lines, without the lists;
 // the lists, the lines not used and written come from the first solve.  Without
 // lists the two are one.
 function written(r){
  const lostC=new Set(r.colourLost),lostH=new Set(r.handLost),out={colours:{},ste:{},st:{}};
  for(const e of r.colourList)if(!lostC.has(e))out.colours[e.c]=e.reg;
  for(const e of r.handList)if(!lostH.has(e))out[e.kind][e.reg]=e.v;
  return out;
 }
 // The lines on the numbers they have now, as st_palettes.py reads them.
 function onNumbers(c){
  const out={colours:{},ste:{},st:{}};
  for(const e of c.colourList||[])out.colours[e.c]=e.reg;
  for(const e of c.handList||[])out[e.kind][e.reg]=e.v;
  return out;
 }
 // Whether a result keeps every line on its number with its colours: a
 // colour line's register holds the colours it joined (anchor), a value's
 // register exactly the colours it was set for, no two values of one kind on
 // one register, none on tactic's ramp of a combat palette.
 function holds(r,p,c){
  const ign=new Set(c.ignore||[]),nr=(!c.reference&&p.fixedRamp)?p.fixedRamp.length:0,seen={ste:new Set(),st:new Set()};
  for(const e of c.colourList||[]){
   if(r.tab[e.c]!==e.reg||e.reg<=nr)return false;
   if(e.anchor&&e.anchor.some(i=>!ign.has(i)&&r.tab[i]!==e.reg))return false;
  }
  for(const e of c.handList||[]){
   if(e.reg<=nr||seen[e.kind].has(e.reg))return false;
   seen[e.kind].add(e.reg);
   if(!e.colours)continue;
   const cs=e.colours.filter(i=>!ign.has(i));
   let n=0;for(let i=1;i<32;i++)if(r.tab[i]===e.reg&&!ign.has(i))n++;
   if(cs.some(i=>r.tab[i]!==e.reg)||n!==cs.length)return false;
  }
  return true;
 }
 function shown(slug,p,c){
  if(!c.handList&&!c.colourList)return solve(slug,p,c);
  // The lines on their numbers first: when that grouping still holds each
  // line's colours, it is what the file builds, and the page shows it
  // unchanged (a file read in is shown as st_palettes.py builds it).
  const base={method:c.method,own:c.own,ramp:c.ramp,ignore:c.ignore,reference:c.reference};
  const w0=onNumbers(c),r0=solve(slug,p,{...base,hand:w0});
  if(!r0.error&&holds(r0,p,c))
   return Object.assign({},r0,{handList:c.handList,handLost:[],colourList:c.colourList,
                               colourLost:[],written:w0});
  const r1=solve(slug,p,c);
  if(r1.error)return r1;
  const w=written(r1);
  const r2=solve(slug,p,{method:c.method,own:c.own,ramp:c.ramp,ignore:c.ignore,hand:w,reference:c.reference});
  if(r2.error)return {error:"the file these lines write: "+r2.error};
  return Object.assign({},r2,{handList:r1.handList,handLost:r1.handLost,colourList:r1.colourList,
                              colourLost:r1.colourLost,written:w});
 }
 return {methods,solve,shown,written};
})();
if (typeof module !== "undefined") module.exports = CAL;
