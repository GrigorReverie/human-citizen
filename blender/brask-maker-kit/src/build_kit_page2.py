"""Brask maker kit page: live room generator (canvas, seeded) + module library + proof room.
python3 build_kit_page.py <render_dir> <page_dir> [sprite_h=640]"""
import sys, os, json, glob
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
SH = int(sys.argv[3]) if len(sys.argv) > 3 else 640
os.makedirs(dst + '/img', exist_ok=True)
kit = json.load(open(os.path.join(src, 'kit.json')))
spr = {}; R = None; ppm = None; DESC = {}
for d in sorted(glob.glob(os.path.join(src, '*__*'))):
    n = os.path.basename(d)
    if not os.path.exists(d + '/info.json'): continue
    info = json.load(open(d + '/info.json'))
    p = d + f'/{n}_painted.png'
    if not os.path.exists(p): p = d + '/quick.png'
    if not os.path.exists(p): continue
    im = Image.open(p).convert('RGBA'); s = (SH / 4.0) / info['ppm']
    im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    bb = im.getbbox()                       # crop transparent margins, keep origin consistent
    im = im.crop(bb)
    ox, oy = info['origin_px'][0] * s - bb[0], info['origin_px'][1] * s - bb[1]
    im.save(f'{dst}/img/{n}.webp', 'WEBP', quality=86, method=5)
    spr[n] = [round(ox, 1), round(oy, 1), im.width, im.height]
    R = info['R']; ppm = info['ppm'] * s
    mod = n.split('__')[0]
    if info.get('desc'): DESC[mod] = info['desc']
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
for k, v in DESC.items(): NAMES.setdefault(k, v)

html = r'''<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Brask Heavy Works: modular kit</title><style>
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
.types{padding-top:0}.types button{padding:7px 10px;font-size:13px}.types button.on{background:#efe8da;color:#2b2520;outline:0}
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
<div><h1 class="st">Brask Heavy Works · Kits 1 + 2</h1><p>Lining, built-ins, fittings, machines, deck pieces and wear. One frame (1.5 m) per piece, snapped by the generator.</p></div></header>
<main>
<section><h2 class="st">Generate a room</h2>
<div class="gen"><canvas id="cv"></canvas>
<div class="bar"><button class="main" id="new">New room</button><button id="cut">Walls: cut</button><span id="legend"></span></div><div class="bar types" id="types"></div></div></section>
<section class="proof"><h2 class="st">Proof rooms (same pieces, composed offline)</h2><img src="proof.jpg" alt="Proof room made only from kit pieces"></section>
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
let seed=Date.now()%100000, CUT=true, room=null, RTYPE='any';
__GEN__


function key(m,v){let n=m+'__'+v;return K.alias[n]||n}
function load(n){if(IM[n])return IM[n];const i=new Image();i.src='img/'+n+'.webp';IM[n]=new Promise(res=>{i.onload=()=>res(i);i.onerror=()=>res(null)});return IM[n]}
async function draw(){const sp=room,it=layout(sp,CUT);const dpr=Math.min(2,window.devicePixelRatio||1);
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
 document.getElementById('legend').textContent=`${sp.name} · ${sp.nx} x ${sp.ny} frames (${(sp.nx*1.5).toFixed(1)} x ${(sp.ny*1.5).toFixed(1)} m) · ${Object.keys(cnt).length} kinds of piece · seed ${sp.seed}`}
function regen(){seed=(seed*16807+11)%2147483647;room=makeRoom(seed,RTYPE);draw()}
function typeBar(){const tb=document.getElementById('types');tb.innerHTML='';[['any','Any room'],...Object.entries(TYPES).map(([k,v])=>[k,v.name])].forEach(([k,n])=>{const b=document.createElement('button');b.textContent=n;b.className=k===RTYPE?'on':'';b.onclick=()=>{RTYPE=k;typeBar();regen()};tb.appendChild(b)})}
document.getElementById('new').onclick=regen;
document.getElementById('cut').onclick=e=>{CUT=!CUT;e.target.textContent=CUT?'Walls: cut':'Walls: far only';draw()};
window.addEventListener('resize',()=>room&&draw());
// library
const FAMS=[['B','Built-ins'],['P','Fittings + runs'],['M','Machines'],['D','Deck pieces'],['H','Hull walls'],['F','Bulkheads'],['O','Doors + hatches'],['G','Floors'],['C','Corners']];let fam='B';
const FIT=/^B_(pipe|junction|scrubwall|tankwall)/;const famOf=m=>FIT.test(m)?'P':m[0];
function lib(){const tb=document.getElementById('tabs');tb.innerHTML='';FAMS.forEach(([f,t])=>{const b=document.createElement('button');b.textContent=t;b.className=f===fam?'on':'';b.onclick=()=>{fam=f;lib()};tb.appendChild(b)});
 const g=document.getElementById('grid');g.innerHTML='';
 Object.keys(K.modules).filter(m=>famOf(m)===fam).forEach(m=>{const e=K.modules[m];const v=e.views[0];const c=document.createElement('div');c.className='card';
  const sy=SYS.find(s=>m.endsWith('_'+s[0]));
  c.innerHTML=`<img loading="eager" src="img/${m}__${v}.webp" alt=""><b>${sy?`<span class="dot" style="background:${sy[2]}"></span>`:''}${NAMES[m]||m}</b><small>${e.views.length+Object.keys(e.alias||{}).length} views · ${m}</small>`;
  c.onclick=()=>big(m);g.appendChild(c)})}
function big(m){const e=K.modules[m];const vs=[...e.views,...Object.keys(e.alias||{})];const B=document.getElementById('big'),I=document.getElementById('bigimg'),V=document.getElementById('bigv');
 document.getElementById('bigt').textContent=NAMES[m]||m;V.innerHTML='';
 const show=v=>{I.src='img/'+key(m,v)+'.webp';[...V.children].forEach(b=>b.className=b.textContent===v?'on':'')};
 vs.forEach(v=>{const b=document.createElement('button');b.textContent=v;b.onclick=ev=>{ev.stopPropagation();show(v)};V.appendChild(b)});show(vs[0]);B.className='big on'}
document.getElementById('big').onclick=e=>{if(e.target.id==='big'||e.target.id==='close')document.getElementById('big').className='big'};
fetch('kit.json').then(r=>r.json()).then(j=>{K=j;typeBar();room=makeRoom(seed,RTYPE);draw();lib()});
</script></body></html>'''
GEN = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen2.js')).read().split('if(typeof module')[0]
html = html.replace('__GEN__', GEN)
html = html.replace('__NAMES__', json.dumps(NAMES)).replace('__SYS__', json.dumps(SYS))
open(dst + '/index.html', 'w').write(html)
print(len(spr), 'sprites ->', dst)
