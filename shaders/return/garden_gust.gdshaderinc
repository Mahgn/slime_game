const vec2 GARDEN_WIND = vec2(0.91, 0.41);

// Sample in world space so the swell crosses plants and the spray together.
vec2 garden_breeze(vec2 root, float t, out float phase, out float swell, out float gust) {
	phase = dot(root, vec2(0.56, 0.31));
	swell = t * 1.39 - phase;
	gust = 0.78 + 0.28 * sin(t * 0.71 - dot(root, vec2(0.21, -0.46)));
	return GARDEN_WIND * (sin(swell) + 0.36 * sin(t * 2.63 - phase * 1.8)) * gust;
}
