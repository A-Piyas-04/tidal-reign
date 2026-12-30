shader_type spatial;
// Painted and bare steel, concrete and rubber for everything people built.
// One paint colour, a tiling surface for detail, and damage laid over it: worn
// edges, rust, streaks and dirt. UVs are in metres times the material's tiling.
// Vertex colour: red is baked shading, green marks bevelled edges.

uniform vec3 paint_color : source_color = vec3(0.3, 0.32, 0.34);
uniform sampler2D detail_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_arm : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
// Average brightness of the detail picture, so any picture can sit under any paint.
uniform float detail_level = 0.2;
uniform float detail_strength : hint_range(0.0, 1.5) = 0.6;
uniform float normal_strength = 1.0;
uniform float uv_scale = 1.0;
uniform float roughness = 0.55;
uniform float metallic = 0.0;

group_uniforms damage;
uniform sampler2D noise_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float edge_wear : hint_range(0.0, 1.0) = 0.6;
uniform vec3 bare_color : source_color = vec3(0.45, 0.46, 0.47);
uniform float rust_amount : hint_range(0.0, 1.0) = 0.25;
uniform float grime_amount : hint_range(0.0, 1.0) = 0.5;
uniform float streak_amount : hint_range(0.0, 1.0) = 0.4;
uniform vec3 grime_color : source_color = vec3(0.05, 0.05, 0.045);
// Stains follow the world, so repeated wall modules do not match. Turn off for
// anything that moves.
uniform bool stains_in_world = false;
instance uniform float variation : instance_index(0) = 0.0;

group_uniforms stripes;
uniform bool hazard_stripes = false;
uniform vec3 stripe_color : source_color = vec3(0.03, 0.03, 0.035);
uniform float stripe_width = 0.24;

group_uniforms grating;
uniform bool grating = false;
uniform vec2 grating_cell = vec2(0.045, 0.12);

varying vec3 stain_position;
varying vec3 stain_normal;
varying vec3 object_position;

void vertex() {
	object_position = VERTEX;
	stain_position = stains_in_world ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : VERTEX + variation * vec3(7.3, 0.0, 3.1);
	stain_normal = stains_in_world ? normalize(MODEL_NORMAL_MATRIX * NORMAL) : NORMAL;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 picture = texture(detail_albedo, uv).rgb;
	vec3 arm = texture(detail_arm, uv).rgb;
	float detail = dot(picture, vec3(0.3, 0.59, 0.11)) / detail_level;
	vec3 color = paint_color * mix(1.0, clamp(detail, 0.0, 2.5), detail_strength);
	if (hazard_stripes) {
		float along = (object_position.x + object_position.y + object_position.z) / stripe_width;
		float soft = clamp(fwidth(along) * 1.2, 0.001, 0.5);
		float wave = abs(fract(along) - 0.5) * 2.0;
		color = mix(stripe_color, color, smoothstep(0.5 - soft, 0.5 + soft, wave));
	}

	// Stains on the face's own plane: upright faces get streaks that run down.
	vec3 side = abs(stain_normal);
	vec2 plane = side.y > 0.7 ? stain_position.xz : (side.x > side.z ? stain_position.zy : stain_position.xy);
	// Opposite faces must not mirror each other.
	plane.x += 13.7 * step(0.0, stain_normal.x + stain_normal.z);
	float upright = 1.0 - smoothstep(0.5, 0.8, side.y);
	vec3 broad = texture(noise_texture, plane * 0.13 + 0.17).rgb;
	vec3 fine = texture(noise_texture, plane * 0.9).rgb;
	float streaks = texture(noise_texture, vec2(plane.x * 1.1, plane.y * 0.07) + 0.3).b;
	streaks = smoothstep(0.5, 0.82, streaks) * upright;

	float shade = COLOR.r;
	float edge = COLOR.g;
	float rough = mix(roughness, clamp(roughness * (0.45 + arm.g), 0.0, 1.0), 0.7);
	float metal = metallic;

	float dirt = grime_amount * clamp((1.0 - shade) * 1.3 + smoothstep(0.45, 1.0, broad.b * 0.8 + fine.b * 0.2) * 0.5 + (1.0 - upright) * 0.1, 0.0, 1.0);
	color = mix(color, grime_color + color * 0.22, dirt * 0.8);
	rough = mix(rough, 0.88, dirt * 0.7);
	metal *= 1.0 - dirt * 0.6;
	color = mix(color, grime_color + color * 0.35, streaks * streak_amount);

	float worn = edge * edge_wear * smoothstep(0.38, 0.62, fine.b * 0.6 + broad.b * 0.4);
	color = mix(color, bare_color * (0.6 + fine.g * 0.7), worn);
	metal = mix(metal, 0.85, worn);
	rough = mix(rough, 0.38, worn);

	// Rust starts in creases, on edges and under streaks, and creeps outwards.
	float weak = broad.b * 0.62 + fine.b * 0.38 + (1.0 - shade) * 0.25 + edge * 0.1 + streaks * 0.08;
	float corrosion = smoothstep(1.02 - rust_amount * 0.62, 1.12 - rust_amount * 0.62, weak);
	float stain = smoothstep(0.90 - rust_amount * 0.62, 1.12 - rust_amount * 0.62, weak);
	vec3 rust = mix(vec3(0.05, 0.02, 0.012), vec3(0.17, 0.07, 0.032), clamp(fine.r * 0.9 + detail * 0.25 - 0.1, 0.0, 1.0));
	color = mix(color, color * vec3(0.75, 0.5, 0.36), stain * 0.55);
	color = mix(color, rust, corrosion);
	metal *= 1.0 - corrosion;
	rough = mix(rough, 0.92, corrosion);

	if (grating) {
		vec2 cells = UV / grating_cell;
		vec2 width = fwidth(cells);
		vec2 bar = smoothstep(vec2(0.5) - width, vec2(0.5) + width, abs(fract(cells) - 0.5) * 2.0 + vec2(-0.12, -0.24));
		float solid = max(bar.x, bar.y);
		// Too fine to draw: become an even dark plate instead of shimmering.
		float far = smoothstep(0.35, 0.8, max(width.x, width.y * 0.7));
		ALPHA = mix(solid, 1.0, far);
		ALPHA_SCISSOR_THRESHOLD = 0.45;
		color *= mix(1.0, 0.5, far);
	}

	ALBEDO = color * mix(0.8, 1.0, shade);
	AO = mix(0.4, 1.0, shade) * mix(1.0, arm.r, 0.6);
	AO_LIGHT_AFFECT = 0.2;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.45;
	NORMAL_MAP = texture(detail_normal, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - dirt * 0.3);
}
