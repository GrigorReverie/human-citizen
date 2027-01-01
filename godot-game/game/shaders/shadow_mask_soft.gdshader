// Still shadows, round 17: the baked mask softened once, right after each bake (never per frame), so the edge of a
// big shadow reads as one clean line with a little softness instead of the buffer's cell stair. Small radius:
// bush and rock shadows stay crisp.
shader_type canvas_item;
render_mode blend_disabled;

uniform sampler2D src : filter_linear, repeat_disable;
uniform float walls_on = 0.0;
uniform float radius = 1.0;      // texels
uniform float all4 = 0.0;        // 1 = the lamps' picture: four of them, softened alike

void fragment() {
	if (all4 > 0.5) {
		vec2 q = 0.5 / vec2(textureSize(src, 0));
		COLOR = texture(src, UV) * 0.36 + (texture(src, UV + q) + texture(src, UV - q) + texture(src, UV + vec2(q.x, -q.y)) + texture(src, UV + vec2(-q.x, q.y))) * 0.16;
	} else {
	vec2 px = radius * 0.75 / vec2(textureSize(src, 0));
	float c = texture(src, UV).r * 0.36;
	c += (texture(src, UV + vec2(px.x, px.y)).r + texture(src, UV + vec2(-px.x, px.y)).r
		+ texture(src, UV + vec2(px.x, -px.y)).r + texture(src, UV + vec2(-px.x, -px.y)).r) * 0.16;
	COLOR = vec4(c, c, c, 1.0);
	if (walls_on > 0.5) {
		COLOR = vec4(c, texture(src, UV).gba);      // (the walls' shade heights go through as they are)
	}
	}
}
