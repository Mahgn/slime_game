uniform float ink_light_gain = 1.22;
varying vec4 tint;

void vertex() { tint=COLOR; }

vec3 graphic_stone() {
	// Keep the actual vertex-colour material families and broad surfaces.
	// Real lighting, shared with the floor, supplies the light/shadow shapes.
	float value=dot(tint.rgb,vec3(0.2126,0.7152,0.0722));
	return mix(tint.rgb,vec3(value),0.18)*1.4;
}

vec3 graphic_diffuse(vec3 normal, vec3 light_direction, vec3 albedo, vec3 light_color, float attenuation) {
	float n=max(dot(normal,light_direction),0.0);
	float band=0.22+0.38*smoothstep(0.20,0.32,n)+0.40*smoothstep(0.64,0.76,n);
	return albedo*light_color*band*attenuation*ink_light_gain/PI;
}
