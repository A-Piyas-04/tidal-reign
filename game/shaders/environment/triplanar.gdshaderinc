// Texturing by world position, for rocks and ruins without UVs.

vec3 triplanar_weights(vec3 normal, float sharpness) {
	vec3 weights = pow(abs(normal), vec3(sharpness));
	return weights / (weights.x + weights.y + weights.z);
}

vec3 triplanar(sampler2D map, vec3 p, vec3 weights) {
	vec3 result = vec3(0.0);
	// Skipping faint sides saves most of the texture reads.
	if (weights.x > 0.04) { result += texture(map, p.zy).rgb * weights.x; }
	if (weights.y > 0.04) { result += texture(map, p.xz).rgb * weights.y; }
	if (weights.z > 0.04) { result += texture(map, p.xy).rgb * weights.z; }
	return result / max(dot(step(vec3(0.04), weights), weights), 0.01);
}

// Returns the bent world normal.
vec3 triplanar_normal(sampler2D map, vec3 p, vec3 weights, vec3 normal, float strength) {
	vec3 bump = vec3(0.0);
	if (weights.x > 0.04) { vec2 n = texture(map, p.zy).xy * 2.0 - 1.0; bump += vec3(0.0, n.y, n.x) * weights.x; }
	if (weights.y > 0.04) { vec2 n = texture(map, p.xz).xy * 2.0 - 1.0; bump += vec3(n.x, 0.0, -n.y) * weights.y; }
	if (weights.z > 0.04) { vec2 n = texture(map, p.xy).xy * 2.0 - 1.0; bump += vec3(n.x, n.y, 0.0) * weights.z; }
	return normalize(normal + bump * strength);
}
