shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;
// Water that boils round the beam: a wide tube that only bends the view behind it.

#include "plasma_noise.gdshaderinc"
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 tint : source_color = vec3(1.0, 0.24, 0.28);
uniform float strength = 0.035;
instance uniform float power = 1.0;
instance uniform float front = 1000.0;
varying float along;
varying float around;

void vertex() {
	along = (0.5 - VERTEX.y) * length(MODEL_MATRIX[1].xyz);
	around = atan(VERTEX.x, VERTEX.z);
	VERTEX.xz *= mix(0.3, 1.0, power) * mix(0.4, 1.0, smoothstep(0.0, 6.0, along));
}

void fragment() {
	if (along > front) {
		discard;
	}
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float a = texture(noise_texture, vec2(around * 0.4, along * 0.09 - TIME * 1.9)).b - 0.5;
	float b = texture(noise_texture, vec2(around * 0.6 + 0.3, along * 0.12 - TIME * 2.6)).b - 0.5;
	float body = smoothstep(0.0, 0.7, facing) * power;
	float near = clamp(-6.0 / VERTEX.z, 0.15, 1.0);
	vec3 behind = textureLod(screen_texture, SCREEN_UV + vec2(a, b) * strength * body * near, 0.0).rgb;
	ALBEDO = behind + tint * (0.05 + max(a + b, 0.0) * 0.35) * body;
	ALPHA = body * smoothstep(0.4, 2.0, -VERTEX.z);
}
