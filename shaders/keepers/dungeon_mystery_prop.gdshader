shader_type spatial;
void fragment() {
	float value=dot(COLOR.rgb,vec3(0.2126,0.7152,0.0722));
	ALBEDO=mix(COLOR.rgb,vec3(value)*vec3(0.86,0.85,1.04),0.50)*0.84;
	ROUGHNESS=0.92;
}
