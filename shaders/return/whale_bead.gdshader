shader_type spatial;
render_mode unshaded, cull_disabled;

// A bead of the same pale green gel as the foot of the slime.
void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = 1.0-max(0.0,dot(n,VIEW));
	vec3 dye = mix(vec3(0.02,0.28,0.31),vec3(0.16,0.96,0.80),smoothstep(-0.2,0.85,n.y));
	dye = mix(dye,vec3(0.74,1.0,0.27),1.0-smoothstep(-0.85,-0.23,n.y));
	dye += vec3(0.70,0.98,0.95)*pow(edge,2.1);
	dye += vec3(0.93,1.0,0.87)*smoothstep(0.947,0.986,dot(n,normalize(vec3(-0.48,0.49,0.77))));
	ALBEDO = dye;
}
