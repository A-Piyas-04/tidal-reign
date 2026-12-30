shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled;
// Water thrown up by the surfing hero: the fins at the feet and the tail behind.
// UV.x runs along the edge it leaves from and UV.y the way it flies, 0 at the surface.
// The far end frays into threads and drops.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform vec2 tiling = vec2(1.6, 0.5);
uniform float speed = 2.2;
uniform float ripple = 0.08;
// Leans the threads back, the way the water is left behind.
uniform float shear = 0.4;
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
instance uniform float amount : hint_range(0.0, 1.0) = 1.0;
instance uniform float seed = 0.0;

void vertex() {
	vec2 at = vec2(UV.x * tiling.x + seed, UV.y * tiling.y - TIME * speed * 0.6);
	VERTEX += NORMAL * (textureLod(flow_texture, at, 3.0).g - 0.5) * ripple * 2.0 * (0.2 + UV.y);
}

void fragment() {
	vec2 uv = vec2((UV.x + UV.y * shear) * tiling.x + seed, UV.y * tiling.y - TIME * speed);
	vec3 broad = texture(flow_texture, uv).rgb;
	vec3 lace = texture(foam_texture, uv * vec2(1.3, 0.8)).rgb;
	// Bent by the broad flow, or the threads stand side by side like a comb.
	float thread = texture(flow_texture, uv * vec2(2.1, 0.6) + (broad.rg - 0.5) * 0.22 + 0.3).r;
	vec3 surface = normalize(dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL);
	surface = normalize(surface + vec3(broad.g - 0.5, broad.r - 0.5, 0.0) + vec3(thread - 0.5, 0.0, 0.0) * 0.7);
	NORMAL = surface;
	float sides = smoothstep(0.0, 0.3, min(UV.x, 1.0 - UV.x) + (broad.r - 0.5) * 0.2);
	float hold = broad.r * 0.5 + thread * 0.45 + lace.g * 0.2 + 0.12;
	hold -= UV.y * (1.15 - thread * 0.5) + (1.0 - sides) * 0.7 + (1.0 - amount) * 0.55;
	float cover = smoothstep(0.0, 0.22, hold);
	float edge = smoothstep(0.3, 0.0, hold);
	float white = clamp(churn * (0.25 + lace.g * 0.7 + UV.y * 0.3) + edge * 0.55, 0.0, 1.0);
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, broad.r, white, albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	// Froth lets light through from behind.
	BACKLIGHT = albedo * 0.75;
	ALPHA = cover * opacity * mix(0.45, 1.0, white) * smoothstep(0.0, 0.04, UV.y) * smoothstep(0.8, 2.4, -VERTEX.z);
}
