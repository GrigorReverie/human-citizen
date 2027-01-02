// Small geometry builder: many simple solids merged into one mesh, flat shaded, with a colour and a material kind per face.
import * as THREE from '/three.module.min.js';
export const K = { paint: 0, rubber: 1, metal: 2, glow: 3, cloth: 4, glass: 5, liner: 6 };

export class Geo {
  constructor() { this.p = []; this.n = []; this.c = []; this.k = []; this.m = null; }
  // everything added while a transform is set goes through it
  at(x, y, z, rx = 0, ry = 0, rz = 0) { this.m = new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, ry, rz, 'YXZ')), new THREE.Vector3(1, 1, 1)); return this; }
  home() { this.m = null; return this; }
  tri(a, b, c, col, kind = 0) {
    const v = [a, b, c].map(q => { const w = new THREE.Vector3(...q); return this.m ? w.applyMatrix4(this.m) : w; });
    const nn = new THREE.Vector3().subVectors(v[1], v[0]).cross(new THREE.Vector3().subVectors(v[2], v[0])).normalize();
    // as written, not turned to linear. A key colour (no green in it) is paint: its shade of grey, and which of the three
    let [R, G, B] = [1, 3, 5].map(i => parseInt(col.slice(i, i + 2), 16) / 255), q = 0; if (G === 0 && R + B > .1) { q = R > B * 1.5 ? 2 : B > R * 1.5 ? 3 : 1; R = G = B = Math.max(R, B) / (208 / 255) * .8; }
    for (const w of v) { this.p.push(w.x, w.y, w.z); this.n.push(nn.x, nn.y, nn.z); this.c.push(R, G, B); this.k.push(kind, q); }
  }
  quad(a, b, c, d, col, kind) { this.tri(a, b, c, col, kind); this.tri(a, c, d, col, kind); return this; }
  // box: centre, size, optional rotation (radians)
  box(cx, cy, cz, sx, sy, sz, col, kind = 0, rx = 0, ry = 0, rz = 0) {
    const h = [sx / 2, sy / 2, sz / 2], e = (rx || ry || rz) ? new THREE.Euler(rx, ry, rz, 'YXZ') : null, o = new THREE.Vector3();
    const P = (x, y, z) => { o.set(x * h[0], y * h[1], z * h[2]); if (e) o.applyEuler(e); return [o.x + cx, o.y + cy, o.z + cz]; };
    const a = P(-1, -1, -1), b = P(1, -1, -1), c = P(1, 1, -1), d = P(-1, 1, -1), f = P(-1, -1, 1), g = P(1, -1, 1), i = P(1, 1, 1), j = P(-1, 1, 1);
    this.quad(b, a, d, c, col, kind); this.quad(f, g, i, j, col, kind); this.quad(a, f, j, d, col, kind);
    this.quad(g, b, c, i, col, kind); this.quad(d, j, i, c, col, kind); this.quad(a, b, g, f, col, kind); return this;
  }
  // prism: outline in x,y (counter-clockwise), from z0 to z1; convex or simple shapes
  prism(pts, z0, z1, col, kind = 0, side = null) {
    const sh = THREE.ShapeUtils.triangulateShape(pts.map(q => new THREE.Vector2(...q)), []);
    for (const [a, b, c] of sh) { this.tri([...pts[a], z1], [...pts[b], z1], [...pts[c], z1], col, kind); this.tri([...pts[c], z0], [...pts[b], z0], [...pts[a], z0], col, kind); }
    for (let i = 0; i < pts.length; i++) { const a = pts[i], b = pts[(i + 1) % pts.length]; this.quad([...a, z0], [...b, z0], [...b, z1], [...a, z1], side || col, kind); }
    return this;
  }
  // cylinder along an axis 'x' 'y' or 'z'
  cyl(cx, cy, cz, r, len, ax, col, kind = 0, seg = 10, r2 = r, cap = col) {
    const P = (t, s, rr) => { const u = Math.cos(t) * rr, v = Math.sin(t) * rr, w = s * len / 2; return ax === 'y' ? [cx + v, cy + w, cz + u] : ax === 'x' ? [cx + w, cy + u, cz + v] : [cx + u, cy + v, cz + w]; };
    for (let i = 0; i < seg; i++) {
      const a = i / seg * Math.PI * 2, b = (i + 1) / seg * Math.PI * 2;
      this.quad(P(a, -1, r), P(b, -1, r), P(b, 1, r2), P(a, 1, r2), col, kind);
      const m = s => ax === 'y' ? [cx, cy + s * len / 2, cz] : ax === 'x' ? [cx + s * len / 2, cy, cz] : [cx, cy, cz + s * len / 2];
      this.tri(m(1), P(a, 1, r2), P(b, 1, r2), cap, kind); this.tri(m(-1), P(b, -1, r), P(a, -1, r), cap, kind);
    }
    return this;
  }
  // a bar between two points
  bar(a, b, w, col, kind = 2, w2 = w) {
    const A = new THREE.Vector3(...a), B = new THREE.Vector3(...b), d = B.clone().sub(A), L = d.length(), q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(1, 0, 0), d.normalize()), M = A.add(B).multiplyScalar(.5), keep = this.m;
    const t = new THREE.Matrix4().compose(M, q, new THREE.Vector3(1, 1, 1)); this.m = keep ? keep.clone().multiply(t) : t;
    this.box(0, 0, 0, L, w, w2, col, kind); this.m = keep; return this;
  }
  get empty() { return !this.p.length; }
}
