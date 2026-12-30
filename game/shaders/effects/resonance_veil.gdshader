shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A curtain of sound: standing ripples that hang in the water and brighten where
// they meet rock. Closes the way out of a fight.

uniform vec3 color : source_color = vec3(1.0, 0.36, 0.1);
uniform float energy = 0.9;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
varying vec3 place;

void vertex() {
	place = VERTEX;
	VERTEX.z += sin(VERTEX.x * 0.22 + TIME * 0.6) * 0.9;
}

void fragment() {
	float bend = texture(noise_texture, place.xy * 0.018 + TIME * 0.01).b - 0.5;
	float rings = length(place.xy + vec2(0.0, 6.0)) * 1.0 + bend * 2.6 - TIME * 2.4;
	float line = pow(0.5 + 0.5 * sin(rings), 14.0) + 0.45 * pow(0.5 + 0.5 * sin(rings * 2.0 + 1.0), 20.0);
	float curtain = smoothstep(0.35, 0.95, texture(noise_texture, vec2(place.x * 0.05 + bend * 0.2, place.y * 0.006 - TIME * 0.05)).b);
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	float behind = INV_PROJECTION_MATRIX[3][2] / (INV_PROJECTION_MATRIX[2][3] * raw + INV_PROJECTION_MATRIX[3][3]);
	float gap = raw > 0.0 ? VERTEX.z - behind : 100.0;
	float contact = exp(-max(gap, 0.0) * 1.1);
	float edge = smoothstep(1.0, 0.25, length(vec2(UV.x * 2.0 - 1.0, UV.y * 2.0 - 1.1)));
	float near = smoothstep(1.0, 6.0, -VERTEX.z);
	float haze = exp(VERTEX.z * 0.012);
	ALBEDO = color * (line * 0.55 + curtain * 0.10 + contact * 0.5) * energy * edge * near * haze;
}
