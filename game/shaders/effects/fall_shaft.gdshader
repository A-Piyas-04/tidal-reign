shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The shaft of disturbed water under falling wreckage.

uniform vec3 color : source_color = vec3(1.0, 0.5, 0.25);
uniform float energy = 0.12;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
instance uniform float age = 0.0;
varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	float edge = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.2);
	float streaks = texture(noise_texture, vec2(UV.x * 3.0, height * 0.02 + TIME * 0.35)).b;
	float fall = smoothstep(0.35, 0.9, streaks);
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	float behind = INV_PROJECTION_MATRIX[3][2] / (INV_PROJECTION_MATRIX[2][3] * raw + INV_PROJECTION_MATRIX[3][3]);
	float gap = raw > 0.0 ? VERTEX.z - behind : 100.0;
	float ends = smoothstep(0.0, 0.25, UV.y) * smoothstep(0.0, 1.2, gap);
	ALBEDO = color * energy * edge * ends * (0.10 + fall * fall * 0.9) * smoothstep(0.0, 0.12, age) * (0.6 + age * 0.8) * exp(VERTEX.z * 0.010) * smoothstep(0.5, 3.0, -VERTEX.z);
}
