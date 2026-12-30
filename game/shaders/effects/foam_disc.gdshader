shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Foam dragged round a whirlpool, on a flat square. Turns faster near the middle.

uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform vec3 foam_color : source_color = vec3(0.84, 0.95, 0.98);
uniform vec3 power_color : source_color = vec3(0.05, 0.75, 1.0);
uniform float spin = 1.5;
uniform float pull = 0.5;
uniform float glow = 0.5;
instance uniform float amount : hint_range(0.0, 1.0) = 1.0;

// Two copies of the texture, each wound up for a while and swapped while invisible.
vec3 wound(vec2 offset, float from_centre, float phase) {
	float age = fract(TIME * 0.45 + phase);
	float turn = -(age + 0.4) * spin / (0.18 + from_centre) - TIME * 0.7;
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * offset;
	return texture(foam_texture, at * (0.9 + age * pull) + phase).rgb * (1.0 - abs(age * 2.0 - 1.0));
}

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float from_centre = length(offset);
	vec3 lace = wound(offset, from_centre, 0.0) + wound(offset, from_centre, 0.5);
	float angle = atan(offset.y, offset.x);
	float arm = 0.5 + 0.5 * sin(angle * 3.0 + log(from_centre + 0.05) * 5.0 + TIME * 4.5);
	float edge = smoothstep(1.0, 0.55, from_centre);
	float cover = smoothstep(0.42, 0.8, lace.r * 0.75 + lace.g * 0.3 + arm * 0.32 + (1.0 - from_centre) * 0.22) * edge * amount;
	ALBEDO = foam_color;
	EMISSION = power_color * glow * (arm * 0.5 + (1.0 - from_centre)) * edge;
	ROUGHNESS = 0.6;
	ALPHA = clamp(cover * 0.8 + edge * (1.0 - from_centre) * 0.15 * amount, 0.0, 1.0);
}
