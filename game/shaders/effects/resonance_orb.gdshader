shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
// The skin of a ball of sound: thin rings race round a skin that shivers with them.

uniform vec3 hot : source_color = vec3(1.0, 0.36, 0.42);
uniform vec3 cool : source_color = vec3(0.5, 0.25, 1.0);
uniform float energy = 2.0;
uniform float shiver = 0.07;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
varying vec3 place;

void vertex() {
	place = normalize(VERTEX);
	float wave = sin(place.y * 4.0 - TIME * 14.0) + sin(place.x * 3.0 + TIME * 11.0) + sin(place.z * 3.5 - TIME * 9.0);
	VERTEX += NORMAL * wave * 0.33 * shiver;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.4);
	vec2 flow = vec2(atan(place.x, place.z) * 0.32, place.y * 0.5);
	float cloud = texture(noise_texture, flow + vec2(TIME * 0.12, -TIME * 0.21)).b;
	float other = texture(noise_texture, flow.yx * 1.7 - vec2(TIME * 0.17, 0.0)).b;
	float veins = smoothstep(0.08, 0.0, abs(cloud - other));
	float rings = pow(0.5 + 0.5 * sin(place.y * 16.0 - TIME * 13.0), 6.0);
	vec3 color = mix(hot, cool, rim * 0.8);
	ALBEDO = color * energy * (rim * 1.1 + veins * (0.35 + rim) + rings * 0.22);
}
