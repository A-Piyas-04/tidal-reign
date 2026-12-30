shader_type spatial;
render_mode specular_schlick_ggx;
// Resonance crystal: glassy facets over a glowing, cloudy core.
// charge (per instance): 0 is dormant, 1 is normal, above 1 while it reacts.

uniform vec3 core_color : source_color = vec3(0.02, 0.62, 0.95);
uniform vec3 edge_color : source_color = vec3(0.55, 0.97, 1.0);
uniform vec3 body_color : source_color = vec3(0.01, 0.12, 0.2);
uniform float energy = 1.7;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;
instance uniform float charge : instance_index(4) = 1.0;
varying vec3 object_position;
varying vec3 object_view;

void vertex() {
	object_position = VERTEX;
	object_view = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
}

void fragment() {
	vec3 inward = -normalize(object_view);
	float depth_light = 0.0;
	// Three slices behind the surface fake cloudy depth.
	for (int i = 1; i <= 3; i++) {
		vec3 p = object_position + inward * float(i) * 0.09;
		float cloud = texture(noise_texture, (p.xy + p.zz * 0.7) * 0.9 + float(i) * 0.31 + TIME * 0.006).b;
		depth_light += smoothstep(0.42, 0.8, cloud) / float(i);
	}
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.5);
	float pulse = 0.88 + 0.12 * sin(TIME * 1.6 + NODE_POSITION_WORLD.x * 1.3 + object_position.y * 2.0);
	float veins = pow(texture(noise_texture, object_position.xy * 0.8 + object_position.z).r, 3.0);
	ALBEDO = body_color;
	METALLIC = 0.0;
	ROUGHNESS = 0.08;
	SPECULAR = 0.9;
	vec3 light = core_color * (0.22 + depth_light * 0.55 + COLOR.r * 0.35) + edge_color * (rim * 0.55 + veins * 0.22);
	EMISSION = light * energy * pulse * charge;
}
