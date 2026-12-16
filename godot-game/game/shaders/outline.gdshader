// Thin lines: one even, dark-warm line on silhouettes and sharp creases (locked look: painted + thin lines).
// Full-screen pass on the camera, reads the depth buffer, works with the orthographic game camera.
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 ink : source_color = vec4(0.17, 0.12, 0.09, 1.0);
uniform float width = 1.0;          // pixels
uniform float strength = 0.75;
uniform float crease = 0.9;         // lower = more crease lines
global uniform vec4 indoor_min;     // the shown ship interior (interior.gd): its deck pictures are painted with their
global uniform vec4 indoor_max;     // own lines and carry a per-pixel depth map, so no extra lines inside that box

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

vec3 view_pos(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}

void fragment() {
	vec2 px = width / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 c = view_pos(uv, INV_PROJECTION_MATRIX);
	vec3 l = view_pos(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 r = view_pos(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 d = view_pos(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 u = view_pos(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float pix = abs(r.x - c.x) + 1e-4;                // metres per pixel (orthographic: constant)
	float lap = abs(l.z + r.z - 2.0 * c.z) + abs(u.z + d.z - 2.0 * c.z);
	float e = lap / pix;
	float edge = smoothstep(crease, crease * 2.0, e);
	// wide zoom (more than ~1 m a pixel): a height step of a few metres is ground, not a silhouette (the streamed ground meeting the
	// baked far land drew a thin dark line along every chunk edge), so only real steps get a line
	float min_lap = 9.0 * smoothstep(1.0, 3.0, pix);
	edge *= smoothstep(min_lap, min_lap * 1.6 + 1e-3, lap);
	// far sky never gets lines
	edge *= step(-c.z, 3000.0);
	if (indoor_min.w > 0.5) {
		vec3 wp = (INV_VIEW_MATRIX * vec4(c, 1.0)).xyz;
		if (all(greaterThan(wp, indoor_min.xyz)) && all(lessThan(wp, indoor_max.xyz))) {
			edge = 0.0;
		}
	}
	ALBEDO = ink.rgb;
	ALPHA = edge * strength;
}
