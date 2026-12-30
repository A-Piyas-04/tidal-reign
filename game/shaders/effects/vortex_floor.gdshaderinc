// The spiral of foam that a vortex drags over the floor or the sea.

#include "vortex_common.gdshaderinc"
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.01, 0.17, 0.24);
uniform vec3 body_color : source_color = vec3(0.06, 0.47, 0.55);
uniform vec3 foam_color : source_color = vec3(0.86, 0.95, 0.98);
uniform vec3 power_color : source_color = vec3(0.05, 0.75, 1.0);
uniform float power = 0.5;
// The bright ring thrown out by the opening and by the burst: its radius in metres, and light.
uniform float ring_reach = 0.0;
uniform float ring_light = 0.0;

// Two copies of the texture, each wound up for a while and swapped while unseen.
vec3 wound(vec2 offset, float share, float phase) {
	float age = fract(turn * 1.1 + phase);
	float angle = (turn * 0.9 + (age - 0.5) * 0.22 / (0.25 + share)) * FULL_TURN;
	vec2 at = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle))) * vec2(offset.x, -offset.y);
	return texture(foam_texture, at * 0.11 * (0.75 + age * 0.6) + phase).rgb * (1.0 - abs(age * 2.0 - 1.0));
}

// offset is metres from the hero, on the ground.
void vortex_floor(vec2 offset, out vec3 albedo, out vec3 emission, out float roughness, out float alpha) {
	float away = length(offset);
	float around = around_of(offset);
	float reach = max(rim_at(around).x, 0.5);
	float share = away / reach;
	vec3 lace = wound(offset, share, 0.0) + wound(offset, share, 0.5);
	// Streaks drawn out along the spiral.
	vec2 swept = vec2(log(share + 0.12) * 1.1 + around * 3.0, around * 4.0 - turn * 3.4);
	lace.r = lace.r * 0.55 + texture(foam_texture, swept).r * 0.5;
	float coil = around * 5.0 - turn * 4.0 + log(share + 0.08) * 1.3;
	float arm = pow(0.5 + 0.5 * cos(coil * FULL_TURN), 2.0);
	float edge = smoothstep(1.12, 0.9, share);
	float outer_ring = exp(-pow((share - 0.93) * 11.0, 2.0));
	float eye = smoothstep(0.05, 0.28, share);
	float amount = edge * (0.14 + arm * 0.44 * eye + outer_ring * 0.36 + fury * 0.08);
	float foam = smoothstep(1.0 - amount, 1.5 - amount, lace.r * 0.95 + lace.g * 0.45 + amount * 0.18);
	// Light runs inwards along the floor, over and over.
	float pulse = fract(-turn * 1.7);
	float wave = exp(-pow((share - pulse) * 9.0, 2.0)) * pulse * (0.35 + fury);
	float thrown = exp(-pow((away - ring_reach) * 1.1, 2.0)) * ring_light * smoothstep(12.3, 10.5, away);
	albedo = mix(mix(deep_color, body_color, 0.1 + arm * 0.45) * 0.8, foam_color, clamp(foam + thrown * 0.35, 0.0, 1.0));
	emission = power_color * power * (arm * edge * 0.35 + wave * edge * 1.4 + thrown * 1.3 + pow(lace.b, 3.0) * edge * 0.3);
	roughness = mix(0.22, 0.7, foam);
	alpha = clamp(foam * 0.9 + edge * (0.58 + arm * 0.2) * smoothstep(0.0, 0.1, strength) + thrown * 0.5, 0.0, 1.0) * strength;
}
