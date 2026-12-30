shader_type sky;
// The far distance under water. At eye level it equals the fog colour, so the sea
// ceiling and floor melt into it with no line.

uniform vec3 above_color : source_color = vec3(0.2, 0.68, 0.76);
uniform vec3 level_color : source_color = vec3(0.06, 0.38, 0.5);
uniform vec3 below_color : source_color = vec3(0.02, 0.17, 0.28);
uniform vec3 sun_direction = vec3(0.3, 0.9, 0.2);
uniform vec3 sun_color = vec3(0.0);

void sky() {
	float height = EYEDIR.y;
	vec3 color = height > 0.0
		? mix(level_color, above_color, smoothstep(0.0, 1.0, height))
		: mix(level_color, below_color, smoothstep(0.0, 0.9, -height));
	vec3 bent = normalize(sun_direction + vec3(0.0, 1.1, 0.0));
	float glow = pow(max(dot(EYEDIR, bent), 0.0), 5.0);
	COLOR = color + above_color * sun_color * glow * 0.35 * smoothstep(0.0, 0.35, height);
}
