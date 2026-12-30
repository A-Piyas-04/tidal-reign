shader_type spatial;
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Full-screen pass while the camera is under water. It dims and colours solid
// surfaces by how deep they are, and projects caustics onto them.

#include "water_common.gdshaderinc"

uniform vec3 absorption = vec3(0.075, 0.018, 0.01);
uniform float caustic_strength = 1.0;
uniform float light_reach = 26.0;
uniform float fog_density = 0.022;
// Colour lost on the way from the surface to the eye, per metre.
uniform vec3 view_absorption = vec3(0.055, 0.008, 0.004);
uniform float surface_height = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(raw, 1e-7), 1.0);
	vec3 seen = view.xyz / view.w;
	vec3 world = (INV_VIEW_MATRIX * vec4(seen, 1.0)).xyz;
	vec3 facing = normalize(cross(dFdy(world), dFdx(world)));
	facing *= sign(dot(facing, CAMERA_POSITION_WORLD - world));
	float depth = surface_height - world.y;
	float distance_to_eye = length(seen);
	float visible = raw > 0.0 ? exp(-distance_to_eye * fog_density) : 0.0;
	vec3 light = exp(-absorption * max(depth, 0.0) - view_absorption * distance_to_eye);
	if (visible > 0.02 && depth > 0.0 && depth < light_reach * 1.5) {
		// Light bends towards vertical on entering the water.
		vec3 bent = normalize(sun_direction + vec3(0.0, 1.1, 0.0));
		vec2 projected = world.xz + bent.xz / bent.y * depth;
		float blur = distance_to_eye * 0.045 + depth * 0.05;
		float pattern = caustics(projected, blur) + caustics(projected.yx * 0.43 + 3.7, blur * 0.6) * 0.6;
		float lit = smoothstep(-0.15, 0.55, dot(facing, bent));
		light *= 1.0 + (pattern - 0.45) * caustic_strength * lit * smoothstep(0.0, 1.0, depth) * exp(-depth / light_reach);
	}
	ALBEDO = mix(vec3(1.0), max(light, vec3(0.0)), visible);
}
