shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Drifting specks around the camera. Each quad lives at a fixed place in a box
// that repeats forever, so the camera can move at any speed without gaps.

uniform vec3 mote_color : source_color = vec3(0.75, 0.95, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.6;
uniform float box = 18.0;
uniform float wave_time = 0.0;
uniform float brightness = 1.0;
varying float fade;

void vertex() {
	// VERTEX holds the place in the box (0-1); UV2 the size and a random number.
	float random = UV2.y;
	vec3 sway = vec3(sin(wave_time * 0.31 + random * 40.0), sin(wave_time * 0.23 + random * 71.0) * 0.6 - wave_time * 0.02, cos(wave_time * 0.27 + random * 53.0)) * 0.5;
	vec3 place = VERTEX * box + sway;
	vec3 offset = mod(place - CAMERA_POSITION_WORLD, box) - box * 0.5;
	float away = length(offset);
	vec4 view = VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + offset, 1.0);
	float size = UV2.x * step(random, amount);
	view.xy += (UV - 0.5) * size;
	fade = smoothstep(box * 0.5, box * 0.3, away) * smoothstep(0.35, 1.3, away) * (0.35 + 0.65 * fract(random * 17.0));
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float disc = smoothstep(1.0, 0.1, length(UV * 2.0 - 1.0));
	ALBEDO = mote_color * brightness;
	ALPHA = disc * fade * 0.55;
}
