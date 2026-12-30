shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// The white-hot thread in the middle of the beam. Brighter knots race along it.

uniform vec3 color : source_color = vec3(1.0, 0.2, 0.26);
uniform vec3 heart : source_color = vec3(1.0, 0.9, 0.82);
uniform float energy = 2.6;
instance uniform float power = 1.0;
instance uniform float front = 1000.0;
varying float along;

void vertex() {
	along = (0.5 - VERTEX.y) * length(MODEL_MATRIX[1].xyz);
	float knots = pow(0.5 + 0.5 * sin(along * 0.75 - TIME * 52.0), 6.0);
	VERTEX.xz *= (0.75 + knots * 0.85 + 1.4 * exp(-pow((along - front) / 3.0, 2.0))) * mix(0.05, 1.0, power);
}

void fragment() {
	if (along > front) {
		discard;
	}
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float knots = pow(0.5 + 0.5 * sin(along * 0.75 - TIME * 52.0), 6.0);
	ALBEDO = mix(color, heart, facing * facing) * pow(facing, 1.4) * (0.75 + knots * 0.8) * energy * power * exp(VERTEX.z * 0.008) * smoothstep(0.3, 1.6, -VERTEX.z);
}
