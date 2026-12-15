uniform float ink_light_gain = 1.22;
varying vec4 tint;
varying vec3 stone_at;

void vertex() { tint=COLOR; stone_at=VERTEX; }

float stone_hash(vec3 p) { return fract(sin(dot(p,vec3(7.13,3.71,9.21)))*157.31); }
float stone_noise(vec3 p) {
	vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(mix(stone_hash(i),stone_hash(i+vec3(1,0,0)),f.x),mix(stone_hash(i+vec3(0,1,0)),stone_hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(stone_hash(i+vec3(0,0,1)),stone_hash(i+vec3(1,0,1)),f.x),mix(stone_hash(i+vec3(0,1,1)),stone_hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}

vec3 graphic_stone() {
	float value=dot(tint.rgb,vec3(0.2126,0.7152,0.0722));
	vec3 stone=mix(tint.rgb,vec3(value)*vec3(0.85,0.99,1.06),0.72)*1.22;
	float deposits=stone_noise(stone_at*vec3(1.2,0.65,1.2));
	float damp=1.0-smoothstep(0.2,1.4+deposits*0.7,stone_at.y);
	stone=mix(stone,stone*vec3(0.48,0.66,0.81),damp*0.70);
	float chalk=smoothstep(0.55,0.77,deposits)*(0.30+0.70*smoothstep(0.4,2.2,stone_at.y));
	stone=mix(stone,vec3(value)*vec3(1.23,1.25,1.26),chalk*0.60);
	float seep=stone_noise(stone_at*vec3(2.7,0.22,2.7));
	stone*=0.84+0.20*smoothstep(0.23,0.72,seep);
	if (tint.r>tint.g*1.35) { stone*=vec3(0.68,0.67,0.83); }
	return stone;
}

vec3 graphic_diffuse(vec3 normal, vec3 light_direction, vec3 albedo, vec3 light_color, float attenuation) {
	float n=max(dot(normal,light_direction),0.0);
	float band=0.22+0.38*smoothstep(0.20,0.32,n)+0.40*smoothstep(0.64,0.76,n);
	return albedo*light_color*band*attenuation*ink_light_gain/PI;
}
