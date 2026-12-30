shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A quad that faces the camera: a white-hot heart in a coloured glow, with rings of
// sound running outwards.

uniform vec3 color : source_color = vec3(1.0, 0.34, 0.42);
uniform vec3 heart : source_color = vec3(1.0, 0.9, 0.86);
uniform float energy = 2.4;
uniform float heart_size = 0.16;
uniform float ring_strength = 0.35;
uniform float ring_speed = 1.5;
uniform float flicker_speed = 17.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float out_from = length(UV * 2.0 - 1.0);
	float edge = smoothstep(1.0, 0.55, out_from);
	float flicker = 0.88 + 0.12 * sin(TIME * flicker_speed) * sin(TIME * flicker_speed * 0.37);
	float glow = exp(-out_from * 5.5) * 0.9;
	float middle = smoothstep(heart_size, heart_size * 0.35, out_from);
	float travel = fract(out_from * 2.2 - TIME * ring_speed);
	float rings = pow(1.0 - abs(travel * 2.0 - 1.0), 10.0) * exp(-out_from * 2.2) * ring_strength;
	ALBEDO = (color * (glow + rings) + heart * middle * 1.6) * energy * flicker * edge;
}
