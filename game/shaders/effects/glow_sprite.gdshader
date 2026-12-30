shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Sparks, flashes and charged motes.

#include "sprite_vertex.gdshaderinc"
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float energy = 3.0;
uniform vec3 tint : source_color = vec3(1.0);

void vertex() {
	turn = INSTANCE_CUSTOM.x;
	MODELVIEW_MATRIX = face_camera(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, turn);
	vec2 first;
	vec2 second;
	float blend;
	pick_frame(UV, INSTANCE_CUSTOM, first, second, blend);
	frame_a = first;
	frame_b = second;
	frame_mix = blend;
}

void fragment() {
	vec4 color = texture(albedo_texture, frame_a) * COLOR;
	ALBEDO = color.rgb * tint * energy * color.a;
}
