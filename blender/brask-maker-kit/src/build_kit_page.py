"""Brask maker kit page: live room generator (canvas, seeded) + module library + proof room.
python3 build_kit_page.py <render_dir> <page_dir> [sprite_h=640]"""
import sys, os, json, glob
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
SH = int(sys.argv[3]) if len(sys.argv) > 3 else 640
os.makedirs(dst + '/img', exist_ok=True)
kit = json.load(open(os.path.join(src, 'kit.json')))
spr = {}; R = None; ppm = None
for d in sorted(glob.glob(os.path.join(src, '*__*'))):
    n = os.path.basename(d)
    if not os.path.exists(d + '/info.json'): continue
    info = json.load(open(d + '/info.json'))
    p = d + f'/{n}_painted.png'
    if not os.path.exists(p): p = d + '/quick.png'
    if not os.path.exists(p): continue
    im = Image.open(p).convert('RGBA'); s = SH / im.height
    im = im.resize((round(im.width * s), SH), Image.LANCZOS)
    bb = im.getbbox()                       # crop transparent margins, keep origin consistent
    im = im.crop(bb)
    ox, oy = info['origin_px'][0] * s - bb[0], info['origin_px'][1] * s - bb[1]
    im.save(f'{dst}/img/{n}.webp', 'WEBP', quality=86, method=5)
    spr[n] = [round(ox, 1), round(oy, 1), im.width, im.height]
    R = info['R']; ppm = info['ppm'] * s
alias = {}
for k, e in kit['modules'].items():
    for v, t in e.get('alias', {}).items(): alias[k + '__' + v] = t
DATA = dict(spr=spr, alias=alias, right=R[0], up=R[1], ppm=ppm, modules=kit['modules'])
json.dump(DATA, open(dst + '/kit.json', 'w'))

SYS = [('PWR', 'Power', '#c9922e'), ('CLN', 'Coolant', '#4fa6b8'), ('FUE', 'Fuel', '#b5473a'), ('HYD', 'Hydraulics', '#5d9a64'),
       ('AIR', 'Air', '#d8d4c6'), ('DAT', 'Data', '#7d6aa8'), ('WTR', 'Water', '#3f6fa8')]
NAMES = dict(H_plain='Hull lining', H_porthole='Hull porthole', H_vent='Hull vent', H_locker='Hull crew locker', H_screen='Hull room panel',
             H_rib='Hull end rib', F_plain='Bulkhead lining', F_vent='Bulkhead vent', F_screen='Bulkhead room panel', F_post='Bulkhead end post',
             O_cabin='Cabin doorway', O_pdoor='Pressure door, shut', O_pdoor_open='Pressure door, open', O_hatch='Escape hatch',
             C_corner='Inside corner', G_plate='Deck plate', G_grate='Deck grating over runs', G_liftout='Lift-out plate, open', G_hatch='Deck hatch')
for k, n, c in SYS:
    NAMES['H_svc_' + k] = f'Hull service panel, {n}'; NAMES['F_svc_' + k] = f'Bulkhead service panel, {n}'

html = r'''<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Brask Heavy Works: modular kit, batch 1</title><style>
:root{--paper:#efe8da;--ink:#2b2520;--deep:#474c50;--frame:#6c7375;--cream:#c6c0ae;--olive:#727253;--orange:#b8582a;--muted:#6d655b}
*{box-sizing:border-box}body{margin:0;background:var(--paper);color:var(--ink);font:15px/1.5 system-ui,-apple-system,Segoe UI,sans-serif}
.st{font-family:'DIN Condensed','Arial Narrow','Roboto Condensed',Impact,sans-serif;font-weight:700;letter-spacing:.14em;text-transform:uppercase}
header{background:var(--deep);color:var(--paper);padding:18px 18px 14px;display:flex;gap:14px;align-items:center}
header h1{margin:0;font-size:22px;line-height:1.1}header p{margin:2px 0 0;color:#cfc8b8;font-size:13px}
main{max-width:1100px;margin:0 auto;padding:12px}
section{margin:18px 0}h2{font-size:15px;margin:0 0 8px;color:var(--deep)}
.gen{background:#26242b;border-radius:10px;overflow:hidden;position:relative}
#cv{display:block;width:100%;height:min(72vh,620px,92vw);touch-action:none}
.bar{display:flex;flex-wrap:wrap;gap:8px;align-items:center;padding:10px;background:#1d1c21;color:#cfc8b8;font-size:13px}
button{font:inherit;border:0;border-radius:6px;padding:9px 14px;background:#3a3940;color:#efe8da;cursor:pointer}
button.main{background:var(--orange);color:#fff}button.on{outline:2px solid var(--orange)}
#legend{flex:1 1 220px;min-width:200px}
.tabs{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px}.tabs button{background:#ddd5c4;color:var(--ink);padding:7px 11px}
.tabs button.on{background:var(--deep);color:var(--paper);outline:0}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(140px,1fr));gap:10px}
.card{background:#e4dccb;border-radius:8px;padding:8px;text-align:center;cursor:pointer}
.card img{width:100%;height:150px;object-fit:contain}.card b{display:block;font-size:12px;line-height:1.25}
.card small{color:var(--muted);font-size:11px}.dot{display:inline-block;width:9px;height:9px;border-radius:2px;margin-right:4px;vertical-align:middle}
.rules{display:grid;grid-template-columns:repeat(auto-fit,minmax(230px,1fr));gap:10px}
.rules div{background:#e4dccb;border-radius:8px;padding:10px 12px;font-size:13px}.rules b{display:block;color:var(--deep)}
.big{position:fixed;inset:0;background:rgba(20,19,23,.92);display:none;align-items:center;justify-content:center;flex-direction:column;z-index:9;color:#efe8da}
.big.on{display:flex}.big img{max-width:92vw;max-height:70vh}.big .vs{display:flex;gap:6px;margin-top:10px;flex-wrap:wrap;justify-content:center}
.proof img{width:100%;border-radius:10px;display:block;background:#26242b}
</style></head><body>
<header><svg viewBox="0 0 120 120" width="46" height="46"><polygon points="34,6 86,6 114,34 114,86 86,114 34,114 6,86 6,34" fill="#474c50" stroke="#b8582a" stroke-width="7"/><path d="M32 34h56v13H68v26h20v13H32V73h20V47H32z" fill="#b8582a"/></svg>
<div><h1 class="st">Brask Heavy Works · Kit 1: the lining</h1><p>Walls, doors, hatches, floors. One frame (1.5 m) per piece, snapped by the generator.</p></div></header>
<main>
<section><h2 class="st">Generate a room</h2>
<div class="gen"><canvas id="cv"></canvas>
<div class="bar"><button class="main" id="new">New room</button><button id="cut">Walls: cut</button><span id="legend"></span></div></div></section>
<section class="proof"><h2 class="st">Proof room (same pieces, composed offline)</h2><img src="proof.jpg" alt="Proof room made only from kit pieces"></section>
<section><h2 class="st">The pieces</h2><div class="tabs" id="tabs"></div><div class="grid" id="grid"></div></section>
<section><h2 class="st">How it snaps</h2><div class="rules">
<div><b>One frame each</b>Every wall piece is 1.5 m wide with its rib on the left seam. Rooms are whole frames, so pieces never need trimming.</div>
<div><b>Four views</b>Far-right and far-left walls are full height. Near walls are cut at knee height (0.95 m) so the captain is never hidden.</div>
<div><b>One camera</b>Every piece is rendered by the same fixed 45° camera, so a sprite lands by its origin pixel alone.</div>
<div><b>Snap data</b>kit.json lists size, views, sockets and look-alikes. Service panel backs and hull backs share one render.</div>
</div></section>
</main>
<div class="big" id="big"><img id="bigimg" alt=""><b id="bigt"></b><div class="vs" id="bigv"></div><button id="close" style="margin-top:10px">Close</button></div>
<script>
const NAMES=__NAMES__, SYS=__SYS__;
let K=null; const IM={};
const cv=document.getElementById('cv'), cx=cv.getContext('2d');
let seed=Date.now()%100000, CUT=true, room=null;
function rng(s){return function(){s|=0;s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296}}
function pick(r,a){return a[Math.floor(r()*a.length)]}
function wpick(r,w){let t=0;for(const k in w)t+=w[k];let x=r()*t;for(const k in w){x-=w[k];if(x<=0)return k}return Object.keys(w)[0]}
function svc(r,fam){return fam+'_svc_'+pick(r,SYS.map(s=>s[0]))}
function wallRun(r,n,fam,door){const out=[];let last='';
 for(let i=0;i<n;i++){let k;
  if(door&&i===door.i){out.push(door.m);last=door.m;continue}
  if(fam==='H'){k=wpick(r,{plain:3,porthole:2,locker:1,screen:1,svc:2,vent:1});if(k==='porthole'&&last==='H_porthole')k='plain'}
  else k=wpick(r,{plain:3,screen:1,vent:1,svc:2});
  if(k==='screen'&&out.some(m=>m.endsWith('_screen')))k='plain';
  const m=k==='svc'?svc(r,fam):fam+'_'+k;out.push(m);last=m}return out}
function makeRoom(s){const r=rng(s);const nx=2+Math.floor(r()*4), ny=2+Math.floor(r()*3);
 const hullFar=r()<.7;
 const fr={kind:hullFar?'hull':'flat',mods:wallRun(r,nx,hullFar?'H':'F',null)};
 const fl={kind:'flat',mods:wallRun(r,ny,'F',{i:Math.floor(r()*ny),m:wpick(r,{O_pdoor_open:3,O_pdoor:2,O_hatch:1})})};
 const nr={kind:hullFar?'flat':'hull',mods:hullFar?wallRun(r,nx,'F',r()<.75?{i:Math.floor(r()*nx),m:'O_cabin'}:null):Array(nx).fill('H_plain')};
 const nl={kind:'flat',mods:wallRun(r,ny,'F',r()<.4?{i:Math.floor(r()*ny),m:'O_hatch'}:null)};
 const fl2={};const gj=hullFar?0:ny-1;for(let i=0;i<nx;i++)fl2[i+','+gj]='G_grate';
 if(r()<.6)fl2[Math.floor(r()*nx)+','+Math.floor(r()*ny)]='G_liftout';
 if(r()<.35)fl2[Math.floor(r()*nx)+','+Math.floor(r()*ny)]='G_hatch';
 return {nx,ny,far_right:fr,far_left:fl,near_right:nr,near_left:nl,floor:fl2,seed:s}}
const FWD=[-.579,.579,-.574],FT=.1;
function dot(a,b){return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]}
function layout(sp){const nx=sp.nx,ny=sp.ny,X=nx*1.5,Y=-ny*1.5,it=[];
 for(let i=0;i<nx;i++)for(let j=0;j<ny;j++){const c=[.75+1.5*i,-.75-1.5*j,0];it.push([0,sp.floor[i+','+j]||'G_plate','TOP',c,c])}
 sp.far_right.mods.forEach((m,i)=>{const c=[.75+1.5*i,0,0];it.push([1,m,'FR',c,[c[0],.2,1.2]])});
 sp.far_left.mods.forEach((m,j)=>{const c=[0,-.75-1.5*j,0];it.push([1,m,'FL',c,[-.2,c[1],1.2]])});
 it.push([1,'C_corner','FR',[0,0,0],[-.1,.1,1.3]]);
 it.push([1,sp.far_right.kind==='hull'?'H_rib':'F_post','FR',[X,0,0],[X,.2,1.2]]);
 it.push([1,'F_post','FL',[0,Y,0],[-.2,Y,1.2]]);
 const cutv=(kind,flatv,hullv)=>CUT?(kind==='flat'?flatv+'c':hullv):(kind==='flat'?flatv+'c':hullv);
 sp.near_right.mods.forEach((m,i)=>{const fl=sp.near_right.kind==='flat';const c=[.75+1.5*i,fl?Y-FT:Y,0];it.push([2,m,fl?'FRc':'NRc',c,[c[0],Y,.5]])});
 sp.near_left.mods.forEach((m,j)=>{const fl=sp.near_left.kind==='flat';const c=[fl?X+FT:X,-.75-1.5*j,0];it.push([2,m,fl?'FLc':'NLc',c,[X,c[1],.5]])});
 if(!CUT)return it.filter(t=>t[0]<2);
 return it}
function key(m,v){let n=m+'__'+v;return K.alias[n]||n}
function load(n){if(IM[n])return IM[n];const i=new Image();i.src='img/'+n+'.webp';IM[n]=new Promise(res=>{i.onload=()=>res(i);i.onerror=()=>res(null)});return IM[n]}
async function draw(){const sp=room,it=layout(sp);const dpr=Math.min(2,window.devicePixelRatio||1);
 const W=cv.clientWidth,H=cv.clientHeight;cv.width=W*dpr;cv.height=H*dpr;
 const P=K.ppm,rt=K.right,up=K.up;const scr=p=>[dot(p,rt)*P,-dot(p,up)*P];
 const pl=[];for(const t of it){const n=key(t[1],t[2]);const s=K.spr[n];if(!s)continue;const o=scr(t[3]);
  pl.push({L:t[0],d:-dot(FWD,t[4]),n,x:o[0]-s[0],y:o[1]-s[1],w:s[2],h:s[3]})}
 let x0=1e9,y0=1e9,x1=-1e9,y1=-1e9;for(const p of pl){x0=Math.min(x0,p.x);y0=Math.min(y0,p.y);x1=Math.max(x1,p.x+p.w);y1=Math.max(y1,p.y+p.h)}
 const sc=Math.min(W*dpr/(x1-x0+40),H*dpr/(y1-y0+40));
 pl.sort((a,b)=>a.L-b.L||a.d-b.d);const imgs=await Promise.all(pl.map(p=>load(p.n)));
 cx.setTransform(1,0,0,1,0,0);cx.fillStyle='#26242b';cx.fillRect(0,0,cv.width,cv.height);
 cx.setTransform(sc,0,0,sc,(W*dpr-(x1-x0)*sc)/2-x0*sc,(H*dpr-(y1-y0)*sc)/2-y0*sc);cx.imageSmoothingQuality='high';
 pl.forEach((p,i)=>{if(imgs[i])cx.drawImage(imgs[i],p.x,p.y,p.w,p.h)});
 const cnt={};it.forEach(t=>{cnt[t[1]]=1});
 document.getElementById('legend').textContent=`Room ${sp.nx} x ${sp.ny} frames (${(sp.nx*1.5).toFixed(1)} x ${(sp.ny*1.5).toFixed(1)} m) · far wall ${sp.far_right.kind} · ${Object.keys(cnt).length} kinds of piece · seed ${sp.seed}`}
function regen(){seed=(seed*16807+11)%2147483647;room=makeRoom(seed);draw()}
document.getElementById('new').onclick=regen;
document.getElementById('cut').onclick=e=>{CUT=!CUT;e.target.textContent=CUT?'Walls: cut':'Walls: far only';draw()};
window.addEventListener('resize',()=>room&&draw());
// library
const FAMS=[['H','Hull walls'],['F','Bulkheads'],['O','Doors + hatches'],['G','Floors'],['C','Corners']];let fam='H';
function lib(){const tb=document.getElementById('tabs');tb.innerHTML='';FAMS.forEach(([f,t])=>{const b=document.createElement('button');b.textContent=t;b.className=f===fam?'on':'';b.onclick=()=>{fam=f;lib()};tb.appendChild(b)});
 const g=document.getElementById('grid');g.innerHTML='';
 Object.keys(K.modules).filter(m=>m[0]===fam).forEach(m=>{const e=K.modules[m];const v=e.views[0];const c=document.createElement('div');c.className='card';
  const sy=SYS.find(s=>m.endsWith('_'+s[0]));
  c.innerHTML=`<img loading="eager" src="img/${m}__${v}.webp" alt=""><b>${sy?`<span class="dot" style="background:${sy[2]}"></span>`:''}${NAMES[m]||m}</b><small>${e.views.length+Object.keys(e.alias||{}).length} views · ${m}</small>`;
  c.onclick=()=>big(m);g.appendChild(c)})}
function big(m){const e=K.modules[m];const vs=[...e.views,...Object.keys(e.alias||{})];const B=document.getElementById('big'),I=document.getElementById('bigimg'),V=document.getElementById('bigv');
 document.getElementById('bigt').textContent=NAMES[m]||m;V.innerHTML='';
 const show=v=>{I.src='img/'+key(m,v)+'.webp';[...V.children].forEach(b=>b.className=b.textContent===v?'on':'')};
 vs.forEach(v=>{const b=document.createElement('button');b.textContent=v;b.onclick=ev=>{ev.stopPropagation();show(v)};V.appendChild(b)});show(vs[0]);B.className='big on'}
document.getElementById('big').onclick=e=>{if(e.target.id==='big'||e.target.id==='close')document.getElementById('big').className='big'};
fetch('kit.json').then(r=>r.json()).then(j=>{K=j;room=makeRoom(seed);draw();lib()});
</script></body></html>'''
html = html.replace('__NAMES__', json.dumps(NAMES)).replace('__SYS__', json.dumps(SYS))
open(dst + '/index.html', 'w').write(html)
print(len(spr), 'sprites ->', dst)
