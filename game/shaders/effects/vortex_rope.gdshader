shader_type spatial;
render_mode fog_disabled, cull_back, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap, vertex_lighting;
// Serpents of water that climb round the vortex. The mesh is a bundle of tubes: UV.x
// round a tube, UV.y from tail to head, UV2.x its number. From inner_from on they are
// thin strands that circle close to the hero.

#include "vortex_common.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform float outer = 5.0;
uniform float inner = 3.0;
uniform float thickness = 0.62;
uniform float height = 6.0;
uniform vec3 deep_color : source_color = vec3(0.01, 0.17, 0.24);
uniform vec3 body_color : source_color = vec3(0.06, 0.47, 0.55);
uniform vec3 foam_color : source_color = vec3(0.86, 0.95, 0.98);
uniform vec3 power_color : source_color = vec3(0.05, 0.75, 1.0);
uniform float power = 0.5;
varying float seen;
varying float close;

vec3 centre(float along, float number) {
	if (number < outer - 0.5) {
		float pace = 1.05 + 0.12 * sin(number * 2.1);
		float around = number / outer + turn * pace + along * (0.34 + 0.05 * sin(number * 3.0));
		vec2 edge = rim_at(around);
		float weave = sin(along * 9.0 + number * 1.7 - turn * 9.0);
		float reach = edge.x * (0.86 - 0.16 * along * along + weave * 0.05);
		float y = mix(edge.y - 0.5, height * (0.75 + 0.3 * sin(number * 2.7 + turn * 5.0)) * tall, pow(along, 1.25)) + weave * 0.35 * along;
		y = mix(y, (along - 0.4) * height * tall + sin(number * 2.0) * 1.2 + weave * 0.4, submerged);
		return place(around, reach, y);
	}
	float own = (number - outer) / inner;
	float around = own + turn * 2.3 + along * 0.75;
	float weave = sin(along * 7.0 + own * 9.0 - turn * 14.0);
	return place(around, (1.25 + 0.35 * own + weave * 0.1) * min(spread, 1.0), (0.15 + along * (1.5 + own * 0.6)) * tall + weave * 0.08);
}

void vertex() {
	float number = UV2.x;
	close = step(outer - 0.5, number);
	vec3 here = centre(UV.y, number);
	vec3 ahead = normalize(centre(UV.y + 0.012, number) - here);
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	vec3 over = cross(side, ahead);
	vec3 outward = side * cos(UV.x * FULL_TURN) + over * sin(UV.x * FULL_TURN);
	float shape = smoothstep(0.0, 0.55, UV.y) * smoothstep(1.0, 0.88, UV.y);
	float lumps = 0.65 + 0.8 * textureLod(flow_texture, vec2(UV.x, UV.y * 3.0 - turn * 6.0 + number * 0.3), 2.0).g;
	float twist = 1.0 + 0.28 * sin(UV.x * FULL_TURN * 2.0 + UV.y * 40.0 - turn * 20.0);
	VERTEX = here + outward * mix(thickness, 0.035, close) * shape * lumps * twist * (0.8 + 0.4 * fury) * tall;
	NORMAL = outward;
	seen = clear_view((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, NODE_POSITION_WORLD, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec3 flow = texture(flow_texture, vec2(UV.x * 2.0 + UV.y * 3.0, UV.y * 6.0 - turn * 9.0 + UV2.x * 0.3)).rgb;
	vec3 surface = normalize(normalize(NORMAL) + vec3(flow.g - 0.5, flow.r - 0.5, 0.0) * 0.9);
	float facing = clamp(dot(surface, VIEW), 0.0, 1.0);
	float rim_light = pow(1.0 - facing, 2.0);
	float lace = texture(foam_texture, vec2(UV.x * 0.5 + UV.y * 2.0, UV.y * 0.9 - turn * 5.0 + UV2.x * 0.3)).g;
	float froth = clamp(smoothstep(0.3, 0.6, lace) * smoothstep(0.3, 0.6, flow.r + 0.1) * (0.35 + 0.4 * UV.y) + smoothstep(0.86, 1.0, UV.y + flow.r * 0.12) * 0.8, 0.0, 1.0);
	ALBEDO = mix(mix(body_color, deep_color, facing * 0.85), foam_color, froth);
	EMISSION = power_color * power * (0.12 + rim_light * 0.9 + close * 0.8 + pow(flow.b, 3.0) * 2.0) + body_color * 0.08;
	float shown = mix(seen, smoothstep(1.0, 2.5, -VERTEX.z), close);
	ALPHA = mix(0.85, 1.0, max(froth, rim_light)) * smoothstep(0.02, 0.25, facing) * strength * shown * mix(1.0, 0.65, submerged);
}
