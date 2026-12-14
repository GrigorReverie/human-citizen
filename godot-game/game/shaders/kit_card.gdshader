// Painted plant cards (performance round 1, 2026-12-13): when a plant is small on screen it is drawn as one card
// baked from the same kit mesh at the game's own 45 degree camera (tools/bake_cards.gd, 8 turns), lit live with the
// same painted light as the mesh (kit_shade): paint + normal + height per texel, so sun, shadows and rain still work.
// One card MultiMesh per 32 m chunk holds every plant in it; the pixel rule picks per plant group which one shows
// (foliage.gd decides the meshes, this shader the cards, from the same numbers).
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords, depth_draw_always, blend_mix;
#define KIT_PLANT

#include "res://shaders/kit_shade.gdshaderinc"

uniform sampler2D card_paint : filter_linear_mipmap, repeat_disable;
uniform sampler2D card_form : filter_linear_mipmap, repeat_disable;
uniform vec4 cards[64];          // per plant: cell size (m), cell centre right / up of the base (m), height scale (m)
uniform vec3 grid = vec3(16.0, 21.0, 80.0);   // columns, rows, cell pixels
uniform float sway = 0.16;
uniform float chunk = 32.0;
global uniform vec4 lod_px;      // render pixels per metre, card below (px), melt below (px), on
global uniform vec4 lod_near;    // chunks kept as full meshes round the captain: x0, z0, x1, z1

varying flat vec3 base;
varying flat vec2 sc_lift;      // scale, crown lift
varying flat float hs;
varying vec3 wq;
varying vec2 uvc;
varying flat float lod;

void vertex() {
	vec3 b = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	vec4 cd = INSTANCE_CUSTOM;
	int cell = int(cd.r + 0.5);
	vec4 ci = cards[cell / 8];
	float px = cd.g * lod_px.x;
	vec2 ch = floor(b.xz / chunk);
	bool near = cd.b > 0.5 && ch.x >= lod_near.x && ch.x <= lod_near.z && ch.y >= lod_near.y && ch.y <= lod_near.w;
	bool show = lod_px.w > 0.5 && px < lod_px.y && px >= lod_px.z && !near;
	vec3 R = normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 U = normalize(INV_VIEW_MATRIX[1].xyz);
	vec3 centre = b + (R * ci.y + U * ci.z) * s;
	vec2 c = UV - 0.5;
	vec3 w = centre + (R * c.x - U * c.y) * ci.x * s;
	// wind: the same travelling gusts as the meshes; a card leans as one piece from its base
	float h = max(w.y - b.y, 0.0);
	vec2 d = wind_vec.xy;
	float ph = b.x * 0.37 + b.z * 0.53;
	float gust = 0.5 + 0.5 * sin(dot(b.xz, d) * 0.07 - wind_vec.w * 1.4 + sin(ph) * 0.7);
	float amt = wind_vec.z * (0.4 + 0.6 * gust);
	float osc = sin(wind_vec.w * 2.3 + ph) * 0.6 + sin(wind_vec.w * 3.9 + ph * 1.7) * 0.4;
	float lean = (amt * amt + amt * 0.42 * osc + 0.012 * sin(TIME * 0.9 + ph)) * sway * pow(h * 0.7, 1.5);
	w.xz += d * lean;
	if (!show) {
		w = b;
	}
	VERTEX = w;
	base = b;
	sc_lift = vec2(s, cd.a);
	hs = ci.w;
	wq = w;
	vec2 cxy = vec2(float(cell % int(grid.x)), float(cell / int(grid.x)));
	vec2 inset = UV * (1.0 - 2.0 / grid.z) + 1.0 / grid.z;
	uvc = (cxy + inset) / grid.xy;
	// one mip sharper than the screen size: keeps the crisp leaf edges the meshes have
	lod = clamp(log2(grid.z / max(ci.x * s * lod_px.x, 1.0)) - 1.0, 0.0, 3.0);
}

vec3 oct_dec(vec2 p) {
	vec3 n = vec3(p.x, 1.0 - abs(p.x) - abs(p.y), p.y);
	if (n.y < 0.0) {
		n.xz = (1.0 - abs(n.zx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.z >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(n);
}

void fragment() {
	vec4 pa = textureLod(card_paint, uvc, lod);
	if (pa.a < 0.5) {
		discard;
	}
	vec4 fo = textureLod(card_form, uvc, lod);
	vec3 n = oct_dec(fo.rg * 2.0 - 1.0);
	// the real leaf behind this texel: walk along the view ray to the baked height
	vec3 F = -normalize(INV_VIEW_MATRIX[2].xyz);
	float hh = fo.a * hs * sc_lift.x;
	vec3 p = wq + F * ((base.y + hh - wq.y) / min(F.y, -0.05));
	ALBEDO = kit_light(pa.rgb, n, p, fo.b, sc_lift.y, false, true, FRAGCOORD.xy, INV_VIEW_MATRIX, 0.0);
	ALPHA = 1.0;
}
