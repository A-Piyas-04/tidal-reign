shader_type spatial;
render_mode depth_draw_opaque, cull_back;
// Skin: soft red-shifted terminator, two specular lobes and thin-part glow.
// A cheap stand-in for real subsurface scattering, with no screen-space pass.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : hint_default_white, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float roughness_scale : hint_range(0.0, 2.0) = 1.0;
uniform float scatter : hint_range(0.0, 1.0) = 0.6;
instance uniform float wet : hint_range(0.0, 1.0), instance_index(0) = 0.0;

varying float thin;

void vertex() {
}

void fragment() {
	vec3 base = texture(albedo_map, UV).rgb * tint;
	vec3 surface = texture(surface_map, UV).rgb;
	thin = surface.g;
	float ao = COLOR.r;
	ALBEDO = base * mix(vec3(1.0), vec3(0.95, 0.9, 0.9), wet) * mix(vec3(0.62, 0.42, 0.38), vec3(1.0), ao);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = clamp(surface.r * roughness_scale * mix(1.0, 0.62, wet), 0.08, 1.0);
	SPECULAR = 0.42;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
}

float ggx(float nh, float r) {
	float a = r * r;
	float d = nh * nh * (a * a - 1.0) + 1.0;
	return a * a / (PI * d * d);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 wrap = vec3(0.34, 0.17, 0.12) * scatter;
	vec3 diffuse = clamp((ndl + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0, 1.0);
	// Light bleeding through a shadow edge arrives red.
	vec3 shade = pow(vec3(clamp(ATTENUATION, 0.0, 1.0)), vec3(1.0 - 0.22 * scatter, 1.0, 1.0 + 0.1 * scatter));
	vec3 through = vec3(0.9, 0.22, 0.10) * thin * 0.6 * pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.4)), 0.0, 1.0), 3.0) * 0.8;
	DIFFUSE_LIGHT += (diffuse * shade + through * ATTENUATION) * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float vh = clamp(dot(VIEW, h), 0.0, 1.0);
	float nl = clamp(ndl, 0.0, 1.0);
	float nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0);
	float k = (ROUGHNESS + 1.0) * (ROUGHNESS + 1.0) / 8.0;
	float vis = 1.0 / (4.0 * (nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	float f = 0.03 + 0.97 * pow(1.0 - vh, 5.0);
	float lobes = mix(ggx(nh, ROUGHNESS), ggx(nh, ROUGHNESS * 0.55), 0.22);
	SPECULAR_LIGHT += vec3(lobes * vis * f * nl) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
