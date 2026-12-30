shader_type spatial;
render_mode cull_disabled;
// Soft living light: stalks and bulbs that sway and pulse. Vertex colour green is
// height along the stalk.

uniform vec3 body_color : source_color = vec3(0.03, 0.12, 0.16);
uniform vec3 glow_color : source_color = vec3(0.12, 0.85, 1.0);
uniform vec3 tip_color : source_color = vec3(0.55, 0.35, 1.0);
uniform float energy = 1.8;
uniform float sway = 0.18;
varying float phase;

void vertex() {
	vec3 origin = NODE_POSITION_WORLD;
	phase = origin.x * 1.3 + origin.z * 0.9 + VERTEX.x * 4.0 + VERTEX.z * 3.0;
	float bend = COLOR.g * COLOR.g * sway;
	VERTEX.x += sin(TIME * 0.8 + phase * 0.4) * bend;
	VERTEX.z += cos(TIME * 0.63 + phase * 0.5) * bend;
}

void fragment() {
	float pulse = 0.55 + 0.45 * sin(TIME * 1.1 - COLOR.g * 4.0 + phase);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 light = mix(glow_color, tip_color, smoothstep(0.6, 1.0, COLOR.g) * 0.6);
	ALBEDO = body_color;
	ROUGHNESS = 0.35;
	EMISSION = light * energy * (0.06 + pow(COLOR.g, 3.0)) * (0.35 + pulse * 0.65) * (0.55 + rim);
}
