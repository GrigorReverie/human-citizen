// Height pass for the MOVER buffer (shadow tier 3, 2026-12-14): a moving ship's own small height map. Heights are
// written relative to the mover's base height (hfm_z.x), so the picture stays the same while she climbs, drops,
// slides or turns (the cameras turn with her); it is redrawn only when her shape changes (pods, gear, pitch, roll).
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

global uniform vec4 hfm_z;      // base y (m), z0 rel, z1 rel, on
varying float h;

void vertex() {
	h = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - hfm_z.x;
}

void fragment() {
	float v = clamp((h - hfm_z.y) / (hfm_z.z - hfm_z.y), 0.0, 1.0) * 65535.0;
	v = max(v, 1.0);
	float hi = floor(v / 256.0);
	float lo = v - hi * 256.0;
	ALBEDO = vec3(hi / 255.0, lo / 255.0, 0.0);
}
