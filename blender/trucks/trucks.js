// Work trucks, put together from parts: a chassis, a cab, a back, and a coat for the land it works in (Grigor 12-30: "put together
// new things with existing mechanics"). Same wheels and same bake as the Outrider (../outrider-bake). x forward, y up from the
// ground, z right, metres. A new truck = one more line in TRUCKS; a new back = one more function in BACK.
import { Geo, K, solid } from './geo.js';
export const AX = [2.55, -1.2, -3.0], WZ = 1.42, WR = .86, DECK = 1.82;
const DK = '#2a2c2e', ST = '#858b8c', GL = '#17262e', LAMP = '#ffe9bd', RED = '#e0402f', RUB = '#232322', RUST = '#7a4527';
export const COAT = {
  forest: { p: '#5f7352', p2: '#c9b98d', patch: '#7d6a4a', wood: '#8a6844', wood2: '#735436', cloth: '#6d6f4c', trim: '#d9a03c' },
  desert: { p: '#c98d4c', p2: '#e6d3ab', patch: '#a8623a', wood: '#a98458', wood2: '#8f6d47', cloth: '#d8c59b', trim: '#3f8a86' },
  salt: { p: '#7fa3a2', p2: '#e9e6da', patch: '#a5694a', wood: '#b3a58c', wood2: '#988a72', cloth: '#e4dcc6', trim: '#c8553a' },
  scrap: { p: '#a4553a', p2: '#8d8f8b', patch: '#5f6f78', wood: '#7e6650', wood2: '#69543f', cloth: '#8c8064', trim: '#e0b04a' },
};
export const TRUCKS = {
  logger: { name: 'Log hauler', back: 'logs', coat: 'forest' }, tanker: { name: 'Water tanker', back: 'tank', coat: 'desert' },
  crane: { name: 'Crane truck', back: 'crane', coat: 'scrap' }, trader: { name: 'Covered trader', back: 'cover', coat: 'salt' },
};
let sd = 1; const rnd = () => (sd = (sd * 16807) % 2147483647) / 2147483647, r = (a, b) => a + (b - a) * rnd();
const tone = (c, k) => '#' + [1, 3, 5].map(i => Math.max(0, Math.min(255, Math.round(parseInt(c.slice(i, i + 2), 16) * k))).toString(16).padStart(2, '0')).join('');

function chassis(g, C) {
  for (const s of [-1, 1]) { g.box(-.35, 1.18, s * .5, 7.5, .24, .12, DK, K.metal); for (let i = 0; i < 8; i++) g.box(-3.7 + i * .95, 1.18, s * .565, .06, .17, .02, ST, K.metal); }
  for (let i = 0; i < 6; i++) g.box(-3.9 + i * 1.4, 1.16, 0, .12, .16, 1, DK, K.metal);
  for (const x of AX) { g.cyl(x, WR, 0, .12, 2.3, 'z', ST, K.metal, 8); g.cyl(x, WR, .12, .27, .3, 'z', RUST, K.metal, 9); for (const s of [-1, 1]) { g.bar([x - .62, 1.08, s * .66], [x, .98, s * .66], .09, DK); g.bar([x, .98, s * .66], [x + .62, 1.08, s * .66], .09, DK); } }
  g.bar([1.6, 1.0, 0], [-3.0, .92, 0], .11, ST);
  // guards over the wheels: bent plate, the back ones share one long lid
  const arch = (x, a0, a1, n, c) => { for (const s of [-1, 1]) for (let i = 0; i < n; i++) { const R = 1.0, a = a0 + (a1 - a0) * i / n, b = a0 + (a1 - a0) * (i + 1) / n; g.bar([x + Math.cos(a) * R, WR + Math.sin(a) * R, s * WZ], [x + Math.cos(b) * R, WR + Math.sin(b) * R, s * WZ], .045, i === 1 ? tone(c, .9) : c, 0, .62); } };
  arch(AX[0], .12, Math.PI - .1, 7, C.p);
  for (const s of [-1, 1]) { g.box((AX[1] + AX[2]) / 2, 1.77, s * WZ, 2.5, .05, .6, DK, K.metal); g.bar([AX[1] + .72, 1.76, s * WZ], [AX[1] + 1.02, 1.2, s * WZ], .045, DK, K.metal, .6); g.box(AX[2] - 1.05, 1.1, s * WZ, .04, .85, .6, RUB, K.rubber); g.box(AX[2] - 1.08, .9, s * WZ, .02, .18, .34, C.trim, K.metal); }
  // between the wheels: tank one side, lockers and a battery the other
  g.cyl(.62, 1.05, 1.18, .36, 1.15, 'x', ST, K.metal, 12); for (const x of [.28, .96]) g.cyl(x, 1.05, 1.18, .375, .07, 'x', DK, K.metal, 12); g.cyl(.95, 1.42, 1.18, .07, .08, 'y', C.trim, K.metal, 8);
  g.box(.62, 1.05, -1.18, 1.15, .66, .56, C.patch); g.box(.36, 1.05, -1.47, .5, .54, .03, tone(C.patch, .85)); g.box(.9, 1.05, -1.47, .5, .54, .03, tone(C.patch, .9)); for (const x of [.36, .9]) g.box(x, 1.22, -1.49, .14, .04, .03, ST, K.metal);
  // tail: beam, lamps, hook
  g.box(-4.12, 1.12, 0, .12, .22, 2.5, DK, K.metal); for (const s of [-1, 1]) { g.box(-4.2, 1.13, s * 1.0, .05, .14, .34, '#1b1e20', K.metal); g.box(-4.23, 1.13, s * 1.06, .03, .08, .16, RED, K.glow); g.box(-4.23, 1.13, s * .9, .03, .08, .1, '#f0a93c', K.metal); } g.box(-4.24, .98, 0, .16, .14, .2, ST, K.metal);
}
function cab(g, C) {
  const Z = 1.24, m = (p, s) => [p[0], p[1], p[2] * s], P = C.p, B = 1.36;      // back of the cab at x = B
  const side = [[B, 1.5], [B, 3.12], [1.5, 3.3], [2.95, 3.3], [3.12, 3.18], [3.62, 2.26], [3.7, 1.5]];
  g.prism(side, -Z, Z, P);
  // lower face: bumper, grille, lamps with cages
  g.box(3.62, 1.2, 0, .3, .62, 2.0, DK, K.metal); g.box(3.8, 1.04, 0, .2, .26, 2.75, ST, K.metal); for (const s of [-1, 1]) { g.box(3.83, 1.04, s * 1.2, .2, .28, .3, C.trim, K.metal); g.box(3.92, .92, s * .5, .14, .1, .1, C.trim, K.metal); }
  g.box(3.7, 1.72, 0, .06, .5, 1.3, '#1b1e20', K.metal); for (let i = 0; i < 6; i++) g.box(3.75, 1.53 + i * .078, 0, .04, .035, 1.24, ST, K.metal);
  g.box(3.76, 1.96, 0, .05, .12, .5, C.p2);
  for (const s of [-1, 1]) { g.cyl(3.74, 1.72, s * .9, .17, .12, 'x', '#1b1e20', K.metal, 10); g.cyl(3.81, 1.72, s * .9, .12, .04, 'x', LAMP, K.glow, 10); g.bar([3.86, 1.72, s * .7], [3.86, 1.72, s * 1.1], .025, DK); g.bar([3.86, 1.54, s * .9], [3.86, 1.9, s * .9], .025, DK); }
  // second colour round the waist, a door patched in another paint on the right
  for (const s of [-1, 1]) {
    g.box(2.52, 2.12, s * (Z + .01), 2.26, .14, .03, C.p2); g.box(2.12, 1.86, s * (Z + .012), 1.06, .66, .03, s > 0 ? C.patch : tone(P, .93)); for (const x of [1.58, 2.66]) g.box(x, 2.3, s * (Z + .02), .03, 1.4, .03, DK, K.metal); g.box(1.76, 2.0, s * (Z + .04), .2, .05, .04, ST, K.metal);
    // side glass: door and a small quarter light
    g.box(2.12, 2.64, s * (Z + .01), .98, .72, .03, '#17191b', K.metal); g.box(2.12, 2.64, s * (Z + .025), .84, .58, .03, GL, K.glass);
    { const a = [2.72, 2.32], b = [3.42, 2.32], c = [3.02, 3.02], d = [2.72, 3.02], z = s * (Z + .02), q = u => [...u, z]; s > 0 ? g.quad(q(a), q(b), q(c), q(d), GL, K.glass) : g.quad(q(d), q(c), q(b), q(a), GL, K.glass); g.bar(q(a), q(b), .05, '#17191b'); g.bar(q(b), q(c), .05, '#17191b'); g.bar(q(c), q(d), .05, '#17191b'); }
    g.box(2.12, 1.22, s * 1.12, .7, .06, .3, ST, K.metal); g.bar([1.86, 1.22, s * 1.2], [1.86, 1.55, s * 1.16], .05, DK); g.bar([2.4, 1.22, s * 1.2], [2.4, 1.55, s * 1.16], .05, DK);
    g.bar([1.46, 1.8, s * (Z + .1)], [1.46, 2.9, s * (Z + .1)], .05, C.trim);
    g.bar([3.2, 2.98, s * Z], [3.42, 2.9, s * (Z + .34)], .04, DK); g.box(3.42, 2.62, s * (Z + .36), .07, .52, .2, DK, K.metal);
  }
  // windscreen in two panes, wipers, visor
  { const lo = [3.6, 2.3], hi = [3.15, 3.13], nx = .045, ny = .024; for (const [a, b] of [[-1.12, -.05], [.05, 1.12]]) { g.quad([lo[0] + nx, lo[1] + ny, a], [lo[0] + nx, lo[1] + ny, b], [hi[0] + nx, hi[1] + ny, b], [hi[0] + nx, hi[1] + ny, a], '#17191b', K.metal); const t = (k) => [lo[0] + (hi[0] - lo[0]) * k + nx * 1.5, lo[1] + (hi[1] - lo[1]) * k + ny * 1.5]; g.quad([...t(.09), a + .07], [...t(.09), b - .07], [...t(.9), b - .07], [...t(.9), a + .07], GL, K.glass); g.bar([...t(.05), b - .1], [...t(.55), (a + b) / 2], .03, DK); } }
  g.prism([[3.0, 3.3], [3.5, 3.12], [3.52, 3.17], [3.02, 3.37]], -1.26, 1.26, C.p2);
  // roof: rack with a tarp roll, a crate and a spare can, lamps, a horn, the stack behind
  for (const s of [-1, 1]) { g.bar([1.5, 3.5, s * 1.08], [2.9, 3.5, s * 1.08], .045, DK); for (const x of [1.55, 2.2, 2.85]) g.box(x, 3.4, s * 1.08, .045, .2, .045, DK, K.metal); } for (const x of [1.5, 2.2, 2.9]) g.bar([x, 3.5, -1.08], [x, 3.5, 1.08], .04, DK);
  g.cyl(1.78, 3.66, 0, .16, 1.9, 'z', C.cloth, K.cloth, 9); for (const z of [-.6, 0, .6]) g.cyl(1.78, 3.66, z, .172, .06, 'z', RUST, K.cloth, 9);
  g.box(2.5, 3.66, -.55, .5, .28, .6, C.wood); g.box(2.5, 3.66, -.55, .52, .06, .62, C.wood2); g.box(2.55, 3.68, .35, .2, .34, .36, C.trim, K.metal);
  for (const z of [-.8, -.4, .4, .8]) { g.box(3.12, 3.44, z, .12, .15, .2, DK, K.metal); g.box(3.19, 3.44, z, .03, .1, .15, LAMP, K.glow); }
  g.cyl(1.18, 2.7, 1.0, .09, 2.6, 'y', ST, K.metal, 9); g.cyl(1.18, 2.5, 1.0, .14, 1.0, 'y', DK, K.metal, 9); g.cyl(1.18, 4.03, 1.0, .1, .1, 'y', '#3a2a22', K.metal, 9);
  // the spare wheel stands behind the cab
  g.cyl(1.14, 2.35, -.35, .62, .3, 'x', RUB, K.rubber, 16); g.cyl(.97, 2.35, -.35, .34, .04, 'x', C.p2, K.metal, 12); g.cyl(.95, 2.35, -.35, .1, .06, 'x', DK, K.metal, 8);
  // rust along the lower edges, runs under the rack and the glass, a welded plate
  for (const s of [-1, 1]) for (let i = 0; i < 7; i++) { const x = r(1.45, 3.3), h = r(.1, .34); g.box(x, (i % 2 ? 2.24 : 3.2) - h / 2, s * (Z + .018), r(.04, .09), h, .02, tone(RUST, r(.8, 1.2))); }
  for (let i = 0; i < 5; i++) g.box(r(1.5, 2.9), 3.31, r(-1.1, 1.1), r(.15, .5), .02, r(.12, .4), i % 2 ? tone(C.p, .82) : RUST);
  for (const s of [-1, 1]) { g.box(1.7, 1.55, s * (Z + .015), .5, .08, .02, RUST); g.box(3.1, 1.95, s * (Z + .015), .34, .2, .02, tone(C.p, .8)); }
}
function deck(g, C, x0 = -4.15, x1 = .82) {
  g.box((x0 + x1) / 2, DECK - .1, 0, x1 - x0, .12, 2.6, DK, K.metal); const n = Math.round((x1 - x0) / .23), w = (x1 - x0) / n;
  for (let i = 0; i < n; i++) g.box(x0 + (i + .5) * w, DECK - .01, 0, w - .025, .07, 2.86, tone(i % 3 ? C.wood : C.wood2, r(.88, 1.08)));
  for (const s of [-1, 1]) { g.box((x0 + x1) / 2, DECK - .05, s * 1.46, x1 - x0, .17, .06, C.p); for (let i = 0; i < 6; i++) g.box(x0 + .4 + i * .85, DECK - .05, s * 1.5, .05, .1, .04, ST, K.metal); }
}
const crate = (g, C, x, y, z, a, b, c, col, ry = 0) => { g.at(x, y + b / 2, z, 0, ry, 0); g.box(0, 0, 0, a, b, c, col); for (const s of [-1, 1]) { g.box(0, s * (b / 2 - .04), 0, a + .03, .07, c + .03, tone(col, .78)); g.box(s * (a / 2 - .04), 0, 0, .07, b, c + .03, tone(col, .82)); } g.home(); };
export const BACK = {
  logs(g, C) {
    deck(g, C); g.box(.78, DECK + .62, 0, .08, 1.24, 2.7, C.p); for (let i = 0; i < 5; i++) g.box(.72, DECK + .62, -1.1 + i * .55, .06, 1.24, .07, DK, K.metal);
    const R = .33, row = [[-1.02, -.34, .34, 1.02], [-.68, 0, .68], [-.34, .34], [0]]; row.slice(0, 3).forEach((zs, j) => zs.forEach(z => { const q = R * r(.88, 1.02), L = r(4.5, 5.1), x = -1.9 - r(0, .35), y = DECK + .05 + R + j * R * 1.74, c = tone('#6d5139', r(.85, 1.12)); g.cyl(x, y, z, q, L, 'x', c, 0, 10, q * .93, '#d2a873'); for (const s of [-1, 1]) g.cyl(x + s * L / 2, y, z, q * .5, .02, 'x', '#b98a55', 0, 8); for (let k = 0; k < 3; k++) { const a = r(0, 6.28); g.cyl(x + r(-2, 2), y + Math.sin(a) * q * .95, z + Math.cos(a) * q * .95, .07, .08, 'y', '#c99d68', 0, 6); } if (j === 2) for (let k = 0; k < 4; k++) g.box(x + r(-1.8, 1.8), y + q * .95, z + r(-.1, .1), r(.3, .7), .04, .2, '#5f7a3c', K.cloth); }));
    for (const s of [-1, 1]) for (const x of [-3.7, -2.2, -.4]) { g.box(x, DECK + .72, s * 1.42, .11, 1.5, .1, DK, K.metal); g.box(x, DECK + 1.44, s * 1.42, .13, .08, .12, C.trim, K.metal); }
    for (const x of [-3.3, -1.1]) { const p = [[1.44, DECK], [1.36, DECK + .72], [.72, DECK + 1.36], [.3, DECK + 1.88], [-.3, DECK + 1.88], [-.72, DECK + 1.36], [-1.36, DECK + .72], [-1.44, DECK]]; for (let i = 0; i < 7; i++) g.bar([x, p[i][1], p[i][0]], [x, p[i + 1][1], p[i + 1][0]], .05, C.trim, K.cloth, .1); }
  },
  tank(g, C) {
    const y = 2.86, R = 1.0; for (const x of [-3.6, -2.4, -1.2, .1]) { g.box(x, 1.75, 0, .18, .5, 1.9, DK, K.metal); }
    g.cyl(-1.7, y, 0, R, 4.5, 'x', C.p2, 0, 18); for (const s of [-1, 1]) { g.cyl(-1.7 + s * 2.33, y, 0, s > 0 ? R : R * .8, .18, 'x', C.p2, 0, 18, s > 0 ? R * .8 : R); g.cyl(-1.7 + s * 2.44, y, 0, R * .5, .06, 'x', C.p, 0, 14); }
    for (const x of [-3.45, -1.7, .05]) g.cyl(x, y, 0, R + .03, .1, 'x', C.p, K.metal, 18); g.cyl(-2.55, y, 0, R + .012, .5, 'x', C.trim, 0, 18);
    g.box(-1.7, y + R + .06, 0, 3.8, .05, .6, ST, K.metal); for (let i = 0; i < 14; i++) g.box(-3.5 + i * .28, y + R + .09, 0, .04, .02, .58, DK, K.metal); for (const s of [-1, 1]) { g.bar([-3.5, y + R + .5, s * .34], [.1, y + R + .5, s * .34], .035, C.trim); for (const x of [-3.5, -2.3, -1.1, .1]) g.box(x, y + R + .27, s * .34, .035, .46, .035, C.trim, K.metal); }
    for (const x of [-2.6, -.8]) { g.cyl(x, y + R + .16, 0, .24, .16, 'y', C.p, K.metal, 12); g.cyl(x, y + R + .26, 0, .1, .06, 'y', DK, K.metal, 8); }
    for (const z of [-.2, .2]) g.bar([-4.14, 1.3, z], [-4.02, y + R + .1, z], .04, ST); for (let i = 0; i < 8; i++) g.bar([-4.13 + i * .014, 1.5 + i * .3, -.2], [-4.13 + i * .014, 1.5 + i * .3, .2], .035, ST);
    for (const s of [-1, 1]) { g.box(-1.7, 1.72, s * 1.32, 4.5, .06, .42, DK, K.metal); g.cyl(-.4, 1.95, s * 1.34, .13, 1.6, 'x', C.cloth, K.rubber, 9); g.box(.3, 2.0, s * 1.34, .4, .44, .34, C.patch); } g.cyl(-3.7, 2.06, 1.3, .3, .22, 'z', C.trim, K.metal, 12); g.cyl(-3.7, 2.06, 1.3, .22, .3, 'z', RUB, K.rubber, 12);
    for (let i = 0; i < 5; i++) g.box(r(-3.6, .1), y - .55, (i % 2 ? 1 : -1) * R * .87, .07, .5, .02, RUST);
  },
  crane(g, C) {
    deck(g, C); g.cyl(.1, DECK + .16, 0, .62, .3, 'y', DK, K.metal, 14); g.cyl(.1, DECK + .75, 0, .42, .95, 'y', C.p, 0, 10, .34); g.box(-.05, DECK + .8, .55, .8, .8, .5, C.patch); g.box(-.05, DECK + .92, .82, .56, .4, .03, GL, K.glass);
    const a = [.1, DECK + 1.35, 0], b = [-3.7, DECK + 2.05, 0]; g.bar(a, b, .42, C.trim, 0, .4); g.bar([-1.4, DECK + 1.63, 0], [-4.5, DECK + 2.2, 0], .3, C.p2, K.metal, .28); g.bar([-.1, DECK + .72, 0], [-1.7, DECK + 1.5, 0], .15, ST); g.bar([-.1, DECK + .72, 0], [-.9, DECK + 1.1, 0], .22, DK);
    for (let i = 0; i < 6; i++) { const t = .1 + i * .15, x = a[0] + (b[0] - a[0]) * t, y = a[1] + (b[1] - a[1]) * t; for (const s of [-1, 1]) g.box(x, y, s * .205, .2, .24, .02, i % 2 ? tone(C.trim, .7) : DK, 0, 0, 0, -.18); }
    g.cyl(-4.5, DECK + 2.2, 0, .2, .2, 'z', DK, K.metal, 10); g.bar([-4.62, DECK + 2.15, 0], [-4.62, DECK + 1.2, 0], .035, DK); g.box(-4.62, DECK + 1.08, 0, .16, .26, .16, C.trim, K.metal); g.cyl(-4.62, DECK + .88, 0, .1, .06, 'z', ST, K.metal, 8);
    for (const s of [-1, 1]) for (const x of [.55, -3.85]) { g.box(x, 1.5, s * 1.45, .24, .24, .5, C.trim, K.metal); g.box(x, 1.1, s * 1.62, .16, .8, .16, ST, K.metal); g.box(x, .66, s * 1.62, .38, .07, .38, DK, K.metal); }
    crate(g, C, -2.1, DECK + .03, .75, .9, .62, .8, C.wood, .1); crate(g, C, -3.1, DECK + .03, -.7, 1.0, .5, .9, C.wood2, -.08); g.cyl(-1.2, DECK + .32, -.85, .3, .56, 'y', '#4c6a7a', K.metal, 11); g.cyl(-1.85, DECK + .32, -.95, .3, .56, 'y', RUST, K.metal, 11); g.cyl(-3.3, DECK + .1, .75, .42, .14, 'y', RUB, K.rubber, 14);
  },
  cover(g, C) {
    deck(g, C); for (const s of [-1, 1]) for (let j = 0; j < 3; j++) g.box(-1.66, DECK + .16 + j * .24, s * 1.4, 4.9, .21, .05, tone(j % 2 ? C.wood : C.wood2, r(.92, 1.06))); for (const s of [-1, 1]) for (let i = 0; i < 6; i++) g.box(-4.0 + i * .94, DECK + .38, s * 1.44, .08, .8, .05, DK, K.metal);
    // canvas over five hoops, sagging between them, one patch, the back rolled up
    const N = 10, x0 = -4.05, x1 = .74, prof = i => { const a = Math.PI * i / 12; return [Math.sign(Math.cos(a)) * Math.pow(Math.abs(Math.cos(a)), .55) * 1.42, DECK + .72 + Math.pow(Math.sin(a), .7) * 1.42]; };
    for (let j = 0; j < N; j++) for (let i = 0; i < 12; i++) { const X = k => x0 + (x1 - x0) * k / N, sag = k => k % 2 ? .955 : 1, q = (k, n) => { const [z, y] = prof(n); return [X(k), DECK + .72 + (y - DECK - .72) * sag(k), z * sag(k)]; }; const c = (i === 7 && j === 6) || (i === 8 && j === 6) ? C.trim : tone(C.cloth, (j % 2 ? .95 : 1.02) * (i < 1 || i > 10 ? .86 : 1)); g.quad(q(j, i + 1), q(j + 1, i + 1), q(j + 1, i), q(j, i), c, K.cloth); }
    for (let j = 0; j <= N; j += 2) for (let i = 0; i < 12; i++) { const a = prof(i), b = prof(i + 1), x = x0 + (x1 - x0) * j / N; g.bar([x, a[1] + .01, a[0] * 1.008], [x, b[1] + .01, b[0] * 1.008], .05, tone(C.cloth, .74), K.cloth); }
    for (let i = 1; i < 11; i++) { const a = prof(i), b = prof(i + 1); g.tri([x1, a[1], a[0]], [x1, b[1], b[0]], [x1, DECK + .7, 0], tone(C.cloth, .8), K.cloth); } g.box(x1, DECK + .4, 0, .06, .8, 2.7, C.wood2); g.cyl(-4.1, DECK + 2.0, 0, .12, 1.9, 'z', C.cloth, K.cloth, 8);
    crate(g, C, -3.6, DECK + .03, .7, .75, .7, .8, C.wood); crate(g, C, -3.55, DECK + .73, .72, .6, .5, .6, C.wood2, .15); crate(g, C, -3.6, DECK + .03, -.45, .8, .5, 1.0, '#7f8f8a'); g.box(-3.65, DECK + .68, -.5, .6, .3, .8, C.trim, K.cloth); g.cyl(-3.2, DECK + .7, -.95, .3, 1.3, 'y', C.p, 0, 10); g.box(-4.2, DECK - .32, 0, .05, .55, 2.6, C.wood); for (const z of [-1, 0, 1]) g.box(-4.23, DECK - .32, z, .03, .55, .08, DK, K.metal);
    for (const s of [-1, 1]) { for (let k = 0; k < 4; k++) { const x = -3.4 + k * 1.1; g.cyl(x, DECK + .42, s * 1.56, .17, .34, 'y', ['#b06a3c', '#7f8f8a', '#c9b98d', '#8a4a36'][k], 0, 9, .13); g.bar([x, DECK + .6, s * 1.54], [x, DECK + .82, s * 1.44], .03, DK, K.cloth); } }
  },
};
// plain steel rims, dusty hubs: the Outrider's wheels without her white and orange
export function steelWheels(R) { for (const n in R.groups) if (/^(w|dv)-?\d/.test(n)) R.groups[n].traverse(o => { if (!o.isMesh || !o.geometry.attributes.color) return; const c = o.geometry.attributes.color; for (let i = 0; i < c.count; i++) { const a = c.getX(i), b = c.getY(i), d = c.getZ(i); if (a > .5 && b > .5) c.setXYZ(i, .2, .19, .165); else if (a > b * 2.2) c.setXYZ(i, .19, .075, .03); } c.needsUpdate = true; }); }
export function buildTruck(id) { const t = TRUCKS[id], C = COAT[t.coat]; sd = 7 + id.length * 31; const g = new Geo(), b = new Geo(); chassis(g, C); cab(g, C); BACK[t.back](b, C); const mk = q => { const m = solid({ camo: null, wear: 1 }); m.userData.uUp.value = -.35; m.userData.uDK2.value = 1.7; return q.mesh(m); }; return { cab: mk(g), back: mk(b) }; }
