shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_schlick_ggx, shadows_disabled;
// The head of the water serpent: a carved shape whose skin keeps running backwards.

#include "liquid.gdshaderinc"
uniform sampler2D flow_texture : filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : filter_linear_mipmap, repeat_enable;
varying vec3 place;

void vertex() {
	place = VERTEX;
	vec3 flow = textureLod(flow_texture, vec2(VERTEX.x + VERTEX.y, VERTEX.z) * 0.35 - vec2(0.0, TIME * 0.8), 2.0).rgb;
	VERTEX += NORMAL * (flow.g - 0.5) * 0.16;
}

void fragment() {
	vec3 flow = texture(flow_texture, vec2(place.x + place.y, place.z) * 0.45 - vec2(0.0, TIME * 0.9)).rgb;
	float foam = texture(foam_texture, vec2(place.x - place.y, place.z) * 0.5 - vec2(0.0, TIME * 0.6)).r;
	vec3 outward = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 surface = normalize(outward + vec3(flow.g - 0.5, flow.r - 0.5, 0.0) * 0.55);
	NORMAL = surface;
	vec3 albedo;
	vec3 emission;
	float roughness;
	liquid(surface, VIEW, SCREEN_UV, clamp(surface.z, 0.0, 1.0), churn * (0.1 + pow(foam, 1.8) * 1.3), albedo, emission, roughness);
	ALBEDO = albedo;
	EMISSION = emission;
	ROUGHNESS = roughness;
	BACKLIGHT = albedo * 0.7;
}
