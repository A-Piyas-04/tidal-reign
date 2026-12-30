shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// A ring of foam and ripple that spreads over a surface. age runs from 0 to 1.

uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform vec3 ring_color : source_color = vec3(0.88, 0.96, 0.98);
uniform float glow = 0.0;
uniform float start_radius : hint_range(0.0, 1.0) = 0.15;
uniform float thickness : hint_range(0.0, 1.0) = 0.22;
uniform float centre_foam : hint_range(0.0, 1.0) = 0.5;
instance uniform float age = 0.0;

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float from_centre = length(offset);
	float eased = 1.0 - (1.0 - age) * (1.0 - age);
	float radius = mix(start_radius, 0.88, eased);
	float width = thickness * (0.6 + age * 0.6);
	vec3 lace = texture(foam_texture, offset * 0.42 / (0.55 + age * 0.5) + 0.31).rgb;
	// Water never spreads as a clean circle: the ring wanders and has gaps.
	float turn = atan(offset.y, offset.x);
	float wander = sin(turn * 2.0 + 1.3) * 0.5 + sin(turn * 3.0 + 4.1) * 0.35 + sin(turn * 7.0 + 0.7) * 0.2;
	radius *= 1.0 + 0.09 * wander;
	width *= 0.85 + 0.5 * sin(turn * 3.0 + 2.2) * sin(turn * 5.0 + 0.4);
	float band = smoothstep(radius - width, radius - width * 0.15, from_centre) * smoothstep(radius + width * 0.25, radius, from_centre);
	float inside = (1.0 - smoothstep(radius * 0.4, radius, from_centre)) * centre_foam;
	float amount = clamp(band + inside, 0.0, 1.0) * (1.0 - age);
	float foam = smoothstep(1.0 - amount, 1.5 - amount, lace.r * 0.8 + lace.g * 0.35 + amount * 0.35);
	ALBEDO = ring_color;
	EMISSION = ring_color * glow * (band + 0.2);
	ROUGHNESS = 0.6;
	ALPHA = clamp(foam + band * band * 0.25 * (1.0 - age) * lace.g * 1.5, 0.0, 1.0) * smoothstep(1.0, 0.75, age) * step(from_centre, 1.0);
}
