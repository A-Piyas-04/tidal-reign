shader_type spatial;
render_mode cull_back;
// A living eye: the iris lies behind a clear, bulging cornea, so it shifts with
// the view, catches light on its far side and carries a soft window reflection.

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
/// Middle of each iris on the texture and the painted iris radius.
uniform vec2 centre_a = vec2(0.705, 0.297);
uniform vec2 centre_b = vec2(0.293, 0.703);
uniform float painted_radius = 0.118;
/// Radius shown on the eyeball, in the same units.
uniform float iris_radius = 0.103;
uniform float pupil : hint_range(0.1, 0.6) = 0.30;
uniform float depth : hint_range(0.0, 1.0) = 0.42;
uniform vec3 iris_tint : source_color = vec3(0.86, 0.95, 1.0);
uniform float iris_gain = 2.1;
uniform float iris_light = 0.05;

varying float iris;
varying vec3 bowl;

void fragment() {
	vec2 centre = UV.x > UV.y ? centre_a : centre_b;
	vec2 at = (UV - centre) / iris_radius;
	// Directions of the texture axes on the eyeball.
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 tx = dFdx(UV);
	vec2 ty = dFdy(UV);
	float det = tx.x * ty.y - ty.x * tx.y;
	vec3 u_way = normalize((px * ty.y - py * tx.y) * sign(det) + 1e-9);
	vec3 v_way = normalize((py * tx.x - px * ty.x) * sign(det) + 1e-9);
	vec3 n = normalize(NORMAL);
	float r = length(at);
	// Refraction: the deeper middle of the iris moves furthest.
	float sink = depth * (1.0 - smoothstep(0.0, 1.05, r));
	vec2 slide = vec2(dot(VIEW, u_way), dot(VIEW, v_way)) / max(dot(VIEW, n), 0.35);
	vec2 seen = at - slide * sink;
	float s = length(seen);
	iris = 1.0 - smoothstep(0.93, 1.04, r);
	vec3 white = texture(albedo_map, centre + at * painted_radius * max(1.0, 1.0 + 0.08 * (r - 1.0))).rgb;
	white = mix(vec3(0.66, 0.62, 0.61), white, 0.45);
	vec3 fibres = texture(albedo_map, centre + seen * painted_radius * 0.97).rgb * iris_gain * iris_tint;
	// Pale ring round the pupil, dark ring at the rim.
	fibres *= mix(1.45, 0.92, smoothstep(pupil, 0.72, s)) * (1.0 - 0.72 * smoothstep(0.76, 1.02, s));
	fibres *= smoothstep(pupil - 0.05, pupil + 0.05, s);
	float ao = COLOR.r;
	vec3 c = mix(white * (1.0 - 0.35 * (1.0 - smoothstep(1.0, 1.16, r))), fibres, iris);
	ALBEDO = c * mix(0.30, 1.0, ao);
	EMISSION = fibres * iris * iris_light * ao;
	// The cornea curves more tightly than the ball; the iris behind it is a shallow bowl.
	float bulge = 1.0 - smoothstep(0.85, 1.25, r);
	vec3 way = u_way * at.x + v_way * at.y;
	NORMAL = normalize(n + way * 0.34 * bulge);
	bowl = normalize(n - way * 0.55);
	ROUGHNESS = mix(0.16, 0.05, bulge);
	SPECULAR = 0.55;
	// A soft window kept in view keeps the eyes alive in any light.
	vec3 mirror = reflect(-VIEW, NORMAL);
	float window = smoothstep(0.955, 0.985, dot(mirror, normalize(vec3(-0.27, 0.34, 0.90))));
	float bounce = smoothstep(0.90, 1.0, dot(mirror, normalize(vec3(0.35, -0.45, 0.82))));
	EMISSION += vec3(0.88, 0.95, 1.0) * (window * 0.75 + bounce * 0.05) * smoothstep(0.25, 0.7, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.7;
}

void light() {
	float open = clamp(dot(NORMAL, LIGHT) * 0.85 + 0.15, 0.0, 1.0);
	float cup = clamp(dot(bowl, LIGHT) * 0.9 + 0.1, 0.0, 1.0);
	DIFFUSE_LIGHT += mix(open, cup * 1.25, iris) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float a = max(ROUGHNESS * ROUGHNESS, 0.004);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	float f = 0.04 + 0.96 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += min(a * a / (PI * d * d), 60.0) * f * 0.25 * clamp(dot(NORMAL, LIGHT) * 2.0, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
