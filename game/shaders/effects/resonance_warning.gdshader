shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The line that shows where the beam will strike: a thin thread with marks racing
// down it, on a unit tube stretched to its length.

uniform vec3 color : source_color = vec3(1.0, 0.42, 0.24);
uniform float energy = 2.2;
varying float along;

void vertex() {
	along = (0.5 - VERTEX.y) * length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float mark = smoothstep(0.55, 1.0, fract(along * 0.28 - TIME * 3.2));
	float blink = 0.7 + 0.3 * sin(TIME * 24.0);
	ALBEDO = color * energy * (0.35 * blink + mark * mark * 2.0) * pow(facing, 1.5) * exp(VERTEX.z * 0.008);
}
