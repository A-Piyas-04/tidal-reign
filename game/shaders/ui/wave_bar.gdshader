shader_type canvas_item;
// Slanted gauge filled with moving water. The fill edge ripples, and a pale
// trailing section shows what was just lost.
uniform float value : hint_range(0.0, 1.0) = 1.0;
uniform float trail : hint_range(0.0, 1.0) = 1.0;
uniform vec4 deep : source_color = vec4(0.03, 0.32, 0.55, 1.0);
uniform vec4 bright : source_color = vec4(0.35, 0.9, 1.0, 1.0);
uniform vec4 trail_color : source_color = vec4(0.95, 0.98, 1.0, 0.75);
uniform vec4 back : source_color = vec4(0.01, 0.05, 0.1, 0.62);
uniform vec4 rim : source_color = vec4(0.78, 0.86, 0.92, 0.9);
uniform vec2 pixels = vec2(360.0, 18.0);
uniform float slant = 0.6;
uniform float pulse = 0.0;

void fragment() {
	vec2 p = UV * pixels;
	float shift = (1.0 - UV.y) * slant * pixels.y;
	float usable = pixels.x - slant * pixels.y;
	float along = (p.x - shift) / usable;
	float left = p.x - shift;
	float edge = min(min(left, usable - left), min(p.y, pixels.y - p.y));
	float inside = smoothstep(0.0, 1.0, edge);
	float ripple = sin(UV.y * 5.0 + TIME * 5.0) * 1.8 / usable;
	float water = 1.0 - smoothstep(0.0, 1.5 / usable, along - value - ripple);
	float lost = 1.0 - smoothstep(0.0, 1.5 / usable, along - trail);
	float flow = 0.5 + 0.5 * sin(along * 26.0 - TIME * 2.2 + sin(UV.y * 4.0 + along * 9.0) * 1.4);
	vec3 fill = mix(deep.rgb, bright.rgb, clamp((1.0 - UV.y) * 0.75 + flow * 0.22, 0.0, 1.0));
	fill += smoothstep(5.0, 0.0, abs(along - value) * usable) * 0.35;
	fill = mix(fill, vec3(1.0), pulse * 0.5);
	vec4 color = back;
	color = mix(color, trail_color, lost * trail_color.a);
	color = mix(color, vec4(fill, 1.0), water);
	color = mix(color, rim, 1.0 - smoothstep(1.0, 2.2, edge));
	COLOR = vec4(color.rgb, color.a * inside * COLOR.a);
}
