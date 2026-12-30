shader_type spatial;
// Cliffs, reef rock and ruins. Textures follow world position, so pieces can be
// turned, scaled and overlapped without visible seams. Something can gather on
// top (sand, moss, silt), and a dark wet band with weed marks the waterline.
// Vertex colour red is baked shading.

#include "triplanar.gdshaderinc"

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rock_scale = 0.25;
uniform vec3 rock_tint : source_color = vec3(1.0);
uniform float rock_saturation = 1.0;
uniform float normal_strength = 1.0;
uniform float roughness_low = 0.6;
uniform float roughness_high = 0.95;

group_uniforms top;
uniform sampler2D top_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float top_scale = 0.3;
uniform vec3 top_tint : source_color = vec3(1.0);
// How flat a face must be to gather the top layer: 1 is level ground only.
uniform float top_start : hint_range(-1.0, 1.0) = 0.62;
uniform float top_amount : hint_range(0.0, 1.0) = 1.0;
// Keeps the top layer out of the sea when it is grass.
uniform float top_minimum_height = -1000.0;

group_uniforms water;
uniform float water_height = 0.0;
uniform float wet_reach = 0.9;
uniform float weed_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 weed_color : source_color = vec3(0.10, 0.13, 0.05);

group_uniforms growth;
// Patches of living colour, for the reef.
uniform float growth_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 growth_color_a : source_color = vec3(0.55, 0.16, 0.24);
uniform vec3 growth_color_b : source_color = vec3(0.62, 0.42, 0.14);
uniform sampler2D noise_texture : filter_linear_mipmap_anisotropic, repeat_enable;

group_uniforms heat;
// Vertex colour green glows with this: the throats of vents.
uniform vec3 hot_color : source_color = vec3(1.0, 0.3, 0.07);
uniform float hot_energy = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 normal = normalize(world_normal);
	// Seen through this much water nothing is left of it but the water's own colour.
	float eye_above = CAMERA_POSITION_WORLD.y - water_height;
	float drop = water_height - world_position.y;
	bool is_hidden = eye_above > 1.5 && drop > 2.0 && drop / (drop + eye_above) * length(VERTEX) > 34.0;
	if (is_hidden) {
		ALBEDO = rock_tint * 0.1;
		ROUGHNESS = 1.0;
	} else {
	vec3 weights = triplanar_weights(normal, 5.0);
	vec3 p = world_position * rock_scale;
	vec3 rock = triplanar(rock_albedo, p, weights);
	float far_blend = smoothstep(12.0, 60.0, length(VERTEX));
	if (far_blend > 0.01) {
		// A larger copy takes over far away, so the repeat never shows.
		rock = mix(rock, triplanar(rock_albedo, p * 0.23 + 0.37, weights), far_blend * 0.65);
	}
	float light_and_dark = dot(rock, vec3(0.3, 0.6, 0.1));
	rock = mix(vec3(light_and_dark), rock, rock_saturation) * rock_tint;
	// Broad stains need no triplanar care: height slants the one reading.
	vec3 broad = texture(noise_texture, (world_position.xz + world_position.y * vec2(0.73, 0.41)) * 0.035).rgb;
	rock *= mix(0.72, 1.22, broad.b);
	// Bumps are finer than a pixel in the distance.
	vec3 bent = far_blend < 0.99 ? triplanar_normal(rock_normal, p, weights, normal, normal_strength) : normal;

	float shade = COLOR.r;
	vec3 albedo = rock;
	float roughness = mix(roughness_high, roughness_low, clamp(light_and_dark * 1.4, 0.0, 1.0));

	if (growth_amount > 0.0) {
		vec3 patches = texture(noise_texture, (world_position.xz + world_position.y * vec2(0.73, 0.41)) * 0.16 + 0.2).rgb;
		float a = smoothstep(0.62 - growth_amount * 0.25, 0.72, patches.b);
		float b = smoothstep(0.62 - growth_amount * 0.2, 0.75, 1.0 - broad.b + (patches.g - 0.5) * 0.35);
		albedo = mix(albedo, growth_color_a * (0.45 + light_and_dark * 1.5), a * 0.75);
		albedo = mix(albedo, growth_color_b * (0.45 + light_and_dark * 1.5), b * 0.65);
	}

	float settle = smoothstep(top_start - 0.14, top_start + 0.14, bent.y * 0.6 + normal.y * 0.4 + (broad.b - 0.5) * 0.35) * top_amount;
	settle *= smoothstep(top_minimum_height, top_minimum_height + 1.5, world_position.y + (broad.b - 0.5) * 3.0);
	if (settle > 0.01) {
		vec3 top = texture(top_albedo, world_position.xz * top_scale).rgb * top_tint;
		albedo = mix(albedo, top * (0.8 + broad.b * 0.4), settle);
		bent = normalize(mix(bent, normal, settle * 0.6));
		roughness = mix(roughness, 0.95, settle);
	}

	float level = world_position.y - water_height + (broad.b - 0.5) * 0.9;
	float wet = 1.0 - smoothstep(wet_reach * 0.3, wet_reach, level);
	float shown = 1.0 - smoothstep(-0.4, -2.2, level);
	albedo *= mix(1.0, 0.5, wet * shown);
	roughness = mix(roughness, 0.32, wet * shown);
	if (weed_amount > 0.0) {
		float weed = weed_amount * smoothstep(wet_reach * 0.7, 0.0, level) * smoothstep(-3.5, -0.6, level) * smoothstep(0.35, 0.65, broad.b * 0.6 + light_and_dark);
		albedo = mix(albedo, weed_color * (0.5 + light_and_dark * 2.0), weed * 0.8);
	}

	ALBEDO = albedo * mix(0.45, 1.0, shade);
	AO = shade;
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = roughness;
	SPECULAR = 0.4;
	if (hot_energy > 0.0) {
		float heat = COLOR.g * COLOR.g * (0.65 + 0.35 * sin(TIME * 2.3 + world_position.x));
		EMISSION = hot_color * hot_energy * heat * smoothstep(0.15, 0.7, broad.b * 0.5 + COLOR.g);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
}
}
