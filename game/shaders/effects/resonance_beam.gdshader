shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The Sovereign's beam, on a unit tube stretched to its length. Noise and coils
// stream along it. Fades with distance as fog would.

uniform vec3 color : source_color = vec3(1.0, 0.3, 0.42);
uniform vec3 heart : source_color = vec3(1.0, 0.88, 0.84);
uniform float energy = 2.2;
// 1 is a solid heart, 0 a thin outer skin.
uniform float solid : hint_range(0.0, 1.0) = 0.0;
uniform float coils = 1.0;
uniform float speed = 26.0;
uniform float wobble = 0.12;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
varying float along;
varying float around;

void vertex() {
	float reach = length(MODEL_MATRIX[1].xyz);
	along = (0.5 - VERTEX.y) * reach;
	around = atan(VERTEX.x, VERTEX.z);
	float swell = sin(along * 0.9 - TIME * 30.0) * 0.6 + sin(along * 2.3 - TIME * 41.0) * 0.4;
	VERTEX.xz *= 1.0 + swell * wobble;
}

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float soft = pow(facing, 1.6);
	float stream = texture(noise_texture, vec2(around * 0.159 * 2.0, along * 0.05 - TIME * speed * 0.05)).b;
	float fine = texture(noise_texture, vec2(around * 0.159 * 3.0 + 0.4, along * 0.13 - TIME * speed * 0.13)).b;
	float strands = smoothstep(0.42, 0.85, stream * 0.6 + fine * 0.5);
	float coil = pow(0.5 + 0.5 * sin(around * 2.0 + along * 1.7 - TIME * speed * 1.2), 9.0) * coils;
	float pulse = 0.85 + 0.15 * sin(TIME * 47.0);
	vec3 shell = color * (strands * 0.8 + coil * 0.9 + 0.10) * soft;
	vec3 middle = mix(color, heart, pow(facing, 1.2)) * (0.7 + strands * 0.6) * smoothstep(0.0, 0.5, facing);
	float haze = exp(VERTEX.z * 0.009);
	float near = smoothstep(0.2, 1.6, -VERTEX.z);
	ALBEDO = mix(shell, middle, solid) * energy * pulse * haze * near;
}
