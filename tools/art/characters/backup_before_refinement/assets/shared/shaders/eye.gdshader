shader_type spatial;
render_mode cull_back;
// Wet eyeball with lit iris and lid shadow from vertex occlusion.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform float iris_light = 0.035;

void fragment() {
	vec3 c = texture(albedo_map, UV).rgb;
	float iris = smoothstep(0.04, 0.2, c.b - c.r);
	float ao = COLOR.r;
	ALBEDO = c * mix(0.35, 1.0, ao);
	EMISSION = c * iris * iris_light * ao;
	ROUGHNESS = 0.06;
	SPECULAR = 0.6;
	// A fixed catchlight keeps the eyes alive in any lighting.
	vec3 mirror = reflect(-VIEW, NORMAL);
	EMISSION += vec3(0.9, 0.95, 1.0) * smoothstep(0.965, 0.985, dot(mirror, normalize(vec3(-0.42, 0.58, 0.70)))) * 0.8 * ao;
	AO = ao;
	AO_LIGHT_AFFECT = 0.7;
}
