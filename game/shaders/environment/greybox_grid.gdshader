shader_type spatial;
// Prototype surface: flat colour with a 1 m world grid, for judging scale and speed.

instance uniform vec3 base_color : source_color = vec3(0.55, 0.58, 0.6);
uniform float line_strength = 0.16;

varying vec3 world_position;
varying vec3 world_normal;

float grid(vec2 point, float spacing, float width) {
	vec2 scaled = point / spacing;
	vec2 pixel = fwidth(scaled);
	vec2 from_line = abs(fract(scaled - 0.5) - 0.5);
	vec2 line = 1.0 - smoothstep(vec2(width), vec2(width) + pixel * 1.5, from_line);
	// Fade out once lines are thinner than a pixel.
	return max(line.x, line.y) * clamp(1.0 - max(pixel.x, pixel.y) * 2.0, 0.0, 1.0);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 facing = abs(world_normal);
	vec2 plane = world_position.xz;
	if (facing.x > facing.y && facing.x > facing.z) {
		plane = world_position.zy;
	} else if (facing.z > facing.y) {
		plane = world_position.xy;
	}
	float lines = max(grid(plane, 1.0, 0.012) * 0.6, grid(plane, 5.0, 0.006));
	ALBEDO = base_color * (1.0 - lines * line_strength * 2.0);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
