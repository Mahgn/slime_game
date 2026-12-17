shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec2 track;
uniform float density;

void fragment() {
	vec2 p = (UV - track) * 0.72;
	float fin = abs(p.y);
	float wing = length(vec2((p.x + 0.18 * fin * fin) * (0.62 + fin * 0.11), fin * 0.22));
	float body = length(vec2((p.x + 0.5) * 0.32, p.y * 0.77));
	float fluke = length(vec2((p.x + 4.2 + 0.49 * fin), p.y * 0.75));
	float tail = length(vec2((p.x + 3.2) * 0.59, p.y * 3.1));
	float shade = min(min(wing, body), min(fluke, tail));
	ALBEDO = vec3(0.012, 0.021, 0.072);
	ALPHA = density * (1.0 - smoothstep(0.76, 1.18, shade));
}
