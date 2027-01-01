// Rivers, and the sights the land has to show (01-01, Grigor: "There should be more unique geological places like
// waterfalls, volcanic places, winding rivers, canyons", "And not just giant wonders. Small regular ones too").
// Same sums as pixel/planet/planet.gd (_cut) and pixel/planet/sights.gd: change both. One picture in layers of 256 x 256:
//   0        the table: which sight stands in each 512 m square of land (32 x 32 squares, 4 texels each), and the wonder
//   1, 2     the rivers (64 m a texel, repeating every 16 km) and the creeks (32 m, 8 km): blender/pixel_sights/rivers.py
//   3 .. 18  the nearest great wonder, 4 x 4 layers
//   19 ..    small sights, one layer each: blender/pixel_sights/sights.py
// A sight's texel: RG its surface (metres over its foot), B over 128 how deep the water or lava is, under 128 how far off
// it is, A how much of its own ground (sinter, cinder, scree) lies there.
global uniform sampler2DArray smap : filter_linear, repeat_enable;
global uniform vec4 wonder_at;                // the great wonder: middle x, z, metres across (0 = none near), its foot's height

const float SG_CELL = 512.0;
const float SG_H0 = -128.0;
const float SG_HQ = 64.0;
const float SG_DEEP = 12.0;                   // metres of depth a full B stands for (before pl_wet), and of dry land beside it
const float SG_DRY = 24.0;
const float SG_LAVA_END = 7.0;
const float RV_W = 20.0;                      // half a river's width, and a creek's, at a full byte
const float CK_W = 6.0;

// one river picture through a soft curve, four reads: how far its middle runs (signed), how wide it is, which way the far side lies
vec4 rv_line(vec2 xz, float layer, float tex, float reach) {
	vec2 t = xz / tex - 0.5;
	vec2 i = floor(t);
	vec2 f = t - i;
	vec2 g = 1.0 - f;
	vec2 w0 = g * g * g / 6.0;
	vec2 w1 = (3.0 * f * f * f - 6.0 * f * f + 4.0) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 a = w0 + w1;
	vec2 b = 1.0 - a;
	vec2 p0 = (i - 0.5 + w1 / a) / 256.0;
	vec2 p1 = (i + 1.5 + w3 / b) / 256.0;
	vec2 v00 = textureLod(smap, vec3(p0, layer), 0.0).rg;
	vec2 v10 = textureLod(smap, vec3(p1.x, p0.y, layer), 0.0).rg;
	vec2 v01 = textureLod(smap, vec3(p0.x, p1.y, layer), 0.0).rg;
	vec2 v11 = textureLod(smap, vec3(p1, layer), 0.0).rg;
	vec2 v = mix(mix(v11, v01, a.x), mix(v10, v00, a.x), a.y);
	vec2 d = vec2(mix(v11.x - v01.x, v10.x - v00.x, a.y), mix(v11.x - v10.x, v01.x - v00.x, a.x));
	d /= (p1 - p0);
	return vec4((v.x * 255.0 - 128.0) / 127.0 * reach, v.y, d / max(length(d), 1e-5));
}

// lays one river into the land. b: height, rise x, rise z, water level; p: its level, how much it may cut, how full it is,
// how far its banks reach; deep: metres in the middle
void rv_cut(inout vec4 b, vec4 r, float half_w, vec4 p, float deep, float reach) {
	float k = smoothstep(0.04, 0.14, r.y) * p.y;
	if (k <= 0.0) {
		return;
	}
	float e = abs(r.x) - half_w * r.y;
	float s = clamp((e - 2.0) / reach, 0.0, 1.0);
	float ss = s * s * (3.0 - 2.0 * s);
	deep *= clamp(half_w * r.y / (half_w * 0.3), 0.3, 1.0);
	float a = e > 0.0 ? p.x + 0.10 * e : p.x - deep * (1.0 - exp(e / 2.5));
	if (b.x > a) {
		float y = mix(a, b.x, ss);
		float de = e > 0.0 ? 0.10 * (1.0 - ss) + (b.x - a) * 6.0 * s * (1.0 - s) / reach : deep * exp(e / 2.5) / 2.5;
		vec2 sl = b.yz * ss + r.zw * sign(r.x) * de;
		b.xyz = mix(b.xyz, vec3(y, sl), k);
	}
	b.w = mix(b.w, p.x - (1.0 - p.z) * (deep + 0.5), smoothstep(0.0, 0.25, k * (1.0 - ss)));
}

// the sight of the square a spot lies in. t: where on its picture, metres from its middle; q: layer (0 = none here),
// metres across, its foot's height, how flat its floor is laid; l: its liquid (Sights.LIQUIDS)
bool sg_find(vec2 xz, out vec2 t, out vec4 q, out float l, out ivec2 cell_at) {
	ivec2 c = ivec2(floor(xz / SG_CELL));
	cell_at = ivec2((c.x & 31) * 4, c.y & 31);
	vec4 a = texelFetch(smap, ivec3(cell_at, 0), 0) * 255.0;
	int id = int(a.b + 0.5);
	q = vec4(0.0);
	t = vec2(0.0);
	l = 0.0;
	if (a.a < 0.5 || id != (((c.x >> 5) & 15) | (((c.y >> 5) & 15) << 4))) {
		return false;
	}
	vec4 b = texelFetch(smap, ivec3(cell_at + ivec2(1, 0), 0), 0) * 255.0;
	int fl = int(b.b + 0.5);
	q = vec4(floor(a.a + 0.5), b.a * 2.0, SG_H0 + (b.r * 256.0 + b.g) / SG_HQ, float(fl >> 4) / 15.0);
	t = xz - vec2(c) * SG_CELL - a.rg * 2.0;
	if (dot(t, t) > q.y * q.y * 0.25) {
		return false;
	}
	t = (fl & 1) == 1 ? vec2(-t.y, -t.x) : t;
	l = float((fl >> 1) & 7);
	return true;
}

vec4 sg_px(ivec2 p, float layer, bool big) {
	if (big) {
		p = clamp(p, ivec2(0), ivec2(1023));
		return texelFetch(smap, ivec3(p & ivec2(255), 3 + (p.x >> 8) + 4 * (p.y >> 8)), 0);
	}
	return texelFetch(smap, ivec3(clamp(p, ivec2(0), ivec2(255)), int(layer)), 0);
}

// puts a sight on the land
void sg_lay(inout vec4 b, vec2 t, vec4 q, bool big, bool flip) {
	float n = big ? 1024.0 : 256.0;
	float tex = q.y / n;
	vec2 u = (t / q.y + 0.5) * n - 0.5;
	ivec2 i = ivec2(floor(u));
	vec2 f = u - floor(u);
	vec2 g = 1.0 - f;
	vec2 w[4] = vec2[4](g * g * g / 6.0, (3.0 * f * f * f - 6.0 * f * f + 4.0) / 6.0, (3.0 * g * g * g - 6.0 * g * g + 4.0) / 6.0, f * f * f / 6.0);
	vec2 d[4] = vec2[4](-0.5 * g * g, 1.5 * f * f - 2.0 * f, -1.5 * g * g + 2.0 * g, 0.5 * f * f);
	vec3 h = vec3(0.0);
	float wet = 0.0;
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			vec3 c = sg_px(i + ivec2(x - 1, y - 1), q.x, big).rgb * 255.0;
			h += (SG_H0 + (c.r * 256.0 + c.g) / SG_HQ) * vec3(w[x].x * w[y].y, d[x].x * w[y].y / tex, w[x].x * d[y].y / tex);
			wet += c.b * w[x].x * w[y].y;
		}
	}
	h.yz = flip ? -h.zy : h.yz;
	vec2 tt = flip ? vec2(-t.y, -t.x) : t;
	float r = length(tt) / (q.y * 0.5);
	float s = clamp((r - 0.78) / 0.20, 0.0, 1.0);
	float m = 1.0 - s * s * (3.0 - 2.0 * s);
	vec2 dm = -6.0 * s * (1.0 - s) / (0.20 * q.y * 0.5) * tt / max(length(tt), 0.01);
	wet = (wet - 128.0) / 127.0;
	float deep = max(wet, 0.0) * SG_DEEP;
	float ovr = wet > 0.0 ? deep : wet * SG_DRY * 0.15;
	float to = mix(b.x, q.z, q.w) + h.x - deep;
	vec3 o = mix(b.xyz, vec3(to, b.yz * (1.0 - q.w) + h.yz), m);
	o.yz += (to - b.x) * dm;
	b = vec4(o, o.x + mix(b.w - b.x, ovr, smoothstep(0.35, 0.75, m)));
}

void sg_land(vec2 xz, inout vec4 b) {
	if (wonder_at.z > 0.0) {
		vec2 t = xz - wonder_at.xy;
		if (dot(t, t) < wonder_at.z * wonder_at.z * 0.25) {
			vec4 c = texelFetch(smap, ivec3(1, 40, 0), 0) * 255.0;
			sg_lay(b, t, vec4(3.0, wonder_at.z, wonder_at.w, c.a / 255.0), true, false);
			return;
		}
	}
	vec2 t;
	vec4 q;
	float l;
	ivec2 cell_at;
	if (sg_find(xz, t, q, l, cell_at)) {
		vec2 was = xz - t;
		sg_lay(b, t, q, false, (int(texelFetch(smap, ivec3(cell_at + ivec2(1, 0), 0), 0).b * 255.0 + 0.5) & 1) == 1);
	}
}

// what a pixel needs of a sight: x signed depth (metres; under 0 how far its shore is), y its own ground 0..1, z liquid,
// w how much of the sight is here; c1, c2: its colours (a of c1: its kind, a of c2: a number of its own)
vec4 sg_ink(vec2 xz, out vec4 c1, out vec4 c2, out vec2 t) {
	c1 = vec4(0.0);
	c2 = vec4(0.0);
	t = vec2(0.0);
	vec4 v = vec4(0.0);
	vec2 ba;
	float size = wonder_at.z;
	if (size > 0.0) {
		t = xz - wonder_at.xy;
	}
	if (size > 0.0 && dot(t, t) < size * size * 0.25) {
		vec2 u = (t / size + 0.5) * 1024.0 - 0.5;
		ivec2 i = ivec2(floor(u));
		vec2 f = u - floor(u);
		ba = mix(mix(sg_px(i, 3.0, true).ba, sg_px(i + ivec2(1, 0), 3.0, true).ba, f.x), mix(sg_px(i + ivec2(0, 1), 3.0, true).ba, sg_px(i + ivec2(1, 1), 3.0, true).ba, f.x), f.y);
		v.z = floor(texelFetch(smap, ivec3(1, 40, 0), 0).b * 255.0 + 0.5);
		c1 = texelFetch(smap, ivec3(2, 40, 0), 0);
		c2 = texelFetch(smap, ivec3(3, 40, 0), 0);
	} else {
		vec4 q;
		ivec2 cell_at;
		float l;
		if (!sg_find(xz, t, q, l, cell_at)) {
			return v;
		}
		size = q.y;
		ba = textureLod(smap, vec3(t / size + 0.5, q.x), 0.0).ba;
		v.z = l;
		c1 = texelFetch(smap, ivec3(cell_at + ivec2(2, 0), 0), 0);
		c2 = texelFetch(smap, ivec3(cell_at + ivec2(3, 0), 0), 0);
	}
	float wet = (ba.x * 255.0 - 128.0) / 127.0;
	v.x = wet > 0.0 ? wet * SG_DEEP : wet * SG_DRY;
	v.w = 1.0 - smoothstep(0.78, 0.98, length(t) / (size * 0.5));
	v.y = ba.y * smoothstep(0.2, 0.8, v.w);
	if (v.z > 0.5 && v.z < 1.5) {
		v.x -= SG_LAVA_END * (1.0 - smoothstep(0.5, 0.95, v.w));      // (a stream of lava runs dry in a narrowing tongue: PlanetSights.lava)
	}
	return v;
}
