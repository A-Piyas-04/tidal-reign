shader_type canvas_item;
render_mode blend_add, unshaded;
// One patch of the wake map. Red is foam, green is how far the water is raised.
// The colour carries strength, age (0-1) and a random number.

uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
varying vec4 patch_data;

void vertex() {
	patch_data = COLOR;
}

void fragment() {
	vec2 offset = UV * 2.0 - 1.0;
	float from_centre = length(offset);
	float age = patch_data.g;
	float fade = (1.0 - age) * (1.0 - age);
	float noise = texture(foam_texture, UV * 0.22 + patch_data.b * 7.3).b;
	float disc = 1.0 - smoothstep(0.25, 1.0, from_centre + (noise - 0.5) * 0.5);
	float ring = exp(-pow((from_centre - 0.72) * 6.0, 2.0)) * smoothstep(1.0, 0.85, from_centre);
	float strength = patch_data.r;
	COLOR = vec4(disc * fade * strength * 0.85, ring * noise * noise * fade * strength * 0.12, 0.0, 1.0);
}
