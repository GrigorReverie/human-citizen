// Rain on the land (weather round 2, 12-29): shared by the darkening pass and the pass that draws water and drops.
#include "res://pixel/fx/storm_common.gdshaderinc"

uniform float rain = 0.0;           // drops falling now, 0..1
uniform float soak = 0.0;           // how wet the land is, 0..1
uniform float creek_up = 0.0;       // m the creek stands higher
uniform float over = 0.0;           // clouds closed
uniform float flash = 0.0;
uniform float view_m = 50.0;
uniform float squall = 0.0;         // a gust drives a fourth sheet of streaks in from the side

// water standing in the level hollows, 0..1 (its rim is the .0 - .3 part)
float puddle(vec2 xz, vec4 k) {
	if (soak < 0.12) {
		return 0.0;
	}
	float slope;
	if (land_wide(xz) < 0.5) {
		ivec2 i = ivec2(floor((xz - VAL.xy) / VAL.zw * vec2(VAL_N)));
		slope = length(vec2(val_px(i + ivec2(1, 0)) - val_px(i - ivec2(1, 0)), val_px(i + ivec2(0, 1)) - val_px(i - ivec2(0, 1)))) / 4.0;
	} else {
		slope = length(wide_hs(xz).yz);
	}
	float flat_k = 1.0 - smoothstep(0.03, 0.14, slope);
	// three sizes of hollow, each turned its own way, so nothing ever comes round again (the old two repeated every 37 m,
	// which from the ship read as a pattern laid over the land, Grigor 01-01), and wide stretches that hold more or less water
	float n = nz(mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * xz / 71.0) * 0.40
			+ nz(mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * xz / 23.7 + 0.37) * 0.30
			+ nz(mat2(vec2(0.28, -0.96), vec2(0.96, 0.28)) * xz / 187.0 + vec2(0.2, 0.0)) * 0.30;
	float wide = nz(mat2(vec2(-0.8, 0.6), vec2(-0.6, -0.8)) * xz / 911.0 + vec2(0.3, 0.0)) * 0.55
			+ nz(mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * xz / 523.0 + vec2(0.0, 0.5)) * 0.45;
	n += 0.05 * k.a - 0.10 * k.b - 0.05 * k.r;
	float thr = mix(0.86, 0.725, soak) + (0.52 - wide) * 0.38 + (1.0 - flat_k) * 0.5;
	return smoothstep(thr, thr + 0.035, n) * (1.0 - smoothstep(0.0, 0.03, k.g));
}

float creek_z(float x) {
	return 205.0 + 70.0 * sin(x / 340.0 + 0.6) + 28.0 * sin(x / 97.0 + 2.0);
}

// the creek's water depth here (m) as it stands now (ValleyMap.water with the bank moved out as it comes up)
float creek_at(vec2 xz) {
	float dc = abs(xz.y - creek_z(xz.x));
	float w = (1.0 - smoothstep(2.0, 7.5 + 2.0 * sin(xz.x * 0.03) + creek_up * 9.0, dc)) * (0.9 + creek_up);
	return xz.x > -590.0 && xz.x < 2900.0 ? w : 0.0;
}

float h21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void over_(inout vec3 c, inout float a, vec3 lc, float la) {
	c = c * (1.0 - la) + lc * la;
	a = a * (1.0 - la) + la;
}

// the falling streaks: three sheets, the near one longer, faster and rarer; they lean with the wind. at = art pixels from the
// world's middle on the picture, al = how much of the rain reaches this dot
void streaks(inout vec3 c, inout float a, vec2 at, float al) {
	float haze = (0.05 + 0.10 * rain) * rain * al;
	over_(c, a, vec3(0.60, 0.66, 0.72) * day_k, haze);
	vec2 g = floor(at + 0.5);
	for (int i = 0; i < 4; i++) {
		if (i == 3 && squall < 0.02) {
			break;
		}
		float fi = i == 3 ? 1.5 : float(i);
		float lean = i == 3 ? 0.62 : 0.13 + 0.03 * fi;
		float w = 5.0 + 3.0 * fi;
		float xx = g.x + floor(g.y * -lean);
		float lane = floor(xx / w);
		float r1 = h21(vec2(lane, 11.0 + fi * 7.0));
		float len = 5.0 + 5.0 * fi + 4.0 * r1;
		float per = 60.0 + 50.0 * r1 + 30.0 * fi;
		float yy = g.y + st * (300.0 + 90.0 * fi + 60.0 * r1) + r1 * 977.0;
		float n = floor(yy / per);
		float r2 = h21(vec2(lane + 0.5, n + fi * 31.0));
		float hit = step(mod(yy, per), len) * step(abs(mod(xx, w) - floor(r2 * w)), 0.4) * step(r2 * 1.02, i == 3 ? squall * 0.9 : rain * (0.95 - 0.2 * fi) + 0.05);
		over_(c, a, mix(vec3(0.74, 0.80, 0.87), vec3(0.88, 0.92, 0.96), fi * 0.5) * max(day_k, vec3(0.42)), hit * (0.20 + 0.10 * fi) * al);
	}
}
