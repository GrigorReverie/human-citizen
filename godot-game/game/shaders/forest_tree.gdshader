// Forest trees (forest round 1 greybox stand-ins: firs, snags, alders, logs). Opaque like the rocks, so the
// captain's ghost shows through them and the thin-line pass outlines them; the same painted light and height-buffer
// shadows as every kit piece. Tall trees lean a little in strong wind (whole tree, no leaf flutter: needles).
// thin = canopy thin-out (TEST, off by default): crowns between the camera and the captain open up in a dithered
// circle round him. Default is the ghost only (Grigor 2026-12-12: no see-through windows in bushes).
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;

#include "res://shaders/kit_shade.gdshaderinc"

uniform float sway = 0.0035;
uniform float thin = 0.0;

varying vec3 wp;
varying vec3 wn;
varying vec3 vc;

void vertex() {
	vec3 w = VERTEX;
	vec3 base = MODEL_MATRIX[3].xyz;
	float h = max(w.y - base.y, 0.0);
	vec2 d = wind_vec.xy;
	float s = wind_vec.z;
	float ph = base.x * 0.37 + base.z * 0.53;
	float gust = 0.5 + 0.5 * sin(dot(base.xz, d) * 0.05 - wind_vec.w * 1.1 + sin(ph) * 0.7);
	float amt = s * (0.4 + 0.6 * gust);
	float osc = sin(wind_vec.w * 1.6 + ph) * 0.6 + sin(wind_vec.w * 2.7 + ph * 1.7) * 0.4;
	float lean = (amt * amt + amt * 0.35 * osc) * sway * pow(h, 1.5);
	w.xz += d * lean;
	VERTEX = w;
	wp = w;
	wn = NORMAL;
	vc = COLOR.rgb;
}

void fragment() {
	if (thin > 0.5 && mov0.w > 0.0) {
		vec3 c = (VIEW_MATRIX * vec4(mov0.xyz + vec3(0.0, 0.9, 0.0), 1.0)).xyz;
		vec3 v = VERTEX;
		float side = length(v.xy - c.xy);
		if (v.z > c.z + 0.8) {
			float k = 1.0 - smoothstep(1.6, 3.2, side);
			// screen dither (interleaved gradient noise): up to 70% of the crown opens, the rest stays a broken veil
			float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			if (k * 0.7 > ign) {
				discard;
			}
		}
	}
	ALBEDO = kit_light(vc, normalize(wn), wp, 0.0, 0.0, false, FRONT_FACING, FRAGCOORD.xy, INV_VIEW_MATRIX, 0.0);
}
