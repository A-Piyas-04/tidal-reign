// Shared by the parts of the hero's vortex. VortexEffect measures the space around the
// hero and passes it in, so the water keeps to rooms, decks and slopes.

const float FULL_TURN = 6.28318530718;

// For 16 directions: how far the water reaches, and the height of the floor or the
// sea there, in metres from the hero's feet.
uniform vec2 rim[16];
// How far everything has turned, in turns.
uniform float turn = 0.0;
// Share of the reach and of the height, for opening, collapsing and bursting.
uniform float spread = 1.0;
uniform float tall = 1.0;
uniform float strength = 1.0;
// Grows from 0 to 1 while the vortex lasts.
uniform float fury = 0.0;
uniform float submerged = 0.0;

vec2 rim_at(float around) {
	float at = fract(around) * 16.0;
	int index = int(at) % 16;
	return mix(rim[index], rim[(index + 1) % 16], smoothstep(0.0, 1.0, fract(at))) * vec2(spread, 1.0);
}

vec3 place(float around, float reach, float height) {
	return vec3(cos(around * FULL_TURN) * reach, height, -sin(around * FULL_TURN) * reach);
}

// The direction of a point on the ground, in turns.
float around_of(vec2 offset) {
	return atan(-offset.y, offset.x) / FULL_TURN;
}

// Keeps the view clear: fades what is close to the eye or between it and the hero.
float clear_view(vec3 world, vec3 feet, vec3 eye) {
	vec3 to_hero = feet + vec3(0.0, 1.0, 0.0) - eye;
	vec3 to_point = world - eye;
	float along = dot(to_point, to_hero) / max(dot(to_hero, to_hero), 0.01);
	float aside = length(to_point - to_hero * along);
	float blocks = (1.0 - smoothstep(1.4, 4.2, aside)) * (1.0 - smoothstep(0.72, 1.0, along));
	return smoothstep(1.6, 5.5, length(to_point)) * (1.0 - blocks * 0.94);
}
