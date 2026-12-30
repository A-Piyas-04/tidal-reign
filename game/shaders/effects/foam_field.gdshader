shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Boiling white water that rides on the sea. The mesh is a flat disc of radius 1;
// SinkingFoamEffect copies the waves of the region into it every frame.

#include "res://shaders/water/water_common.gdshaderinc"
uniform sampler2D foam_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 foam_color : source_color = vec3(0.86, 0.93, 0.95);
// Water full of air, between the foam.
uniform vec3 air_color : source_color = vec3(0.26, 0.56, 0.60);
uniform float radius = 14.0;
instance uniform float strength : hint_range(0.0, 1.0) = 1.0;
varying vec2 place;
varying vec2 offset;

// Domes of water pushed up by the air below. Each spot heaves in its own time.
float boil(vec2 point) {
	float a = textureLod(foam_texture, point * 0.043 + vec2(0.0, wave_time * 0.021), 2.0).b;
	float b = textureLod(foam_texture, point * 0.071 - vec2(wave_time * 0.034, 0.0), 2.0).b;
	return a * b * (0.7 + 0.5 * sin(wave_time * 2.6 + a * 17.0));
}

void vertex() {
	offset = VERTEX.xz;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX.x * radius, 0.0, VERTEX.z * radius, 1.0)).xyz;
	place = at.xz;
	for (int i = 0; i < wave_count; i++) {
		at.y += wave_shape(waves[i], at.xz).x;
	}
	float middle = 1.0 - smoothstep(0.2, 0.95, length(offset));
	// Seen from below, the froth hangs under the surface instead.
	vec3 eye = CAMERA_POSITION_WORLD;
	float side = eye.y < at.y ? -1.0 : 1.0;
	at.y += side * (0.05 + boil(place) * 0.9 * middle * strength + (side < 0.0 ? 0.12 : 0.0));
	// Drawn slightly towards the eye, so it never cuts into the sea it lies on.
	at = mix(at, eye, 0.012);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float from_centre = length(offset);
	vec2 outwards = offset / max(from_centre, 0.01);
	// The froth streams away from the middle: two copies, swapped while unseen.
	float phase = fract(wave_time * 0.23);
	vec3 one = texture(foam_texture, (place - outwards * phase * 3.4) * 0.21).rgb;
	vec3 two = texture(foam_texture, (place - outwards * fract(phase + 0.5) * 3.4) * 0.21 + 0.37).rgb;
	vec3 lace = mix(one, two, abs(phase * 2.0 - 1.0));
	float patchy = texture(foam_texture, place * 0.037 - vec2(wave_time * 0.010, 0.0)).b;
	float reach = from_centre + (patchy - 0.45) * 0.55 + (lace.b - 0.5) * 0.12;
	float amount = (1.0 - smoothstep(0.38, 1.02, reach)) * strength;
	float swell = boil(place);
	float foam = smoothstep(1.0 - amount * 0.92, 1.6 - amount * 0.92, lace.r * 0.8 + lace.g * 0.3 + swell * 0.8);
	float air = smoothstep(0.05, 0.6, amount) * 0.62;
	vec3 slope = vec3(dFdx(swell + lace.r * 0.25), dFdy(swell + lace.r * 0.25), 0.0);
	NORMAL = normalize(normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) - slope * 2.5);
	ALBEDO = mix(air_color, foam_color, foam) * (0.68 + 0.32 * smoothstep(0.08, 0.5, swell + lace.b * 0.2));
	ROUGHNESS = mix(0.25, 0.75, foam);
	SPECULAR = 0.35;
	ALPHA = clamp(foam + air * (1.0 - foam), 0.0, 1.0) * smoothstep(1.0, 0.9, from_centre);
}
