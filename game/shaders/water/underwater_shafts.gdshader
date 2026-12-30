shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Full-screen pass that adds soft beams of sunlight. It walks along the view ray
// and looks up where the light at each step came through the surface.

#include "water_common.gdshaderinc"

uniform vec3 shaft_color : source_color = vec3(0.45, 0.9, 1.0);
uniform float shaft_strength = 1.0;
uniform float light_reach = 26.0;
uniform float fog_density = 0.022;
uniform float surface_height = 0.0;
uniform sampler2D pattern_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float beam(vec2 point) {
	float a = textureLod(pattern_texture, point * 0.021 + vec2(wave_time * 0.0045, 0.0), 1.0).b;
	float b = textureLod(pattern_texture, point.yx * 0.047 - vec2(0.0, wave_time * 0.0065), 1.0).b;
	return pow(smoothstep(0.7, 1.3, a + b * 0.75), 1.4);
}

void fragment() {
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(raw, 1e-7), 1.0);
	vec3 seen = view.xyz / view.w;
	float limit = min(length(seen), 46.0);
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(seen, 0.0)).xyz);
	vec3 eye = CAMERA_POSITION_WORLD;
	if (ray.y > 0.001) {
		limit = min(limit, max(surface_height - eye.y, 0.0) / ray.y);
	}
	vec3 bent = normalize(sun_direction + vec3(0.0, 1.1, 0.0));
	// Steps grow with distance: detail matters close to the eye.
	const int STEPS = 12;
	float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float total = 0.0;
	float last = 0.0;
	for (int i = 0; i < STEPS; i++) {
		float share = (float(i) + 0.35 + noise * 0.16) / float(STEPS);
		float reach = limit * share * share;
		vec3 point = eye + ray * reach;
		float depth = max(surface_height - point.y, 0.0);
		vec2 entry = point.xz + bent.xz / bent.y * depth;
		total += beam(entry) * (reach - last) * exp(-reach * fog_density * 1.6 - depth / light_reach) * smoothstep(1.0, 5.0, reach);
		last = reach;
	}
	// Beams read best against the light.
	float towards_sun = 0.35 + 0.65 * pow(max(dot(ray, bent) * 0.5 + 0.5, 0.0), 2.0);
	ALBEDO = shaft_color * sun_color * total * 0.055 * towards_sun * shaft_strength;
}
