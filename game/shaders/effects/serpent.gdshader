shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx, shadows_disabled;
// The body of the water serpent. The mesh holds no shape of its own: UV.x runs around
// the body (or up a fin), UV.y from the neck to the tail, UV2.x is the part: 0 the
// trunk, 1 the fin along the back, 2 and more the threads that wind around it.
// Every slice sits on the path the head has already swum.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform float body_length = 17.0;
uniform float thick = 1.0;
instance uniform float travel = 0.0;
instance uniform float stop_at = 1000.0;
varying float part;
varying float along;

// Must match SurgeEffect.path().
vec3 path(float d) {
	float wide = smoothstep(0.0, 13.0, d);
	float arch = 2.3 * smoothstep(0.0, 7.0, d) * (1.0 - smoothstep(9.0, 30.0, d));
	return vec3(sin(d * 0.46) * 2.1 * wide, cos(d * 0.46 * 0.8) * 1.3 * wide + arch, -d);
}

float girth(float v) {
	return thick * mix(0.62, 1.0, smoothstep(0.0, 0.18, v)) * pow(max(1.0 - v, 0.0), 0.72);
}

void vertex() {
	part = UV2.x;
	float v = UV.y;
	float raw = travel - v * body_length;
	float d = clamp(raw, 0.0, stop_at);
	// Nothing shows before the serpent has left the hands, or after it has poured out.
	float there = smoothstep(0.0, 1.6, raw) * (1.0 - smoothstep(stop_at - 0.4, stop_at + 0.4, raw));
	vec3 here = path(d);
	vec3 ahead = normalize(path(d + 0.2) - path(d - 0.2));
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, ahead);
	float radius = girth(v) * there;
	float pulse = 0.86 + 0.3 * textureLod(flow_texture, vec2(UV.x, d * 0.11 + TIME * 0.7), 2.0).g;
	along = d;
	if (part < 0.5) {
		float angle = UV.x * TAU;
		vec3 outward = side * cos(angle) + up * sin(angle);
		// Rings of muscle, a little deeper than wide.
		float rings = 1.0 + 0.05 * sin(d * 7.0);
		VERTEX = here + (side * cos(angle) + up * sin(angle) * 1.12) * radius * pulse * rings;
		NORMAL = outward;
	} else if (part < 1.5) {
		float tall = 0.95 * sin(clamp(v * 1.05, 0.0, 1.0) * PI) * (0.72 + 0.28 * sin(d * 4.2 - TIME * 6.0));
		float lean = sin(d * 1.4 - TIME * 5.0) * 0.35 * UV.x;
		VERTEX = here + up * (radius * 0.9 + tall * UV.x * there) + side * lean * there - ahead * UV.x * 0.85 * there;
		NORMAL = side;
	} else {
		float angle = UV.x * TAU;
		float turn = d * 1.5 + part * 2.094 - TIME * 3.0;
		vec3 outward = side * cos(turn) + up * sin(turn);
		vec3 middle = here + outward * (radius * 1.12 + 0.22 * there * (0.6 + 0.4 * sin(d * 2.3 + part * 3.0)));
		vec3 around = outward * cos(angle) + ahead * sin(angle) * 0.35 + cross(ahead, outward) * sin(angle);
		VERTEX = middle + around * 0.10 * there * (0.6 + 0.8 * pulse) * (1.0 - v * 0.6);
		NORMAL = normalize(around);
	}
}

void fragment() {
	vec2 at = vec2(UV.x * (part > 0.5 && part < 1.5 ? 0.5 : 2.0), along * 0.17);
	vec3 flow = texture(flow_texture, at + vec2(0.0, TIME * 0.55)).rgb;
	float foam = texture(foam_texture, vec2(at.x * 1.5, along * 0.24 + TIME * 0.35)).r;
	vec3 outward = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 surface = normalize(outward + vec3(flow.g - 0.5, flow.r - 0.5, 0.0) * 0.75);
	NORMAL = surface;
	float froth = churn * (pow(foam, 3.0) * 1.1 + smoothstep(0.8, 1.0, UV.y) * 0.8);
	float cover = 1.0;
	if (part > 0.5 && part < 1.5) {
		// The fin frays towards its edge.
		cover = smoothstep(0.0, 0.25, 1.15 - UV.x - (1.0 - foam) * UV.x * 0.9);
		froth += UV.x * 0.4;
	} else if (part < 0.5) {
		// Scales of light along the flanks.
		float row = abs(fract(along * 1.15 + abs(UV.x * 2.0 - 1.0) * 1.0) - 0.5);
		froth += smoothstep(0.42, 0.5, row) * 0.3;
	}
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, clamp(surface.z, 0.0, 1.0), froth, albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	BACKLIGHT = albedo * 0.7;
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
}
