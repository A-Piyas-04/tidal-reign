shader_type spatial;
render_mode fog_disabled, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, specular_disabled, vertex_lighting;
// Lays the foam of a vortex over whatever solid ground lies round the hero. The mesh
// is a flat box; the ground is found again from the depth of the picture.

#include "vortex_floor.gdshaderinc"
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	// Lit at the corners of the box as level ground: one light for the whole floor costs little.
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(raw, 1e-7), 1.0);
	vec3 at = seen.xyz / seen.w;
	vec3 offset = (INV_VIEW_MATRIX * vec4(at, 1.0)).xyz - NODE_POSITION_WORLD;
	if (raw <= 0.0 || dot(offset.xz, offset.xz) > 170.0) {
		discard;
	}
	vec3 slope = normalize(cross(dFdy(at), dFdx(at)));
	float level = abs(dot(slope, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz));
	vec2 edge = rim_at(around_of(offset.xz));
	float ground = edge.y * clamp(length(offset.xz) / max(edge.x, 0.5), 0.0, 1.0);
	float close = smoothstep(1.3, 0.5, abs(offset.y - ground)) * smoothstep(0.45, 0.75, level);
	if (close <= 0.0) {
		discard;
	}
	vec3 albedo;
	vec3 emission;
	float roughness;
	float alpha;
	vortex_floor(offset.xz, albedo, emission, roughness, alpha);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	ALPHA = alpha * close * (1.0 - submerged);
}
