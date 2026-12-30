// Smooth three-dimensional noise from a flat texture, and the colours of plasma.

uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

float cloud(vec3 p) {
	float a = textureLod(noise_texture, p.xy + p.z * vec2(0.37, 0.71), 1.5).b;
	float b = textureLod(noise_texture, p.zx + p.y * vec2(0.53, 0.29) + 0.4, 1.5).b;
	return (a + b) * 0.5;
}

// From dark through the colour to white as the heat rises from 0 to 1.
vec3 heat_color(float heat, vec3 deep, vec3 color, vec3 heart) {
	vec3 result = mix(deep, color, smoothstep(0.05, 0.5, heat));
	return mix(result, heart, smoothstep(0.62, 1.0, heat));
}
