shader_type spatial;
render_mode fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap, vertex_lighting;
// Rolling waves drawn in towards the hero along a spiral. UV.x runs across a wave from
// its inner foot to its outer one, UV.y along it from the rim inwards. UV2.x is its number.

#include "vortex_common.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform float arms = 5.0;
uniform float winding = 0.42;
uniform float inner_reach = 2.3;
uniform vec3 deep_color : source_color = vec3(0.01, 0.17, 0.24);
uniform vec3 body_color : source_color = vec3(0.06, 0.47, 0.55);
uniform vec3 foam_color : source_color = vec3(0.86, 0.95, 0.98);
uniform vec3 power_color : source_color = vec3(0.05, 0.75, 1.0);
uniform float power = 0.5;

vec3 wave(vec2 uv, float arm) {
	float along = uv.y;
	float around = arm / arms + turn * 0.8 + along * winding + arm * 0.013;
	vec2 edge = rim_at(around);
	float swell = textureLod(flow_texture, vec2(arm * 0.37 + 0.1, along * 0.55 - turn * 1.1), 4.0).g;
	float size = pow(sin(clamp(along * 0.93 + 0.05, 0.0, 1.0) * 3.14159), 0.7) * (0.7 + 1.1 * swell) * tall;
	float reach = mix(edge.x * 0.95, min(inner_reach, edge.x * 0.5), pow(along, 0.8));
	float lift = pow(sin(uv.x * 3.14159), 1.3);
	// The crest leans inwards and falls over, like a breaker.
	float across = (uv.x - 0.55) * 1.7 * (0.35 + size * 0.75) - lift * lift * size * 0.55;
	float ground = edge.y * reach / max(edge.x, 0.1);
	float floating = sin(arm * 2.4 + turn * 3.0) * 1.3 + 1.0 + (0.5 - along) * 2.0;
	float y = mix(ground - 0.06, floating, submerged) + lift * size * 0.95;
	return place(around, reach + across, y);
}

void vertex() {
	float arm = UV2.x;
	VERTEX = wave(UV, arm);
	vec3 across = wave(UV + vec2(0.02, 0.0), arm) - VERTEX;
	vec3 along = wave(UV + vec2(0.0, 0.01), arm) - VERTEX;
	NORMAL = normalize(cross(across, along) + vec3(0.0, 1e-5, 0.0));
	NORMAL *= NORMAL.y < 0.0 && UV.x > 0.5 ? -1.0 : 1.0;
}

void fragment() {
	float seed = UV2.x * 0.37;
	vec3 broad = texture(flow_texture, vec2(UV.x * 0.7 + seed, UV.y * 2.2 - turn * 5.0)).rgb;
	vec3 fine = texture(flow_texture, vec2(UV.x * 1.9 + seed, UV.y * 5.0 - turn * 9.0)).rgb;
	vec3 lace = texture(foam_texture, vec2(UV.x * 0.6 + seed, UV.y * 2.4 - turn * 5.0)).rgb;
	float crest = smoothstep(0.25, 0.5, UV.x) * smoothstep(0.85, 0.52, UV.x);
	float sides = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.75, UV.x) * smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.7, UV.y);
	float body = broad.r * 0.55 + fine.r * 0.45;
	float hold = body + crest * 0.35 - 0.42 - (1.0 - sides) * 0.9;
	float cover = smoothstep(0.0, 0.22, hold);
	float froth = clamp(crest * (0.25 + lace.r * 0.9) * 0.9 + smoothstep(0.2, 0.0, hold) * lace.r + (1.0 - sides) * lace.g, 0.0, 1.0);
	// Lit once per corner, so the bright flecks of wet water are painted.
	float fleck = smoothstep(0.62, 0.82, fine.r * 0.6 + broad.g * 0.5) * (0.3 + crest);
	froth = max(froth, fleck);
	ALBEDO = mix(mix(body_color, deep_color, smoothstep(0.1, 0.6, hold) * (1.0 - crest * 0.7)), foam_color, froth);
	EMISSION = power_color * power * (0.10 + crest * 0.25 + pow(fine.b, 3.0) * (0.6 + 2.0 * fury)) + body_color * crest * 0.12;
	ALPHA = clamp(cover * mix(0.84, 1.0, froth) * mix(1.0, 0.45, submerged), 0.0, 1.0) * strength * smoothstep(2.0, 5.5, -VERTEX.z);
}
