shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled;
// Water that keeps flowing over a mesh: funnels, fins of spray, ribbons.
// UV.x runs across the flow and UV.y along it, from 0 where it starts to 1 where it ends.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform vec2 tiling = vec2(3.0, 1.0);
uniform vec2 flow = vec2(0.0, 1.0);
// Leans the streaks over, for water that spirals.
uniform float shear = 0.0;
// Moves the surface in and out along its normal, in metres.
uniform float ripple = 0.06;
// Higher values tear the water into strands sooner.
uniform float tear : hint_range(0.0, 1.5) = 0.6;
// How strongly the texture roughens the surface.
uniform float relief = 1.0;
uniform float fade_in = 0.1;
uniform float fade_out = 0.45;
// Fades the two sides of an open strip. Closed tubes use 0.
uniform float side_fade = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
instance uniform float amount : hint_range(0.0, 1.0) = 1.0;
instance uniform float seed = 0.0;

void vertex() {
	vec2 at = vec2(UV.x * tiling.x, UV.y * tiling.y * 0.6) - flow * TIME * 0.6 + seed;
	float swell = textureLod(flow_texture, at, 2.0).g - 0.5;
	VERTEX += NORMAL * swell * ripple * 2.0 * (0.3 + UV.y);
}

void fragment() {
	vec2 uv = vec2(UV.x * tiling.x + UV.y * shear, UV.y * tiling.y) - flow * TIME + seed;
	vec3 broad = texture(flow_texture, uv).rgb;
	vec3 fine = texture(flow_texture, uv * vec2(3.0, 1.6) - flow * TIME * 0.35 + 0.37).rgb;
	vec3 surface = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	surface = normalize(surface + vec3(broad.g - 0.5, broad.r - 0.5, 0.0) * 0.8 * relief + vec3(fine.r - 0.5, fine.g - 0.5, 0.0) * 0.55 * relief);
	NORMAL = surface;
	float body = broad.r * 0.45 + fine.r * 0.35 + broad.g * 0.3;
	float ends = smoothstep(0.0, fade_in, UV.y) * (1.0 - smoothstep(1.0 - fade_out, 1.0, UV.y));
	float side = side_fade > 0.0 ? smoothstep(0.0, side_fade, min(UV.x, 1.0 - UV.x)) : 1.0;
	float hold = body + 0.45 - tear * (0.35 + UV.y * 0.65) - (1.0 - ends * side * amount) * 1.15;
	float cover = smoothstep(0.0, 0.28, hold);
	float froth = smoothstep(0.35, 0.02, hold) * 0.8 + pow(fine.b, 2.0) * 0.6;
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, body, churn * (0.35 + froth), albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	// Froth lets light through from behind.
	BACKLIGHT = albedo * 0.75;
	ALPHA = cover * opacity;
}
