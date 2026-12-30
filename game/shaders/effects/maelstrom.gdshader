shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The Sovereign's whirlpool: a tall funnel of streaked, foaming water. Drawn on the
// effect tube; radius and height are shaped here.

uniform vec3 foam_color : source_color = vec3(0.42, 0.68, 0.8);
uniform vec3 water_color : source_color = vec3(0.05, 0.25, 0.36);
uniform float waist = 5.5;
uniform float mouth = 20.0;
uniform float height = 30.0;
uniform float twist = 5.0;
uniform float speed = 0.42;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
instance uniform float amount = 0.0;
instance uniform float seed = 0.0;
varying vec2 place;

void vertex() {
	float up = clamp(VERTEX.y, 0.0, 1.0);
	float angle = atan(VERTEX.x, VERTEX.z);
	float radius = mix(waist, mouth, pow(up, 1.7)) * (0.7 + 0.3 * amount) * (1.0 - seed * 0.28);
	radius *= 1.0 + 0.07 * sin(angle * 3.0 + TIME * 2.0 + up * 6.0 + seed * 9.0);
	vec2 sway = vec2(sin(TIME * 0.9 + up * 3.0), cos(TIME * 0.7 + up * 2.6)) * up * 1.4;
	VERTEX = vec3(sin(angle) * radius + sway.x, up * height, cos(angle) * radius + sway.y);
	place = vec2(angle / 6.28318, up);
}

void fragment() {
	float turn = place.x + place.y * twist * 0.16 - TIME * speed * mix(1.3, 0.7, place.y) + seed;
	float broad = texture(noise_texture, vec2(turn * 2.0, place.y * 0.22 + seed)).b;
	float fine = texture(noise_texture, vec2(turn * 4.0, place.y * 0.6 - TIME * 0.05)).r;
	float streak = smoothstep(0.35, 1.15, broad * 0.8 + fine * 0.5);
	float ends = smoothstep(0.0, 0.10, place.y) * smoothstep(1.0, 0.35, place.y);
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	float behind = INV_PROJECTION_MATRIX[3][2] / (INV_PROJECTION_MATRIX[2][3] * raw + INV_PROJECTION_MATRIX[3][3]);
	float gap = raw > 0.0 ? VERTEX.z - behind : 100.0;
	float haze = exp(VERTEX.z * 0.012);
	ALBEDO = mix(water_color, foam_color, streak * haze);
	ALPHA = clamp(0.05 + streak * 0.42, 0.0, 1.0) * ends * amount * clamp(gap / 1.5, 0.0, 1.0) * smoothstep(1.5, 8.0, -VERTEX.z) * (0.35 + 0.65 * haze);
}
