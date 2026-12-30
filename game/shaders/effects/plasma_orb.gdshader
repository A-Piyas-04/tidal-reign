shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// A ball of trapped sound with real depth: swirling filaments round a hot heart,
// looked into step by step, inside a skin that bends the view behind it.

#include "plasma_noise.gdshaderinc"
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 deep : source_color = vec3(0.10, 0.0, 0.09);
uniform vec3 color : source_color = vec3(1.0, 0.13, 0.2);
uniform vec3 heart : source_color = vec3(1.0, 0.86, 0.72);
uniform vec3 turned_deep : source_color = vec3(0.0, 0.05, 0.12);
uniform vec3 turned_color : source_color = vec3(0.08, 0.62, 1.0);
uniform vec3 turned_heart : source_color = vec3(0.85, 1.0, 1.0);
uniform float radius = 0.75;
uniform float energy = 2.6;
uniform float bend = 0.09;
instance uniform float turned = 0.0;
varying vec3 place;
varying vec3 eye;

const int STEPS = 11;

void vertex() {
	float shiver = sin(VERTEX.y * 7.0 - TIME * 19.0) + sin(VERTEX.x * 6.0 + TIME * 16.0) + sin(VERTEX.z * 8.0 - TIME * 13.0);
	VERTEX += NORMAL * shiver * 0.014;
	place = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 way = normalize(place - eye);
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float through = 2.0 * radius * max(-dot(normalize(place), way), 0.05);
	float stride = through / float(STEPS);
	vec3 at = place + way * stride * fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 cold = mix(deep, turned_deep, turned);
	vec3 warm = mix(color, turned_color, turned);
	vec3 white = mix(heart, turned_heart, turned);
	vec3 light = vec3(0.0);
	float clear = 1.0;
	for (int i = 0; i < STEPS; i++) {
		float from_heart = length(at) / radius;
		// It turns faster the nearer it is to the heart.
		float turn = TIME * 2.4 + 1.5 / (from_heart + 0.25);
		vec3 swirled = vec3(at.x * cos(turn) - at.z * sin(turn), at.y, at.x * sin(turn) + at.z * cos(turn));
		float slow = cloud(swirled * 0.42 + vec3(0.0, -TIME * 0.22, 0.0));
		float fine = cloud(swirled * 1.05 + vec3(slow * 0.5, TIME * 0.31, 0.0));
		float thread = pow(1.0 - abs(fine * 2.0 - 1.0), 7.0);
		float middle = exp(-from_heart * from_heart * 9.0);
		float heat = clamp(thread * (1.15 - from_heart * 0.55) + middle * 1.3, 0.0, 1.0);
		float thick = clamp((0.35 + slow * 0.9 + thread * 2.0 + middle * 4.0) * stride * 2.6, 0.0, 1.0);
		light += heat_color(heat, cold, warm, white) * thick * clear * (0.35 + heat * heat * 2.6);
		clear *= 1.0 - thick * 0.75;
		at += way * stride;
	}
	float rim = pow(1.0 - facing, 3.0);
	vec2 shift = NORMAL.xy * vec2(1.0, -1.0) * bend * (0.3 + rim);
	vec3 behind = textureLod(screen_texture, SCREEN_UV - shift, 0.0).rgb;
	ALBEDO = behind * clear + light * energy + warm * rim * 1.5;
	ALPHA = smoothstep(0.0, 0.22, facing);
}
