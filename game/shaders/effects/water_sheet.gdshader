shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled;
// A curtain of water on a tube mesh: splash crowns, launch columns, funnels.
// UV.x runs around the tube, UV.y from 0 at the bottom to 1 at the top.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform float radius_start = 0.3;
uniform float radius_end = 1.4;
uniform float height = 1.3;
uniform float flare = 0.9;
uniform float twist = 0.0;
uniform float flow_speed = 1.2;
uniform vec2 flow_tiling = vec2(3.0, 0.7);
uniform float opacity = 1.0;
instance uniform float age = 0.0;
instance uniform float seed = 0.0;

void vertex() {
	float eased = 1.0 - pow(1.0 - age, 2.4);
	float around = UV.x * TAU + twist * UV.y + twist * age * 1.5;
	float lift = sin(min(age * 1.15, 1.0) * PI * 0.62) * smoothstep(1.35, 0.55, age);
	float ragged = 0.72 + 0.42 * textureLod(flow_texture, vec2(UV.x * 2.0 + seed, 0.2), 3.0).g + 0.12 * sin(UV.x * TAU * 9.0 + seed * 20.0);
	float up = UV.y * height * lift * ragged;
	float out_radius = mix(radius_start, radius_end, eased) * (1.0 + flare * UV.y * UV.y * (0.4 + age));
	out_radius *= 0.9 + 0.2 * textureLod(flow_texture, vec2(UV.x * 2.0, UV.y * 0.3 + age * 0.4 + seed), 3.0).g;
	VERTEX = vec3(cos(around) * out_radius, up, sin(around) * out_radius);
	NORMAL = normalize(vec3(cos(around), -flare * UV.y * 0.8, sin(around)));
}

void fragment() {
	vec2 uv = vec2(UV.x * flow_tiling.x + seed + UV.y * twist * 0.15, UV.y * flow_tiling.y - age * flow_speed + seed * 3.0);
	vec3 flow = texture(flow_texture, uv).rgb;
	vec3 fine = texture(flow_texture, uv * vec2(2.7, 2.1) + 0.4).rgb;
	vec3 surface = normalize(dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL);
	surface = normalize(surface + vec3(flow.g - 0.5, flow.r - 0.5, 0.0) * 0.9 + vec3(fine.g - 0.5, fine.r - 0.5, 0.0) * 0.5);
	NORMAL = surface;
	float body = flow.r * 0.55 + fine.r * 0.3 + flow.g * 0.35;
	vec3 lace = texture(foam_texture, uv * vec2(1.3, 0.9)).rgb;
	// Threads that run up the sheet: its top frays into them, so no straight edge shows.
	float thread = texture(flow_texture, vec2(UV.x * 7.0 + seed + UV.y * twist * 0.3, UV.y * 0.22 - age * 0.5)).r;
	// Holes open from the top and spread until the sheet is gone.
	float hold = body - UV.y * 0.42 - age * 0.95 + 0.34 + lace.g * 0.12;
	hold -= smoothstep(0.35, 1.0, UV.y) * (1.25 - thread) * 0.75;
	float cover = smoothstep(0.0, 0.2, hold);
	float edge = smoothstep(0.22, 0.0, hold);
	float white = clamp(churn * (0.15 + lace.g * 0.8) + edge * 0.7 * (0.3 + churn), 0.0, 1.0);
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, body, white, albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	// Froth lets light through from behind.
	BACKLIGHT = albedo * 0.75;
	// Clear water shows less than froth does.
	ALPHA = cover * opacity * mix(0.5, 0.95, white) * smoothstep(1.2, 3.6, -VERTEX.z) * smoothstep(0.0, 0.06, age) * smoothstep(1.0, 0.7, age);
}
