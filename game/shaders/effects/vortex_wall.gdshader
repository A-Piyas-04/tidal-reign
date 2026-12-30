shader_type spatial;
render_mode fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap, vertex_lighting;
// The turning wall of the vortex, seen mostly from inside. UV.x runs round it and UV.y
// up it. Drawn twice: a tall outer wall and a lower, faster one inside it.

#include "vortex_common.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 deep_color : source_color = vec3(0.01, 0.17, 0.24);
uniform vec3 body_color : source_color = vec3(0.06, 0.47, 0.55);
uniform vec3 foam_color : source_color = vec3(0.86, 0.95, 0.98);
uniform vec3 power_color : source_color = vec3(0.05, 0.75, 1.0);
uniform float power = 0.5;
uniform float height = 8.0;
// 0 for the outer wall, 1 for the inner one.
instance uniform float layer = 0.0;
varying float seen;
varying float up;
varying float rise;

void vertex() {
	float around = UV.x;
	float spin = turn * (1.0 + layer * 0.45);
	vec2 edge = rim_at(around);
	// Tongues of water leap from the top edge.
	float tongue = textureLod(flow_texture, vec2(0.31 + layer * 0.4, around * 2.0 - spin * 2.0), 2.0).g;
	float lick = textureLod(flow_texture, vec2(0.77, around * 5.0 - spin * 5.0), 2.0).g;
	float top = height * (1.0 - layer * 0.52) * tall * (0.55 + 0.62 * tongue + 0.22 * lick);
	up = UV.y;
	float y = mix(edge.y - 0.4, top, up);
	y = mix(y, (up - 0.45) * height * 1.5 * tall, submerged);
	rise = y;
	float lobes = sin((around * 3.0 - spin * 3.0) * FULL_TURN + y * 0.35) * 0.035 + sin((around * 7.0 - spin * 7.0) * FULL_TURN - y * 0.8) * 0.015;
	// Narrow above a sea far below, wide open at the hero, and curling in at the crest.
	float shape = mix(0.93, 0.6, smoothstep(1.0, 14.0, -y)) + 0.12 * smoothstep(0.0, 4.5, y) - 0.10 * up * up * up;
	float reach = edge.x * (shape + lobes) - layer * 0.9;
	VERTEX = place(around + up * 0.02, max(reach, 0.3), y);
	NORMAL = normalize(vec3(-cos(around * FULL_TURN), 0.25, sin(around * FULL_TURN)));
	seen = clear_view((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, NODE_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	// Much of the wall is cleared away in front of the eye. Spend nothing on that.
	if (seen < 0.02) {
		discard;
	}
	float spin = turn * (1.0 + layer * 0.45);
	// The water runs round the wall and climbs. Everything is drawn out along its path,
	// with hard edges: soft streaks would look like a smeared picture.
	float across = rise * 0.24 - UV.x * 9.0 + layer * 0.37;
	vec3 broad = texture(flow_texture, vec2(across * 0.5, UV.x * 3.0 - spin * 3.0)).rgb;
	vec3 fine = texture(flow_texture, vec2(across * 2.0 + 0.3, UV.x * 8.0 - spin * 9.0)).rgb;
	vec3 lace = texture(foam_texture, vec2(across * 1.25, UV.x * 4.0 - spin * 5.0 + layer * 0.5)).rgb;
	float body = broad.r * 0.55 + fine.r * 0.3 + broad.g * 0.3;
	float hold = body - 0.30 - UV.y * UV.y * UV.y * 0.36 + fury * 0.08;
	float thick = smoothstep(0.02, 0.36, hold);
	float film = smoothstep(-0.08, 0.02, hold);
	float gathered = smoothstep(0.35, 0.75, broad.g * 0.6 + fine.r * 0.5);
	float strings = smoothstep(0.52, 0.66, lace.r * 0.6 + fine.r * 0.35 + broad.r * 0.1) * (0.2 + 0.8 * gathered);
	float torn = smoothstep(0.10, 0.0, abs(hold - 0.01)) * (0.35 + lace.r);
	float foot = (1.0 - smoothstep(0.0, 0.10, UV.y)) * (0.3 + lace.r);
	float froth = clamp(strings * 0.75 + torn + foot, 0.0, 1.0);
	vec3 water = mix(body_color * 1.25, deep_color, clamp(thick * 0.75 + fine.r * 0.5 - 0.25 - UV.y * 0.25, 0.0, 1.0));
	// Charge runs through the water along its thinnest lines.
	float charged = smoothstep(0.3, 1.0, sin(UV.x * 31.0 + rise * 0.6 + turn * 9.0) * 0.6 + sin(UV.x * 50.0 - rise * 0.9 - turn * 13.0) * 0.5);
	float arc = pow(fine.b, 3.0) * charged * (0.4 + 1.6 * fury);
	ALBEDO = mix(water, foam_color, froth);
	EMISSION = power_color * power * (0.08 + arc * 9.0 + (1.0 - thick) * film * 0.18) + water * 0.12;
	float raw = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	float behind = INV_PROJECTION_MATRIX[3][2] / (INV_PROJECTION_MATRIX[2][3] * raw + INV_PROJECTION_MATRIX[3][3]);
	float gap = raw > 0.0 ? VERTEX.z - behind : 100.0;
	float ends = smoothstep(0.0, 0.05, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y));
	float cover = clamp(film * mix(0.45, 0.94, thick) + froth * 0.6, 0.0, 0.96) * ends;
	// Under water only the light on the currents shows.
	float current = (strings * 0.4 + smoothstep(0.55, 0.8, fine.r) * 0.28 + film * 0.10) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.6, UV.y);
	ALPHA = mix(cover, current, submerged) * strength * clamp(gap / 0.7, 0.0, 1.0) * seen;
}
