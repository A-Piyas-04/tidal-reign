shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, vertex_lighting;
// The foam of a vortex on the sea, riding on its waves. The mesh is a flat disc of
// radius 1; WaterRegion.share_waves copies the waves into it.

#include "res://shaders/water/water_common.gdshaderinc"
#include "vortex_floor.gdshaderinc"
uniform float radius = 12.5;
varying vec2 offset;

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 at = middle + vec3(VERTEX.x, 0.0, VERTEX.z) * radius;
	offset = VERTEX.xz * radius;
	for (int i = 0; i < wave_count; i++) {
		at.y += wave_shape(waves[i], at.xz).x;
	}
	float side = CAMERA_POSITION_WORLD.y < at.y ? -1.0 : 1.0;
	at.y += side * 0.06;
	at = mix(at, CAMERA_POSITION_WORLD, 0.01);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 albedo;
	vec3 emission;
	float roughness;
	float alpha;
	vortex_floor(offset, albedo, emission, roughness, alpha);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	ALPHA = alpha;
}
