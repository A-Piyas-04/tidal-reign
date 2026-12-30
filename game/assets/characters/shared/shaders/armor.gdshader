shader_type spatial;
render_mode cull_back;
// Painted hard surface: worn edges show metal, recesses hold grime.
// Vertex colour: r occlusion, g edge wear.

uniform vec3 paint_color : source_color = vec3(0.115, 0.125, 0.14);
uniform vec3 metal_color : source_color = vec3(0.50, 0.51, 0.53);
uniform vec3 grime_color : source_color = vec3(0.045, 0.043, 0.04);
uniform vec3 flash_color : source_color = vec3(1.0, 0.62, 0.30);
uniform sampler2D detail_map : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float paint_roughness : hint_range(0.0, 1.0) = 0.56;
uniform float wear : hint_range(0.0, 2.0) = 1.0;
instance uniform float wet : hint_range(0.0, 1.0), instance_index(0) = 0.0;
instance uniform float flash : hint_range(0.0, 1.0), instance_index(3) = 0.0;

void fragment() {
	// r scratches, g soft blotches, b fine grain
	vec3 d = texture(detail_map, UV).rgb;
	float ao = COLOR.r;
	float worn = smoothstep(0.62, 0.80, COLOR.g * 0.62 + d.r * 0.34 * wear + (d.g - 0.5) * 0.25);
	worn = max(worn, smoothstep(0.86, 0.97, d.r) * 0.35 * wear);
	float grime = clamp((1.0 - ao) * 1.3 + (d.g - 0.62) * 0.8, 0.0, 1.0) * 0.6;
	vec3 base = paint_color * mix(0.82, 1.16, d.g) * mix(0.94, 1.06, d.b);
	base = mix(base, grime_color, grime);
	ALBEDO = mix(base, metal_color, worn) * mix(0.6, 1.0, ao) * mix(1.0, 0.7, wet);
	METALLIC = max(metal, worn * 0.85);
	ROUGHNESS = clamp(mix(paint_roughness + (d.g - 0.5) * 0.22 + grime * 0.2, 0.36, worn), 0.05, 1.0) * mix(1.0, 0.45, wet);
	SPECULAR = 0.45;
	NORMAL_MAP = texture(detail_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	EMISSION = flash_color * flash * 0.2;
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
}
