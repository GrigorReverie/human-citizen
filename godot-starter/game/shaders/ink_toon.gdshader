// Ink look, part 1: painted toon light.
// Flat faces (normal from screen derivatives), two light bands, soft cool shadows.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec4 albedo : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float emission = 0.0;
uniform float grain = 0.03;      // painted grain on big surfaces

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	// low-frequency paint variation so big plates are not dead flat
	float g = hash(floor(world_pos * 0.9)) * 0.35 + hash(floor(world_pos * 0.3)) * 0.65;
	ALBEDO = albedo.rgb * (1.0 - grain + grain * 2.0 * g);
	ROUGHNESS = 1.0;
	EMISSION = albedo.rgb * emission;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, 0.06, ndl);
	float band = mix(0.62, 1.0, smoothstep(0.42, 0.48, ndl));
	float shadow = smoothstep(0.3, 0.7, ATTENUATION);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR / PI * lit * band * shadow;
}
