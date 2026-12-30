shader_type spatial;
render_mode cull_back, depth_draw_never, specular_schlick_ggx, shadows_disabled;
// The hydro shield: a bubble of water held in tension. Clear in the middle so the
// hero stays readable, bright at the edge, torn open as its strength runs out.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform vec3 warning_color : source_color = vec3(1.0, 0.45, 0.2);
instance uniform float strength : hint_range(0.0, 1.0) = 1.0;
instance uniform float rise : hint_range(0.0, 1.0) = 1.0;
// 1 at the moment of a hit, falling to 0. The ripple starts at hit_point.
instance uniform float hit = 0.0;
instance uniform vec3 hit_point = vec3(0.0, 0.0, -1.0);
varying vec3 shell;

void vertex() {
	shell = normalize(VERTEX);
	float swell = sin(shell.y * 7.0 + TIME * 2.6) * sin(shell.x * 5.0 - TIME * 1.9) * sin(shell.z * 6.0 + TIME * 2.2);
	float away = distance(shell, normalize(hit_point));
	float front = (1.0 - hit) * 2.2;
	float dent = exp(-pow((away - front) * 4.0, 2.0)) * hit;
	VERTEX += NORMAL * (swell * 0.025 * (1.6 - strength) - dent * 0.09);
}

void fragment() {
	vec2 uv = vec2(UV.x * 4.0 + UV.y * 0.7, UV.y * 1.7 + TIME * 0.22);
	vec3 broad = texture(flow_texture, uv).rgb;
	vec3 fine = texture(flow_texture, uv * vec2(2.0, 1.5) + vec2(TIME * 0.05, TIME * 0.1)).rgb;
	vec3 flat_normal = normalize(NORMAL);
	vec3 surface = normalize(flat_normal + vec3(broad.g - 0.5, broad.r - 0.5, 0.0) * 0.2 + vec3(fine.r - 0.5, fine.g - 0.5, 0.0) * 0.1);
	NORMAL = surface;
	float rim = pow(1.0 - clamp(dot(flat_normal, VIEW), 0.0, 1.0), 2.2);
	float away = distance(shell, normalize(hit_point));
	float front = (1.0 - hit) * 2.2;
	float wave = exp(-pow((away - front) * 5.0, 2.0)) * hit;
	float lace = pow(broad.b, 1.6);
	vec3 albedo;
	vec3 emission;
	float roughness;
	float thickness = 0.04 + rim * 0.8;
	// Bend the view less than the highlights, or the hero breaks up.
	liquid(normalize(mix(flat_normal, surface, 0.35)), VIEW, SCREEN_UV, thickness, churn * (lace * (0.25 + rim) + wave * 1.4), albedo, emission, roughness);
	vec3 light = mix(warning_color, power_color, smoothstep(0.12, 0.4, strength));
	emission += light * (rim * 0.75 + lace * (0.05 + rim * 0.5) + wave * 2.2 + hit * hit * 0.25);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	// Froth lets light through from behind.
	BACKLIGHT = albedo * 0.75;
	// The top closes last as it rises. Weak shields open in patches.
	float grown = smoothstep(0.0, 0.18, rise * 1.2 - (shell.y * 0.5 + 0.5));
	float torn = smoothstep(0.0, 0.12, broad.r * 0.6 + broad.g * 0.4 + rim * 0.2 + strength * 1.3 - 0.52);
	ALPHA = grown * torn * mix(0.85, 1.0, rim);
}
