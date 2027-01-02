// Parts of everything on wheels but the rover. A vehicle is a recipe (godot-game/game/pixel/library/vehicle_kit.gd): a body, a back,
// wheels and what is bolted on, each drawn once from 32 sides and shared by all who wear it. x forward, y up from the ground,
// z right, metres. Paint is not in the pictures: P1, P2 and P3 are key colours (no green in them) that the game's own shader
// fills with this vehicle's three paints, and rust, dirt, scratches and dents are worked out there too.
// A new part = one entry in PARTS, then bake.js and pack.py, then a line in vehicle_kit.gd.
import { Geo, K } from './geo.js';
export const P1 = '#d000d0', P2 = '#d00068', P3 = '#6800d0';
export const AX = [2.55, -1.2, -3.0], WZ = 1.42, WR = .86, DECK = 1.82;
export const PICK = { AX: [1.5, -1.5], WZ: .78, WR: .42 };
export const CAR = { AX: [1.28, -1.28], WZ: .76, WR: .33 };
const DK = '#2a2c2e', ST = '#858b8c', GL = '#17262e', LAMP = '#ffe9bd', RED = '#e0402f', RUB = '#232322', RUST = '#7a4527', BLK = '#17191b', AMB = '#f0a93c';
const C = { p: P1, p2: P2, patch: P3, wood: '#94714c', wood2: '#7c5c3c', cloth: '#d2c5a4', trim: '#d9a03c' };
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
  g.cyl(1.18, 1.7, 1.0, .07, .5, 'y', DK, K.metal, 8);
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
function pickup(g, C, face) {
  const DY = .80, Z = .9, P = C.p, W = PICK;                        // DY = the bed's floor
  for (const s of [-1, 1]) { g.box(-.1, .58, s * .36, 4.5, .13, .09, DK, K.metal); g.bar([-1.0, .5, s * .5], [-2.05, .56, s * .5], .06, DK); }
  for (const x of W.AX) { g.cyl(x, W.WR, 0, .07, 1.36, 'z', ST, K.metal, 8); g.cyl(x, W.WR, .08, .15, .2, 'z', RUST, K.metal, 9); }
  const arch = (x, c) => { for (const s of [-1, 1]) for (let i = 0; i < 7; i++) { const R = .55, a = .08 + (Math.PI - .16) * i / 7, b = .08 + (Math.PI - .16) * (i + 1) / 7; g.bar([x + Math.cos(a) * R, W.WR + Math.sin(a) * R, s * .84], [x + Math.cos(b) * R, W.WR + Math.sin(b) * R, s * .84], .04, i === 2 ? tone(c, .86) : c, 0, .3); } };
  arch(W.AX[0], P); arch(W.AX[1], C.patch);
  const flat = face === 'flat', B = flat ? .1 : -.62, lo = flat ? 1.98 : 1.05, hi = flat ? 1.66 : .62, top = flat ? 1.98 : 1.84;      // cab: back, foot and head of the glass, roof
  if (flat) g.prism([[B, .66], [B, top - .1], [B + .12, top], [hi - .06, top], [hi + .1, top - .1], [lo + .1, 1.24], [2.2, 1.12], [2.24, .62], [1.98, .62], [1.86, .92], [1.14, .92], [1.02, .62]], -Z, Z, P);
  else {
    g.prism([[B, .62], [B, top - .1], [B + .12, top], [hi - .05, top], [hi + .08, top - .08], [lo, 1.22], [lo, .62]], -Z + .04, Z - .04, P);
    g.prism([[lo - .02, .66], [lo - .02, 1.24], [2.1, 1.12], [2.24, 1.0], [2.26, .66]], -.6, .6, P); g.prism([[lo - .02, .9], [lo - .02, 1.14], [2.05, 1.02], [2.22, .92], [2.22, .8]], -.86, .86, tone(P, .94));
    for (const s of [-1, 1]) for (let i = 0; i < 3; i++) g.box(1.45 + i * .16, 1.0, s * .605, .07, .1, .02, DK, K.metal); g.box(1.55, 1.2, 0, .9, .03, .12, C.p2, 0, 0, 0, -.1);
  }
  const nx = flat ? 2.25 : 2.28;
  g.box(nx, .84, 0, .05, .34, 1.02, '#1b1e20', K.metal); for (let i = 0; i < 4; i++) g.box(nx + .035, .73 + i * .075, 0, .03, .03, .96, ST, K.metal);
  g.bar([nx + .05, .56, -.84], [nx + .05, .56, .84], .08, DK, K.metal, .12);
  for (const s of [-1, 1]) { g.cyl(nx + .03, .9, s * .66, .12, .1, 'x', '#1b1e20', K.metal, 10); g.cyl(nx + .09, .9, s * .66, .085, .03, 'x', LAMP, K.glow, 10); }
  // glass: front in one pane, a door each side, the back window
  { const y0 = flat ? 1.3 : 1.28, y1 = top - .15, x0 = flat ? 2.06 : lo - .02, x1 = hi + .1, n = .03; const q = (k, z) => [x0 + (x1 - x0) * k + n, y0 + (y1 - y0) * k + .014, z]; g.quad(q(0, -.76), q(0, .76), q(1, .72), q(1, -.72), '#17191b', K.metal); const r2 = (k, z) => { const v = q(k, z); return [v[0] + n * .6, v[1] + .01, z]; }; g.quad(r2(.08, -.71), r2(.08, .71), r2(.93, .67), r2(.93, -.67), GL, K.glass); g.bar(r2(.1, -.3), r2(.5, .1), .02, DK); g.bar(r2(.1, .3), r2(.5, .62), .02, DK); }
  const zc = flat ? Z : Z - .04, dx = flat ? 1.0 : .2, gx1 = flat ? 1.72 : .78, gx0 = dx - .5;
  for (const s of [-1, 1]) {
    { const z = s * (zc + .012), a = [gx0, 1.3], b = [gx1 + .08, 1.3], c = [flat ? 1.5 : .56, top - .16], d = [gx0, top - .16], q = u => [...u, z]; s > 0 ? g.quad(q(a), q(b), q(c), q(d), GL, K.glass) : g.quad(q(d), q(c), q(b), q(a), GL, K.glass); for (const [e, f] of [[a, b], [b, c], [c, d], [d, a]]) g.bar(q(e), q(f), .04, '#17191b'); }
    g.box(dx + .02, .96, s * (zc + .008), .92, .5, .02, s > 0 ? C.patch : tone(P, .92)); g.box(dx - .3, 1.12, s * (zc + .03), .14, .04, .03, ST, K.metal); g.box(dx + .1, 1.2, s * (zc + .016), flat ? 1.7 : 1.3, .06, .02, C.p2);
    g.bar([gx1 + .1, 1.36, s * zc], [gx1 + .16, 1.42, s * (zc + .2)], .025, DK); g.box(gx1 + .16, 1.4, s * (zc + .22), .05, .26, .12, DK, K.metal); g.box(dx, .56, s * (zc - .02), .8, .05, .16, ST, K.metal);
  }
  g.box(B - .012, 1.55, 0, .02, .34, 1.1, GL, K.glass);
  // the bed: planks, steel sides, a tailgate with one plate from something else, lamps
  const x0 = -2.3, x1 = B - .08, L = x1 - x0, mx = (x0 + x1) / 2; g.box(mx, DY - .06, 0, L, .08, 1.6, DK, K.metal); const n = Math.round(L / .16); for (let i = 0; i < n; i++) g.box(x0 + (i + .5) * L / n, DY, 0, L / n - .02, .04, 1.62, tone(i % 3 ? C.wood : C.wood2, r(.88, 1.08)));
  for (const s of [-1, 1]) { g.box(mx, DY + .2, s * .86, L, .42, .05, P); g.box(mx, DY + .42, s * .87, L, .05, .08, C.p2, K.metal); for (let i = 0; i < 4; i++) g.box(x0 + .15 + i * (L - .3) / 3, DY + .2, s * .895, .05, .4, .03, tone(P, .78)); g.box(x0 - .05, DY - .05, s * .72, .04, .14, .2, '#1b1e20', K.metal); g.box(x0 - .075, DY - .05, s * .76, .02, .08, .09, RED, K.glow); g.box(W.AX[1] - .6, .5, s * .8, .03, .4, .3, RUB, K.rubber); }
  g.box(x0, DY + .2, 0, .05, .42, 1.7, tone(P, .9)); g.box(x0 - .03, DY + .22, .25, .02, .26, .7, C.patch); g.box(x0 - .1, .56, 0, .1, .1, 1.5, ST, K.metal);
  return { x0, x1, DY, mx, L };
}
export const BED = {
  crates(g, C, b) { crate(g, C, b.mx + .35, b.DY + .02, -.36, .62, .5, .66, C.wood, .06); crate(g, C, b.mx + .38, b.DY + .02, .42, .6, .42, .6, C.wood2, -.05); crate(g, C, b.mx + .32, b.DY + .52, -.3, .5, .34, .52, '#7f8f8a', .2); crate(g, C, b.x0 + .42, b.DY + .02, .3, .56, .36, .8, C.trim, .04); g.cyl(b.x0 + .4, b.DY + .14, -.42, .16, .7, 'z', C.cloth, K.cloth, 9); g.cyl(b.x0 + .4, b.DY + .14, -.42, .172, .06, 'z', RUST, K.cloth, 9);
    for (const x of [b.mx + .12, b.mx + .55]) { g.bar([x, b.DY + .44, .86], [x, b.DY + .5, .2], .03, C.trim, K.cloth); g.bar([x, b.DY + .5, .2], [x, b.DY + .9, -.1], .03, C.trim, K.cloth); g.bar([x, b.DY + .9, -.5], [x, b.DY + .44, -.86], .03, C.trim, K.cloth); g.bar([x, b.DY + .9, -.1], [x, b.DY + .9, -.5], .03, C.trim, K.cloth); } },
  drums(g, C, b) { const c = ['#4c6a7a', C.trim, C.p2, '#4c6a7a', C.p, C.p2]; for (let i = 0; i < 6; i++) { const x = b.x0 + .42 + (i % 3) * .66, z = i < 3 ? -.4 : .4; g.cyl(x, b.DY + .4, z, .29, .78, 'y', c[i], K.metal, 12); for (const y of [.18, .4, .62]) g.cyl(x, b.DY + y, z, .305, .035, 'y', tone(c[i], .8), K.metal, 12); g.cyl(x + .1, b.DY + .81, z, .05, .04, 'y', DK, K.metal, 7); } for (const s of [-1, 1]) g.bar([b.x0 + .05, b.DY + .6, s * .74], [b.x1 - .02, b.DY + .6, s * .74], .035, C.cloth, K.cloth); g.cyl(b.x0 + .75, b.DY + .9, 0, .2, .1, 'y', RUB, K.rubber, 12); },
  wool(g, C, b) { const N = 5, prof = i => { const a = Math.PI * i / 8; return [Math.sign(Math.cos(a)) * Math.pow(Math.abs(Math.cos(a)), .6) * .84, b.DY + .44 + Math.pow(Math.sin(a), .7) * .72]; }, X = k => b.x0 + .5 + (b.L - .55) * k / N;
    for (let j = 0; j < N; j++) for (let i = 0; i < 8; i++) { const sg = k => k % 2 ? .95 : 1, q = (k, n) => { const [z, y] = prof(n); return [X(k), b.DY + .44 + (y - b.DY - .44) * sg(k), z * sg(k)]; }; g.quad(q(j, i + 1), q(j + 1, i + 1), q(j + 1, i), q(j, i), i === 5 && j === 2 ? C.trim : tone(C.cloth, (j % 2 ? .94 : 1.03)), K.cloth); }
    for (const k of [0, 2.5, 5]) for (let i = 0; i < 8; i++) { const a = prof(i), c = prof(i + 1); g.bar([X(k), a[1] + .01, a[0] * 1.01], [X(k), c[1] + .01, c[0] * 1.01], .035, tone(C.cloth, .74), K.cloth); }
    for (const [x, z, k, y] of [[.32, -.42, 1, 0], [.3, .38, .95, 0], [.55, 0, .9, .34], [.62, -.5, 1, .02]]) { g.at(b.x0 + x, b.DY + .24 + y, z, 0, k * 2, 0); g.box(0, 0, 0, .5, .42, .56, tone('#d9d0bb', k)); g.box(0, 0, 0, .06, .44, .58, RUST, K.cloth); g.home(); } },
  tools(g, C, b) { for (const s of [-1, 1]) { g.box(b.mx, b.DY + .62, s * .74, b.L - .1, .4, .34, s > 0 ? C.p2 : C.patch); for (let i = 0; i < 3; i++) { g.box(b.x0 + .4 + i * .66, b.DY + .62, s * .92, .56, .32, .02, tone(s > 0 ? C.p2 : C.patch, .86)); g.box(b.x0 + .4 + i * .66, b.DY + .62, s * .935, .14, .04, .02, DK, K.metal); } } for (const x of [b.x0 + .12, b.x1 - .1]) for (const s of [-1, 1]) g.box(x, b.DY + .75, s * .6, .05, 1.3, .05, DK, K.metal);
    for (const s of [-.28, .14]) g.bar([b.x0 - .25, b.DY + 1.42, s], [b.x1 + .9, b.DY + 1.42, s], .045, C.trim); for (let i = 0; i < 9; i++) g.bar([b.x0 - .1 + i * .34, b.DY + 1.42, -.28], [b.x0 - .1 + i * .34, b.DY + 1.42, .14], .035, C.trim); for (const x of [b.x0 + .12, b.x1 - .1]) g.bar([x, b.DY + 1.37, -.62], [x, b.DY + 1.37, .62], .045, DK);
    for (const [x, c] of [[.5, '#4c6a7a'], [.8, RUST]]) { g.cyl(b.x1 - x, b.DY + .55, 0, .13, 1.0, 'y', c, K.metal, 10); g.cyl(b.x1 - x, b.DY + 1.09, 0, .05, .1, 'y', ST, K.metal, 7); } g.cyl(b.x0 + .5, b.DY + .2, 0, .28, .34, 'y', RUB, K.rubber, 14); g.cyl(b.x0 + .5, b.DY + .39, 0, .14, .04, 'y', C.p2, K.metal, 9); },
};

// ---- the four-door and the estate: one skin drawn over cross-sections, wheel arches cut by pulling it up, glass laid in --------------------
const mix = (a, b, k) => a + (b - a) * k;
const at = (t, x) => { for (let i = 1; i < t.length; i++) if (x >= t[i][0]) { const k = (x - t[i][0]) / (t[i - 1][0] - t[i][0]), u = k * k * (3 - 2 * k); return mix(t[i][1], t[i - 1][1], mix(k, u, .5)); } return t[t.length - 1][1]; };
const TOP = [[2.06, .64], [1.98, .74], [1.7, .815], [1.2, .875], [.84, .93], [-1.1, .965], [-1.3, .985], [-1.9, .975], [-2.02, .93], [-2.08, .84]];
const WIDE = [[2.06, .58], [2.0, .70], [1.85, .775], [1.5, .81], [.6, .825], [-.8, .83], [-1.5, .815], [-1.86, .775], [-2.02, .71], [-2.08, .62]];
const FOOT = [[2.06, .36], [1.9, .25], [1.6, .2], [-1.6, .2], [-1.9, .29], [-2.08, .38]];
function car(g, o) {
  const flare = x => Math.max(0, ...CAR.AX.map(a => 1 - Math.pow(Math.abs(x - a) / .56, 2))) * .055, R = .405;
  const arch = (x, y) => { for (const a of CAR.AX) { const d = Math.abs(x - a); if (d < R) return Math.max(y, CAR.WR + .01 + Math.sqrt(R * R - d * d)); } return y; };
  const row = x => { const T = at(TOP, x), b = at(FOOT, x), w = at(WIDE, x), f = flare(x), sh = T - .055, l = k => mix(b, sh, k); return [[arch(x, b), w - .10 + f], [arch(x, l(.13)), w - .015 + f], [arch(x, l(.40)), w + f], [arch(x, l(.66)), w + .004 + f * .9], [l(.90), w - .018 + f * .3], [sh + .012, w - .062], [T - .012, w * .62], [T, 0]]; };
  const X = []; for (let x = 2.06; x > -2.08; x -= .04) X.push(x); for (const a of CAR.AX) X.push(a - R, a + R); X.push(-2.08); X.sort((a, b) => b - a);
  const S = X.map(row), paint = (i, x) => i === 0 ? tone(P2, .8) : i === 1 ? (o.band ? P2 : P1) : i >= 5 && x < .9 && x > -1.26 ? BLK : P1;
  for (let j = 0; j + 1 < X.length; j++) for (let i = 0; i < 7; i++) for (const s of [-1, 1]) { const q = (k, n) => [X[k], S[k][n][0], s * S[k][n][1]], c = paint(i, (X[j] + X[j + 1]) / 2), a = q(j, i), b = q(j, i + 1), d = q(j + 1, i + 1), e = q(j + 1, i); if (Math.abs(a[1] - b[1]) + Math.abs(a[2] - b[2]) < .002 && Math.abs(d[1] - e[1]) + Math.abs(d[2] - e[2]) < .002) continue; s > 0 ? g.quad(a, b, d, e, c) : g.quad(e, d, b, a, c); }
  for (const [k, sg] of [[0, 1], [X.length - 1, -1]]) for (const s of [-1, 1]) for (let i = 0; i < 7; i++) { const a = [X[k], S[k][i][0], s * S[k][i][1]], b = [X[k], S[k][i + 1][0], s * S[k][i + 1][1]], m = [X[k] + sg * .012, .55, 0]; s * sg > 0 ? g.tri(m, b, a, i ? P1 : P2) : g.tri(m, a, b, i ? P1 : P2); }
  g.box(0, .24, 0, 3.5, .1, 1.3, BLK, K.metal); for (const a of CAR.AX) { for (let i = 0; i < 10; i++) { const u = Math.PI * i / 10, v = Math.PI * (i + 1) / 10, q = (t, z) => [a + Math.cos(t) * R, CAR.WR + .01 + Math.sin(t) * R, z]; for (const s of [-1, 1]) { g.quad(q(u, s * .52), q(v, s * .52), q(v, s * .84), q(u, s * .84), BLK, K.rubber); g.tri([a, CAR.WR, s * .52], q(u, s * .52), q(v, s * .52), BLK, K.rubber); } } g.cyl(a, CAR.WR, 0, .035, 1.4, 'z', ST, K.metal, 8); }
  // round the arches a rolled lip, and the joints of the doors, bonnet and boot
  for (const a of CAR.AX) for (const s of [-1, 1]) for (let i = 0; i < 12; i++) { const u = Math.PI * (.02 + .96 * i / 12), v = Math.PI * (.02 + .96 * (i + 1) / 12), p = t => { const x = a + Math.cos(t) * R, y = CAR.WR + .01 + Math.sin(t) * R; return [x, y, s * (at(WIDE, x) + flare(x) + .004)]; }; g.bar(p(u), p(v), .022, o.lip || P1, 0, .05); }
  const line = (x0, x1, lo, hi, c = BLK, w = .016, out = .004) => { for (const s of [-1, 1]) { let p = null; for (let i = 0; i <= 8; i++) { const k = i / 8, x = mix(x0, x1, k), r = row(x), y = mix(lo, hi, k); let z = r[0][1]; for (let n = 1; n < 6; n++) if (y <= r[n][0] && r[n][0] > r[n - 1][0]) { z = mix(r[n - 1][1], r[n][1], Math.max(0, (y - r[n - 1][0]) / (r[n][0] - r[n - 1][0]))); break; } else z = r[n][1]; const q = [x, y, s * (z + out)]; if (p) g.bar(p, q, w, c, K.metal, .012); p = q; } } };
  const D0 = .74, D1 = -.16, D2 = o.estate ? -.99 : -.97; line(D0, D0 + .02, .27, .92); line(D1, D1, .25, .93); line(D2 + .12, D2, .62, .94); line(D0, D2 + .24, .27, .27); line(D2 + .24, D2 + .12, .27, .62);
  for (const [x] of [[D1 + .13], [D2 + .2]]) for (const s of [-1, 1]) g.box(x, .795, s * (.835), .13, .028, .03, BLK, K.metal);
  if (o.band) line(1.66, -1.66, .565, .6, P2, .05, .012); line(1.86, -1.9, .44, .47, tone(P1, .78), .012);
  { const t = x => at(TOP, x) + .004; for (const s of [-1, 1]) { g.bar([1.92, t(1.92) - .01, s * .6], [.86, t(.86) - .012, s * .66], .012, BLK); if (!o.estate) g.bar([-1.34, t(-1.34) - .012, s * .64], [-1.98, t(-1.98) - .012, s * .6], .012, BLK); } if (!o.estate) g.bar([-1.34, t(-1.34), -.64], [-1.34, t(-1.34), .64], .012, BLK); g.bar([.86, t(.86), -.66], [.86, t(.86), .66], .014, BLK);
    for (const s of [-1, 1]) { g.box(1.15, t(1.15) + .012, s * .28, .34, .03, .16, tone(P1, .8), 0, 0, 0, -.115); for (let i = 0; i < 3; i++) g.box(1.06 + i * .09, t(1.15) + .035 - i * .01, s * .28, .03, .02, .13, BLK, K.metal); }
    for (let j = 0; j < 14; j++) { const a = 1.9 - j * .074, b = a - .074; g.quad([a, t(a) + .005, -.11], [a, t(a) + .005, .11], [b, t(b) + .005, .11], [b, t(b) + .005, -.11], P2); } }
  // the house on top: pillars lean in, glass in every opening, a crowned roof in the third paint
  const A = [.80, .945], F = [.10, 1.355], B = o.estate ? [-1.70, 1.375] : [-.72, 1.375], E = o.estate ? [-2.0, .985] : [-1.30, .985], zb = .745, zr = .575;
  const side = (u, v) => { const x = v <= 0 ? mix(A[0], E[0], u) : mix(mix(A[0], E[0], u), mix(F[0], B[0], u), v), y = mix(mix(A[1], E[1], u), mix(F[1], B[1], u), v); return [x, y, mix(zb, zr, v)]; };
  const pane = (x0, x1, y0, y1, c, k, n) => { const P = (x, y) => { const v = (y - .965) / (1.365 - .965); return [x, y, mix(zb, zr, v) + n]; }; const q = [P(x0[0], y0), P(x1[0], y0), P(x1[1], y1), P(x0[1], y1)]; for (const s of [-1, 1]) { const p = q.map(v => [v[0], v[1], v[2] * s]); s > 0 ? g.quad(p[1], p[0], p[3], p[2], c, k) : g.quad(p[0], p[1], p[2], p[3], c, k); } };
  for (const s of [-1, 1]) { const N = 10; for (let i = 0; i < N; i++) { const q = (u, v) => { const p = side(u, v); return [p[0], p[1], p[2] * s]; }; const a = q(i / N, 0), b = q((i + 1) / N, 0), c = q((i + 1) / N, 1), d = q(i / N, 1); g.quad(a, b, c, d, P1); } }
  pane([.66, .14], [-.12, -.12], .99, 1.325, BLK, K.metal, .010); pane([.56, .13], [-.09, -.09], 1.005, 1.305, GL, K.glass, .016);
  const r0 = o.estate ? [-.90, -.90] : [-.98, -.68]; pane([-.20, -.20], r0, .99, 1.33, BLK, K.metal, .010); pane([-.23, -.23], [r0[0] + .03, r0[1] + .03], 1.005, 1.31, GL, K.glass, .016);
  if (o.estate) { pane([-.98, -.98], [-1.80, -1.64], .99, 1.33, BLK, K.metal, .010); pane([-1.01, -1.01], [-1.75, -1.61], 1.005, 1.31, GL, K.glass, .016); }
  { const scr = (a, b, n, out, za = zb - .02, zc = zr - .015) => { const nx = out * n * .7, ny = n * .7, q = (k, z) => [mix(a[0], b[0], k) + nx, mix(a[1], b[1], k) + ny, mix(za, zc, k) * z]; g.quad(q(0, -1), q(0, 1), q(1, 1), q(1, -1), P1); const e = .016, h = (k, z) => { const p = q(k, z); return [p[0] + out * e * .7, p[1] + e * .7, p[2]]; }, i2 = (k, z) => { const p = q(k, z); return [p[0] + out * e * 1.3, p[1] + e * 1.3, p[2]]; }; g.quad(h(.06, -.97), h(.06, .97), h(.95, .96), h(.95, -.96), BLK, K.metal); g.quad(i2(.11, -.93), i2(.11, .93), i2(.9, .92), i2(.9, -.92), GL, K.glass); return i2; };
    const w = scr(A, F, .0, 1); g.bar(w(.07, .55), w(.5, .1), .016, BLK); g.bar(w(.07, -.1), w(.5, -.55), .016, BLK); scr(E, B, .0, -1); }
  { const n = 8, yc = k => .035 * (1 - k * k), L = (k, z) => [mix(F[0], B[0], k), mix(F[1], B[1], k) + yc(z) * Math.min(1, Math.min(k, 1 - k) * 8 + .35), z * zr]; for (let i = 0; i < n; i++) for (let j = 0; j < 8; j++) { const a = L(i / n, -1 + j / 4), b = L(i / n, -1 + (j + 1) / 4), c = L((i + 1) / n, -1 + (j + 1) / 4), d = L((i + 1) / n, -1 + j / 4); g.quad(a, b, c, d, P3); } for (const s of [-1, 1]) g.bar([F[0], F[1] + .006, s * zr], [B[0], B[1] + .006, s * zr], .022, BLK, K.metal); }
  for (const s of [-1, 1]) { g.bar([.60, 1.0, s * .75], [.60, 1.02, s * .84], .03, BLK); g.box(.60, 1.04, s * .885, .07, .10, .15, P1); g.box(.565, 1.04, s * .885, .01, .08, .12, '#8fa3a8', K.metal); }
  // face and tail: slim grille, paired lamps, plates
  g.box(2.045, .665, 0, .05, .12, .66, BLK, K.metal); for (let i = 0; i < 3; i++) g.box(2.075, .63 + i * .034, 0, .012, .012, .62, ST, K.metal);
  for (const s of [-1, 1]) { g.box(2.035, .665, s * .47, .07, .135, .25, BLK, K.metal, 0, s * .1); g.cyl(2.085, .665, s * .41, .052, .03, 'x', LAMP, K.glow, 10); g.cyl(2.07, .665, s * .53, .052, .03, 'x', LAMP, K.glow, 10); g.box(1.965, .66, s * .665, .10, .09, .05, AMB, K.metal, 0, s * .5); }
  for (const s of [-1, 1]) { const x = -2.075; g.box(x, .745, s * .50, .05, .15, .26, BLK, K.metal); g.box(x - .03, .775, s * .50, .02, .07, .23, RED, K.glow); g.box(x - .03, .70, s * .55, .02, .05, .12, AMB, K.metal); } g.box(-2.095, .735, 0, .02, .1, .42, '#d8d2c2', K.metal);
  g.cyl(-2.06, .27, .46, .035, .16, 'x', ST, K.metal, 9);
}
// ---- what is bolted on ---------------------------------------------------------------------------------------------------------------------
const lampPod = (g, x, y, z, r, d = .09) => { g.cyl(x, y, z, r, d, 'x', BLK, K.metal, 12); g.cyl(x + d / 2 + .008, y, z, r * .82, .016, 'x', LAMP, K.glow, 12); };
const can = (g, x, y, z, c = C.trim) => { g.box(x, y + .19, z, .16, .36, .30, c, K.metal); g.box(x + .085, y + .19, z, .01, .24, .2, tone(c, .8), K.metal); g.cyl(x, y + .4, z + .08, .03, .06, 'y', DK, K.metal, 7); };
const spare = (g, x, y, z, r, w, ax) => { g.cyl(x, y, z, r, w, ax, RUB, K.rubber, 18); g.cyl(x, y, z, r * .62, w + .02, ax, '#6e6b62', K.metal, 14); g.cyl(x, y, z, r * .2, w + .05, ax, DK, K.metal, 8); };
const rack = (g, x0, x1, y, w, leg, n = 3, lip = .09) => { for (const s of [-1, 1]) { g.bar([x0, y, s * w], [x1, y, s * w], .03, DK); g.bar([x0, y + lip, s * w], [x1, y + lip, s * w], .025, DK); for (const k of [.06, .5, .94]) g.box(mix(x0, x1, k), y - leg / 2 + lip / 2, s * w, .03, leg + lip, .03, DK, K.metal); } for (let i = 0; i <= n * 2; i++) g.bar([mix(x0, x1, i / n / 2), y, -w], [mix(x0, x1, i / n / 2), y, w], .025, DK); for (const x of [x0, x1]) g.bar([x, y + lip, -w], [x, y + lip, w], .025, DK); };
const cargo = (g, x0, x1, y, w) => { const L = x1 - x0; crate(g, C, x0 + L * .28, y + .02, -w * .42, L * .42, .24, w * .85, C.wood, .04); g.cyl(x0 + L * .62, y + .13, 0, .11, w * 1.7, 'z', C.cloth, K.cloth, 9); for (const z of [-.5, .5]) g.cyl(x0 + L * .62, y + .13, z * w, .12, .05, 'z', '#8a5636', K.cloth, 9); can(g, x0 + L * .88, y + .01, -w * .45); can(g, x0 + L * .88, y + .01, w * .2, '#5d6f6a'); g.box(x0 + L * .28, y + .12, w * .42, L * .36, .2, w * .6, '#7f8f8a', K.cloth); };
const roofY = 1.40;
export const PARTS = {
  // bodies
  car_sedan: { y0: 0, range: 1.8, draw: g => car(g, { band: 1 }) },
  car_estate: { y0: 0, range: 1.8, draw: g => car(g, { band: 0, estate: 1 }) },
  pick_nose: { y0: 0, range: 2.4, draw: g => pickup(g, C, 'nose') },
  pick_flat: { y0: 0, range: 2.4, draw: g => pickup(g, C, 'flat') },
  truck_cab: { y0: .4, range: 3.4, draw: g => { chassis(g, C); cab(g, C); } },
  // backs and loads
  ...Object.fromEntries(Object.keys(BACK).map(k => ['truck_' + k, { y0: 1.0, range: 4.0, draw: g => BACK[k](g, C) }])),
  ...Object.fromEntries([['crates', -.70], ['drums', .02], ['wool', -.70], ['tools', .02]].map(([k, x1]) => ['bed_' + k, { y0: .6, range: 2.2, draw: g => BED[k](g, C, { x0: -2.3, x1, DY: .8, mx: (x1 - 2.3) / 2, L: x1 + 2.3 }) }])),
  // the car's own
  car_bumper: { y0: 0, range: 1.8, bit: 1, draw: g => { for (const e of [1, -1]) { const x = 2.1 * e; g.bar([x, .45, -.6], [x, .45, .6], .11, DK, K.rubber, .09); for (const s of [-1, 1]) g.bar([x, .45, s * .6], [x - .26 * e, .45, s * .815], .11, DK, K.rubber, .07); } } },
  car_bull: { y0: 0, range: 1.8, bit: 1, draw: g => { g.bar([2.13, .44, -.62], [2.13, .44, .62], .1, ST, K.metal, .1); for (const s of [-1, 1]) { g.bar([2.13, .44, s * .62], [1.88, .46, s * .84], .08, ST); g.bar([2.15, .40, s * .32], [2.10, .82, s * .32], .045, DK); } g.bar([2.11, .81, -.34], [2.11, .81, .34], .045, DK); g.quad([2.1, .36, -.5], [2.1, .36, .5], [1.8, .2, .46], [1.8, .2, -.46], ST, K.metal); const x = -2.1; g.bar([x, .45, -.6], [x, .45, .6], .11, DK, K.rubber, .09); for (const s of [-1, 1]) g.bar([x, .45, s * .6], [x + .26, .45, s * .815], .11, DK, K.rubber, .07); } },
  car_lamps: { y0: 0, range: 1.8, bit: 1, draw: g => { g.bar([2.15, .78, -.52], [2.15, .78, .52], .03, DK); for (const z of [-.42, -.15, .15, .42]) { lampPod(g, 2.16, .865, z, .088); g.box(2.14, .79, z, .03, .06, .03, DK, K.metal); } } },
  car_roof_lamps: { y0: 0, range: 1.8, bit: 1, draw: g => { g.bar([.06, roofY + .035, -.5], [.06, roofY + .035, .5], .035, DK); for (const z of [-.42, -.21, 0, .21, .42]) { g.box(.07, roofY + .075, z, .07, .09, .13, BLK, K.metal); g.box(.11, roofY + .075, z, .012, .065, .105, LAMP, K.glow); } } },
  car_rack: { y0: 0, range: 2.2, bit: 1, draw: g => rack(g, -.82, .0, roofY + .09, .56, .1, 2, .07) },
  car_load: { y0: 0, range: 2.2, bit: 1, draw: g => { rack(g, -.82, .0, roofY + .09, .56, .1, 2, .07); cargo(g, -.82, .0, roofY + .10, .54); } },
  car_wing: { y0: 0, range: 1.8, bit: 1, draw: g => { for (const s of [-1, 1]) { g.box(-1.90, 1.08, s * .52, .2, .22, .03, P2, 0, 0, 0, .15); g.box(-1.96, 1.21, s * .70, .32, .13, .025, P2); } g.box(-1.96, 1.20, 0, .27, .03, 1.38, P2, 0, 0, 0, -.1); } },
  car_scoop: { y0: 0, range: 1.8, bit: 1, draw: g => { g.prism([[-.02, 1.385], [-.02, 1.47], [-.08, 1.48], [-.34, 1.41], [-.34, 1.385]], -.13, .13, P3); g.box(-.012, 1.435, 0, .012, .05, .21, BLK, K.metal); } },
  car_spare: { y0: 0, range: 1.8, bit: 1, draw: g => { spare(g, -1.66, 1.07, 0, .32, .17, 'y'); g.bar([-1.66, 1.18, -.42], [-1.66, 1.18, .42], .03, C.trim, K.cloth, .05); } },
  car_flaps: { y0: 0, range: 1.8, bit: 1, draw: g => { for (const a of CAR.AX) for (const s of [-1, 1]) g.box(a - .46, .24, s * .74, .02, .26, .24, P2, K.rubber, 0, 0, .12); } },
  car_cage: { y0: 0, range: 1.8, bit: 1, draw: g => { g.box(1.55, .865, 0, .5, .05, .5, tone(P3, .9), 0, 0, 0, -.11); g.bar([.78, .36, -.86], [-.78, .36, -.86], .06, ST); g.bar([.78, .36, .86], [-.78, .36, .86], .06, ST); for (const s of [-1, 1]) for (const x of [.6, 0, -.6]) g.bar([x, .36, s * .86], [x, .33, s * .72], .04, DK); g.bar([-.9, 1.39, .3], [-1.0, 1.9, .31], .012, DK); } },
  car_number: { y0: 0, range: 1.8, bit: 1, draw: g => { for (const s of [-1, 1]) { g.cyl(.30, .665, s * .838, .165, .012, 'z', '#e9e3d4', K.metal, 18); const n = [[0, .08, .15, .04], [.055, .04, .04, .09], [.03, -.03, .04, .09], [.01, -.085, .04, .07]]; for (const [x, y, w, h] of n) g.box(.30 + x * s, .665 + y, s * .848, w, h, .01, BLK, K.metal); } } },
  car_snorkel: { y0: 0, range: 1.8, bit: 1, draw: g => { g.bar([1.0, .86, .80], [.78, .96, .80], .07, BLK); g.bar([.78, .96, .80], [.16, 1.38, .635], .065, BLK); g.cyl(.12, 1.45, .635, .065, .14, 'y', BLK, K.metal, 10); } },
  // pickups
  pick_bumper: { y0: 0, range: 2.4, bit: 1, draw: g => { const nx = 2.28; g.bar([nx + .1, .56, -.86], [nx + .1, .56, .86], .12, ST, K.metal, .16); for (const s of [-1, 1]) { g.bar([nx + .12, .56, s * .4], [nx + .12, 1.02, s * .4], .05, DK); g.box(nx + .11, .55, s * .82, .16, .19, .14, C.trim, K.metal); } g.bar([nx + .12, 1.02, -.4], [nx + .12, 1.02, .4], .05, DK); } },
  pick_nose_top: { y0: 0, range: 3.0, bit: 1, draw: g => pickTop(g, -.62, .62, 1.84) },
  pick_flat_top: { y0: 0, range: 3.0, bit: 1, draw: g => pickTop(g, .1, 1.66, 1.98) },
  pick_nose_load: { y0: 0, range: 2.8, bit: 1, draw: g => { rack(g, -.56, .5, 1.95, .7, .12, 2, .07); cargo(g, -.56, .5, 1.96, .66); } },
  pick_flat_load: { y0: 0, range: 2.8, bit: 1, draw: g => { rack(g, .2, 1.55, 2.09, .74, .12, 2, .07); cargo(g, .2, 1.55, 2.1, .7); } },
  pick_spare: { y0: 0, range: 2.4, bit: 1, draw: g => { spare(g, -2.44, 1.0, -.28, .38, .2, 'x'); can(g, -2.42, .82, .42); } },
  pick_hoops: { y0: .4, range: 2.4, bit: 1, draw: g => { for (const x of [-2.2, -1.5, -.8]) { for (const s of [-1, 1]) g.bar([x, 1.2, s * .86], [x, 1.78, s * .74], .035, DK); g.bar([x, 1.78, -.74], [x, 1.78, .74], .035, DK); } for (const s of [-1, 1]) g.bar([-2.2, 1.78, s * .74], [-.8, 1.78, s * .74], .03, DK); } },
  // trucks
  truck_rack: { y0: 1, range: 4.0, bit: 1, draw: g => { rack(g, 1.5, 2.9, 3.44, 1.08, .14, 2, .1); } },
  truck_load: { y0: 1, range: 4.0, bit: 1, draw: g => { rack(g, 1.5, 2.9, 3.44, 1.08, .14, 2, .1); cargo(g, 1.5, 2.9, 3.46, 1.0); } },
  truck_lamps: { y0: 1, range: 4.0, bit: 1, draw: g => { for (const z of [-.8, -.4, .4, .8]) { g.box(3.0, 3.40, z, .12, .15, .2, DK, K.metal); g.box(3.07, 3.40, z, .03, .1, .15, LAMP, K.glow); } } },
  truck_visor: { y0: 1, range: 4.0, bit: 1, draw: g => g.prism([[3.0, 3.3], [3.5, 3.12], [3.52, 3.17], [3.02, 3.37]], -1.26, 1.26, P2) },
  truck_stack: { y0: 1, range: 4.0, bit: 1, draw: g => { for (const z of [1.0]) { g.cyl(1.18, 2.7, z, .09, 2.6, 'y', ST, K.metal, 9); g.cyl(1.18, 2.5, z, .14, 1.0, 'y', DK, K.metal, 9); g.cyl(1.18, 4.03, z, .1, .1, 'y', '#3a2a22', K.metal, 9); } } },
  truck_spare: { y0: 1, range: 4.0, bit: 1, draw: g => { g.cyl(1.14, 2.35, -.35, .62, .3, 'x', RUB, K.rubber, 16); g.cyl(.97, 2.35, -.35, .34, .04, 'x', P2, K.metal, 12); g.cyl(.95, 2.35, -.35, .1, .06, 'x', DK, K.metal, 8); } },
  truck_bull: { y0: 0, range: 4.0, bit: 1, draw: g => { g.bar([4.02, .95, -1.2], [4.02, .95, 1.2], .14, DK); g.bar([4.05, 2.0, -.95], [4.05, 2.0, .95], .08, DK); for (const z of [-.95, -.35, .35, .95]) g.bar([4.05, .95, z], [4.05, 2.0, z], .08, DK); for (const s of [-1, 1]) g.bar([4.02, .95, s * 1.2], [3.7, .98, s * 1.44], .14, DK); } },
};
function pickTop(g, B, hi, top) { for (const x of [B + .22, hi - .1]) g.bar([x, top + .1, -.7], [x, top + .1, .7], .04, DK); for (const x of [B + .22, hi - .1]) for (const s of [-1, 1]) g.box(x, top + .05, s * .68, .04, .12, .04, DK, K.metal); for (const z of [-.35, .35]) { g.box(hi + .02, top + .12, z, .09, .13, .18, DK, K.metal); g.box(hi + .075, top + .12, z, .02, .09, .13, LAMP, K.glow); } g.bar([B + .1, top, .78], [B - .1, top + 1.0, .8], .015, DK); }
// ---- wheels: the right one, its middle on x = z = 0. n = how many times round its picture repeats (the three turns cover one of those) ------
function tyre(g, R, W, o) { const rim = R * o.rim, seg = 30, h = W / 2, ring = (r0, z0, r1, z1, c, k) => { for (let i = 0; i < seg; i++) { const a = i / seg * 6.28319, b = (i + 1) / seg * 6.28319, p = (r, t, z) => [Math.cos(t) * r, Math.sin(t) * r, z]; g.quad(p(r0, a, z0), p(r0, b, z0), p(r1, b, z1), p(r1, a, z1), c, k); } };
  ring(R, -h * .78, R, h * .78, RUB, K.rubber); for (const s of [-1, 1]) { ring(R, s * h * .78, R * .93, s * h, RUB, K.rubber); ring(R * .93, s * h, rim, s * h * .92, '#2c2b29', K.rubber); ring(R * .84, s * (h + .001), R * .80, s * (h + .001), '#3a3937', K.rubber); }
  for (let i = 0; i < o.lugs; i++) { const a = i / o.lugs * 6.28319; for (const s of [-1, 1]) { g.at(0, 0, 0, 0, 0, a + (s > 0 ? 3.14159 / o.lugs : 0)); g.box(R + o.deep / 2 - .004, 0, s * h * .46, o.deep, R * 6.28 / o.lugs * .5, h * .78, '#2b2a28', K.rubber); if (o.side) g.box(R * .97, 0, s * h * .98, R * .09, R * 6.28 / o.lugs * .46, .02, '#2b2a28', K.rubber); } } g.home();
  return { rim, h, ring }; }
const WHEEL = {
  steel(g, R, W, o) { const t = tyre(g, R, W, o), c = '#8c877b'; t.ring(t.rim, t.h * .92, t.rim * .92, t.h * .55, c, K.metal); t.ring(t.rim * .92, t.h * .55, t.rim * .4, t.h * .78, tone(c, .9), K.metal); g.cyl(0, 0, t.h * .74, t.rim * .42, .04, 'z', tone(c, 1.06), K.metal, 14); g.cyl(0, 0, t.h * .84, t.rim * .18, .06, 'z', DK, K.metal, 9); for (let i = 0; i < 10; i++) { const a = i / 10 * 6.28319; g.cyl(Math.cos(a) * t.rim * .68, Math.sin(a) * t.rim * .68, t.h * .68, t.rim * .1, .03, 'z', BLK, K.metal, 7); } for (let i = 0; i < 5; i++) { const a = i / 5 * 6.28319; g.cyl(Math.cos(a) * t.rim * .29, Math.sin(a) * t.rim * .29, t.h * .8, t.rim * .05, .05, 'z', ST, K.metal, 6); } },
  rally(g, R, W, o) { const t = tyre(g, R, W, o), c = P3; t.ring(t.rim, t.h * .92, t.rim * .9, t.h * .7, tone(c, .9), K.paint); t.ring(t.rim * .9, t.h * .7, t.rim * .86, t.h * .1, BLK, K.metal); g.cyl(0, 0, 0, t.rim * .87, .02, 'z', BLK, K.metal, 18); g.cyl(0, 0, .02, t.rim * .6, .02, 'z', '#8d8d8d', K.metal, 18); for (let i = 0; i < 5; i++) { const a = i / 5 * 6.28319; g.bar([Math.cos(a) * t.rim * .1, Math.sin(a) * t.rim * .1, t.h * .74], [Math.cos(a) * t.rim * .92, Math.sin(a) * t.rim * .92, t.h * .74], .09 * R * 2, c, K.paint, .05); } g.cyl(0, 0, t.h * .76, t.rim * .24, .06, 'z', tone(c, .92), K.paint, 12); g.cyl(0, 0, t.h * .86, t.rim * .12, .04, 'z', DK, K.metal, 9); },
  spoke(g, R, W, o) { const t = tyre(g, R, W, o), c = '#a39f95'; t.ring(t.rim, t.h * .92, t.rim * .9, t.h * .6, c, K.metal); g.cyl(0, 0, 0, t.rim * .9, .02, 'z', BLK, K.metal, 18); for (let i = 0; i < 10; i++) { const a = i / 10 * 6.28319; g.bar([0, 0, t.h * .7], [Math.cos(a) * t.rim * .92, Math.sin(a) * t.rim * .92, t.h * .66], .035 * R * 2, c, K.metal, .04); } g.cyl(0, 0, t.h * .76, t.rim * .3, .07, 'z', P2, K.paint, 12); },
  plate(g, R, W, o) { const t = tyre(g, R, W, o), c = P2; t.ring(t.rim, t.h * .92, t.rim * .86, t.h * .2, tone(c, .8), K.paint); t.ring(t.rim * .86, t.h * .2, t.rim * .3, t.h * .42, c, K.paint); g.cyl(0, 0, t.h * .45, t.rim * .32, t.h * .5, 'z', DK, K.metal, 12); for (let i = 0; i < 10; i++) { const a = i / 10 * 6.28319; g.cyl(Math.cos(a) * t.rim * .48, Math.sin(a) * t.rim * .48, t.h * .44, t.rim * .05, .05, 'z', ST, K.metal, 6); g.cyl(Math.cos(a + .31) * t.rim * .7, Math.sin(a + .31) * t.rim * .7, t.h * .34, t.rim * .08, .03, 'z', BLK, K.metal, 7); } },
};
const wheel = (kind, R, W, o) => ({ wheel: 1, y0: 0, range: Math.ceil(R * 22) / 10, R, n: o.lugs % 10 === 0 ? 10 : 5, draw: g => WHEEL[kind](g, R, W, o) });
Object.assign(PARTS, {
  wheel_rally: wheel('rally', .33, .21, { rim: .66, lugs: 30, deep: .012 }),
  wheel_steel: wheel('steel', .33, .19, { rim: .64, lugs: 30, deep: .008 }),
  wheel_knob: wheel('steel', .35, .24, { rim: .56, lugs: 20, deep: .03, side: 1 }),
  wheel_p_steel: wheel('steel', .42, .26, { rim: .56, lugs: 20, deep: .025, side: 1 }),
  wheel_p_spoke: wheel('spoke', .42, .26, { rim: .60, lugs: 20, deep: .025, side: 1 }),
  wheel_t_plate: wheel('plate', .86, .46, { rim: .56, lugs: 20, deep: .05, side: 1 }),
  wheel_t_steel: wheel('steel', .86, .46, { rim: .58, lugs: 20, deep: .05, side: 1 }),
});
export const KEYS = { P1, P2, P3 };
// one part -> positions, normals, colours (0..1 as written), kind and paint (0 none, 1..3) for every corner
export function build(id) { sd = 7 + [...id].reduce((a, c) => a + c.charCodeAt(0), 0) * 31; const g = new Geo(); PARTS[id].draw(g); return g; }
