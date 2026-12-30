shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Tongues of fire. One mesh holds several upright cards that turn to the camera.
// VERTEX is the foot of the card, UV its corner (0-1, up is 1), UV2 size and seed.

uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform float energy = 2.0;
uniform vec3 hot : source_color = vec3(1.0, 0.66, 0.20);
uniform vec3 middle : source_color = vec3(1.0, 0.29, 0.03);
uniform vec3 cool : source_color = vec3(0.42, 0.035, 0.008);
// How far the tips are pushed by the wind, in metres.
uniform vec2 lean = vec2(0.5, 0.15);
instance uniform float strength : hint_range(0.0, 1.0) = 1.0;
varying flat float seed;

void vertex() {
	seed = UV2.y;
	float size = UV2.x * (0.35 + 0.65 * strength);
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX * (0.4 + 0.6 * strength), 1.0)).xyz;
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	float breathe = 0.86 + 0.14 * sin(TIME * (3.1 + seed) + seed * 40.0);
	vec3 at = foot + right * (UV.x - 0.5) * size * 0.95 + vec3(0.0, UV.y * size * 1.6 * breathe - 0.08, 0.0);
	at.xz += lean * UV.y * UV.y * size * 0.7;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float time = TIME * (0.85 + seed * 0.3) + seed * 13.0;
	float high = UV.y;
	// Broad curls bend the tongue, fine ones tear its edge, both rushing upwards.
	float curl = texture(flow_texture, vec2(UV.x * 0.22 + seed, high * 0.32 - time * 0.62)).g - 0.5;
	float across = (UV.x - 0.5) * 2.0 + curl * 0.95 * high;
	float wide = 0.62 * pow(1.0 - high, 0.55) * smoothstep(-0.12, 0.16, high) + 0.04;
	float body = 1.0 - abs(across) / wide;
	// Most of the card is empty: stop there before the costly part.
	if (body < -1.1) {
		discard;
	}
	vec2 fine_uv = vec2(across * 0.30 + seed * 3.0, high * 0.42 - time * 0.95);
	float fine = texture(flow_texture, fine_uv).g;
	float finest = texture(flow_texture, fine_uv * 2.3 + 0.4).g;
	float heat = body * 0.85 + (fine - 0.5) * 1.5 * (0.35 + high) + (finest - 0.5) * 0.6 - high * 0.42 + 0.12;
	heat *= smoothstep(1.0, 0.8, abs(UV.x - 0.5) * 2.0) * smoothstep(1.0, 0.85, high);
	// A ragged foot: the fire licks over the floor instead of standing on a line.
	heat -= (1.0 - smoothstep(0.03, 0.2, high)) * (0.25 + 1.7 * fine);
	float cover = smoothstep(0.02, 0.30, heat);
	vec3 color = mix(cool, middle, smoothstep(0.05, 0.38, heat));
	color = mix(color, hot, smoothstep(0.38, 0.95, heat));
	ALBEDO = color * energy * cover * strength;
	// Thick flame hides a little of what is behind it, thin flame only adds light.
	ALPHA = cover * mix(0.45, 0.8, smoothstep(0.1, 0.6, heat)) * strength;
}
