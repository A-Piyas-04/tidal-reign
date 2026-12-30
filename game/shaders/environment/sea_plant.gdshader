shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Kelp and seagrass. Vertex colour: red is shading at the roots, green is height.


uniform vec3 root_color : source_color = vec3(0.07, 0.13, 0.04);
uniform vec3 tip_color : source_color = vec3(0.42, 0.45, 0.10);
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
uniform float sway = 0.9;
uniform float sway_speed = 0.7;
uniform float ripple = 0.05;
uniform float light_through = 0.8;
varying float tone;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = COLOR.g;
	float phase = TIME * sway_speed + dot(origin.xz, vec2(0.21, 0.17));
	// The bend travels up the stalk, as it does in a slow current.
	vec2 push = vec2(sin(phase - height * 1.9), cos(phase * 0.77 - height * 1.6) * 0.7) * height * height * sway;
	push += vec2(sin(TIME * 2.1 + world.y * 2.7 + world.x * 3.0), cos(TIME * 1.8 + world.y * 2.3 + world.z * 3.0)) * ripple * height;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push.x, -dot(push, push) * 0.12, push.y, 0.0)).xyz;
	tone = fract(sin(dot(floor(origin.xz * 3.0), vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 streaks = texture(noise_texture, UV * vec2(1.3, 0.35)).rgb;
	vec3 color = mix(root_color, tip_color, smoothstep(0.0, 1.0, COLOR.g + (streaks.b - 0.5) * 0.5));
	color *= mix(0.75, 1.2, tone) * mix(0.75, 1.2, streaks.b);
	ALBEDO = color * COLOR.r;
	AO = COLOR.r;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	BACKLIGHT = color * light_through;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
}
