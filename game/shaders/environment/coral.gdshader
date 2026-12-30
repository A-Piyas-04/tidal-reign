shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Corals, sponges and other soft reef life. Vertex colour: red is baked shading,
// green is how much of the tip colour. Set tint per instance for variety:
//   mesh_instance.set_instance_shader_parameter("tint_shift", 0.0 to 1.0)

#include "triplanar.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.42, 0.13, 0.12);
uniform vec3 tip_color : source_color = vec3(0.95, 0.62, 0.42);
uniform sampler2D palette : source_color, filter_linear, repeat_enable, hint_default_white;
uniform bool use_palette = true;
instance uniform float tint_shift : hint_range(0.0, 1.0), instance_index(5) = 0.0;
uniform sampler2D detail_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 1.6;
uniform float glow = 0.05;
// Bend in the current. 0 for hard corals.
uniform float sway = 0.0;
uniform float sway_height = 1.0;
varying vec3 object_position;
varying vec3 object_normal;

void vertex() {
	object_position = VERTEX;
	object_normal = NORMAL;
	if (sway > 0.0) {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float bend = clamp(VERTEX.y / sway_height, 0.0, 1.5);
		bend *= bend * sway;
		float swell = TIME * 0.9 + dot(world.xz, vec2(0.31, 0.22));
		vec3 push = vec3(sin(swell), 0.0, cos(swell * 0.83)) + vec3(sin(TIME * 2.3 + world.x * 5.0 + world.y * 7.0), 0.0, cos(TIME * 2.0 + world.z * 6.0)) * 0.22;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(push * bend, 0.0)).xyz;
	}
}

void fragment() {
	vec3 normal = normalize(object_normal);
	vec3 weights = triplanar_weights(normal, 4.0);
	vec3 p = object_position * detail_scale;
	float detail = dot(triplanar(detail_texture, p, weights), vec3(0.4, 0.45, 0.15));
	vec3 low = base_color;
	vec3 high = tip_color;
	if (use_palette) {
		low = texture(palette, vec2(tint_shift + 0.0625, 0.25)).rgb;
		high = texture(palette, vec2(tint_shift + 0.0625, 0.75)).rgb;
	}
	vec3 color = mix(low, high, smoothstep(0.1, 1.0, COLOR.g + (detail - 0.4) * 0.35));
	color *= mix(0.6, 1.35, detail * 1.4);
	float shade = COLOR.r;
	ALBEDO = color * mix(0.35, 1.0, shade);
	AO = shade;
	AO_LIGHT_AFFECT = 0.2;
	ROUGHNESS = 0.72;
	SPECULAR = 0.35;
	BACKLIGHT = color * 0.35 * COLOR.g;
	EMISSION = color * glow * COLOR.g;
	vec3 surface = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 bent = triplanar_normal(detail_normal, p, weights, normal, 0.7) - normal;
	NORMAL = normalize(surface + (VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz * 0.8);
}
