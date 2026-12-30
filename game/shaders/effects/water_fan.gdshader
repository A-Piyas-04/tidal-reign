shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx;
// A wall of water flung along the node's up direction, spreading level to both sides and
// falling back. Drawn on a flat grid with UV.x across and UV.y outwards. age runs 0 to 1.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform float reach = 2.8;
uniform float width = 1.2;
// How far the outer edge is wider than the foot.
uniform float splay = 1.8;
uniform float fall = 1.6;
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
instance uniform float age = 0.0;
instance uniform float seed = 0.0;

void vertex() {
	vec3 out_way = normalize(MODEL_MATRIX[1].xyz);
	vec3 level = cross(out_way, vec3(0.0, 1.0, 0.0));
	level = length(level) > 0.1 ? normalize(level) : normalize(MODEL_MATRIX[0].xyz);
	float size = length(MODEL_MATRIX[1].xyz);
	float eased = 1.0 - pow(1.0 - age, 2.0);
	float ragged = textureLod(flow_texture, vec2(UV.x * 0.9 + seed, 0.3 + seed), 2.0).r;
	float far = UV.y * reach * (0.12 + eased) * (0.62 + 0.75 * ragged);
	float side = (UV.x - 0.5) * width * (1.0 + splay * UV.y * eased);
	float swell = (textureLod(flow_texture, vec2(UV.x * 1.4 + seed, UV.y * 0.8 - age * 0.7), 2.0).g - 0.5) * 0.7 * UV.y;
	vec3 at = out_way * far + level * side + cross(level, out_way) * swell;
	at.y -= fall * age * age * (0.3 + UV.y) + pow(abs(UV.x - 0.5) * 2.0, 2.0) * 0.2 * UV.y;
	at.y += 0.05;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(MODEL_MATRIX[3].xyz + at * size, 1.0)).xyz;
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(cross(level, out_way) - level * swell, 0.0)).xyz);
}

void fragment() {
	vec2 uv = vec2(UV.x * 1.5 + seed, UV.y * 0.8 - age * 1.3);
	vec3 flow = texture(flow_texture, uv).rgb;
	vec3 fine = texture(flow_texture, uv * vec2(3.0, 1.6) + 0.4).rgb;
	vec3 lace = texture(foam_texture, uv * vec2(0.9, 0.6)).rgb;
	vec3 surface = normalize(dot(NORMAL, VIEW) < 0.0 ? -NORMAL : NORMAL);
	surface = normalize(surface + vec3(flow.g - 0.5, flow.r - 0.5, 0.0) * 1.0 + vec3(fine.g - 0.5, fine.r - 0.5, 0.0) * 0.6);
	NORMAL = surface;
	float sides = smoothstep(0.0, 0.3, min(UV.x, 1.0 - UV.x) + (flow.r - 0.5) * 0.25);
	float body = flow.r * 0.5 + fine.r * 0.35 + lace.g * 0.25;
	float hold = body + 0.34 - UV.y * 0.45 - age * 0.75 - (1.0 - sides) * 0.8 - smoothstep(0.4, 1.0, UV.y) * (1.2 - texture(flow_texture, vec2(UV.x * 3.5 + seed, UV.y * 0.25 - age * 0.5)).r) * 0.6;
	float cover = smoothstep(0.0, 0.2, hold);
	float edge = smoothstep(0.26, 0.0, hold);
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, body, churn * (0.3 + edge * 0.9 + lace.g * 0.4 * UV.y), albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	BACKLIGHT = albedo * 0.75;
	ALPHA = cover * opacity * mix(0.5, 1.0, clamp(edge + lace.g, 0.0, 1.0)) * smoothstep(0.0, 0.14, UV.y + (flow.g - 0.5) * 0.1) * smoothstep(1.0, 0.65, age) * smoothstep(0.6, 2.0, -VERTEX.z);
}
