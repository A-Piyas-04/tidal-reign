shader_type canvas_item;
// Round ability badge with a radial cooldown sweep.
uniform float ready : hint_range(0.0, 1.0) = 1.0;
uniform float active = 0.0;
uniform float affordable = 1.0;
uniform float flash = 0.0;
uniform vec4 face : source_color = vec4(0.02, 0.09, 0.17, 0.82);
uniform vec4 glow : source_color = vec4(0.3, 0.88, 1.0, 1.0);
uniform vec4 rim : source_color = vec4(0.78, 0.86, 0.92, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r);
	float angle = fract(atan(p.x, -p.y) / TAU);
	float swept = step(angle, ready);
	vec3 color = mix(face.rgb, glow.rgb * 0.45, swept * (1.0 - smoothstep(0.1, 0.9, 1.0 - r)) * 0.8 * affordable);
	color = mix(color, glow.rgb * 0.8, active * 0.45);
	float ring = smoothstep(0.86 - aa, 0.86, r) * (1.0 - smoothstep(0.95 - aa, 0.95, r));
	vec3 ring_color = mix(rim.rgb * 0.28, mix(rim.rgb, glow.rgb, max(active, step(0.999, ready) * 0.35)), swept);
	color = mix(color, ring_color, ring);
	color = mix(color, vec3(1.0), flash * 0.6);
	float alpha = (1.0 - smoothstep(0.95 - aa, 0.95 + aa, r)) * mix(face.a, 1.0, ring);
	COLOR = vec4(color, alpha * COLOR.a * mix(0.55, 1.0, affordable));
}
