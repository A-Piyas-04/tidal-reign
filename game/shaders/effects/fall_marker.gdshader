shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A mark on the sea floor where wreckage will land: a ring at the edge of the danger
// and one that closes in on the middle as it falls.

uniform vec3 color : source_color = vec3(1.0, 0.4, 0.16);
uniform float energy = 2.0;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
// 0 when the warning starts, 1 at the moment it lands.
instance uniform float age = 0.0;

void fragment() {
	vec2 place = UV * 2.0 - 1.0;
	float out_from = length(place) * 1.18;
	float angle = atan(place.y, place.x);
	float silt = texture(noise_texture, place * 0.35 + TIME * 0.02).b;
	float edge = exp(-pow((out_from - 1.0) / 0.035, 2.0));
	float ticks = step(0.35, fract(angle * 2.546 + TIME * 0.25));
	float closing = exp(-pow((out_from - mix(1.0, 0.05, age)) / 0.05, 2.0));
	float fill = smoothstep(1.0, 0.2, out_from) * (0.10 + 0.4 * age * age);
	float urgency = 0.75 + 0.25 * sin(TIME * mix(9.0, 34.0, age));
	ALBEDO = color * energy * (edge * mix(0.5, 1.0, ticks) + closing * 0.9 + fill * (0.5 + silt)) * urgency * smoothstep(1.18, 1.05, out_from) * smoothstep(0.0, 0.08, age);
}
