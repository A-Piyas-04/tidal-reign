shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx, shadows_disabled, world_vertex_coords;
// A rope of water between two points in the world. The mesh is a straight bundle of
// tubes: UV.x around a tube, UV.y from 0 at the hand to 1 at the target, UV2.x the
// strand (0 is the core, the others wind around it).

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform float core_radius = 0.05;
uniform float strand_radius = 0.018;
uniform float winding = 5.0;
instance uniform vec3 from_point = vec3(0.0);
instance uniform vec3 to_point = vec3(0.0, 0.0, -3.0);
instance uniform float sag = 0.0;
instance uniform float amount : hint_range(0.0, 1.0) = 1.0;

vec3 centre(float t, float reach, vec3 side, vec3 up) {
	float slack = sin(t * PI);
	vec3 at = mix(from_point, to_point, t);
	at.y -= sag * slack;
	at += side * sin(t * reach * 1.7 - TIME * 7.0) * 0.07 * slack;
	at += up * cos(t * reach * 1.3 - TIME * 5.3) * 0.06 * slack;
	return at;
}

vec3 strand_at(float t, float strand, float reach, vec3 side, vec3 up) {
	vec3 at = centre(t, reach, side, up);
	if (strand > 0.5) {
		float turn = t * winding * max(reach * 0.35, 1.0) + strand * 2.1 - TIME * (6.0 + strand);
		float wide = (0.075 + 0.03 * sin(t * 9.0 + strand * 4.0 - TIME * 3.0)) * smoothstep(0.0, 0.12, t);
		// The strands open to take hold of the target.
		wide += smoothstep(0.82, 1.0, t) * 0.22;
		// The outer ones are loose: thin threads that whip round the rest.
		wide += step(3.5, strand) * (0.05 + 0.07 * sin(t * 7.0 - TIME * 4.0 + strand * 2.6)) * sin(t * PI);
		at += (side * cos(turn) + up * sin(turn)) * wide;
	}
	return at;
}

void vertex() {
	vec3 line = to_point - from_point;
	float reach = max(length(line), 0.01);
	vec3 along = line / reach;
	vec3 side = normalize(cross(along, abs(along.y) > 0.95 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(side, along);
	float t = UV.y * amount;
	float strand = UV2.x;
	vec3 here = strand_at(t, strand, reach, side, up);
	vec3 ahead = normalize(strand_at(t + 0.01, strand, reach, side, up) - here);
	vec3 across = normalize(cross(ahead, up));
	vec3 rise = cross(across, ahead);
	float angle = UV.x * TAU;
	vec3 outward = across * cos(angle) + rise * sin(angle);
	float pulse = 0.75 + 0.5 * textureLod(flow_texture, vec2(UV.x, t * reach * 0.25 - TIME * 0.9 + strand * 0.3), 2.0).g;
	float beads = 1.0 + 0.35 * sin(t * reach * 5.0 - TIME * 16.0 + strand * 2.0);
	float radius = strand < 0.5 ? core_radius * pulse * beads * (1.0 - smoothstep(0.86, 1.0, t) * 0.6) : strand_radius * pulse * (1.3 - 0.3 * beads);
	radius *= strand > 3.5 ? 0.45 : 1.0;
	radius *= smoothstep(1.0, 0.97, UV.y) * smoothstep(-0.02, 0.05, UV.y);
	VERTEX = here + outward * radius;
	NORMAL = outward;
}

void fragment() {
	vec3 flow = texture(flow_texture, vec2(UV.x, UV.y * 2.5 - TIME * 1.4 + UV2.x * 0.3)).rgb;
	vec3 surface = normalize(normalize(NORMAL) + vec3(flow.g - 0.5, flow.r - 0.5, 0.0) * 0.6);
	if (!FRONT_FACING) {
		discard;
	}
	NORMAL = surface;
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, clamp(surface.z, 0.0, 1.0), churn * (0.3 + pow(flow.b, 2.0) + smoothstep(0.9, 1.0, UV.y)), albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	// Froth lets light through from behind.
	BACKLIGHT = albedo * 0.75;
	ALPHA = 1.0;
}
