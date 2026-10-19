// Fixed Ink lighting for the building's opaque materials.
uniform float ink_light_gain = 1.22;

void light() {
	float n = max(dot(NORMAL, LIGHT), 0.0);
	float band = 0.18 + 0.37 * smoothstep(0.20, 0.26, n) + 0.45 * smoothstep(0.66, 0.72, n);
	float attenuation = ATTENUATION;
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * band * attenuation * ink_light_gain / PI;
	vec3 halfway = normalize(LIGHT + VIEW);
	float highlight = smoothstep(0.91, 0.97, dot(NORMAL, halfway));
	SPECULAR_LIGHT += LIGHT_COLOR * highlight * pow(1.0 - ROUGHNESS, 2.0) * attenuation * 0.22;
}
