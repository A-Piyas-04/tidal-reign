shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Leaves, grass and shrubs that bend in the wind, with light passing through.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D arm_texture : filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.38;
uniform float wind_strength = 0.06;
uniform float wind_speed = 1.3;
uniform vec2 wind_direction = vec2(0.8, 0.6);
// Height above the origin at which the bend reaches full strength.
uniform float stiffness_height = 1.0;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bend = clamp(VERTEX.y / stiffness_height, 0.0, 3.0);
	bend *= bend;
	float gust = sin(TIME * wind_speed + dot(world.xz, wind_direction) * 0.35) * 0.6 + 0.4;
	float flutter = sin(TIME * wind_speed * 4.7 + dot(world, vec3(3.1, 2.3, 2.7))) * 0.25;
	vec2 push = wind_direction * (gust + flutter) * wind_strength * bend;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push.x, -length(push) * 0.2, push.y, 0.0)).xyz;
}

void fragment() {
	vec4 color = texture(albedo_texture, UV);
	vec3 arm = texture(arm_texture, UV).rgb;
	ALBEDO = color.rgb * tint;
	ALPHA = color.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = max(arm.g, 0.45);
	AO = arm.r;
	SPECULAR = 0.3;
	BACKLIGHT = color.rgb * tint * 0.55;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
