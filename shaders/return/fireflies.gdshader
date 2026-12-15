shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

// Driven by the pausable guide, including the wing beats and both smaller lights.
uniform float age;
uniform float phase;
uniform vec3 flight = vec3(0.0);
uniform vec3 left_flight = vec3(0.0);
uniform vec3 right_flight = vec3(0.0);
varying float pulse;
varying float visibility;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// Light slowly breaks through the blue mist beneath a rising bridge.
	visibility = smoothstep(-5.5, 0.6, MODEL_MATRIX[3].y);
	float spark = UV2.y;
	vec3 offset = spark < -0.5 ? left_flight : (spark > 0.5 ? right_flight : flight);
	float t = age * (1.0 + spark * 0.17) + spark * (2.3 + phase);
	VERTEX *= 0.96 + 0.10 * cos(phase * 3.0);
	pulse = 0.5 + 0.5 * sin(t * 2.75 + offset.y * 1.7);
	if (abs(spark) > 0.5) {
		VERTEX += vec3(spark * (0.34 + 0.12 * sin(t * 2.2)), -0.16 + 0.22 * cos(t * 1.72), 0.08 * cos(t));
	} else {
		if (UV2.x > 0.5 && UV2.x < 1.5) {
			// Fold about the shoulder, preserving the length of each wing.
			float side = sign(VERTEX.x);
			float flap = side * (0.48 + 0.54 * sin(t * 34.0 + 0.8 * cos(t * 2.1) + offset.y * 3.0));
			VERTEX.x -= 0.025 * side;
			VERTEX.xz = mat2(vec2(cos(flap),sin(flap)),vec2(-sin(flap),cos(flap))) * VERTEX.xz;
			VERTEX.x += 0.025 * side;
		}
		float tilt = -0.28 * cos(t * 1.39) + 0.12 * sin(phase) - 0.18 * offset.x;
		VERTEX.xy = mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt))) * VERTEX.xy;
		VERTEX += vec3(0.19 * sin(t * 1.39) + 0.083 * cos(t * 0.91),
			0.113 * sin(t * 2.17) + 0.127 * cos(t * 0.86 + phase), 0.075 * cos(t * 1.39));
	}
	// All three billboards and their halos follow separate paths in world space.
	VERTEX += mat3(VIEW_MATRIX) * offset;
}

void fragment() {
	if (UV2.x > 1.5) {
		float falloff = max(0.0, 1.0 - length(UV));
		ALBEDO = vec3(1.0, 0.66 + 0.085 * sin(phase), 0.14);
		ALPHA = visibility * falloff * falloff * (0.42 + pulse * 0.27);
	} else {
		ALBEDO = COLOR.rgb * (1.0 + pulse * 0.20);
		ALPHA = visibility * (UV2.x > 0.5 ? 0.85 : 1.0);
	}
}
