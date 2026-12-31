// Snow you can walk through (12-31, Grigor: "it just felt like I'm walking on nothing. So there should be snow up to at least
// the waist in some places. Some places maybe just to the ankle"). The land's height is the TOP of the snow, so nothing
// standing on it had to move: people sink in below it, and what they dig out is looked into here, pixel by pixel.
// Included by ground.gdshader after land.gdshaderinc and pixel_common.gdshaderinc (snow_path.gdshaderinc: the ways).
uniform vec4 snow_feet[8];           // who stands in it now: x, z, half the width of what he digs, unused (V3Snow)
uniform int snow_feet_n = 0;
uniform vec4 snow_packed[8];         // trodden flat: x, z, radius (Planet.packed)
uniform int snow_packed_n = 0;

// xz, nz = the place (nz small numbers), g = [height, rise x, rise z], under = what the land is made of, detail 0..1 by zoom.
// base, n: colour and normal to light. lit: how much of the sun gets down there. Returns how much of the pixel is snow
float snow_ground(vec2 xz, vec2 nz, float sn, vec3 g, float rk, vec3 bk, float detail, float pxm, inout vec3 base, inout vec3 n, out float lit, out float glint) {
	lit = 1.0;
	glint = 0.0;
	float d = snow_depth(xz, sn, length(g.yz), g.x);
	for (int i = 0; i < 8; i++) {
		if (i >= snow_packed_n) {
			break;
		}
		d = min(d, mix(0.05, 1.0, smoothstep(snow_packed[i].z, snow_packed[i].z + 3.0, distance(xz, snow_packed[i].xy))));
	}
	float ice = step(g.x, PL_SEA + 0.001);
	// the drifts: long soft backs, and the small ridges the wind cuts into them, all leaning one way
	float b0 = pl_tile(xz * 4.0).x;
	vec2 slope = vec2(pl_tile((xz + vec2(0.7, 0.0)) * 4.0).x - b0, pl_tile((xz + vec2(0.0, 0.7)) * 4.0).x - b0) * 2.2 * (1.0 - ice) * mix(0.45, 1.0, smoothstep(0.15, 0.5, sun_dir.y));
	vec2 wq = vec2(nz.x * 0.80 + nz.y * 0.60, nz.y * 0.80 - nz.x * 0.60);
	float bend = px_noise(nz / 7.0 + 3.0);
	vec2 rq = vec2(wq.x / 2.6, wq.y / 0.62 + bend * 2.5);
	float r0 = px_noise(rq);
	float ridge_k = detail * smoothstep(0.35, 0.7, px_noise(nz / 11.0 + 41.0)) * (1.0 - smoothstep(0.10, 0.35, pxm));
	float r1 = px_noise(rq + vec2(0.0, 0.35));
	slope += vec2(-0.60, 0.80) * (r1 - r0) * 0.55 * ridge_k;
	vec2 sq6 = mod(nz, 512.0);                      // (grain in cells that stand square on the screen: no diamonds)
	float fine = px_hash(floor(vec2(dot(sq6, normalize(vec2(bk.z, -bk.x))), dot(sq6, normalize(bk.xz)) * 0.6) * 15.0));
	vec3 snow = mix(vec3(0.615, 0.705, 0.845), vec3(0.695, 0.765, 0.865), smoothstep(0.25, 0.7, b0 * 0.6 + bend * 0.4));
	snow *= 1.0 + (fine - 0.5) * 0.022 * detail + (step(0.72, r0) - step(r0, 0.25)) * 0.022 * ridge_k;
	vec3 sno_n = normalize(n - vec3(slope.x, 0.0, slope.y));
	// what the wind keeps bare: frozen ground with straw in it, or the ice of the sea
	float blown = px_noise(nz / 2.1 + 17.0) * 0.55 + px_noise(nz / 0.55 + 5.0) * 0.30 + fine * 0.15;
	float bare = smoothstep(0.155, 0.11, d) * smoothstep(0.55, 0.63, blown) * detail * step(0.9, sn);
	vec3 low = mix(vec3(0.40, 0.37, 0.34), vec3(0.55, 0.50, 0.39), step(0.80, fine));
	low = mix(low, snow, 0.30 + 0.25 * step(0.55, px_noise(nz / 0.25 + 2.0)));      // frost and blown snow in it
	if (ice > 0.5) {
		float ck = abs(px_noise(nz / 6.0 + 9.0) - 0.5) + abs(px_noise(nz / 1.7) - 0.5) * 0.12;
		low = mix(vec3(0.36, 0.52, 0.62), vec3(0.45, 0.60, 0.68), px_noise(nz / 3.0 + 60.0));
		low = mix(vec3(0.66, 0.74, 0.79), low, smoothstep(0.008, 0.020 + pxm * 0.05, ck));
		bare = max(bare, step(0.46, px_noise(nz / 13.0 + 77.0) + (px_noise(nz / 1.9 + 7.0) - 0.5) * 0.18) * 0.92);
	}
	snow = mix(snow, low, bare);
	// down into what somebody dug
	vec3 own = vec3(0.0);
	float near = 1.8;
	for (int i = 0; i < 8; i++) {
		if (i >= snow_feet_n) {
			break;
		}
		float q = distance(xz, snow_feet[i].xy);
		if (q < near) {
			near = q;
			own = snow_feet[i].xyz;
		}
	}
	if (d > 0.13 && pxm < 0.6 && (own.z > 0.0 || trail_near(xz))) {
		vec2 run = -bk.xz / bk.y;                      // how far the eye travels over the ground for each metre down
		float s = 0.0;
		vec2 p = xz;
		float cut = snow_cut(p, d, own);
		if (cut > 0.01) {
			float lo = 0.0;
			float hi = d;
			for (int i = 1; i <= 12; i++) {
				s = d * 0.92 * float(i) / 12.0;
				p = xz + run * s;
				cut = snow_cut(p, d, own);
				if (s >= cut) {
					hi = s;
					break;
				}
				lo = s;
			}
			for (int i = 0; i < 4; i++) {
				s = (lo + hi) * 0.5;
				p = xz + run * s;
				if (s >= snow_cut(p, d, own)) {
					hi = s;
				} else {
					lo = s;
				}
			}
			s = hi;
			p = xz + run * s;
			cut = snow_cut(p, d, own);
			vec2 dc = vec2(snow_cut(p + vec2(0.05, 0.0), d, own) - snow_cut(p - vec2(0.05, 0.0), d, own),
					snow_cut(p + vec2(0.0, 0.05), d, own) - snow_cut(p - vec2(0.0, 0.05), d, own)) / 0.1;
			// the floor is lumpy where legs went, the walls are cut
			vec2 pq = mod(p, 512.0);
			float lump = px_noise(pq / 0.21);
			float wall = smoothstep(0.6, 2.0, length(dc));
			dc += (vec2(px_noise(pq / 0.21 + vec2(0.4, 0.0)), px_noise(pq / 0.21 + vec2(0.0, 0.4))) - lump) * 1.1 * (1.0 - wall);
			vec2 lean = dc * 0.55;
			lean *= min(1.0, 0.42 / max(length(lean), 0.001));      // (snow lets light through: a wall in shade is blue, never black)
			sno_n = normalize(vec3(lean.x, 1.0, lean.y));
			float deep = clamp(s / 0.85, 0.0, 1.0);
			vec3 inside = mix(vec3(0.60, 0.69, 0.83), vec3(0.52, 0.64, 0.84), smoothstep(0.0, 0.9, deep));
			inside *= 0.95 + 0.09 * step(0.5, lump) * (1.0 - wall);
			inside *= 1.0 - 0.10 * wall * step(0.55, px_noise(vec2(dot(pq, vec2(3.1, 2.3)), s * 14.0)));       // the layers it fell in
			snow = mix(snow, inside, smoothstep(0.01, 0.06, s));
			// the sun over the edge
			if (s > 0.03 && sun_dir.y > 0.02) {
				vec2 up = sun_dir.xz / max(sun_dir.y, 0.12);
				for (int i = 1; i <= 5; i++) {
					float h = s * float(i) / 5.0;
					if (s - h > snow_cut(p + up * h, d, own) + 0.03) {
						lit = 0.58;
						break;
					}
				}
			}
		} else if (pxm < 0.12) {
			// what was thrown out lies along the edge
			float a = snow_cut(xz + vec2(0.13, 0.0), d, own);
			float b = snow_cut(xz - vec2(0.13, 0.0), d, own);
			float c = snow_cut(xz + vec2(0.0, 0.13), d, own);
			float e = snow_cut(xz - vec2(0.0, 0.13), d, own);
			float rim = smoothstep(0.02, 0.25, max(max(a, b), max(c, e)));
			float cl = px_noise(nz / 0.16);
			sno_n = normalize(sno_n + vec3(b - a, 0.0, e - c) * 0.35 + vec3(cl - 0.5, 0.0, px_noise(nz / 0.16 + 9.0) - 0.5) * 0.7 * rim);
			snow *= 1.0 + 0.05 * rim * (step(0.6, cl) - 0.5);
		}
	}
	// by night the light is blue enough: the snow itself goes grey then
	float nk = smoothstep(0.05, 0.35, (sun_color.b - sun_color.r) / max(sun_color.b, 0.001));
	snow = mix(snow, vec3(dot(snow, vec3(0.3, 0.59, 0.11))) * vec3(1.0, 0.95, 0.80), 0.9 * nk);
	// a low sun paints it rose, not sand: the blue of the sky stays in it
	snow *= mix(vec3(1.0), vec3(0.92, 1.03, 1.24), smoothstep(0.35, 0.75, (sun_color.r - sun_color.b) / max(sun_color.r, 0.001)));
	// steep rock keeps only what lies on its ledges
	float k = 1.0 - rk * mix(0.92, 0.35, step(0.62, px_noise(vec2(dot(nz, vec2(0.7, 0.3)) / 3.0, g.x / 1.1))));
	k *= smoothstep(0.02, 0.25, sn + (fine - 0.5) * 0.2);
	base = mix(base, snow, k);
	n = normalize(mix(n, sno_n, k));
	// here and there a crystal catches the light, for a moment
	float tw = px_hash(floor(nz / 0.045) + 5.0);
	glint = step(0.9988, tw) * step(0.93, sin(TIME * 1.3 + tw * 9000.0)) * detail * k * lit * (1.0 - bare) * (1.0 - smoothstep(0.06, 0.14, pxm));
	return k;
}
