shader_type sky;
// Sky from an upper-half panorama, with sea haze at the horizon, a soft sun disc
// and a lightning flash. The sun comes from the first DirectionalLight.

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
// Turns the picture around the vertical axis: 0 to 1 is a full circle.
uniform float rotation = 0.0;
uniform float energy = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform vec3 haze_color : source_color = vec3(0.8, 0.82, 0.86);
uniform float haze_energy = 1.0;
uniform float haze_height : hint_range(0.005, 0.5) = 0.06;
uniform float haze_strength : hint_range(0.0, 1.0) = 0.6;
uniform float sun_disc = 1.0;
// Set by the storm script. Lights the clouds from one direction.
uniform float flash = 0.0;
uniform vec3 flash_direction = vec3(0.0, 0.3, -1.0);

void sky() {
	float height = max(EYEDIR.y, 0.0);
	float turn = atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5 + rotation;
	vec2 uv = vec2(turn, clamp(1.0 - asin(height) / (PI * 0.5), 0.001, 0.9985));
	// The seam where the angle wraps would pick a tiny mipmap, so choose it here.
	vec3 color = textureLod(panorama, uv, AT_CUBEMAP_PASS ? 3.0 : 0.0).rgb * tint;
	color = max(mix(vec3(dot(color, vec3(0.2126, 0.7152, 0.0722))), color, saturation), vec3(0.0)) * energy;
	float haze = exp(-height / haze_height) * haze_strength;
	float around_flash = pow(max(dot(EYEDIR, normalize(flash_direction)) * 0.5 + 0.5, 0.0), 6.0);
	color += color * flash * 7.0 * around_flash + vec3(0.55, 0.68, 1.0) * flash * 0.16 * around_flash;
	color = mix(color, haze_color * haze_energy * (1.0 + flash * 2.5 * around_flash), haze);
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		float to_sun = dot(EYEDIR, LIGHT0_DIRECTION);
		float disc = smoothstep(0.99990, 0.99996, to_sun);
		color += LIGHT0_COLOR * LIGHT0_ENERGY * sun_disc * (disc * 9.0 + pow(max(to_sun, 0.0), 700.0) * 0.5) * smoothstep(-0.01, 0.01, EYEDIR.y);
	}
	COLOR = color;
}
