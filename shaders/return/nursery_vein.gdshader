shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Each end, the complete cast and the rooted state, all from the actual
// spike reach test. The centre of a diagonal runs beneath the amber bud.
uniform vec4 energy;
uniform float phase;
uniform bool crossing;

void fragment() {
	float t = UV.x;
	float y = abs(UV.y);
	float grown = smoothstep(0.0, 0.9, energy.w);
	float joined = energy.z * (1.0 - grown);
	float side = mix(energy.x, energy.y, smoothstep(0.46, 0.54, t));
	float d = min(t, 1.0 - t);
	float reach = crossing ? 0.33 : 0.44;
	float partial = side * (1.0 - smoothstep(reach - 0.075, reach, d));
	float power = mix(partial, 1.0, joined) * (1.0 - grown);

	// A short glimmer dies before the far bud on a partial hit. A complete
	// chord carries a single bright crest through both halves.
	float travel = mix(d, t, joined);
	float front = fract((joined > 0.5 ? phase : abs(phase)) * 1.36) * 1.14 - 0.07;
	float crest = power * (1.0 - smoothstep(0.0, 0.13, abs(travel - front)));
	float knot = crossing ? 0.25 : 0.5;
	float facet = max(0.0, 1.0 - 20.0 * abs(d - knot));
	float radius = 0.060 + 0.055 * power + 0.028 * grown;
	radius += facet * (0.10 + 0.17 * joined + 0.05 * grown);
	float core = 1.0 - smoothstep(radius - 0.025, radius + 0.025, y);
	float base = 1.0 - smoothstep(radius + 0.11, radius + 0.17, y);
	float glow = power * (1.0 - smoothstep(0.12, 0.99, y));
	vec3 mineral = mix(vec3(0.66, 0.49, 0.94), vec3(1.0, 0.78, 1.0), power);
	mineral = mix(mineral, vec3(1.0, 0.98, 0.72), joined);
	mineral = mix(mineral, vec3(0.24, 0.92, 0.79), grown);
	vec3 rock = mix(vec3(0.17, 0.14, 0.30), mineral * 0.8, 0.60 * glow);
	ALBEDO = mix(rock, mineral, core) + vec3(crest * (0.21 + 0.48 * core));
	ALPHA = max(base, glow * 0.66);
}
