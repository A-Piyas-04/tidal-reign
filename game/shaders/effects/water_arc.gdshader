shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled;
// Water that follows a stroke: the blade's cuts and the ribbons that climb round the hero.
// UV.x runs along the stroke, UV.y from the hand to the tip. Both ends taper to a point
// and break into streaks; as fade falls the water tears away from the tail onwards.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform float tail = 0.85;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
// Length of the pointed ends, as a share of the stroke.
uniform float taper : hint_range(0.01, 0.5) = 0.16;
instance uniform float head = 0.0;
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;

void fragment() {
	// Streaks run along the stroke, so the texture is turned a quarter.
	vec2 along = vec2(UV.y * 0.6, UV.x * 1.6 + seed);
	vec3 broad = texture(flow_texture, along * vec2(1.7, 0.5) + vec2(0.0, head * 0.35)).rgb;
	vec3 fine = texture(flow_texture, along * vec2(4.5, 1.0) + vec2(0.3, head * 0.6)).rgb;
	vec3 lace = texture(foam_texture, along * vec2(0.9, 0.55) + vec2(seed, head * 0.4)).rgb;
	float streak = broad.r * 0.6 + fine.r * 0.4;
	// Every streak starts and ends at its own place.
	float behind = head - UV.x - (1.0 - streak) * taper * 0.9;
	float age = clamp(behind / tail, 0.0, 1.0);
	vec3 surface = normalize(dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL);
	surface = normalize(surface + vec3(broad.g - 0.5, broad.r - 0.5, 0.0) * 0.9 + vec3(fine.g - 0.5, fine.r - 0.5, 0.0) * 0.4);
	NORMAL = surface;
	float front = smoothstep(0.0, taper, behind);
	float ends = smoothstep(0.0, taper, min(UV.x, 1.0 - UV.x) + (streak - 0.6) * taper * 0.8);
	float full = front * ends;
	// Thin at the hand, full at the tip, and drawn to a point near the tip at both ends.
	float narrow = mix(0.05, 0.6, max(age, 1.0 - full));
	float width = smoothstep(narrow, narrow + 0.35, UV.y);
	float lip = mix(0.80, 0.99, full);
	float outer = smoothstep(lip + 0.012, lip - 0.05, UV.y + (fine.g - 0.5) * 0.05);
	float crest = smoothstep(lip - 0.22, lip - 0.06, UV.y) * outer;
	float hold = streak * 0.95 + 0.60 - age * 1.0 - (1.0 - width) * 0.9 + crest * 0.35 * (1.0 - age) - (1.0 - full) * 0.55 - (1.0 - fade) * 1.25;
	float cover = smoothstep(0.0, 0.18, hold) * outer * smoothstep(0.0, 0.02, behind);
	float lead = smoothstep(0.22, 0.0, behind);
	float torn = smoothstep(0.24, 0.02, hold);
	vec3 albedo;
	vec3 emission;
	float roughness;
	float white = churn * (torn * 0.8 + crest * 0.8 + lead * 0.35 + smoothstep(0.35, 0.65, lace.g) * (0.25 + 0.5 * age));
	liquid(surface, VIEW, SCREEN_UV, streak * width, white, albedo, emission, roughness);
	emission += power_color * power * (crest * 1.5 + lead * 0.7 + torn * 0.25) * (1.0 - age) * fade;
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	// Froth lets light through from behind.
	BACKLIGHT = albedo * 0.75;
	ALPHA = cover * opacity * smoothstep(0.0, 0.12, fade) * smoothstep(0.5, 1.6, -VERTEX.z);
}
