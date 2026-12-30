shader_type spatial;
render_mode cull_back;
// Brushed silver. UV is in metres: x along the grain, y across it.

uniform vec3 metal_color : source_color = vec3(0.86, 0.88, 0.92);
uniform sampler2D brushed : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D brushed_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 tiling = vec2(4.0, 22.0);
uniform float base_roughness : hint_range(0.0, 1.0) = 0.42;
uniform float grain : hint_range(0.0, 1.0) = 0.55;
uniform float metallic : hint_range(0.0, 1.0) = 0.92;

void fragment() {
	vec2 uv = UV * tiling;
	vec2 streak = texture(brushed, uv).rg;
	float ao = COLOR.r;
	ALBEDO = metal_color * mix(0.80, 1.04, streak.x) * mix(0.35, 1.0, ao);
	METALLIC = metallic;
	// Narrower highlights than this flash as single hot pixels and feed the bloom.
	ROUGHNESS = clamp(base_roughness + (streak.x - 0.5) * 0.22 + (streak.y - 0.5) * 0.12, 0.34, 1.0);
	NORMAL_MAP = texture(brushed_normal, uv).rgb;
	NORMAL_MAP_DEPTH = grain;
	ANISOTROPY = 0.45;
	AO = ao;
	AO_LIGHT_AFFECT = 0.4;
}
