shader_type spatial;
render_mode cull_disabled, depth_draw_always;

// Set by WaterRegion: direction * wave number (xy), amplitude (z), angular speed (w).
uniform vec4 waves[3];
uniform float wave_time = 0.0;

group_uniforms colour;
uniform vec3 shallow_color : source_color = vec3(0.16, 0.62, 0.62);
uniform vec3 deep_color : source_color = vec3(0.02, 0.16, 0.25);
uniform vec3 foam_color : source_color = vec3(0.9, 0.97, 0.98);
// How quickly the water hides what is behind it, per metre.
uniform float absorption = 0.22;
uniform float foam_width = 0.45;

group_uniforms ripples;
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ripple_scale = 0.11;
uniform float ripple_strength = 0.32;
uniform float ripple_speed = 0.018;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 world_position;
varying vec2 wave_slope;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = 0.0;
	wave_slope = vec2(0.0);
	for (int i = 0; i < 3; i++) {
		float phase = dot(waves[i].xy, world_position.xz) + waves[i].w * wave_time;
		height += waves[i].z * sin(phase);
		wave_slope += waves[i].z * waves[i].xy * cos(phase);
	}
	VERTEX.y += height;
	world_position.y += height;
}

void fragment() {
	vec2 drift = vec2(ripple_speed * wave_time);
	vec2 uv = world_position.xz * ripple_scale;
	vec2 ripple = texture(ripple_normal, uv + drift).xy + texture(ripple_normal, uv * 1.7 - drift.yx * vec2(1.0, -0.7)).xy - 1.0;
	// Ripples fade with distance, which stops the horizon from shimmering.
	float ripple_fade = 1.0 / (1.0 + length(VERTEX) * 0.02);
	vec2 slope = -wave_slope + ripple * ripple_strength * ripple_fade;
	vec3 surface_normal = normalize(vec3(slope.x, 1.0, slope.y));
	if (!FRONT_FACING) {
		surface_normal = -surface_normal;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(surface_normal, 0.0)).xyz);

	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	float thickness = max(VERTEX.z - behind.z / behind.w, 0.0);

	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
	if (FRONT_FACING) {
		float hidden = 1.0 - exp(-thickness * absorption);
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
		float foam = 1.0 - smoothstep(0.0, foam_width, thickness + ripple.x * 0.35);
		ALBEDO = mix(mix(shallow_color, deep_color, hidden), foam_color, foam);
		ROUGHNESS = mix(ROUGHNESS, 0.8, foam);
		ALPHA = clamp(max(mix(0.3, 0.97, hidden), max(fresnel, foam * 0.85)), 0.0, 1.0);
	} else {
		ALBEDO = shallow_color;
		EMISSION = shallow_color * (0.25 + 0.5 * clamp(ripple.x + ripple.y + 0.3, 0.0, 1.0));
		ALPHA = 0.7;
	}
}
