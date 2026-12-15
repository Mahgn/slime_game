shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform float age;
uniform bool caught;

void fragment() {
	// Negative time reveals the faint leader. The bright return stroke and its
	// dimmer echo retrace the same path, including every attached fork.
	float t = max(age, 0.0);
	float echo = exp(-pow(abs(t-0.108)*35.0, 2.0));
	float pulse = min(1.0, exp(-t*10.0) + 0.51*echo);
	vec3 violet = vec3(0.39, 0.27, 1.0);
	vec3 ice = vec3(0.28, 0.70, 1.0);
	vec3 answer = caught ? vec3(0.19,1.0,0.87) : vec3(1.0,0.54,0.24);
	if (UV2.x > 2.5) {
		vec2 q = UV * vec2(1.9,1.0);
		float spark = exp(-length(q*vec2(1.0,16.0))*2.45);
		float halo = exp(-dot(q,q)*4.7);
		ALBEDO = mix(answer, vec3(1.0), min(1.0,halo*0.94 + spark));
		ALPHA = step(0.0,age) * pulse * (0.62*halo + 0.84*spark);
	} else {
		float branch = UV2.x;
		float fade = 1.0 - step(0.5,branch)*smoothstep(0.46,1.0,UV2.y);
		float lead = smoothstep(-0.21,0.0,age);
		float front = mix(10.0,0.66,lead) + branch * UV2.y;
		float arrival = smoothstep(front-0.26,front+0.29,UV.y);
		float power = age < 0.0 ? arrival * (0.25 + 0.32*lead) : pulse;
		float d = abs(UV.x);
		float aa = max(fwidth(UV.x)*0.46,0.014);
		float width = mix(0.032,0.155,power);
		float core = 1.0 - smoothstep(width-aa,width+aa,d);
		float aura = exp(-d*d*4.6);
		float hot = exp(-d*d*27.0);
		float spark = clamp(hot*0.43 + core*0.82,0.0,1.0);
		vec3 inner = mix(ice,answer,(1.0-smoothstep(0.0,1.6,UV.y))*step(0.0,age));
		ALBEDO = mix(mix(violet,inner,aura), vec3(1.0), spark);
		float energy = power * (1.0-0.24*branch) * fade;
		ALPHA = min(1.0,(0.61*aura + 0.8*hot + 1.25*core)*energy) * (1.0-smoothstep(0.21,0.34,t));
	}
}
