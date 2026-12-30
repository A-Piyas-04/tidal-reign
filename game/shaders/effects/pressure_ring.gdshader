shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A pulse of pressure in deep water: soft light with a sharp front, racing outwards
// on a quad that faces the camera.

uniform vec3 color : source_color = vec3(1.0, 0.34, 0.42);
uniform float energy = 1.6;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
instance uniform float age = 0.0;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 place = UV * 2.0 - 1.0;
	float angle = atan(place.y, place.x);
	float ragged = texture(noise_texture, vec2(angle * 0.32, age * 0.4)).b - 0.5;
	float radius = 0.08 + 0.84 * (1.0 - pow(1.0 - age, 3.0));
	float gap = radius + ragged * 0.07 - length(place);
	float front = exp(-pow(gap / 0.018, 2.0));
	float tail = gap > 0.0 ? exp(-gap * 8.0) * 0.22 : 0.0;
	float fade = pow(1.0 - age, 1.6) * smoothstep(1.0, 0.9, length(place));
	ALBEDO = color * energy * (front * (0.6 + ragged) + tail) * fade;
}
