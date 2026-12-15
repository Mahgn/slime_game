#include "res://shaders/return/garden_gust.gdshaderinc"

// Both surfaces use the same local clock, including pauses and hidden gardens.
uniform float wind_clock;
uniform sampler2D pressure_map : filter_nearest, repeat_disable;
uniform vec3 hero = vec3(0.0, -100.0, 0.0);
varying vec3 world;

void vertex() {
	// UV stores the root on the ground plane. UV2 stores the point's height
	// along the stem and the kind of motion. COLOR.a is leaf-tip flexibility.
	vec2 root = (MODEL_MATRIX * vec4(UV.x, 0.0, UV.y, 1.0)).xz;
	float height = UV2.x;
	float mode = UV2.y;
	float time = wind_clock;
	float phase, swell, gust;
	vec2 wind = garden_breeze(root, time, phase, swell, gust);
	float free_tip = COLOR.a;
	if (mode > 0.5) {
		// Pressure is per root so even the far side of the clump lies down.
		// Rigid flower heads use the height of the last ring of their stem.
		vec3 touch = texelFetch(pressure_map, ivec2(int(mode) - 1, 0), 0).rgb;
		float rise = max(height, 0.0);
		float held = touch.b;
		float grass = 0.12 * rise * smoothstep(0.0, 0.31, rise);
		VERTEX.xz += wind * grass * (1.0 - held);
		VERTEX.xz += touch.rg * rise * held * (0.50 + 0.28 * smoothstep(0.0, 0.43, rise));
		VERTEX.y -= rise * held * 0.81;
		free_tip *= (1.0 - held) * smoothstep(0.0, 0.16, rise);
	} else {
		// A hanging shoot inherits the displacement at its attachment, then
		// swings with a lag that increases towards the tip.
		float branch = mode < -0.5 ? -mode - 1.0 : height;
		float lever = max(branch - 0.21, 0.0);
		VERTEX.xz += wind * (0.031 * lever * smoothstep(0.0, 2.65, lever));
		if (mode < -0.5) {
			float drop = max(branch - height, 0.0);
			float swing = sin(swell - 0.76 * drop) + 0.31 * sin(2.42 * time - phase - drop);
			VERTEX.xz += vec2(0.073, 0.035) * swing * min(drop, 2.8) * gust;
		}
	}
	float ripple = sin(3.84 * time - dot(VERTEX.xz, vec2(3.1, 2.2)) + height * 2.7);
	VERTEX += vec3(0.025, 0.013, -0.009) * ripple * free_tip * gust;
	world = VERTEX;
}

bool in_front_of_slime(vec2 pixel, float mode) {
	// Open a stippled window only in front of the hero in the fixed 38° view.
	vec3 diff = world - hero;
	float distance_on_screen = length(vec2(diff.x, dot(diff.yz, vec2(0.788, -0.616))));
	if (dot(diff.yz, vec2(0.616, 0.788)) > 0.14 && distance_on_screen < 1.10) {
		float pattern = fract(dot(floor(pixel), vec2(0.75, 0.4375)));
		// Low grass has already bent out of the way. Only fade tall stalks
		// and flowers on higher ledges that could still mask the slime.
		float keep = mode > 0.5 ? 1.0 - smoothstep(-0.03, 0.20, diff.y) : 0.0;
		return pattern > 0.09 + keep + smoothstep(0.62, 1.10, distance_on_screen);
	}
	return false;
}
