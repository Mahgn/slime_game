shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec2 charge;
uniform vec4 sources;
uniform float phase;
uniform float call;

// A soft tail follows a sharp, travelling point. Flip by using the opposite
// coordinate so an empty passage calls out, then the current returns home.
float glint(float x) {
	float t = fract(phase*0.47-x+0.2)-0.2;
	return smoothstep(-0.035,0.0,t)*(1.0-smoothstep(0.0,0.23,t));
}

void fragment() {
	bool west = UV2.x < 0.0;
	float t = UV.x;
	float lateral = abs(UV.y);
	float full = west ? charge.x : charge.y;
	float flow = full;
	float part = UV2.y;
	bool rim = part > 0.5 && part < 1.5;
	bool back = part > 1.5 && part < 2.5;
	bool feed = part > 2.5 && part < 4.5;
	bool upper = part > 4.5;
	bool fork = part < 0.5;
	vec3 hue = west ? vec3(1.0,0.63,0.12) : vec3(0.75,0.47,1.0);
	float fade = 1.0;
	if (feed) {
		vec2 pair = west ? sources.xy : sources.zw;
		flow = part < 3.5 ? pair.x : pair.y;
	}
	float run = feed ? t : t*1.6;
	float light = mix(glint(-run),glint(run),flow);
	if (rim) {
		light = glint(abs(t-0.5)*1.1)*flow;
	} else if (back) {
		fade = (1.0-full)*(west ? charge.y : charge.x);
		light = glint(t);
	} else if (upper) {
		// The dark upper branch ends over the void. Never send the player there.
		light *= flow;
		fade = mix(0.52,1.0,flow);
	}
	if (!rim) {
		fade *= smoothstep(0.0,0.045,t);
		if (feed || back) {
			fade *= 1.0-smoothstep(0.95,1.0,t);
		}
	}
	float pulse = 0.5+0.5*sin(phase*3.1-t*6.28);
	float flash = light*(0.6+0.4*max(call,flow));
	float ornament = rim ? abs(t-0.5)*11.0 : abs(fract(t*(feed || back ? 2.0 : 4.0))-0.5)*6.8;
	float edge = max(rim ? 0.128 : 0.081,0.39-ornament);
	if (fork) {
		edge = max(edge,0.58-abs(t-0.965)*16.0);
	}
	float aa = max(fwidth(lateral)*0.45,0.025);
	float brass = 1.0-smoothstep(edge-aa,edge+aa,lateral);
	float cut = 1.0-smoothstep(edge+0.09-aa,edge+0.09+aa,lateral);
	float power = clamp(0.56+flow*0.35+0.18*call + flash,0.0,1.0);
	float spill = pow(1.0-min(lateral,1.0),2.1)*(0.26*flow+flash+0.18*call*pulse);
	vec3 tint = mix(vec3(0.11,0.14,0.25),hue,power);
	vec3 core = mix(tint,vec3(1.0,0.99,0.86),flash+flow*0.15);
	ALBEDO = mix(tint,mix(vec3(0.13,0.13,0.25),core,brass),cut);
	ALPHA = fade*clamp(max(cut*0.94,spill),0.0,1.0);
}
