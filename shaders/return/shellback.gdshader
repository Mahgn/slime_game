shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float flash = 0.0;
uniform float wind = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	vec3 key = normalize(vec3(-0.57, 0.78, 0.33));
	float sun = dot(n, key);
	float shine = max(0.0, dot(n, normalize(key + VIEW)));
	// Each shell plate has a recessed root and a curled lip. The flecks
	// follow the ribs of the shell as the plates fan open.
	float u = abs(UV.x);
	float v = UV.y;
	float plate = UV2.x;
	float keel = 1.0 - smoothstep(0.01, 0.074, u);
	float edge = smoothstep(0.75, 0.8, v) * (1.0 - smoothstep(0.84, 0.91, v));
	float vein = u + 0.12*v*v - 0.04*sin(8.0*u);
	float fleck = 1.0 - smoothstep(0.02, 0.065, length(vec2(vein-0.42, 0.35*(v-0.52))));
	fleck += 1.0 - smoothstep(0.01, 0.05, length(vec2(vein-0.57, 0.4*(v-0.45))));
	float lit = smoothstep(-0.23, 0.57, sun + 0.14*keel - 0.24*u);
	vec3 brass = mix(vec3(0.31, 0.09, 0.119), vec3(0.88, 0.44, 0.115), lit);
	brass = mix(brass, vec3(1.0, 0.78, 0.29), 0.66*smoothstep(0.57, 0.97, sun));
	vec3 enamel = mix(vec3(0.067, 0.101, 0.17), vec3(0.137, 0.38, 0.41), lit);
	float tide = 0.75 + 0.118*sin(3.0*plate + 1.1) - 0.18*abs(plate-2.0);
	float seam = u - tide + 0.105*sin(v*4.8 + plate*1.1) + 0.04*sin(20.0*u + v*3.1);
	float inset = smoothstep(-0.023, 0.021, seam);
	vec3 col = mix(brass, enamel, inset);
	col *= 0.77 + 0.23*smoothstep(0.0,0.07,abs(seam));
	col = mix(col, vec3(1.0, 0.36, 0.03), wind*(0.39-0.18*inset));
	vec3 nacre = mix(vec3(1.0, 0.87, 0.52), vec3(0.57, 0.94, 0.78), inset);
	col = mix(col, nacre, clamp(edge*0.54 + keel*0.47 + fleck*0.73, 0.0, 1.0));
	col *= (0.32 + 0.68*smoothstep(0.13, 0.41, v))*(1.0-0.48*smoothstep(0.87, 1.0, v));
	col += vec3(1.0, 0.87, 0.58)*(0.24*pow(shine, 28.0) + wind*(edge + keel)*0.36);
	col = mix(col, vec3(1.0, 0.89, 0.73), flash*0.57);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col, vec3(0.0)), vec3(2.2));
}
