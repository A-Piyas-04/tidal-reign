shader_type spatial;
// Ground for sculpted level meshes. No UVs needed. Flat ground is sand, steep
// ground is rock, high ground can be grass, and a wet band follows the waterline.
// Vertex colour overrides: red adds rock, green adds grass, blue adds path sand.

group_uniforms sand;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sand_scale = 0.33;
uniform vec3 sand_tint : source_color = vec3(1.0);

group_uniforms seabed;
// Rippled sand that replaces the beach sand below the waterline.
uniform sampler2D seabed_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D seabed_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float seabed_scale = 0.13;
uniform vec3 seabed_tint : source_color = vec3(1.0);

group_uniforms rock;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rock_scale = 0.22;
uniform vec3 rock_tint : source_color = vec3(1.0);
// Slope at which rock takes over: 0 is flat, 1 is vertical.
uniform float rock_start : hint_range(0.0, 1.0) = 0.22;
uniform float rock_full : hint_range(0.0, 1.0) = 0.42;

group_uniforms grass;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grass_scale = 0.3;
uniform vec3 grass_tint : source_color = vec3(1.0);
// World height where grass begins. Set it very high for none.
uniform float grass_height = 1000.0;
uniform float grass_blend = 1.5;

group_uniforms water;
uniform float water_height = 0.0;
uniform float wet_reach = 0.55;
uniform sampler2D noise_texture : filter_linear_mipmap, repeat_enable;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Two offset copies blended by noise hide the repeat.
vec3 varied(sampler2D map, vec2 uv, float mask) {
	return mix(texture(map, uv).rgb, texture(map, uv.yx * 0.83 + 0.41).rgb, mask);
}

void fragment() {
	vec3 normal = normalize(world_normal);
	vec3 weights = pow(abs(normal), vec3(5.0));
	weights /= weights.x + weights.y + weights.z;
	float broad = texture(noise_texture, world_position.xz * 0.019).b;
	float medium = texture(noise_texture, world_position.xz * 0.11).b;
	float patches = smoothstep(0.42, 0.58, broad);

	vec2 top = world_position.xz;
	vec3 sand = varied(sand_albedo, top * sand_scale, patches) * sand_tint;
	vec3 sand_bump = varied(sand_normal, top * sand_scale, patches);
	vec3 sand_surface = varied(sand_arm, top * sand_scale, patches);

	float under = smoothstep(0.1, -1.2, world_position.y - water_height + (medium - 0.5) * 0.5);
	if (under > 0.01) {
		sand = mix(sand, varied(seabed_albedo, top * seabed_scale, patches) * seabed_tint, under);
		sand_bump = mix(sand_bump, varied(seabed_normal, top * seabed_scale, patches), under);
	}

	vec3 p = world_position * rock_scale;
	vec3 rock = texture(rock_albedo, p.zy).rgb * weights.x + texture(rock_albedo, p.xz).rgb * weights.y + texture(rock_albedo, p.xy).rgb * weights.z;
	vec3 rock_surface = texture(rock_arm, p.zy).rgb * weights.x + texture(rock_arm, p.xz).rgb * weights.y + texture(rock_arm, p.xy).rgb * weights.z;
	vec3 nx = texture(rock_normal, p.zy).rgb * 2.0 - 1.0;
	vec3 ny = texture(rock_normal, p.xz).rgb * 2.0 - 1.0;
	vec3 nz = texture(rock_normal, p.xy).rgb * 2.0 - 1.0;
	// From afar a much larger copy takes over, which hides the repeat.
	float far = smoothstep(14.0, 70.0, length(VERTEX));
	vec3 q = world_position * rock_scale * 0.17;
	vec3 large = texture(rock_albedo, q.zy + 0.37).rgb * weights.x + texture(rock_albedo, q.xz).rgb * weights.y + texture(rock_albedo, q.xy + 0.61).rgb * weights.z;
	rock = mix(rock, large * 1.05, 0.3 + far * 0.6);
	vec3 fx = texture(rock_normal, q.zy + 0.37).rgb * 2.0 - 1.0;
	vec3 fz = texture(rock_normal, q.xy + 0.61).rgb * 2.0 - 1.0;
	nx = mix(nx, fx * vec3(1.3, 1.3, 1.0), far * 0.85);
	nz = mix(nz, fz * vec3(1.3, 1.3, 1.0), far * 0.85);
	rock *= rock_tint * mix(0.8, 1.15, broad);

	float slope = 1.0 - normal.y;
	float rockiness = smoothstep(rock_start, rock_full, slope + (rock_surface.r - 0.5) * 0.12 + (medium - 0.5) * 0.12);
	rockiness = clamp(rockiness + COLOR.r * step(COLOR.r, 0.999) , 0.0, 1.0);
	float grassiness = smoothstep(0.0, grass_blend, world_position.y - grass_height + (medium - 0.5) * 2.5) * (1.0 - rockiness);
	grassiness = clamp(grassiness * (1.0 - COLOR.b * step(COLOR.b, 0.999)), 0.0, 1.0);

	vec3 albedo = mix(sand, rock, rockiness);
	vec3 surface = mix(sand_surface, rock_surface, rockiness);
	vec3 flat_bump = vec3(sand_bump.xy * 2.0 - 1.0, 0.0);
	if (grassiness > 0.01) {
		vec3 grass = varied(grass_albedo, top * grass_scale, patches) * grass_tint;
		albedo = mix(albedo, grass, grassiness);
		flat_bump = mix(flat_bump, vec3(varied(grass_normal, top * grass_scale, patches).xy * 2.0 - 1.0, 0.0), grassiness);
	}

	// Wet sand is darker and shinier; just below the surface light bleaches it.
	float above = world_position.y - water_height + (medium - 0.5) * 0.3;
	float wet = (1.0 - smoothstep(wet_reach * 0.35, wet_reach, above)) * (1.0 - grassiness);
	albedo *= mix(1.0, 0.56, wet * (1.0 - under * 0.55));
	ALBEDO = albedo * mix(0.9, 1.08, broad);
	ROUGHNESS = mix(clamp(surface.g, 0.45, 1.0), mix(0.28, 0.5, rockiness), wet * (1.0 - under));
	AO = mix(1.0, surface.r, 0.8);
	SPECULAR = 0.4;

	// Whiteout blend of the tangent normals in world space.
	vec3 rock_world = normalize(
		vec3(0.0, nx.yx) * weights.x + vec3(ny.x, 0.0, -ny.y) * weights.y + vec3(nz.xy, 0.0) * weights.z + normal * 1.1);
	vec3 sand_world = normalize(vec3(flat_bump.x, 0.0, -flat_bump.y) * mix(0.9, 0.35, wet) + normal);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(sand_world, rock_world, rockiness), 0.0)).xyz);
}
