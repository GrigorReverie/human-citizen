// Brask Heavy Works room generator v2: room types furnished from kit 1 + kit 2 with house rules.
// Exposes makeRoom(seed, type) and layout(room, cut) -> [layer, module, view, origin, sortPoint].
const SYSK=['PWR','CLN','FUE','HYD','AIR','DAT','WTR'];
const TYPES={
 cabin:{name:'Cabin',nx:[3,4],ny:[2,3],hull:1},
 bunkroom:{name:'Crew bunkroom',nx:[4,4],ny:[3,3],hull:1},
 workshop:{name:'Workshop',nx:[3,5],ny:[3,3],hull:.6},
 machinery:{name:'Machinery space',nx:[4,5],ny:[3,4],hull:.7},
 suitroom:{name:'Suit room',nx:[3,4],ny:[2,3],hull:.8},
 corridor:{name:'Corridor',nx:[4,6],ny:[1,1],hull:0},
 hold:{name:'Cargo hold',nx:[4,5],ny:[3,4],hull:1}};
function rng(s){return function(){s|=0;s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
const pick=(r,a)=>a[Math.floor(r()*a.length)];
const rint=(r,a,b)=>a+Math.floor(r()*(b-a+1));
function wpick(r,w){let t=0;for(const k in w)t+=w[k];let x=r()*t;for(const k in w){x-=w[k];if(x<=0)return k}return Object.keys(w)[0]}
function makeRoom(seed,type){
 const r=rng(seed);if(!type||type==='any')type=pick(r,Object.keys(TYPES));const T=TYPES[type];
 const nx=rint(r,T.nx[0],T.nx[1]),ny=rint(r,T.ny[0],T.ny[1]);
 const hullFar=r()<T.hull;const F=hullFar?'H':'F';
 const R={type,name:T.name,seed,nx,ny,fr:{kind:hullFar?'hull':'flat',mods:Array(nx).fill(F+'_plain'),over:{}},
  fl:{kind:'flat',mods:Array(ny).fill('F_plain'),over:{}},nr:{kind:hullFar?'flat':'hull',mods:Array(nx).fill(hullFar?'F_plain':'H_plain')},
  nl:{kind:'flat',mods:Array(ny).fill('F_plain')},floor:{},items:[],busy:{}};
 const busy=(i,j)=>R.busy[i+','+j];const take=(i,j)=>{R.busy[i+','+j]=1};
 // doors first (Lili: every room has two ways out)
 const dj=rint(r,0,ny-1);R.fl.mods[dj]=type==='corridor'?'O_pdoor_open':wpick(r,{O_pdoor_open:3,O_pdoor:1,O_hatch:type==='machinery'?2:0});take(0,dj);
 if(type==='corridor'){R.nl.mods[0]='O_pdoor';for(let i=0;i<nx;i++)if(r()<.45&&R.nr.kind==='flat'){R.nr.mods[i]='O_cabin';}}
 else if(R.nr.kind==='flat'&&r()<.8){const di=rint(r,1,nx-1);R.nr.mods[di]='O_cabin';take(di,ny-1)}
 else{const dj2=rint(r,0,ny-1);R.nl.mods[dj2]='O_hatch';take(nx-1,dj2)}
 // helpers: wall overlay on far right (i) / far left (j); 2-frame pieces
 const frFree=i=>i>=0&&i<nx&&!R.fr.over[i]&&/_plain$/.test(R.fr.mods[i]);
 const flFree=j=>j>=0&&j<ny&&!R.fl.over[j]&&R.fl.mods[j]==='F_plain';
 function onFR(name,frames){frames=frames||1;const c=[];for(let i=0;i<=nx-frames;i++){let ok=true;for(let k=0;k<frames;k++)ok=ok&&frFree(i+k);if(ok)c.push(i)}
  if(!c.length)return false;const i=pick(r,c);R.fr.over[i]=name;for(let k=1;k<frames;k++)R.fr.over[i+k]='-';for(let k=0;k<frames;k++)take(i+k,0);return true}
 function onFL(name,frames){frames=frames||1;const c=[];for(let j=frames-1;j<ny;j++){let ok=true;for(let k=0;k<frames;k++)ok=ok&&flFree(j-k);if(ok)c.push(j)}
  if(!c.length)return false;const j=pick(r,c);R.fl.over[j]=name;for(let k=1;k<frames;k++)R.fl.over[j-k]='-';for(let k=0;k<frames;k++)take(0,j-k);return true}
 const svc=fam=>fam+'_svc_'+pick(r,SYSK);
 function sprinkle(fam,run,n,choices){for(let k=0;k<n;k++){const i=rint(r,0,run.mods.length-1);if(/_plain$/.test(run.mods[i])&&!run.over[i])run.mods[i]=choices()}}
 const plateAll=g=>{for(let i=0;i<nx;i++)for(let j=0;j<ny;j++)R.floor[i+','+j]=g};
 plateAll('G_plate');
 const gj=hullFar?0:ny-1;
 if(type==='cabin'){
  if(hullFar)onFR('B_bunk',2);else onFL('B_bunk',2);
  onFR(pick(r,['B_desk','B_lockers']));onFL(pick(r,['B_lockers','B_crewboard']));
  sprinkle(F,R.fr,1,()=>hullFar?'H_porthole':'F_screen');sprinkle(F,R.fr,1,()=>svc(F));
 }else if(type==='bunkroom'){
  onFR('B_bunks2',2);onFR(r()<.5?'B_bunks2':'B_bunk',2);onFL('B_lockers');onFL('B_jumpseats');
  sprinkle(F,R.fr,1,()=>svc(F));for(let i=0;i<nx;i++)R.floor[i+','+gj]='G_grate';
 }else if(type==='workshop'){
  onFR('B_toolboard');onFR('B_shelf');onFR('B_junction');onFL('B_firepoint');onFL('B_shelf');
  sprinkle(F,R.fr,2,()=>svc(F));
  const ci=rint(r,1,nx-2),cj=rint(r,1,ny-1);if(!busy(ci,cj)){R.items.push({m:'M_cellrack',cell:[ci,cj]});take(ci,cj)}
  R.floor[rint(r,0,nx-1)+','+rint(r,1,ny-1)]='G_liftout';
 }else if(type==='machinery'){
  plateAll('G_grate');
  for(let k=0;k<2;k++)onFR('B_pipe_'+pick(r,SYSK));onFR(r()<.3?'B_pipe_WTR_leak':'B_scrubwall');onFL('B_junction');onFL('B_firepoint');
  sprinkle(F,R.fr,2,()=>F+'_open_'+pick(r,SYSK));sprinkle(F,R.fr,1,()=>svc(F));
  // big plant: 2x2 cells clear of walls + doors, one walkway row left free
  let placed=false;for(let t=0;t<12&&!placed;t++){const i=rint(r,1,nx-2),j=rint(r,1,ny-2);
   if(i+1<nx&&j+1<ny&&![[i,j],[i+1,j],[i,j+1],[i+1,j+1]].some(([a,b])=>busy(a,b))){
    R.items.push({m:'M_powerplant',cell:[i+.5,j+.5]});[[i,j],[i+1,j],[i,j+1],[i+1,j+1]].forEach(([a,b])=>take(a,b));placed=true}}
  const small=['M_pump','M_cellrack','M_reclaimer','M_scrubber'];
  for(let t=0,n=0;t<20&&n<(placed?1:3);t++){const i=rint(r,1,nx-1),j=rint(r,1,ny-1);if(!busy(i,j)&&j!==ny-1){R.items.push({m:pick(r,small),cell:[i,j]});take(i,j);n++}}
 }else if(type==='suitroom'){
  onFR('B_suitrack');onFR('B_suitrack');onFR('B_emlocker');onFL('B_jumpseats');onFL('B_lockers');
  R.floor[(nx-1)+',0']='G_grate';const dc=[rint(r,1,nx-1),ny-1];if(!busy(...dc))R.floor[dc.join(',')]='D_drain';
  if(!busy(nx-1,ny-1)&&ny>1){R.items.push({m:'D_ladder',cell:[nx-1,ny-1],v:'TOP',cover:[[nx-1,ny-1]]});take(nx-1,ny-1)}
 }else if(type==='corridor'){
  for(let k=0;k<2;k++)onFR('B_pipe_'+pick(r,SYSK));onFR('B_firepoint');onFR(pick(r,['B_emlocker','B_crewboard']));
  sprinkle(F,R.fr,2,()=>r()<.5?svc(F):F+'_open_'+pick(r,SYSK));
 }else if(type==='hold'){
  plateAll('D_tiedown');
  onFR('B_shelf');onFR('B_shelf');onFL('B_firepoint');onFL('B_emlocker');
  // stairs down to the lower deck (Gale): 2 cells along x on the near row, landing cell free on the +x side
  if(r()<.7)for(let t=0;t<12;t++){const i=rint(r,1,nx-3),j=rint(r,1,ny-1);
   if(![[i,j],[i+1,j],[i+2,j]].some(([a,b])=>busy(a,b))){R.items.push({m:'D_stairs',cell:[i+.5,j],v:'TOP',cover:[[i,j],[i+1,j]]});take(i,j);take(i+1,j);take(i+2,j);break}}
  for(let t=0;t<12;t++){const i=rint(r,1,nx-2),j=rint(r,0,ny-2);
   if(![[i,j],[i+1,j],[i,j+1],[i+1,j+1]].some(([a,b])=>busy(a,b))){R.items.push({m:'D_liftdeck',cell:[i+.5,j+.5],v:'TOP',cover:[[i,j],[i+1,j],[i,j+1],[i+1,j+1]]});[[i,j],[i+1,j],[i,j+1],[i+1,j+1]].forEach(([a,b])=>take(a,b));break}}
 }
 // wear (Wren): a used ship. Worn panels and the odd damaged one on plain far walls
 sprinkle(F,R.fr,1,()=>r()<.75?F+'_worn':F+'_dmg');if(r()<.5)sprinkle('F',R.fl,1,()=>'F_worn');
 return R}
const FWD=[-.579,.579,-.574],FT=.1;const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const UPS={D_ladder:1,D_stairs:1,D_liftdeck:1,D_rail:1};
function layout(R,cut){const nx=R.nx,ny=R.ny,X=nx*1.5,Y=-ny*1.5,it=[],cov={};
 for(const t of R.items)(t.cover||[]).forEach(([a,b])=>cov[a+','+b]=1);
 for(let i=0;i<nx;i++)for(let j=0;j<ny;j++){if(cov[i+','+j])continue;const c=[.75+1.5*i,-.75-1.5*j,0];it.push([0,R.floor[i+','+j]||'G_plate','TOP',c,c])}
 R.fr.mods.forEach((m,i)=>{const c=[.75+1.5*i,0,0];it.push([1,m,'FR',c,[c[0],.2,1.2]]);const o=R.fr.over[i];
  if(o&&o!=='-')it.push([1.5,o,'FR',c,[c[0]+(o.startsWith('B_bunk')?.75:0),-.4,1.0]])});
 R.fl.mods.forEach((m,j)=>{const c=[0,-.75-1.5*j,0];it.push([1,m,'FL',c,[-.2,c[1],1.2]]);const o=R.fl.over[j];
  if(o&&o!=='-')it.push([1.5,o,'FL',c,[.4,c[1]+(o.startsWith('B_bunk')?.75:0),1.0]])});
 it.push([1,'C_corner','FR',[0,0,0],[-.1,.1,1.3]]);
 it.push([1,R.fr.kind==='hull'?'H_rib':'F_post','FR',[X,0,0],[X,.2,1.2]]);
 it.push([1,'F_post','FL',[0,Y,0],[-.2,Y,1.2]]);
 for(const t of R.items){const [ci,cj]=t.cell;const c=[.75+1.5*ci,-.75-1.5*cj,0];
  if(t.m.startsWith('D_')){ // deck piece: floor part in the floor layer, upright part with the items
   if(t.cover)it.push([0,t.m,t.v,c,c]);
   if(UPS[t.m])it.push([1.5,t.m,t.v.replace('TOP','UP'),c,[c[0],c[1],.5]]);continue}
  const v=t.v||(((ci*7+cj*3)|0)%2?'FL':'FR');it.push([1.5,t.m,v,c,[c[0],c[1],.8]])}
 if(cut!==false){
  R.nr.mods.forEach((m,i)=>{const fl=R.nr.kind==='flat';const c=[.75+1.5*i,fl?Y-FT:Y,0];it.push([2,m,fl?'FRc':'NRc',c,[c[0],Y,.5]])});
  R.nl.mods.forEach((m,j)=>{const c=[X+FT,-.75-1.5*j,0];it.push([2,m,'FLc',c,[X,c[1],.5]])});
 }
 return it}
if(typeof module!=='undefined')module.exports={makeRoom,layout,TYPES,FWD};
