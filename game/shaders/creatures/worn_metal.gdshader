shader_type spatial;
// Painted machinery that has lived in salt water: chipped paint, streaks of
// rust and grime, scratches down to bare metal.

uniform vec3 paint : source_color = vec3(0.6, 0.63, 0.66);
uniform vec3 bare : source_color = vec3(0.34, 0.35, 0.37);
uniform vec3 rust : source_color = vec3(0.2, 0.075, 0.03);
uniform float metallic_paint = 0.25;
uniform float wear : hint_range(0.0, 1.0) = 0.45;
uniform float detail_scale = 1.6;
uniform sampler2D detail : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 rest_position;
varying vec3 rest_normal;

void vertex() {
	rest_position = VERTEX;
	rest_normal = NORMAL;
}

vec3 wrap(vec3 p, vec3 weights) {
	return texture(detail, p.zy).rgb * weights.x + texture(detail, p.xz).rgb * weights.y + texture(detail, p.xy).rgb * weights.z;
}

void fragment() {
	vec3 weights = pow(abs(normalize(rest_normal)), vec3(5.0));
	weights /= weights.x + weights.y + weights.z;
	vec3 p = rest_position * detail_scale;
	vec3 close_up = wrap(p, weights);
	float broad = wrap(p * 0.31 + 0.4, weights).r;
	// Rain and salt run downwards, so stretch one sample vertically.
	float streak = texture(detail, vec2((p.x + p.z) * 1.7, p.y * 0.16)).r;

	float chips = smoothstep(0.62 - wear * 0.22, 0.66 - wear * 0.2, close_up.r * 0.6 + broad * 0.5);
	chips = max(chips, close_up.b * 0.9);
	float grime = smoothstep(0.42, 0.85, streak * 0.7 + broad * 0.45) * (0.35 + wear * 0.6);
	float rusty = chips * smoothstep(0.5, 0.75, broad) * wear * 1.6;

	vec3 color = mix(paint * mix(0.86, 1.06, close_up.r), bare, chips);
	color = mix(color, rust, clamp(rusty, 0.0, 0.85));
	color *= 1.0 - grime * 0.55;
	ALBEDO = color;
	METALLIC = mix(metallic_paint, 0.85, chips * (1.0 - clamp(rusty, 0.0, 1.0)));
	ROUGHNESS = clamp(mix(0.42, 0.34, chips) + grime * 0.35 + rusty * 0.4, 0.2, 1.0);
}
