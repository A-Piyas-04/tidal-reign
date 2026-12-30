shader_type spatial;
render_mode cull_back, depth_draw_never, specular_schlick_ggx, shadows_disabled;
// A held or flying mass of water: a sphere that keeps rippling. Stretch it with its scale.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform float ripple = 0.12;
uniform float speed = 3.0;
// Pulls the back of the sphere (+Z) into a tail.
uniform float tail = 0.0;
instance uniform float seed = 0.0;

float swell(vec3 at) {
	float time = TIME * speed + seed * 10.0;
	return sin(at.x * 6.0 + time) * sin(at.y * 7.0 - time * 1.2) + sin(at.z * 8.0 + time * 1.5) * 0.7 + sin((at.x + at.y - at.z) * 11.0 + time * 1.9) * 0.4;
}

void vertex() {
	vec3 at = VERTEX;
	float bump = swell(at) * ripple * 0.5;
	VERTEX *= 1.0 + bump;
	float back = clamp(at.z, 0.0, 1.0);
	VERTEX.xy *= 1.0 - back * back * 0.75 * min(tail, 1.0);
	VERTEX.z += back * back * tail;
	vec3 slope = vec3(swell(at + vec3(0.05, 0.0, 0.0)), swell(at + vec3(0.0, 0.05, 0.0)), swell(at + vec3(0.0, 0.0, 0.05))) - swell(at);
	NORMAL = normalize(NORMAL - slope * ripple * 4.0);
}

void fragment() {
	vec3 flow = texture(flow_texture, vec2(UV.x * 3.0, UV.y * 1.4 - TIME * speed * 0.12) + seed).rgb;
	vec3 surface = normalize(normalize(NORMAL) + vec3(flow.g - 0.5, flow.r - 0.5, 0.0) * 0.5);
	NORMAL = surface;
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, clamp(surface.z, 0.0, 1.0), churn * (0.25 + pow(flow.b, 1.5) * 1.2), albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	// Froth lets light through from behind.
	BACKLIGHT = albedo * 0.75;
	ALPHA = smoothstep(0.02, 0.3, dot(normalize(NORMAL), VIEW));
}
