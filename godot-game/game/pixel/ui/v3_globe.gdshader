shader_type canvas_item;
// The wrist map's globe (12-31, Grigor's planet plan step 1: "This globe goes into the game's map, built by the recipe.
// You can spin it and see where Halden is"). A ball seen from straight in front, drawn pixel by pixel from the planet's
// one small picture (Planet.globe_image: colour, height in a, sea under 0.25). Same coarse map pixels as v3_map.

uniform sampler2D globe : filter_linear, repeat_disable;
uniform vec2 cells = vec2(510.0, 254.0);                    // the picture without its border of one
uniform vec2 at = vec2(0.0, 0.0);                           // latitude, longitude in the middle (radians)
uniform float radius = 140.0;                               // game px
uniform vec2 size_px = vec2(300.0, 300.0);
uniform float px = 2.0;
uniform vec3 back : source_color = vec3(0.07, 0.08, 0.09);

vec4 land(vec2 ll) {
	vec2 c = vec2((ll.y / TAU + 0.5) * cells.x, (0.5 - ll.x / PI) * cells.y);
	c.x = mod(c.x, cells.x);
	return textureLod(globe, (c + 1.0) / (cells + 2.0), 0.0);
}

// one land's own colour, not mixed with its neighbours'
vec3 land_flat(vec2 ll) {
	vec2 c = vec2(mod((ll.y / TAU + 0.5) * cells.x, cells.x), (0.5 - ll.x / PI) * cells.y);
	return texelFetch(globe, ivec2(floor(c + 1.0)), 0).rgb;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float bayer(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void fragment() {
	vec2 cell = floor(UV * size_px / px);
	vec2 q = ((cell + 0.5) * px - size_px * 0.5) / radius;
	q.y = -q.y;
	float r2 = dot(q, q);
	vec3 col = back;
	if (r2 >= 1.0) {
		// thin air round the ball
		float r = sqrt(r2);
		col = mix(back, vec3(0.42, 0.58, 0.68), 0.42 * pow(clamp(1.0 - (r - 1.0) * 14.0, 0.0, 1.0), 2.0));
		// a few far stars
		float s = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		col += vec3(0.35) * step(0.9985, s);
	} else {
		float z = sqrt(1.0 - r2);
		float sl = sin(at.x);
		float cl = cos(at.x);
		float lat = asin(clamp(z * sl + q.y * cl, -1.0, 1.0));
		float lon = at.y + atan(q.x, z * cl - q.y * sl);
		// close to, a cell of the picture is several map pixels wide: its borders wander, and every land has its own grain
		vec2 fine = vec2(mod(lon, TAU), lat) / 0.0123;
		float closer = smoothstep(110.0, 360.0, radius / px);
		vec2 bend = (vec2(noise(fine * 1.3), noise(fine * 1.3 + 41.0)) - 0.5) * 1.1 + (vec2(noise(fine * 4.1 + 9.0), noise(fine * 4.1 + 77.0)) - 0.5) * 0.5;
		vec4 c = land(vec2(lat, lon) + bend * 0.0123 * closer);
		c.rgb = mix(c.rgb, land_flat(vec2(lat, lon) + bend * 0.0123 * closer), smoothstep(0.3, 0.8, closer));
		float e = 0.0125;
		float ce = max(cos(lat), 0.2);
		float dx = land(vec2(lat, lon + e / ce)).a - land(vec2(lat, lon - e / ce)).a;
		float dy = land(vec2(min(lat + e, 1.57), lon)).a - land(vec2(max(lat - e, -1.57), lon)).a;
		c.rgb = mix(vec3(dot(c.rgb, vec3(0.3, 0.55, 0.15))), c.rgb, 0.78);
		col = c.rgb * c.rgb * 0.25 + c.rgb * 0.62;
		float sea = 1.0 - step(0.25, c.a);
		if (closer > 0.0 && sea < 0.5) {
			float green = smoothstep(0.02, 0.14, c.g - max(c.r, c.b));             // woods: dark clumps; elsewhere low soft patches
			float grain = noise(fine * 3.0) * 0.6 + noise(fine * 9.0) * 0.4;
			float t = floor(grain * 4.99) / 4.0 - 0.5;
			col *= 1.0 + t * mix(0.26, 0.55, green) * closer;
		}
		float shade = 1.0 + clamp((dy - dx) * 2.6, -0.42, 0.42) * (1.0 - sea);
		if (sea > 0.5) {
			col = mix(vec3(0.11, 0.24, 0.36), vec3(0.20, 0.41, 0.55), smoothstep(0.10, 0.25, c.a));
		}
		// light from the upper left, in a few steps
		float li = clamp(dot(vec3(q, z), normalize(vec3(-0.5, 0.55, 0.75))), 0.0, 1.0);
		li = floor((0.34 + 0.76 * li) * 9.0 + bayer(ivec2(cell)) * 0.8) / 9.0;
		col *= shade * li;
		// every 30 degrees a thin line, so that it reads as a globe that turns
		vec2 g = abs(fract(vec2(lat, lon) / radians(30.0) + 0.5) - 0.5) * radians(30.0) * vec2(1.0, ce);
		float w = 0.6 * px / radius / max(z, 0.25);
		col = mix(col, vec3(0.75, 0.80, 0.82), 0.16 * step(min(g.x, abs(lat) > 1.45 ? 1.0 : g.y), w));
		col = mix(col, vec3(0.42, 0.58, 0.68), 0.5 * pow(1.0 - z, 3.0));
	}
	COLOR = vec4(col, 1.0);
}
