shader_type spatial;
render_mode cull_back;
// Woven or leathery navy cloth with welted seams and a soft grazing sheen.

uniform vec3 base_color : source_color = vec3(0.075, 0.135, 0.31);
uniform vec3 deep_color : source_color = vec3(0.045, 0.085, 0.21);
uniform vec3 seam_color : source_color = vec3(0.17, 0.29, 0.53);
uniform vec3 sheen_color : source_color = vec3(0.30, 0.48, 0.85);
uniform float sheen : hint_range(0.0, 1.0) = 0.35;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_height : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float weave_tiling = 30.0;
/// 1 when vertex green holds the stretch of the cloth.
uniform float even_weave : hint_range(0.0, 1.0) = 0.0;
uniform float weave_strength : hint_range(0.0, 2.0) = 0.8;
uniform float seam_strength : hint_range(0.0, 1.0) = 0.5;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.5;
uniform float specular : hint_range(0.0, 1.0) = 0.5;
instance uniform float wet : hint_range(0.0, 1.0), instance_index(0) = 0.0;

void fragment() {
	vec3 mask = texture(mask_map, UV).rgb;
	float ao = COLOR.r * mix(0.35, 1.0, mask.r);
	// Vertex green tells how far the cloth is stretched on its map; the weave keeps one size.
	float finer = (1.0 - COLOR.g) * 2.0 * even_weave;
	float step_a = exp2(floor(finer));
	float blend = smoothstep(0.2, 0.8, fract(finer));
	vec2 tile = UV * weave_tiling * step_a;
	float height = mix(texture(weave_height, tile).r, texture(weave_height, tile * 2.0).r, blend);
	vec3 base = mix(deep_color, base_color, clamp(mask.b * 0.75 + 0.25 * height, 0.0, 1.0));
	base = mix(base, seam_color, mask.g * seam_strength);
	ALBEDO = base * mix(0.55, 1.0, height) * mix(1.0, 0.6, wet) * mix(0.55, 1.0, ao);
	vec2 n = texture(normal_map, UV).rg * 2.0 - 1.0;
	vec2 d = (mix(texture(weave_normal, tile).rg, texture(weave_normal, tile * 2.0).rg, blend) * 2.0 - 1.0) * weave_strength;
	NORMAL_MAP = vec3((n + d) * 0.5 + 0.5, 1.0);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ROUGHNESS = clamp(base_roughness + (1.0 - height) * 0.18 - mask.g * 0.12, 0.05, 1.0) * mix(1.0, 0.5, wet);
	SPECULAR = specular;
	EMISSION = sheen_color * sheen * pow(1.0 - facing, 4.0) * 0.05 * ao;
	RIM = sheen;
	RIM_TINT = 0.6;
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
}
