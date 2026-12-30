// Shared by the water surface and the underwater passes.

#define TAU_F 6.28318530718

// Set by WaterRegion: direction * wave number (xy), amplitude (z), angular speed (w).
uniform vec4 waves[8];
uniform int wave_count = 6;
// 1 is a plain sine. Higher values sharpen crests and flatten troughs.
uniform float crest_sharpness = 1.0;
uniform float wave_time = 0.0;
uniform vec3 sun_direction = vec3(0.4, 0.8, 0.4); // towards the sun, world space
uniform vec3 sun_color = vec3(1.0, 0.95, 0.88); // linear colour times energy

uniform sampler2DArray caustic_frames : filter_linear_mipmap, repeat_enable;

// One wave: (height, slope along its direction). WaterRegion.get_surface_height
// uses the same formula.
vec2 wave_shape(vec4 wave, vec2 point) {
	float phase = dot(wave.xy, point) + wave.w * wave_time;
	float lift = 0.5 + 0.5 * sin(phase);
	float body = pow(max(lift, 1e-4), crest_sharpness - 1.0);
	return wave.z * vec2(2.0 * body * lift - 1.0, crest_sharpness * body * cos(phase));
}

float caustics(vec2 point, float blur) {
	float frame = fract(wave_time / 4.2) * 32.0;
	vec2 uv = point * 0.23;
	float a = textureLod(caustic_frames, vec3(uv, floor(frame)), blur).r;
	float b = textureLod(caustic_frames, vec3(uv, mod(floor(frame) + 1.0, 32.0)), blur).r;
	float light = mix(a, b, fract(frame));
	return light * light * 2.1;
}
