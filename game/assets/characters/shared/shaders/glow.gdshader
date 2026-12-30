shader_type spatial;
render_mode cull_back;
// Cyan inlay: living water behind glass. glow raises it when power is used.

uniform vec3 deep_color : source_color = vec3(0.0, 0.16, 0.30);
uniform vec3 glow_color : source_color = vec3(0.0, 0.72, 0.92);
uniform vec3 hot_color : source_color = vec3(0.62, 1.0, 1.0);
uniform sampler2D water_light : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform vec2 flow_tiling = vec2(1.6, 0.22);
uniform float flow_speed = 0.05;
uniform float idle_energy = 0.75;
uniform float active_energy = 3.2;
instance uniform float glow : hint_range(0.0, 1.0), instance_index(2) = 0.0;

void fragment() {
	// UV2.x runs along the inlay, UV2.y across it.
	float across = 1.0 - abs(UV2.y * 2.0 - 1.0);
	float ends = smoothstep(0.0, 0.18, UV2.x) * smoothstep(1.0, 0.8, UV2.x);
	vec2 uv = UV * vec2(6.0, 6.0) * flow_tiling.x + vec2(-TIME * flow_speed * (1.0 + glow * 3.0), 0.0);
	vec3 w = texture(water_light, uv).rgb;
	vec3 w2 = texture(water_light, uv * 0.47 + vec2(TIME * flow_speed * 0.6, 0.31)).rgb;
	float caustic = clamp(w.r * 0.8 + w2.r * 0.7, 0.0, 1.5);
	float core = smoothstep(0.0, 0.75, across) * mix(0.45, 1.0, ends);
	vec3 color = mix(deep_color, glow_color, clamp(core * (0.55 + w2.g * 0.7), 0.0, 1.0));
	color = mix(color, hot_color, clamp(caustic * core * 0.62 + glow * core * 0.4, 0.0, 1.0));
	ALBEDO = color * 0.35;
	EMISSION = color * mix(idle_energy, active_energy, glow) * (0.75 + 0.5 * core);
	ROUGHNESS = 0.24;
	SPECULAR = 0.6;
}
