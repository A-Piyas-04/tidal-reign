shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Leaves, grass and shrubs that bend in the wind, with light passing through.
// The whole plant shades like one soft shape instead of as many separate cards. All its
// normals agree, so sun glints are off: a whole meadow would flash white at sunrise.

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.4;

group_uniforms shape;
// Middle of the crown above the origin. Below 0 for plants that all shade upwards.
uniform float crown_height = 0.3;
uniform float crown_radius = 0.8;
// 0 shades every leaf by itself, 1 shades the crown as a ball.
uniform float rounded : hint_range(0.0, 1.0) = 0.75;

group_uniforms look;
// How much light comes through the leaves.
uniform float translucency = 0.6;
// Share of straw-coloured tips and plants.
uniform float dryness : hint_range(0.0, 1.0) = 0.15;
uniform vec3 dry_color : source_color = vec3(0.86, 0.76, 0.46);
// Darkness deep inside the plant and at its foot.
uniform float depth_shade : hint_range(0.0, 1.0) = 0.55;
// Plants shrink away towards this distance. 0 keeps them.
instance uniform float reach = 0.0;

group_uniforms wind;
uniform float wind_strength = 0.06;
uniform float wind_speed = 1.3;
uniform vec2 wind_direction = vec2(0.8, 0.6);
// Height above the origin at which the bend reaches full strength.
uniform float stiffness_height = 1.0;

varying vec3 plant_tint;
varying float dry;
varying float inside;
varying vec3 crown_normal;

float hash(vec2 at) {
	at = fract(at * vec2(0.1031, 0.1137));
	at += dot(at, at.yx + 33.33);
	return fract((at.x + at.y) * at.x * 7.13);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float chance = hash(root.xz * 17.0);
	if (reach > 0.0) {
		// Every plant leaves at its own distance, so no edge can be seen.
		float away = distance(root, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		VERTEX *= 1.0 - smoothstep(0.62, 0.95, away / reach + (chance - 0.5) * 0.3);
	}
	vec3 out_from = VERTEX - vec3(0.0, crown_height, 0.0);
	float depth = length(out_from) / crown_radius;
	inside = smoothstep(0.15, 1.0, depth) * mix(1.0, smoothstep(-0.1, 0.8, VERTEX.y / stiffness_height), 0.7);

	// Meadows differ from place to place, and plants from their neighbours.
	float broad = sin(root.x * 0.071 + 1.3 * sin(root.z * 0.049)) * sin(root.z * 0.083 + 0.9 * sin(root.x * 0.037)) * 0.5 + 0.5;
	float tone = broad * 0.6 + chance * 0.4;
	plant_tint = mix(vec3(0.80, 0.93, 0.78), vec3(1.16, 1.08, 0.88), tone);
	dry = dryness * smoothstep(0.35, 1.0, broad * 0.45 + fract(chance * 7.7) * 0.75) * (0.4 + 0.6 * clamp(VERTEX.y / stiffness_height, 0.0, 1.0));

	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float bend = clamp(VERTEX.y / stiffness_height, 0.0, 1.6);
	bend *= bend;
	float gust = sin(TIME * wind_speed + dot(world.xz, wind_direction) * 0.35) * 0.6 + 0.4;
	float flutter = sin(TIME * wind_speed * 4.7 + dot(world, vec3(3.1, 2.3, 2.7))) * 0.25;
	vec2 push = wind_direction * (gust + flutter) * wind_strength * bend;
	// The basis only turns and scales evenly, so its transpose undoes it.
	mat3 turned = mat3(MODEL_MATRIX);
	float size = dot(turned[1], turned[1]);
	VERTEX += vec3(push.x, -length(push) * 0.2, push.y) * turned / size;
	crown_normal = normalize((MODELVIEW_MATRIX * vec4(out_from + vec3(0.0, crown_radius * 0.25, 0.0), 0.0)).xyz);
}

void fragment() {
	vec4 color = texture(albedo_texture, UV);
	// A crisp edge one pixel wide, however near or far the leaf is.
	float edge = (color.a - alpha_cut) / max(fwidth(color.a), 0.02) + 0.5;
	ALPHA = clamp(edge, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;

	vec3 leaf = color.rgb * tint * plant_tint;
	float grey = dot(color.rgb, vec3(0.3, 0.55, 0.15));
	leaf = mix(leaf, dry_color * (grey * 1.5 + 0.03), dry);
	float shade = mix(1.0 - depth_shade, 1.0, inside);
	ALBEDO = leaf * shade;
	ROUGHNESS = 0.62;
	SPECULAR = 0.15;
	AO = shade;
	BACKLIGHT = leaf * vec3(1.15, 1.2, 0.6) * translucency * shade;
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = 0.7;
	NORMAL = normalize(mix(NORMAL, crown_normal, rounded));
}
