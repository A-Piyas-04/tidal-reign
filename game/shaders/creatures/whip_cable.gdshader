shader_type spatial;
render_mode cull_back;
// Armoured cable that thrashes about its root. Vertex colour green is the way up to
// the torn tip, which glows with stray current.

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec3 paint : source_color = vec3(0.07, 0.075, 0.085);
uniform vec3 hot : source_color = vec3(1.0, 0.45, 0.14);
uniform float thrash = 0.75;

void vertex() {
	float up = COLOR.g;
	float free = up * up;
	VERTEX.x += (sin(TIME * 6.1 - up * 4.2) + 0.45 * sin(TIME * 13.7 - up * 7.0)) * free * thrash;
	VERTEX.z += (cos(TIME * 4.9 - up * 3.6) + 0.4 * sin(TIME * 11.3 - up * 6.0)) * free * thrash * 0.8 + free * 0.7;
}

void fragment() {
	float wear = texture(detail, UV * vec2(1.0, 0.6)).r;
	ALBEDO = paint * mix(0.7, 1.6, wear);
	METALLIC = 0.6;
	ROUGHNESS = mix(0.4, 0.75, wear);
	float surge = pow(0.5 + 0.5 * sin(TIME * 21.0 - COLOR.g * 14.0), 5.0);
	EMISSION = hot * (smoothstep(0.84, 1.0, COLOR.g) * 7.0 + surge * COLOR.g * 1.4) * (0.8 + 0.2 * sin(TIME * 53.0));
}
