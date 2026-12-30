shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled;
// Water particles. The texture holds a surface direction and coverage.

#include "liquid.gdshaderinc"
#include "sprite_vertex.gdshaderinc"
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D shape_texture : filter_linear_mipmap, repeat_disable;

void vertex() {
	turn = INSTANCE_CUSTOM.x;
	MODELVIEW_MATRIX = face_camera(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, turn);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	vec2 first;
	vec2 second;
	float blend;
	pick_frame(UV, INSTANCE_CUSTOM, first, second, blend);
	frame_a = first;
	frame_b = second;
	frame_mix = blend;
}

void fragment() {
	vec4 shape = mix(texture(shape_texture, frame_a), texture(shape_texture, frame_b), frame_mix);
	vec3 direction = shape.rgb * 2.0 - 1.0;
	float angle = facing_mode == 1 ? turn : 0.0;
	direction.xy = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * direction.xy;
	direction = normalize(vec3(direction.xy, max(direction.z, 0.05)));
	NORMAL = direction;
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(direction, VIEW, SCREEN_UV, direction.z, churn * (1.3 - direction.z * 0.6) * COLOR.r, albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	// Froth lets light through from behind.
	BACKLIGHT = albedo * 0.75;
	SPECULAR = 0.6;
	ALPHA = smoothstep(0.08, 0.6, shape.a) * COLOR.a * foot_fade(frame_a) * smoothstep(0.35, 1.3, -VERTEX.z);
	// Melt into the surface it stands on.
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	float behind = INV_PROJECTION_MATRIX[3][2] / (INV_PROJECTION_MATRIX[2][3] * raw + INV_PROJECTION_MATRIX[3][3]);
	ALPHA *= raw > 0.0 ? clamp((VERTEX.z - behind) / 0.12, 0.0, 1.0) : 1.0;
}
