shader_type spatial;
render_mode cull_back;
// Coated amber glass and lamps. `glow` brightens them as an attack warning.

uniform vec3 glass_color : source_color = vec3(0.16, 0.055, 0.01);
uniform vec3 light_color : source_color = vec3(1.0, 0.50, 0.10);
uniform float brightness = 0.9;
uniform float warning_brightness = 4.0;
uniform float edge_light : hint_range(0.0, 1.0) = 0.7;
instance uniform float glow : hint_range(0.0, 1.0), instance_index(2) = 0.0;

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = glass_color;
	METALLIC = 0.4;
	ROUGHNESS = 0.22;
	SPECULAR = 0.7;
	float shape = mix(1.0, pow(1.0 - facing, 1.6) * 1.6 + 0.16, edge_light);
	EMISSION = light_color * shape * mix(brightness, warning_brightness, glow) * COLOR.r;
}
