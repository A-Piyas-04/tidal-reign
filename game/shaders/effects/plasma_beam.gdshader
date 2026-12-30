shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// The outside of the beam, on a unit tube stretched to its length: strands of plasma
// twist round it with dark water between them, so its speed and depth can be seen.

#include "plasma_noise.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.16, 0.0, 0.1);
uniform vec3 color : source_color = vec3(1.0, 0.09, 0.17);
uniform vec3 heart : source_color = vec3(1.0, 0.8, 0.68);
uniform float energy = 2.6;
uniform float speed = 30.0;
uniform float twist = 0.55;
uniform float wobble = 0.1;
instance uniform float power = 1.0;
instance uniform float front = 1000.0;
varying float along;
varying float around;

void vertex() {
	along = (0.5 - VERTEX.y) * length(MODEL_MATRIX[1].xyz);
	around = atan(VERTEX.x, VERTEX.z);
	float swell = sin(along * 0.8 - TIME * 34.0) * 0.6 + sin(along * 2.1 - TIME * 47.0) * 0.4;
	// Narrow at the lips, and a bulge that runs with the front.
	float shape = mix(0.45, 1.0, smoothstep(0.0, 5.0, along)) + 0.7 * exp(-pow((along - front) / 4.0, 2.0));
	VERTEX.xz *= (1.0 + swell * wobble) * shape * mix(0.1, 1.0, power);
}

void fragment() {
	if (along > front) {
		discard;
	}
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float turn = around / TAU + along * 0.045 * twist;
	float slow = texture(noise_texture, vec2(turn * 2.0, along * 0.035 - TIME * speed * 0.035)).b;
	float fine = texture(noise_texture, vec2(turn * 4.0 + slow * 0.3, along * 0.075 - TIME * speed * 0.085)).b;
	float strands = pow(1.0 - abs(fine * 2.0 - 1.0), 5.0);
	float coil = pow(0.5 + 0.5 * sin(around * 3.0 + along * 1.3 - TIME * speed * 0.9 + slow * 5.0), 14.0);
	float heat = clamp(strands * 0.95 + coil * 0.75, 0.0, 1.0);
	float haze = exp(VERTEX.z * 0.008);
	ALBEDO = heat_color(heat, deep, color, heart) * (0.4 + heat * heat * 2.4) * energy * haze;
	float body = smoothstep(0.0, 0.55, facing);
	float near = smoothstep(0.3, 1.8, -VERTEX.z);
	ALPHA = clamp((0.1 + slow * 0.35 + heat * 1.1) * body, 0.0, 1.0) * power * near * haze;
}
