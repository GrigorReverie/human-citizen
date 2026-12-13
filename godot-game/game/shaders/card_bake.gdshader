// Bakes one kit plant into a painted card (tools/bake_cards.gd): what the game camera sees of it at the 45 degree
// corner view. mode 0 = paint (vertex colour, as stored), 1 = normal (octahedral) + leafiness, 2 = height above base.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, fog_disabled, shadows_disabled;

uniform int mode = 0;
uniform float hscale = 1.0;
varying vec3 wn;
varying vec3 vc;
varying float leafy;
varying float hy;

void vertex() {
	wn = NORMAL;
	vc = COLOR.rgb;
	leafy = COLOR.a;
	hy = VERTEX.y - MODEL_MATRIX[3].y;
}

vec2 oct_enc(vec3 n) {
	n /= (abs(n.x) + abs(n.y) + abs(n.z));
	vec2 p = n.xz;
	if (n.y < 0.0) {
		p = (1.0 - abs(p.yx)) * vec2(p.x >= 0.0 ? 1.0 : -1.0, p.y >= 0.0 ? 1.0 : -1.0);
	}
	return p;
}

void fragment() {
	if (mode == 0) {
		ALBEDO = vc;
	} else if (mode == 1) {
		ALBEDO = vec3(oct_enc(normalize(wn)) * 0.5 + 0.5, leafy);
	} else if (mode == 2) {
		ALBEDO = vec3(clamp(hy / hscale, 0.0, 1.0));
	} else {
		ALBEDO = vec3(0.5, 0.25, 0.75);
	}
}
