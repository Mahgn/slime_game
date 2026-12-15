shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Ribbons and glints use a constant UV outside the bead atlas.
void fragment() {
	vec3 tint = COLOR.rgb;
	float opacity = COLOR.a;
	if (UV.x < 2.0) {
		float r = length(UV);
		float edge = clamp(fwidth(r), 0.035, 0.45);
		opacity *= 1.0 - smoothstep(1.0 - edge, 1.0, r);
		vec3 n = vec3(UV, sqrt(max(0.0, 1.0 - r*r)));
		float key = dot(n, vec3(-0.49, 0.73, 0.46));
		vec3 shadow = tint * vec3(0.44, 0.44, 0.64) + vec3(0.03, 0.01, 0.09);
		vec3 glow = mix(tint, vec3(1.0, 1.0, 0.73), 0.43);
		tint = mix(shadow, tint, smoothstep(-0.64, 0.36, key));
		tint += glow * (0.40 * (1.0 - smoothstep(0.04, 0.58, r)));
		tint += glow * 0.46 * smoothstep(0.50, 0.81, r) * max(0.0, -key);
		tint = mix(tint, shadow, smoothstep(0.78, 1.0, r));
		float shine = dot(n, vec3(-0.42, 0.52, 0.743));
		tint = mix(tint, vec3(1.0, 1.0, 0.97), smoothstep(0.947, 0.983, shine));
	}
	ALBEDO = OUTPUT_IS_SRGB ? tint : pow(max(tint, vec3(0.0)), vec3(2.2));
	ALPHA = opacity;
}
