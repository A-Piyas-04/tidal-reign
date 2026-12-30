// Turns particle quads towards the camera and picks a frame of a flipbook.

uniform ivec2 sheet = ivec2(1, 1);
// 0: leave the particle's own transform, 1: face the camera, 2: face it but stay upright.
uniform int facing_mode = 1;
// Whether the sheet plays through over a particle's life, or each picks one frame.
uniform bool play_sheet = true;
// Pictures of water standing on a surface: how far down that surface lies (0 is off).
// The sea is not in the depth texture, so the foot is faded here instead.
uniform float foot : hint_range(0.0, 1.0) = 0.0;
instance uniform float size_scale = 1.0;
varying vec2 frame_a;
varying vec2 frame_b;
varying float frame_mix;
varying float turn;

float foot_fade(vec2 frame) {
	return foot > 0.0 ? smoothstep(0.0, 0.17, foot - fract(frame.y * float(sheet.y))) : 1.0;
}

mat4 face_camera(mat4 view, mat4 inv_view, mat4 model, float angle) {
	mat4 result = view * model;
	float size_x = length(model[0].xyz) * size_scale;
	float size_y = length(model[1].xyz) * size_scale;
	if (facing_mode == 1) {
		result[0] = vec4(cos(angle) * size_x, sin(angle) * size_x, 0.0, 0.0);
		result[1] = vec4(-sin(angle) * size_y, cos(angle) * size_y, 0.0, 0.0);
		result[2] = vec4(0.0, 0.0, size_x, 0.0);
	} else if (facing_mode == 2) {
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), inv_view[2].xyz));
		result[0] = view * vec4(right * size_x * (fract(angle * 3.0) > 0.5 ? 1.0 : -1.0), 0.0);
		result[1] = view * vec4(0.0, size_y, 0.0, 0.0);
		result[2] = view * vec4(normalize(cross(right, vec3(0.0, 1.0, 0.0))) * size_x, 0.0);
	} else {
		result[0] *= size_scale;
		result[1] *= size_scale;
	}
	return result;
}

void pick_frame(vec2 uv, vec4 custom, out vec2 first, out vec2 second, out float blend) {
	float count = float(sheet.x * sheet.y);
	float at = play_sheet ? clamp(custom.y, 0.0, 0.999) * (count - 1.0) : floor(custom.z * count);
	float low = floor(at);
	blend = at - low;
	vec2 size = 1.0 / vec2(sheet);
	first = (uv + vec2(mod(low, float(sheet.x)), floor(low / float(sheet.x)))) * size;
	low = min(low + 1.0, count - 1.0);
	second = (uv + vec2(mod(low, float(sheet.x)), floor(low / float(sheet.x)))) * size;
}
