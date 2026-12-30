// The look shared by every piece of thrown or conjured water: it bends what is
// behind it, mirrors the sky at its edges and turns white where it is churned.

uniform vec3 water_tint : source_color = vec3(0.52, 0.86, 0.92);
uniform vec3 deep_tint : source_color = vec3(0.02, 0.20, 0.30);
// Light carried by water under the hero's control. Ordinary splashes use 0.
uniform vec3 power_color : source_color = vec3(0.05, 0.75, 1.0);
uniform float power = 0.0;
uniform float churn : hint_range(0.0, 1.0) = 0.25;
uniform float bend = 0.05;
// How dark and blue the thick parts are.
uniform float murk : hint_range(0.0, 1.0) = 0.16;
uniform sampler2D liquid_screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;

// normal is in view space, thickness from 0 at the rim to 1.
void liquid(vec3 normal, vec3 view, vec2 screen_uv, float thickness, float whiteness,
		out vec3 albedo, out vec3 emission, out float roughness) {
	float facing = clamp(dot(normal, view), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0);
	vec3 seen = textureLod(liquid_screen, clamp(screen_uv - normal.xy * bend, 0.002, 0.998), 0.5).rgb;
	vec3 body = seen * mix(vec3(1.0), water_tint, 0.35 + 0.5 * thickness);
	body = mix(body, deep_tint * 0.6, murk * (0.3 + 0.7 * thickness));
	float white = clamp(whiteness, 0.0, 1.0);
	albedo = mix(deep_tint * 0.35, vec3(0.86, 0.94, 0.97), white);
	emission = body * (1.0 - white) * (1.0 - rim * 0.6);
	emission += power_color * power * (0.16 + rim * 1.5 + pow(thickness, 3.0) * 0.18);
	roughness = mix(0.05, 0.7, white);
}
