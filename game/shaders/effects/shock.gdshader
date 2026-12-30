shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// A pressure wave: a thin shell of bent light, on a quad that faces the camera.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 tint : source_color = vec3(0.6, 0.95, 1.0);
uniform float strength = 0.05;
uniform float glow = 0.4;
// The screen texture holds no water, so a wide ring over the sea must cover less.
uniform float cover = 3.0;
instance uniform float age = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float from_centre = length(offset);
	float radius = 0.1 + 0.82 * (1.0 - pow(1.0 - age, 3.0));
	float shell = exp(-pow((from_centre - radius) / 0.075, 2.0));
	float fade = (1.0 - age) * (1.0 - age) * smoothstep(1.0, 0.9, from_centre);
	vec2 push = normalize(offset + 0.0001) * vec2(1.0, -1.0) * shell * strength * fade;
	ALBEDO = textureLod(screen_texture, SCREEN_UV - push, 0.0).rgb + tint * shell * fade * glow;
	ALPHA = clamp(shell * cover * fade, 0.0, 1.0);
}
