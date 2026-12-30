shader_type canvas_item;
// Edge tint when hurt, strongest towards the source of the hit.
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float low_health : hint_range(0.0, 1.0) = 0.0;
uniform vec2 direction = vec2(0.0);
uniform vec4 tint : source_color = vec4(0.75, 0.08, 0.12, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = smoothstep(0.62, 1.35, length(p * vec2(0.95, 1.05)));
	float side = 0.45 + 0.55 * clamp(dot(normalize(p + vec2(0.0001)), direction) + (1.0 - length(direction)), 0.0, 1.0);
	float beat = 0.5 + 0.5 * sin(TIME * 5.0);
	COLOR = vec4(tint.rgb, edge * clamp(strength * side + low_health * (0.22 + 0.14 * beat), 0.0, 0.8));
}
