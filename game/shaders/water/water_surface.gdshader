shader_type spatial;
render_mode cull_disabled, depth_draw_always, blend_mix, specular_schlick_ggx;
// The sea surface, seen from above and from below. It is drawn opaque over a copy
// of the scene, so waves never sort against each other. WaterRegion supplies the
// waves, the sun and the wake map.

#include "water_common.gdshaderinc"

group_uniforms colour;
// Light lost per metre, for red, green and blue.
uniform vec3 absorption = vec3(0.46, 0.105, 0.075);
uniform vec3 scatter_color : source_color = vec3(0.012, 0.17, 0.215);
uniform vec3 crest_glow : source_color = vec3(0.05, 0.62, 0.58);
uniform float crest_glow_strength : hint_range(0.0, 2.0) = 0.55;
uniform float refraction_strength : hint_range(0.0, 1.0) = 0.35;

group_uniforms ripples;
uniform sampler2DArray slope_frames : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.17;
uniform float ripple_tile = 7.0;

group_uniforms foam;
uniform sampler2D foam_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 foam_color : source_color = vec3(0.86, 0.93, 0.95);
uniform float shore_foam_width = 0.7;
uniform float crest_foam : hint_range(0.0, 1.0) = 0.0;

group_uniforms reflection;
uniform bool screen_reflections = true;

group_uniforms underside;
// Set by UnderwaterView: what the ceiling dissolves into when it is far overhead.
uniform vec3 deep_color : source_color = vec3(0.06, 0.24, 0.36);
uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform bool has_panorama = false;
uniform float sky_rotation = 0.0;
uniform float sky_energy = 1.0;
uniform vec3 sky_top : source_color = vec3(0.2, 0.42, 0.68);
uniform vec3 sky_horizon : source_color = vec3(0.68, 0.8, 0.87);

group_uniforms wake;
uniform sampler2D wake_map : filter_linear, repeat_disable, hint_default_black;
uniform vec4 wake_area = vec4(0.0, 0.0, 0.0, 0.0); // centre xz, size, on or off

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;

varying vec3 world_position;
varying float still_height;
varying float grid_step;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	still_height = origin.y;
	grid_step = UV.x;
	float height = 0.0;
	for (int i = 0; i < wave_count; i++) {
		// Far cells are too coarse for the short waves; the normals keep them.
		float per_cell = length(waves[i].xy) * grid_step / TAU_F;
		height += wave_shape(waves[i], origin.xz).x * (1.0 - smoothstep(0.17, 0.4, per_cell));
	}
	VERTEX.y += height;
	world_position = origin + vec3(0.0, height, 0.0);
}

float view_depth(vec2 uv, mat4 inv_projection) {
	float raw = textureLod(depth_texture, uv, 0.0).r;
	return inv_projection[3][2] / (inv_projection[2][3] * raw + inv_projection[3][3]);
}

vec4 ripple_sample(vec2 uv, float speed) {
	float frame = fract(wave_time / 6.4 * speed) * 64.0;
	vec4 a = texture(slope_frames, vec3(uv, floor(frame)));
	vec4 b = texture(slope_frames, vec3(uv, mod(floor(frame) + 1.0, 64.0)));
	return mix(a, b, fract(frame)) * 2.0 - 1.0;
}

// Marches the reflected ray through the depth buffer. Returns colour and confidence.
vec4 screen_reflection(vec3 start, vec3 direction, mat4 projection, mat4 inv_projection) {
	float stride = 0.4 + abs(start.z) * 0.035;
	float travelled = stride;
	float previous = 0.0;
	for (int i = 0; i < 13; i++) {
		vec3 point = start + direction * travelled;
		vec4 clip = projection * vec4(point, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (clip.w <= 0.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float gap = view_depth(uv, inv_projection) - point.z;
		if (gap > 0.0 && gap < 0.6 + (travelled - previous) * 1.6) {
			float low = previous;
			float high = travelled;
			for (int j = 0; j < 5; j++) {
				float middle = (low + high) * 0.5;
				vec3 probe = start + direction * middle;
				vec4 probe_clip = projection * vec4(probe, 1.0);
				vec2 probe_uv = probe_clip.xy / probe_clip.w * 0.5 + 0.5;
				if (view_depth(probe_uv, inv_projection) > probe.z) {
					high = middle;
					uv = probe_uv;
				} else {
					low = middle;
				}
			}
			vec2 edge = smoothstep(vec2(0.0), vec2(0.12), uv) * smoothstep(vec2(0.0), vec2(0.12), 1.0 - uv);
			float confidence = edge.x * edge.y * smoothstep(0.6 + (travelled - previous) * 1.6, 0.0, gap) * (1.0 - float(i) / 13.0);
			return vec4(textureLod(screen_texture, uv, 0.0).rgb, confidence);
		}
		previous = travelled;
		stride *= 1.42;
		travelled += stride;
	}
	return vec4(0.0);
}

vec3 sky_light(vec3 direction) {
	vec3 light;
	if (has_panorama) {
		float turn = atan(direction.x, -direction.z) / TAU_F + 0.5 + sky_rotation;
		light = textureLod(sky_panorama, vec2(turn, 1.0 - asin(clamp(direction.y, 0.0, 1.0)) / (TAU_F * 0.25)), 2.0).rgb * sky_energy;
		light = min(light, vec3(6.0));
	} else {
		light = mix(sky_horizon, sky_top, pow(clamp(direction.y, 0.0, 1.0), 0.6)) * sky_energy;
	}
	float to_sun = max(dot(direction, sun_direction), 0.0);
	return light + sun_color * (pow(to_sun, 900.0) * 9.0 + pow(to_sun, 24.0) * 0.35);
}

float dielectric(float cosine, float ratio) {
	float inside = 1.0 - ratio * ratio * (1.0 - cosine * cosine);
	if (inside <= 0.0) {
		return 1.0;
	}
	float bent = sqrt(inside);
	float a = (ratio * cosine - bent) / (ratio * cosine + bent);
	float b = (ratio * bent - cosine) / (ratio * bent + cosine);
	return clamp(0.5 * (a * a + b * b), 0.0, 1.0);
}

void fragment() {
	vec2 point = world_position.xz;
	float distance_to_eye = length(VERTEX);
	vec2 footprint_x = dFdx(point);
	vec2 footprint_y = dFdy(point);
	float footprint = max(length(footprint_x), length(footprint_y));

	// Large waves. Detail finer than a pixel turns into roughness instead of noise.
	vec2 slope = vec2(0.0);
	float lost = 0.0;
	float crest = 0.0;
	float reach = 1e-4;
	for (int i = 0; i < wave_count; i++) {
		vec2 shape = wave_shape(waves[i], point);
		float blur = dot(footprint_x, waves[i].xy) * dot(footprint_x, waves[i].xy) + dot(footprint_y, waves[i].xy) * dot(footprint_y, waves[i].xy);
		float keep = exp(-blur * 0.35);
		slope += waves[i].xy * shape.y * keep;
		float steep = waves[i].z * length(waves[i].xy);
		lost += steep * steep * (1.0 - keep * keep);
		crest += shape.x;
		reach += waves[i].z;
	}
	crest /= reach;

	// Three sizes of small waves from the baked wind sea.
	mat2 turn_a = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819));
	mat2 turn_b = mat2(vec2(0.940, -0.342), vec2(0.342, 0.940));
	vec4 fine = ripple_sample(point / ripple_tile, 1.0);
	vec4 middle = ripple_sample(turn_a * point / (ripple_tile * 2.9) + 0.37, 0.6);
	vec4 broad = texture(slope_frames, vec3(turn_b * point / (ripple_tile * 9.7) + 0.71 + wave_time * 0.004, 7.0)) * 2.0 - 1.0;
	vec2 ripple = fine.xy * 0.9 + (middle.xy * turn_a) * 0.8 + (broad.xy * turn_b) * 0.55;
	float gusts = texture(foam_texture, point * 0.0061 + wave_time * 0.0012).b;
	float strength = ripple_strength * mix(0.55, 1.3, gusts);
	slope += ripple * strength;
	lost += strength * strength * 0.35 * smoothstep(0.02, 1.4, footprint / ripple_tile * 12.0);

	// Wakes: foam in red, raised water in green.
	float wake_foam = 0.0;
	if (wake_area.w > 0.5) {
		vec2 uv = (point - wake_area.xy) / wake_area.z + 0.5;
		vec2 inside = smoothstep(vec2(0.0), vec2(0.06), uv) * smoothstep(vec2(0.0), vec2(0.06), 1.0 - uv);
		float fade = inside.x * inside.y;
		if (fade > 0.0) {
			vec2 texel = vec2(1.0 / 512.0);
			vec4 centre = textureLod(wake_map, uv, 0.0);
			float right = textureLod(wake_map, uv + vec2(texel.x, 0.0), 0.0).g;
			float below = textureLod(wake_map, uv + vec2(0.0, texel.y), 0.0).g;
			// Many patches overlap behind a fast mover: keep the lace visible.
			wake_foam = centre.r / (1.0 + centre.r * 0.6) * fade;
			slope += clamp(vec2(right - centre.g, below - centre.g) * 5.0, -0.7, 0.7) * fade;
		}
	}

	vec3 up_normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 world_view = normalize(CAMERA_POSITION_WORLD - world_position);
	vec3 behind_view = vec3(0.0);
	float raw_depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec4 unprojected = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(raw_depth, 1e-7), 1.0);
	behind_view = unprojected.xyz / unprojected.w;
	vec3 behind_world = (INV_VIEW_MATRIX * vec4(behind_view, 1.0)).xyz;

	if (FRONT_FACING) {
		// Waves tilted away from the eye would reflect the seabed; lean them back.
		float facing = dot(up_normal, world_view);
		up_normal = normalize(up_normal + world_view * max(0.06 - facing, 0.0));
		NORMAL = normalize((VIEW_MATRIX * vec4(up_normal, 0.0)).xyz);
		float cosine = clamp(dot(up_normal, world_view), 0.0, 1.0);
		float fresnel = 0.02 + 0.98 * pow(1.0 - cosine, 5.0);

		// Refraction. A sample that lands on something in front of the water is undone.
		float thickness = max(VERTEX.z - behind_view.z, 0.0);
		vec2 bend = (VIEW_MATRIX * vec4(up_normal.x, 0.0, up_normal.z, 0.0)).xy;
		vec2 bent_uv = SCREEN_UV + bend * refraction_strength * min(thickness, 3.0) / (2.0 + distance_to_eye);
		bent_uv = clamp(bent_uv, vec2(0.001), vec2(0.999));
		float bent_z = view_depth(bent_uv, INV_PROJECTION_MATRIX);
		if (bent_z > VERTEX.z) {
			bent_uv = SCREEN_UV;
			bent_z = behind_view.z;
		}
		vec3 bent_view = VERTEX * (bent_z / VERTEX.z);
		vec3 floor_world = (INV_VIEW_MATRIX * vec4(bent_view, 1.0)).xyz;
		float path = min(length(floor_world - world_position), 400.0);
		vec3 through = exp(-absorption * path);
		vec3 behind = textureLod(screen_texture, bent_uv, 0.0).rgb;
		float floor_depth = max(still_height - floor_world.y, 0.0);
		if (floor_depth < 14.0 && path < 24.0 && distance_to_eye < 90.0) {
			vec2 projected = floor_world.xz + sun_direction.xz / max(sun_direction.y, 0.25) * floor_depth;
			float pattern = caustics(projected, distance_to_eye * 0.05);
			behind *= 1.0 + (pattern - 0.35) * smoothstep(0.05, 0.6, floor_depth) * exp(-floor_depth * 0.16) * 1.5 * min(dot(sun_color, vec3(0.33)), 1.0);
		}

		// Foam: shore, wake and breaking crests, all cut from the same lace.
		float shallow = max(world_position.y - behind_world.y, 0.0);
		vec2 foam_uv = point * 0.23 + slope * 0.06;
		vec3 lace_near = texture(foam_texture, foam_uv + vec2(wave_time * 0.006, 0.0)).rgb;
		vec3 lace_far = texture(foam_texture, point * 0.071 - vec2(0.0, wave_time * 0.004)).rgb;
		float swash = sin(shallow * 7.0 / max(shore_foam_width, 0.05) + wave_time * 1.1 + lace_far.b * 7.0) * 0.5 + 0.5;
		float edge = 1.0 - smoothstep(0.0, shore_foam_width * (0.35 + gusts + lace_far.b * 0.5), shallow);
		float shore = max(edge * edge * (0.44 + 0.22 * swash), (1.0 - smoothstep(0.0, shore_foam_width * 2.2, shallow)) * swash * 0.62);
		// On flat sand the last centimetres are a clear film behind a bright, ragged lip.
		float uneven = shallow + (lace_near.b - 0.5) * 0.05 + (lace_far.b - 0.5) * 0.07;
		float film = smoothstep(0.0, 0.06, min(uneven, shallow * 3.0));
		shore = max(shore, (1.0 - smoothstep(0.0, 0.07, abs(uneven - 0.08))) * 0.8);
		shore *= 1.0 - smoothstep(120.0, 400.0, distance_to_eye);
		float breaking = crest_foam * smoothstep(0.42, 1.0, crest + (gusts - 0.5) * 0.7 + (lace_far.r - 0.5) * 0.45 + broad.z * 0.2);
		breaking *= 0.45 + 0.4 * lace_far.b;
		float streaks = crest_foam * smoothstep(0.5, 0.95, gusts) * 0.42;
		float amount = clamp(max(max(shore, wake_foam), max(breaking, streaks)), 0.0, 1.0);
		float pattern = max(lace_near.r * 0.75 + lace_near.g * 0.35, lace_far.r * 0.7);
		pattern = mix(pattern, 0.45, smoothstep(0.03, 0.4, footprint));
		float foam = smoothstep(1.0 - amount, 1.6 - amount, pattern + amount * 0.42) * smoothstep(0.0, 0.08, amount);
		foam = clamp(foam + amount * amount * 0.3 * lace_near.g, 0.0, 0.94) * film;

		// Light through the crests, strongest when looking towards the sun.
		float towards_sun = pow(clamp(dot(-world_view, normalize(sun_direction + up_normal * 0.35)), 0.0, 1.0), 3.0);
		float lifted = clamp(crest * 0.5 + 0.5, 0.0, 1.0) * min(reach * 2.2, 1.0);
		float tilt = clamp(1.0 - up_normal.y, 0.0, 0.5) * 2.0;
		vec3 glow = crest_glow * sun_color * crest_glow_strength * (towards_sun * (0.12 + lifted * 0.8) + tilt * 0.35 * lifted);

		vec4 mirrored = vec4(0.0);
		if (screen_reflections && fresnel > 0.05 && distance_to_eye < 140.0) {
			vec3 calm_normal = normalize(mix(vec3(0.0, 1.0, 0.0), up_normal, 0.45));
			vec3 bounce = reflect(-world_view, calm_normal);
			bounce.y = max(bounce.y, 0.015);
			mirrored = screen_reflection(VERTEX, normalize((VIEW_MATRIX * vec4(bounce, 0.0)).xyz), PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
			mirrored.a *= 1.0 - smoothstep(70.0, 140.0, distance_to_eye);
		}

		vec3 body = scatter_color * (1.0 - exp(-absorption.g * 2.2 * path));
		ALBEDO = mix(body, foam_color, foam);
		EMISSION = (behind * through + glow * (1.0 - through.r)) * (1.0 - fresnel) * (1.0 - foam);
		EMISSION += mirrored.rgb * fresnel * mirrored.a * (1.0 - foam);
		ROUGHNESS = mix(clamp(sqrt(0.0035 + lost * 1.4), 0.05, 0.42), 0.75, foam);
		SPECULAR = 0.36 * (1.0 - mirrored.a) * (1.0 - foam * 0.6) * film;
		ALBEDO *= film;
		EMISSION = mix(textureLod(screen_texture, SCREEN_UV, 0.0).rgb, EMISSION, film);
	} else {
		// From below: a bright window overhead, a mirror of the deep around it.
		vec3 down_normal = -normalize(vec3(-slope.x * 0.75, 1.0, -slope.y * 0.75));
		NORMAL = normalize((VIEW_MATRIX * vec4(down_normal, 0.0)).xyz);
		vec3 ray = -world_view;
		float cosine = clamp(dot(-ray, down_normal), 0.0, 1.0);
		// Waves too small to draw blur the edge of the window, so soften it.
		float escape = 1.0 - 1.769 * (1.0 - cosine * cosine);
		float mirror = mix(1.0, dielectric(max(cosine, 0.665), 1.33), smoothstep(-0.05, 0.16, escape));
		vec3 window = vec3(0.0);
		if (mirror < 1.0) {
			vec3 escaped = refract(ray, down_normal, 1.33);
			escaped = dot(escaped, escaped) < 0.1 ? vec3(ray.x, 0.02, ray.z) : escaped;
			escaped.y = max(escaped.y, 0.02);
			window = sky_light(normalize(escaped));
			if (raw_depth > 0.0 && behind_world.y > world_position.y) {
				vec2 bent_uv = clamp(SCREEN_UV + (VIEW_MATRIX * vec4(down_normal.x, 0.0, down_normal.z, 0.0)).xy * 0.12, 0.001, 0.999);
				vec3 seen = textureLod(screen_texture, bent_uv, 0.0).rgb;
				window = mix(window, seen, smoothstep(0.0, 0.4, behind_world.y - world_position.y));
			}
		}
		// Foam floats above and blocks light; the thin wave tops focus it.
		float focus = pow(clamp(fine.z * 0.5 + middle.z * 0.5 + 0.35, 0.0, 1.0), 2.0);
		vec3 filtered = window * vec3(0.6, 0.98, 1.0) * (0.9 + focus * 1.1);
		filtered *= 1.0 - wake_foam * 0.4;
		vec3 veil = scatter_color * dot(sun_color, vec3(0.6)) * (0.6 + focus * 1.6);
		vec4 mirrored = vec4(0.0);
		if (screen_reflections && mirror > 0.3 && distance_to_eye < 60.0) {
			vec3 bounce = reflect(ray, normalize(mix(vec3(0.0, -1.0, 0.0), down_normal, 0.8)));
			mirrored = screen_reflection(VERTEX, normalize((VIEW_MATRIX * vec4(bounce, 0.0)).xyz), PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		}
		ALBEDO = vec3(mirror * (1.0 - mirrored.a));
		METALLIC = 1.0;
		ROUGHNESS = 0.12;
		EMISSION = filtered * (1.0 - mirror) + veil * mirror + mirrored.rgb * mirrored.a * mirror * vec3(0.55, 0.9, 1.0);
		// Seen from the deep, the ceiling is only a paler colour overhead.
		float lost_above = smoothstep(26.0, 70.0, world_position.y - CAMERA_POSITION_WORLD.y);
		ALBEDO *= 1.0 - lost_above;
		EMISSION = mix(EMISSION, deep_color, lost_above);
	}
}
