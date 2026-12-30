shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A soft column of light that fades at its edges and ends.

uniform vec4 color : source_color = vec4(0.3, 0.95, 1.0, 1.0);
uniform float strength = 1.5;
uniform float pulse_speed = 1.2;

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	float height = 1.0 - UV.y * 2.0;
	float fade = smoothstep(0.0, 0.03, UV.y) * smoothstep(1.0, 0.75, 1.0 - UV.y);
	float pulse = 0.8 + 0.2 * sin(TIME * pulse_speed * 6.283 + height * 9.0);
	ALBEDO = color.rgb * strength * pulse;
	ALPHA = edge * fade * color.a;
}
