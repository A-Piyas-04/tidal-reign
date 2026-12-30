shader_type spatial;
// Living skin for sea creatures. Swimming is done here: a wave runs from head
// to tail, sideways for fish and up-down for the leviathan, and wings flap.
// Vertex colour: R glowing lines, G mouth, B fins.

uniform vec3 back_color : source_color = vec3(0.02, 0.05, 0.08);
uniform vec3 flank_color : source_color = vec3(0.05, 0.13, 0.17);
uniform vec3 belly_color : source_color = vec3(0.42, 0.5, 0.5);
uniform vec3 mouth_color : source_color = vec3(0.32, 0.05, 0.06);
uniform vec3 glow_color : source_color = vec3(0.1, 0.85, 1.0);
uniform vec3 warn_color : source_color = vec3(1.0, 0.22, 0.06);
uniform sampler2D detail : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normals : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float detail_scale = 1.4;
uniform float normal_strength = 0.9;
uniform float glow_energy = 2.0;
uniform float roughness_wet = 0.3;

group_uniforms swimming;
uniform float body_length = 2.6;
uniform float bend = 0.16;
uniform bool bends_vertically = false;
// Nothing ahead of this z bends, so the head and jaw stay rigid.
uniform float stiff_until = -0.4;
uniform float wave_number = 3.4;
uniform float flap = 0.0;
uniform float flap_root = 2.4;
uniform float wing_span = 9.0;

instance uniform float swim_phase = 0.0;
instance uniform float swim_power = 1.0;
instance uniform float turn = 0.0;
// Wings laid back along the body, and a bend of the whole body (one over its radius).
instance uniform float fold = 0.0;
instance uniform float curl = 0.0;
instance uniform float telegraph = 0.0;
instance uniform float hurt = 0.0;
instance uniform float life = 1.0;

varying vec3 rest_position;
varying vec3 rest_normal;

vec3 deform(vec3 p) {
	float tail = max(p.z - stiff_until, 0.0) / body_length;
	float wave = sin(swim_phase - tail * wave_number) * tail * tail * 2.4 * bend * body_length * swim_power;
	float lean = turn * tail * tail * body_length * 0.5;
	if (bends_vertically) {
		p.y += wave;
		p.x += lean;
	} else {
		p.x += wave + lean;
	}
	float out_wing = max(abs(p.x) - flap_root, 0.0) / wing_span;
	float beat = sin(swim_phase - out_wing * 1.5 - 0.6) * flap * swim_power * (1.0 - fold * 0.8);
	p.y += beat * pow(out_wing, 1.25) * wing_span;
	p.x -= sign(p.x) * abs(beat) * out_wing * out_wing * wing_span * 0.22;
	float laid = max(abs(p.x) - flap_root, 0.0) * fold;
	p += vec3(-sign(p.x) * 0.8, -0.3, 0.75) * laid;
	float along = p.z - stiff_until;
	if (along > 0.0 && abs(curl) > 0.0005) {
		float angle = along * curl;
		float s = sin(angle);
		float c = cos(angle);
		p = vec3((1.0 - c) / curl + p.x * c, p.y, stiff_until + s / curl - p.x * s);
	}
	return p;
}

void vertex() {
	rest_position = VERTEX;
	rest_normal = NORMAL;
	vec3 side = normalize(cross(NORMAL, abs(NORMAL.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 other = cross(NORMAL, side);
	float reach = body_length * 0.004;
	vec3 moved = deform(VERTEX);
	vec3 a = deform(VERTEX + side * reach) - moved;
	vec3 b = deform(VERTEX + other * reach) - moved;
	vec3 bent = normalize(cross(a, b));
	NORMAL = bent * sign(dot(bent, NORMAL));
	VERTEX = moved;
}

vec4 wrap(sampler2D map, vec3 p, vec3 weights) {
	return texture(map, p.zy) * weights.x + texture(map, p.xz) * weights.y + texture(map, p.xy) * weights.z;
}

void fragment() {
	vec3 weights = pow(abs(normalize(rest_normal)), vec3(4.0));
	weights /= weights.x + weights.y + weights.z;
	vec3 p = rest_position * detail_scale;
	vec3 marks = wrap(detail, p, weights).rgb;
	float broad = wrap(detail, p * 0.23, weights).r;
	float up = normalize(rest_normal).y;

	vec3 skin = mix(flank_color, back_color, smoothstep(-0.05, 0.65, up + (broad - 0.5) * 0.9));
	skin = mix(skin, belly_color, smoothstep(0.15, 0.75, -up + (broad - 0.5) * 0.5) * (1.0 - COLOR.b * 0.6));
	skin *= mix(0.62, 1.3, marks.r) * mix(0.7, 1.08, marks.g);
	// Fins thin out to a paler, translucent edge.
	skin = mix(skin, flank_color * 1.7, COLOR.b * 0.45);
	skin = mix(skin, belly_color * 0.8, marks.b * 0.55);
	skin = mix(skin, mouth_color, COLOR.g);
	ALBEDO = mix(vec3(dot(skin, vec3(0.33))) * 0.6, skin, 0.35 + 0.65 * life);

	vec3 bump = wrap(normals, p, weights).rgb;
	NORMAL_MAP = bump;
	NORMAL_MAP_DEPTH = normal_strength;
	vec3 tangent = normalize(cross(NORMAL, vec3(0.0, 0.0, 1.0)) + vec3(0.0001));
	TANGENT = tangent;
	BINORMAL = cross(NORMAL, tangent);
	ROUGHNESS = clamp(roughness_wet + (1.0 - marks.g) * 0.35 + marks.b * 0.2, 0.08, 1.0);
	SPECULAR = 0.6;

	float pulse = 0.75 + 0.25 * sin(TIME * 2.0 + rest_position.z * 1.5);
	vec3 lines = mix(glow_color * pulse, warn_color * 3.0, telegraph) * COLOR.r * glow_energy * life;
	vec3 rim = warn_color * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5) * telegraph * 0.8;
	EMISSION = lines + rim + vec3(1.0, 0.85, 0.8) * hurt * 0.55;
	BACKLIGHT = flank_color * COLOR.b * 1.2;
}
