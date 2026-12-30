shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Light round a ball of plasma on a quad that faces the camera, with arcs that leap
// from its skin and never twice in the same place.

#include "plasma_noise.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0, 0.16, 0.22);
uniform vec3 heart : source_color = vec3(1.0, 0.75, 0.66);
uniform vec3 turned_color : source_color = vec3(0.08, 0.6, 1.0);
uniform vec3 turned_heart : source_color = vec3(0.8, 1.0, 1.0);
uniform float energy = 2.2;
// Where the skin of the ball is, as a share of the quad.
uniform float skin = 0.4;
uniform float arcs = 1.0;
uniform float glow = 0.55;
instance uniform float turned = 0.0;

float hash(float n) {
	return fract(sin(n * 91.3458) * 47453.5453);
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 place = UV * 2.0 - 1.0;
	float out_from = length(place);
	float angle = atan(place.y, place.x);
	float light = exp(-max(out_from - skin * 0.7, 0.0) * 6.5) * glow;
	float bolts = 0.0;
	for (int i = 0; i < 5; i++) {
		float beat = TIME * (7.0 + float(i) * 1.7) + float(i) * 3.1;
		float step_now = floor(beat);
		float life = fract(beat);
		float at = hash(step_now + float(i) * 17.0) * TAU;
		float jag = (texture(noise_texture, vec2(out_from * 0.55 + hash(step_now) * 7.0, float(i) * 0.21)).b - 0.5) * 2.4;
		float gap = abs(mod(angle - at - jag * smoothstep(skin * 0.8, 1.0, out_from) + PI, TAU) - PI) * out_from;
		float reach = skin + (0.3 + 0.35 * hash(step_now * 1.3 + 4.0)) * (0.5 + life);
		float inside = smoothstep(reach, reach - 0.2, out_from) * smoothstep(skin * 0.82, skin * 0.95, out_from);
		bolts += (exp(-gap * 90.0) * 1.8 + exp(-gap * 18.0) * 0.25) * inside * (1.0 - life);
	}
	vec3 tone = mix(color, turned_color, turned);
	vec3 white = mix(heart, turned_heart, turned);
	ALBEDO = (tone * light + mix(tone, white, clamp(bolts, 0.0, 1.0)) * bolts * arcs) * energy * smoothstep(1.0, 0.75, out_from);
}
