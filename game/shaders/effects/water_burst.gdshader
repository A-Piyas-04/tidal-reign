shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;
// A bubble of water that is thrown outwards and tears into lace. Drawn on a sphere of
// radius 1. age runs from 0 to 1.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform float radius_start = 0.3;
uniform float radius_end = 1.6;
// Flattens it: 1 is a ball, 0.3 a low wave.
uniform float tall = 1.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
instance uniform float age = 0.0;
instance uniform float seed = 0.0;
varying vec3 shell;

void vertex() {
	shell = normalize(VERTEX);
	float eased = 1.0 - pow(1.0 - age, 2.6);
	float lump = textureLod(flow_texture, vec2(UV.x * 2.0 + seed, UV.y - age * 0.2), 4.0).g - 0.5;
	lump += (textureLod(flow_texture, vec2(UV.x * 4.0 + seed, UV.y * 2.0 - age * 0.3), 3.0).r - 0.5) * 0.4;
	VERTEX = shell * mix(radius_start, radius_end, eased) * (1.0 + lump * 0.7 * age) * vec3(1.0, tall, 1.0);
	NORMAL = normalize(shell + vec3(lump) * 0.5);
}

void fragment() {
	vec2 uv = vec2(UV.x * 5.0 + UV.y * 1.3 + seed, UV.y * 2.6 - age * 0.8);
	vec3 flow = texture(flow_texture, uv).rgb;
	vec3 lace = texture(foam_texture, uv * 0.55 + seed).rgb;
	vec3 surface = normalize(dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL);
	surface = normalize(surface + vec3(flow.g - 0.5, flow.r - 0.5, 0.0) * 0.8);
	NORMAL = surface;
	// It holds longest along the threads of the lace.
	float hold = flow.r * 0.4 + flow.g * 0.25 + lace.g * 0.55 + 0.22 - age * 1.3;
	float cover = smoothstep(0.0, 0.2, hold);
	float edge = smoothstep(0.24, 0.0, hold);
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, flow.r * 0.6, churn * (0.2 + edge * 0.9 + lace.g * 0.3), albedo, emission, roughness);
	float rim = pow(1.0 - clamp(dot(surface, VIEW), 0.0, 1.0), 2.0);
	emission += power_color * power * edge * (1.0 - age) * 0.7;
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	BACKLIGHT = albedo * 0.75;
	// Clear in the middle, so the hero stays in sight.
	ALPHA = cover * opacity * mix(0.22, 0.85, max(rim, max(edge * 0.8, lace.g * 0.7))) * smoothstep(1.0, 0.7, age) * smoothstep(1.0, 3.2, -VERTEX.z);
}
