shader_type spatial;
render_mode cull_disabled, alpha_to_coverage, depth_draw_opaque;
// Strand hair: two shifted highlights along each lock and a cheap sway.
// Vertex colour: r occlusion, g position root to tip, b lock tone, a flexibility.

uniform vec3 root_color : source_color = vec3(0.045, 0.048, 0.085);
uniform vec3 tip_color : source_color = vec3(0.125, 0.135, 0.225);
uniform vec3 shine_color : source_color = vec3(0.62, 0.70, 0.95);
uniform vec3 under_color : source_color = vec3(0.20, 0.25, 0.50);
uniform sampler2D strands : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D strand_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float solid : hint_range(0.0, 1.0) = 0.0;
uniform float shine : hint_range(0.0, 4.0) = 1.0;
uniform float idle_sway = 0.004;
/// Model-space push from acceleration and flow, set by the visual script.
instance uniform vec3 sway : instance_index(1) = vec3(0.0);
instance uniform float wet : hint_range(0.0, 1.0), instance_index(0) = 0.0;

varying vec3 strand_dir;
varying float strand_id;
varying float occlusion;

void vertex() {
	float flex = COLOR.a;
	float t = TIME * 1.7 + VERTEX.y * 9.0 + VERTEX.x * 14.0;
	VERTEX += (sway + vec3(sin(t), sin(t * 0.7) * 0.4, cos(t * 0.83)) * idle_sway * (1.0 + length(sway) * 25.0)) * flex;
}

void fragment() {
	vec4 s = texture(strands, UV);
	vec3 base = mix(root_color, tip_color, clamp(COLOR.g * 0.75 + 0.1, 0.0, 1.0) * (1.0 - 0.6 * solid));
	occlusion = mix(0.30, 1.0, COLOR.r) * mix(0.5, 1.0, s.b);
	ALBEDO = base * mix(0.55, 1.5, s.r) * (COLOR.b * 1.25) * mix(1.0, 0.55, wet) * mix(0.78, 1.0, COLOR.r);
	strand_id = s.g;
	vec3 n = texture(strand_normal, UV).rgb;
	n.xy = n.xy * 2.0 - 1.0;
	vec3 geo = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(geo + TANGENT * n.x * 0.9);
	strand_dir = normalize(BINORMAL + geo * (s.g - 0.5) * 0.28);
	ROUGHNESS = mix(0.52, 0.34, wet);
	SPECULAR = 0.5;
	AO = mix(0.66, 1.0, occlusion);
	// Sky light catching the outer strands keeps the shape readable in shade.
	EMISSION = under_color * pow(1.0 - clamp(dot(geo, VIEW), 0.0, 1.0), 3.0) * 0.025 * s.r * occlusion;
	// Sheen of the open sky along each strand: keeps the back of the head, which
	// the player sees most, from turning into one dark shape.
	vec3 sky = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + VIEW * 0.8);
	float along = dot(normalize(strand_dir + geo * (s.g - 0.5) * 0.35), sky);
	EMISSION += shine_color * pow(max(1.0 - along * along, 0.0), 7.0) * (0.25 + s.r) * 0.020 * occlusion;
	AO_LIGHT_AFFECT = 0.5;
	// The cap thins out strand by strand at the hairline.
	float edge = clamp((COLOR.g * 1.5 - s.g) * 4.0, 0.0, 1.0);
	// Fine wisps close into one point and wide locks stop short of the last loose
	// texels; otherwise the tips break up into floating specks.
	float wisp = step(0.5, fract(UV.x)) * smoothstep(0.45, 0.75, COLOR.g);
	float cover = max(s.a, wisp) * mix(smoothstep(0.99, 0.90, COLOR.g), 1.0, wisp);
	ALPHA = mix(cover, edge, solid);
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(strands, 0));
}

float strand(vec3 t, vec3 h, float power) {
	float th = dot(t, h);
	return smoothstep(-1.0, 0.0, th) * pow(max(1.0 - th * th, 0.0), power * 0.5);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float diffuse = clamp(ndl * 0.7 + 0.3, 0.0, 1.0);
	DIFFUSE_LIGHT += diffuse * diffuse * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	vec3 t1 = normalize(strand_dir + NORMAL * (0.10 + (strand_id - 0.5) * 0.22));
	vec3 t2 = normalize(strand_dir + NORMAL * (-0.16 + (strand_id - 0.5) * 0.30));
	float grip = mix(1.0, 2.2, wet);
	vec3 spec = shine_color * strand(t1, h, 120.0 * grip) * 0.07 * grip + under_color * strand(t2, h, 22.0) * 0.06;
	SPECULAR_LIGHT += spec * shine * occlusion * clamp(ndl * 1.4 + 0.35, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR;
}
