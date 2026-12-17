shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

// Plane in world metres. Keep the leading edge almost exactly at the
// gameplay radius. Only the foam and the incoming warning break into petals.
uniform float clock;
uniform float charge;
uniform float radius;
uniform bool warm;
uniform bool passed;
varying vec2 floor_pos;

void vertex() {
	// Keep the original world coordinates and cap by the original plane.
	// Even at maximum curl the warning ends before 4.50 and foam before r+0.46.
	float extent = max(charge > 0.0 ? 4.52 : 0.0, radius >= 0.05 ? radius + 0.48 : 0.0);
	VERTEX.xz = clamp(VERTEX.xz, vec2(-extent), vec2(extent));
	floor_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = floor_pos;
	float r = length(p);
	// Tail extends inward by at most 1.22 + (0.15 + 0.045) * 1.55.
	if ((charge <= 0.0 || r > 4.52) && (radius < 0.05 || r < radius - 1.55 || r > radius + 0.48)) {
		discard;
	}
	float a = atan(p.y,p.x+0.00001);
	float curl = sin(7.0*a-3.5*clock+0.75*r)+0.55*sin(11.0*a+4.0*clock-0.5*r);
	float spray = sin(31.0*a-2.0*clock+curl)+0.55*cos(43.0*a+clock);
	float d = r-radius + 0.045*curl;
	float crest = 1.0-smoothstep(0.038,0.091,abs(d));
	float foam = 1.0-smoothstep(0.03,0.34+0.082*spray,abs(d+0.085));
	float tail = smoothstep(-1.22,0.0,d+0.15*spray)*smoothstep(-0.02,0.3,-d);
	float streak = 1.0-smoothstep(0.012,0.048,abs(d+0.52+0.18*curl+0.06*spray));
	float enabled = step(0.05,radius);
	float light = (crest + 0.58*foam + 0.55*streak*tail)*enabled;
	float ink = (0.63*tail+0.91*foam+0.46*streak*tail)*enabled;
	// Once the crest has passed the hero, leave a fading trail. A second
	// warning can form independently while this first ring recedes.
	float echo = passed && !warm ? ink : 0.0;
	if (passed && !warm) {
		light = 0.0;
		ink = 0.0;
	}
	float wind = r-(1.26+2.9*pow(1.0-charge,1.67)+0.13*curl);
	float warning = smoothstep(0.0,0.22,charge)*(1.0-smoothstep(0.016,0.13,abs(wind)));
	light += warning*(0.46+0.30*charge)+charge*charge*0.42*(1.0-smoothstep(1.2,2.4,r));
	ink += warning+charge*smoothstep(1.1,1.5,r)*(1.0-smoothstep(1.5,2.55,r));
	vec3 low = warm ? vec3(0.09,0.49,0.38) : vec3(0.53,0.04,0.19);
	vec3 mid = warm ? vec3(0.53,0.99,0.68) : vec3(1.0,0.24,0.16);
	vec3 high = warm ? vec3(1.0,1.0,0.82) : vec3(1.0,0.91,0.50);
	ALBEDO = mix(mix(low,mid,smoothstep(0.0,0.54,light)),high,smoothstep(0.5,1.08,light));
	ALBEDO = mix(ALBEDO, vec3(0.48,0.98,0.89), smoothstep(0.0,0.28,echo));
	float edge = length(p/vec2(7.56,p.y<0.0 ? 9.16 : 7.72));
	ALPHA = clamp(ink+0.42*echo,0.0,1.0)*(1.0-smoothstep(0.91,1.01,edge));
}
