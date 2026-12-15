shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float age;
uniform bool caught;

void fragment() {
	vec2 p = (UV-0.5)*5.6;
	float r = length(p);
	float a = atan(p.y,p.x+0.00001);
	float t = max(age,0.0);
	float curl = sin(5.0*a + t*8.0) + 0.57*sin(13.0*a + age*16.0) + 0.31*cos(28.0*a);
	float charge = smoothstep(-0.51,0.0,age);
	bool before = age < 0.0;
	float radius = before ? mix(1.35,0.64,charge) : 0.64 + 1.69*(1.0-exp(-t*6.8));
	float distance_to_wave = abs(r - radius - curl * (before ? 0.044 : 0.078));
	float current = 0.46+0.54*smoothstep(-0.6,0.8,sin(3.0*a+age*12.0)+0.4*curl);
	float wave = exp(-distance_to_wave*32.0);
	float haze = exp(-distance_to_wave*4.65);
	vec3 tint = before ? vec3(0.59,0.6,1.0) : (caught ? vec3(0.15,1.0,0.86) : vec3(1.0,0.45,0.18));
	ALBEDO = mix(tint,vec3(1.0),0.94*wave);
	float power = before ? charge : 1.0-smoothstep(0.04,0.46,t);
	ALPHA = power * current * (wave + 0.58*haze);
}
