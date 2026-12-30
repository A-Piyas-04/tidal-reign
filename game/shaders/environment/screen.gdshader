shader_type spatial;
// A working display: grid, trace, bars and readouts. UVs are in metres.

uniform vec3 color : source_color = vec3(0.1, 0.85, 1.0);
uniform vec3 alert_color : source_color = vec3(1.0, 0.32, 0.08);
uniform float energy = 1.5;
// 0 is off, 1 is on. alert turns the display to the warning colour.
instance uniform float power : instance_index(2) = 1.0;
instance uniform float alert : instance_index(3) = 0.0;

float random(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float line(float value, float width) {
	float soft = fwidth(value);
	return 1.0 - smoothstep(width, width + soft * 1.5, abs(value));
}

void fragment() {
	vec2 panel = vec2(0.46, 0.30);
	vec2 cell = floor(UV / panel);
	vec2 p = fract(UV / panel);
	float kind = floor(random(cell) * 3.0);
	float clock = floor(TIME * 3.0);
	float shown = 0.0;
	vec2 inner = (p - 0.08) / 0.84;
	float inside = step(0.0, inner.x) * step(inner.x, 1.0) * step(0.0, inner.y) * step(inner.y, 1.0);
	float frame = max(line(abs(p.x - 0.5) - 0.45, 0.004), line(abs(p.y - 0.5) - 0.45, 0.005)) * step(abs(p.x - 0.5), 0.456) * step(abs(p.y - 0.5), 0.458);
	if (kind < 1.0) {
		float wave = 0.5 + 0.28 * sin(inner.x * 17.0 - TIME * 2.4) * sin(inner.x * 5.0 + TIME * 0.7 + cell.x) + 0.06 * sin(inner.x * 61.0 - TIME * 5.0);
		shown = line(inner.y - wave, 0.012) + 0.18 * max(line(fract(inner.x * 8.0) - 0.5, 0.02), line(fract(inner.y * 5.0) - 0.5, 0.02));
	} else if (kind < 2.0) {
		float bar = floor(inner.x * 12.0);
		float level = 0.2 + 0.7 * abs(sin(bar * 1.7 + cell.y * 3.0 + TIME * (0.3 + 0.2 * random(vec2(bar, 2.0)))));
		shown = step(1.0 - level, inner.y) * step(fract(inner.x * 12.0), 0.7) * step(fract(inner.y * 16.0), 0.72) * 0.75;
	} else {
		vec2 letter = floor(inner * vec2(22.0, 9.0));
		float typed = step(letter.x, 6.0 + 14.0 * random(vec2(letter.y, cell.x)));
		shown = step(0.35, random(letter + floor(clock * step(0.93, random(letter.yy + 4.0))))) * typed * step(fract(inner.y * 9.0), 0.55) * step(fract(inner.x * 22.0), 0.75) * 0.7;
	}
	shown = shown * inside + frame * 0.5;
	vec3 tint = mix(color, alert_color, alert);
	ALBEDO = vec3(0.012, 0.016, 0.02);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	EMISSION = tint * energy * power * (shown + 0.035);
}
