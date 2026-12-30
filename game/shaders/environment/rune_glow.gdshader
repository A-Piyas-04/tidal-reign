shader_type spatial;
// Light running through carved channels. power (per instance) fades it in and out.

uniform vec3 color : source_color = vec3(0.12, 0.85, 1.0);
uniform float energy = 2.4;
uniform float flow_speed = 0.8;
instance uniform float power : instance_index(1) = 1.0;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float run = 0.6 + 0.4 * sin(world_position.y * 3.0 + length(world_position.xz) * 2.2 - TIME * flow_speed * 3.0);
	ALBEDO = mix(vec3(0.05, 0.08, 0.09), color * 0.2, power);
	EMISSION = color * energy * run * power;
	ROUGHNESS = 0.4;
}
