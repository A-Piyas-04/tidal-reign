shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded;
// Water in a glass tank seen from outside: dark, brighter towards the middle where
// a lamp hangs, and denser the more of it the eye looks through.

uniform vec4 near_color : source_color = vec4(0.008, 0.06, 0.09, 1.0);
uniform vec4 lamp_color : source_color = vec4(0.12, 0.65, 0.8, 1.0);
uniform float density = 0.07;
uniform float radius = 11.7;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	if (!FRONT_FACING) {
		discard;
	}
	vec4 clip = vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_texture, SCREEN_UV).r, 1.0);
	vec4 behind = INV_PROJECTION_MATRIX * clip;
	float through = clamp(length(behind.xyz / behind.w) - length(VERTEX), 0.0, radius * 2.0);
	// How near the line of sight passes to the lamp in the middle.
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 way = normalize(local_position - eye);
	vec3 lamp = vec3(0.0, 3.0, 0.0);
	float along = clamp(dot(lamp - eye, way), 0.0, length(local_position - eye) + through);
	float miss = length(eye + way * along - lamp);
	float shine = exp(-miss * 0.34);
	float drift = sin(local_position.x * 0.7 + TIME * 0.4) * sin(local_position.z * 0.6 - TIME * 0.3) * 0.08;
	ALBEDO = mix(near_color.rgb, lamp_color.rgb, clamp(shine + drift * shine, 0.0, 1.0));
	ALPHA = clamp(1.0 - exp(-through * density) + 0.12, 0.0, 0.97);
}
