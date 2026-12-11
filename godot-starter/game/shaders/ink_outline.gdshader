// Ink look, part 2: one thin even outline on every silhouette and sharp crease.
// A full-screen pass that reads the depth buffer, rebuilds positions and marks
// pixels where the surface jumps (silhouette) or bends (crease).
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 ink : source_color = vec4(0.09, 0.085, 0.08, 1.0);
uniform float width = 1.0;          // pixels
uniform float strength = 0.9;
uniform float crease = 0.35;        // lower = more crease lines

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
	// size of one pixel in metres at this depth
	float dist = max(length(c), 0.001);
	float pix = max(length(r - c), 1e-4);
	pix = min(pix, length(l - c) + 1e-4);
	float pix_y = min(length(u - c), length(d - c)) + 1e-4;
	pix = min(pix, pix_y);
	vec3 lap = (l + r + u + d) - 4.0 * c;
	float e = length(lap) / (pix + dist * 0.0015);
	float edge = smoothstep(crease, crease * 2.2, e);
	// fade out on the far sky
	edge *= step(dist, 3000.0);
	ALBEDO = ink.rgb;
	ALPHA = edge * strength;
}
