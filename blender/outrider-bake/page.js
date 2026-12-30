// Runs inside the mock-up page: turns the Outrider model into pixel pictures, piece by piece (body, wheel, arm, ramp, turret, drill, dome).
// Three pictures per piece and heading: plain colour (with soft contact shade), view normal, height + lamp mask.
window.bakeInit = async () => {
  const m = window.__m, T = m.THREE, R = m.R, geo = await import('/geo.js'), P = Math.PI;
  R.root.parent.remove(R.root); const sc = new T.Scene(), hold = new T.Group(); sc.add(hold); hold.add(R.root);
  R.root.position.set(0, 0, 0); R.root.rotation.set(0, 0, 0); R.body.position.set(0, 0, 0); R.body.rotation.set(0, 0, 0);
  geo.U.uGlow.value = 0; geo.U.uDustK.value *= .55;
  const W = 1360, H = 1200, cv = document.createElement('canvas'); cv.width = W; cv.height = H;
  const gl = new T.WebGLRenderer({ canvas: cv, alpha: true, antialias: false, preserveDrawingBuffer: true, powerPreference: 'high-performance' }); gl.setPixelRatio(1); gl.setSize(W, H, false); gl.setClearColor(0, 0); gl.toneMapping = T.NoToneMapping;
  gl.shadowMap.enabled = true; gl.shadowMap.type = T.PCFShadowMap;
  const p = 35 * P / 180, y = -45 * P / 180, CD = new T.Vector3(Math.sin(y) * Math.cos(p), Math.sin(p), Math.cos(y) * Math.cos(p)), RT = new T.Vector3(0, 1, 0).cross(CD).normalize(), UP = CD.clone().cross(RT);
  const cam = new T.OrthographicCamera(-1, 1, 1, -1, 1, 200); cam.position.copy(CD).multiplyScalar(60); cam.quaternion.setFromRotationMatrix(new T.Matrix4().makeBasis(RT, UP, CD));
  const amb = new T.AmbientLight('#fff', P), sun = new T.DirectionalLight('#fff', P); sun.castShadow = true; sun.shadow.mapSize.set(1024, 1024); sun.shadow.bias = -.004; sun.shadow.normalBias = .03; const s = sun.shadow.camera; s.left = s.bottom = -6; s.right = s.top = 6; s.near = 1; s.far = 60; sc.add(amb, sun, sun.target);
  const V = 'attribute float kind; varying float vk; varying vec3 vn; varying float vy; void main(){ vk=kind; vn=normalize(normalMatrix*normal); vec4 w=modelMatrix*vec4(position,1.); vy=w.y; gl_Position=projectionMatrix*viewMatrix*w; }';
  const nrm = new T.ShaderMaterial({ side: T.DoubleSide, vertexShader: V, fragmentShader: 'varying vec3 vn; void main(){ vec3 n=normalize(vn); if(!gl_FrontFacing) n=-n; gl_FragColor=vec4(n*.5+.5,1.); }' });
  const hgt = new T.ShaderMaterial({ side: T.DoubleSide, vertexShader: V, fragmentShader: 'varying float vk,vy; void main(){ float v=clamp((vy+4.)/12.,0.,.99999)*255.; gl_FragColor=vec4(floor(v)/255.,fract(v),floor(vk+.5)==3.?1.:0.,1.); }' });
  const white = new T.MeshLambertMaterial({ color: '#fff', side: T.DoubleSide }), ghost = new T.MeshBasicMaterial({ colorWrite: false, depthWrite: false, side: T.DoubleSide });
  const meshes = {}, own = {}; for (const n in R.groups) { meshes[n] = []; R.groups[n].traverse(o => { if (o.isMesh) { let q = o, k = null; while (q && !k) { for (const g in R.groups) if (R.groups[g] === q) k = g; q = q.parent; } if (k === n) { meshes[n].push(o); own[o.uuid] = o.material; o.castShadow = true; o.receiveShadow = true; } } }); }
  R.root.traverse(o => { if (o.isMesh && !own[o.uuid]) o.visible = false; });
  // directions for the soft shade: the open sky, and a little light back from the ground
  const dirs = []; for (let i = 0; i < 22; i++) { const u = (i + .5) / 22, r = Math.sqrt(u), a = i * 2.39996; dirs.push([r * Math.cos(a), Math.sqrt(1 - u) + .02, r * Math.sin(a), 1]); } for (let i = 0; i < 6; i++) { const a = i / 6 * 2 * P; dirs.push([Math.cos(a) * .85, -.35, Math.sin(a) * .85, .5]); }
  const setMat = (names, f) => { const on = new Set(names); for (const n in meshes) for (const o of meshes[n]) o.material = f(o, on.has(n)); };
  const vis = (n, v) => { let q = R.groups[n]; q.visible = v; if (v) while (q && q !== R.root) { q.visible = true; q = q.parent; } };
  const read = () => { const g = gl.getContext(), a = new Uint8Array(W * H * 4); g.readPixels(0, 0, W, H, g.RGBA, g.UNSIGNED_BYTE, a); return a; };
  window.B = { m, T, R, hold, sc, gl, cam, meshes, own, vis, setMat, read, W, H, P, RT, UP, CD };
  // one picture. names = the pieces drawn; cast = pieces that only shade them; h = heading (deg); at = the piece's own origin (rover space)
  window.shoot = (names, cast, h, at, o = {}) => {
    const MP = .03, SS = 4; for (const n in R.groups) vis(n, false); for (const n of names.concat(cast)) vis(n, true); for (const n of names.concat(cast)) for (const q of meshes[n]) q.visible = true;
    hold.rotation.y = h * P / 180; hold.position.set(0, 0, 0); hold.updateMatrixWorld(true); const A = new T.Vector3(...at).applyMatrix4(hold.matrixWorld); hold.position.copy(A).negate(); hold.updateMatrixWorld(true);
    const px = MP / SS; cam.left = -W / 2 * px; cam.right = W / 2 * px; cam.bottom = -H / 2 * px; cam.top = H / 2 * px; cam.updateProjectionMatrix();
    amb.visible = true; sun.visible = false; gl.shadowMap.autoUpdate = false; setMat(names, (q, on) => on ? own[q.uuid] : ghost); const pass = f => { if (f) setMat(names, f); gl.render(sc, cam); return read(); };
    const c = pass(), n = pass((q, on) => on ? nrm : ghost), g = pass((q, on) => on ? hgt : ghost);
    amb.visible = false; sun.visible = true; gl.shadowMap.autoUpdate = true; setMat(names, (q, on) => on ? white : ghost); const lit = new Float32Array(W * H); let sum = 0;
    // bounds first, so the rest stays small
    let x0 = W, x1 = -1, y0 = H, y1 = -1; for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) if (c[(j * W + i) * 4 + 3] > 127) { if (i < x0) x0 = i; if (i > x1) x1 = i; if (j < y0) y0 = j; if (j > y1) y1 = j; } if (x1 < 0) return null;
    for (const d of dirs) { sun.position.set(d[0], d[1], d[2]).normalize().multiplyScalar(25); sun.updateMatrixWorld(); sun.target.updateMatrixWorld(); gl.render(sc, cam); const a = read(); sum += d[3]; for (let j = y0; j <= y1; j++) for (let i = x0; i <= x1; i++) { const k = j * W + i, v = a[k * 4] / 255; lit[k] += d[3] * (v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)); } }
    const lin = v => { v /= 255; return v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4); }, enc = v => Math.max(0, Math.min(255, Math.round((v <= .0031308 ? v * 12.92 : 1.055 * Math.pow(v, 1 / 2.4) - .055) * 255)));
    // shrink. y goes down in the result; the piece's origin is at W/2, H/2
    const out = {}; for (const [key, f] of [['hd', 4], ['lo', 8]]) { const f2 = f * 2, X0 = Math.floor((x0 - W / 2) / f2) * 2 - 2, X1 = Math.ceil((x1 + 1 - W / 2) / f2) * 2 + 2, Y0 = Math.floor((H / 2 - y1 - 1) / f2) * 2 - 2, Y1 = Math.ceil((H / 2 - y0) / f2) * 2 + 2, w = X1 - X0, hh = Y1 - Y0, col = new Uint8Array(w * hh * 4), nh = new Uint8Array(w / 2 * hh / 2 * 4);
      const cell = (cx, cy, f, F) => { for (let b = 0; b < f; b++) for (let a = 0; a < f; a++) { const i = cx * f + a + W / 2, j = H / 2 - 1 - (cy * f + b); if (i < 0 || j < 0 || i >= W || j >= H) continue; F(j * W + i); } };
      for (let j = 0; j < hh; j++) for (let i = 0; i < w; i++) { let k = 0, r = 0, gg = 0, bb = 0; const cs = []; cell(X0 + i, Y0 + j, f, q => { if (c[q * 4 + 3] > 127) { const ao = o.flat ? 1 : .42 + .58 * Math.min(1, Math.pow(lit[q] / sum * 1.9, .8)); cs.push([lin(c[q * 4]) * ao, lin(c[q * 4 + 1]) * ao, lin(c[q * 4 + 2]) * ao]); } }); k = cs.length; if (k < f * f * .4) continue;
        // the colour most of the cell agrees on: the average, then the samples nearest to it (keeps lines and lamps crisp)
        for (let it = 0; it < 2; it++) { r = gg = bb = 0; for (const e of cs) { r += e[0]; gg += e[1]; bb += e[2]; } r /= cs.length; gg /= cs.length; bb /= cs.length; if (it) break; const L = r + gg + bb, dark = cs.filter(e => e[0] + e[1] + e[2] < L), light = cs.filter(e => e[0] + e[1] + e[2] >= L), pick = dark.length > light.length ? dark : light; if (pick.length > cs.length * .3) cs.splice(0, cs.length, ...pick); }
        const e = (j * w + i) * 4; col[e] = enc(r); col[e + 1] = enc(gg); col[e + 2] = enc(bb); col[e + 3] = 255; }
      const w2 = w / 2, h2 = hh / 2, has = new Uint8Array(w2 * h2); for (let j = 0; j < h2; j++) for (let i = 0; i < w2; i++) { let k = 0, nx = 0, ny = 0, y = 0, gm = 0; cell(X0 / 2 + i, Y0 / 2 + j, f2, q => { if (c[q * 4 + 3] > 127) { k++; nx += n[q * 4]; ny += n[q * 4 + 1]; y += (g[q * 4] + g[q * 4 + 1] / 255) / 255 * 12 - 4; gm += g[q * 4 + 2] > 127 ? 1 : 0; } }); const e = (j * w2 + i) * 4; nh[e + 3] = 255; if (!k) continue; has[j * w2 + i] = 1; nh[e] = Math.round(nx / k); nh[e + 1] = Math.round(ny / k); nh[e + 2] = Math.max(0, Math.min(255, Math.round((y / k - o.y0) / o.range * 255))); nh[e + 3] = 255 - Math.round(229 * Math.min(1, gm / k * 1.4)); }
      // spread the edge outwards so a blended sample at the outline stays true
      for (let it = 0; it < 3; it++) { const h0 = has.slice(); for (let j = 0; j < h2; j++) for (let i = 0; i < w2; i++) { if (h0[j * w2 + i]) continue; for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const x = i + a, y = j + b; if (x >= 0 && y >= 0 && x < w2 && y < h2 && h0[y * w2 + x]) { for (let z = 0; z < 3; z++) nh[(j * w2 + i) * 4 + z] = nh[(y * w2 + x) * 4 + z]; has[j * w2 + i] = 1; break; } } } }
      const b64 = a => { let s = ''; for (let i = 0; i < a.length; i += 32768) s += String.fromCharCode(...a.subarray(i, i + 32768)); return btoa(s); }; out[key] = { w, h: hh, ax: -X0, ay: -Y0, col: b64(col), nh: b64(nh) }; }
    return out;
  };
  return Object.keys(R.groups);
};
