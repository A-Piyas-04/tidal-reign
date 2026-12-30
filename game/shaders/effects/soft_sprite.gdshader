shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap, vertex_lighting;
// Spray, smoke, bubbles and dust. Fades where it meets a surface.

#include "sprite_vertex.gdshaderinc"
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float soft_distance = 0.35;
// How much of its own colour it shows without light. Fire and glow use more.
uniform float self_light = 0.1;
// Fades it in over these distances from the eye, for spray that must not hide the hero.
uniform vec2 near_fade = vec2(0.1, 0.5);
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	turn = INSTANCE_CUSTOM.x;
	MODELVIEW_MATRIX = face_camera(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, turn);
	// Lit once per corner: a puff has no surface to shade, and big ones overlap.
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.8, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.6));
	vec2 first;
	vec2 second;
	float blend;
	pick_frame(UV, INSTANCE_CUSTOM, first, second, blend);
	frame_a = first;
	frame_b = second;
	frame_mix = blend;
}

void fragment() {
	vec4 color = mix(texture(albedo_texture, frame_a), texture(albedo_texture, frame_b), frame_mix) * COLOR;
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	float behind = INV_PROJECTION_MATRIX[3][2] / (INV_PROJECTION_MATRIX[2][3] * raw + INV_PROJECTION_MATRIX[3][3]);
	float gap = raw > 0.0 ? VERTEX.z - behind : 100.0;
	ALBEDO = color.rgb;
	EMISSION = color.rgb * self_light;
	ROUGHNESS = 1.0;
	ALPHA = color.a * clamp(gap / soft_distance, 0.0, 1.0) * smoothstep(near_fade.x, near_fade.y, -VERTEX.z) * foot_fade(frame_a);
}
