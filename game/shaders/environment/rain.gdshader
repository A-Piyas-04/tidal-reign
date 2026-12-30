shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Rain streaks in a box that repeats around the camera. Same mesh as the water motes.

uniform vec3 rain_color : source_color = vec3(0.62, 0.72, 0.82);
uniform float amount = 1.0;
uniform float brightness = 0.55;
uniform vec2 wind = vec2(5.0, 2.0);
uniform float rain_time = 0.0;
varying float fade;

void vertex() {
	const vec3 BOX = vec3(26.0, 18.0, 26.0);
	float random = UV2.y;
	vec3 fall = vec3(wind.x, -19.0 - random * 5.0, wind.y);
	vec3 place = VERTEX * BOX + fall * rain_time;
	vec3 offset = mod(place - CAMERA_POSITION_WORLD, BOX) - BOX * 0.5;
	float away = length(offset);
	vec3 along = normalize(fall);
	vec3 across = normalize(cross(along, offset + vec3(0.001)));
	float width = 0.0035 + away * 0.00055;
	float alive = step(random, amount);
	vec3 point = CAMERA_POSITION_WORLD + offset + (along * (UV.y - 0.5) * (0.38 + random * 0.3) + across * (UV.x - 0.5) * width) * alive;
	fade = smoothstep(13.0, 8.0, away) * smoothstep(0.6, 2.5, away);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(point, 1.0));
}

void fragment() {
	float shape = smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.7, UV.y) * (1.0 - abs(UV.x * 2.0 - 1.0));
	ALBEDO = rain_color * brightness;
	// Under anti-aliasing the edges reach past the quad, where the shape turns negative.
	ALPHA = clamp(shape * fade, 0.0, 1.0) * 0.4;
}
