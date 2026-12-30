shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// The tail of a comet: a strip along the node's z axis that turns round that axis to
// face the camera, with strands that stream backwards and tear off.

#include "plasma_noise.gdshaderinc"
uniform vec3 color : source_color = vec3(1.0, 0.1, 0.2);
uniform vec3 far_color : source_color = vec3(0.34, 0.02, 0.5);
uniform vec3 turned_color : source_color = vec3(0.05, 0.55, 1.0);
uniform vec3 turned_far : source_color = vec3(0.0, 0.16, 0.6);
uniform float energy = 2.4;
uniform float speed = 2.2;
instance uniform float turned = 0.0;

void vertex() {
	vec3 axis = normalize(MODEL_MATRIX[2].xyz);
	vec3 base = MODEL_MATRIX[3].xyz + MODEL_MATRIX[2].xyz * UV.y;
	vec3 side = normalize(cross(axis, CAMERA_POSITION_WORLD - base));
	float sway = sin(UV.y * 7.0 - TIME * 9.0) * 0.16 * UV.y;
	vec3 world = base + side * ((UV.x - 0.5) + sway) * length(MODEL_MATRIX[0].xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float along = UV.y;
	float slow = texture(noise_texture, vec2(UV.x * 0.5, along * 0.7 - TIME * speed * 0.4)).b;
	float fine = texture(noise_texture, vec2(UV.x * 1.4 + slow * 0.4, along * 1.1 - TIME * speed)).b;
	float strands = pow(1.0 - abs(fine * 2.0 - 1.0), 4.0);
	float narrow = mix(0.85, 0.12, pow(along, 0.7));
	float body = smoothstep(narrow, narrow * 0.15, across + (slow - 0.5) * 0.35);
	float fade = pow(1.0 - along, 1.5) * smoothstep(0.0, 0.05, along);
	vec3 tone = mix(mix(color, far_color, along), mix(turned_color, turned_far, along), turned);
	ALBEDO = tone * (0.35 + strands * 2.4) * body * fade * energy;
}
