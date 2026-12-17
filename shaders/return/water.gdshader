shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float time;

varying float age;
varying float across;

#include "res://shaders/return/flow_noise.gdshaderinc"
#include "res://shaders/return/garden_gust.gdshaderinc"

void vertex() {
	age = 0.0;
	vec2 source = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	across = source.x;
	if (UV2.x < 0.0) {
		bool fine = UV2.y < 0.0;
		bool mist = UV2.x < -2.0;
		age = fract(time*abs(UV2.y) - UV2.x);
		float flight = age / abs(UV2.y);
		float t = fine ? flight : age*0.69;
		// Sample the gust halfway through the flight. The bias matches the
		// drifting leaves, with much less wind pickup for heavy drops.
		float phase, swell, gust;
		vec2 wind = garden_breeze(source, time - flight*0.5, phase, swell, gust);
		vec2 drift = (GARDEN_WIND * (0.44*gust) + 0.68*wind) * (fine ? 1.72 : 0.26);
		vec2 impulse = vec2((COLOR.r-0.5)*3.33, COLOR.b*2.5+0.38);
		float lift = COLOR.g * 1.25;
		float gravity = 8.4;
		float drag = 0.0;
		if (fine) {
			// A slightly different break at each release, fixed during flight.
			float burst = sin((time-flight)*3.8 + UV2.x*52.0);
			impulse *= vec2(0.84 + 0.14*burst, 0.55);
			lift = 0.24 + COLOR.g*1.25 + 0.23*burst;
			gravity = mist ? 0.79 : 1.95;
			drag = 0.32;
		}
		float pickup = t / (0.38+t);
		VERTEX.xz += (impulse*(1.0-drag*t) + drift*pickup) * t;
		VERTEX.y += (lift - gravity*t) * t;
		vec2 offset = UV-0.5;
		if (mist) {
			offset *= (0.36 + age*0.84) * vec2(1.0,0.72);
		} else {
			// Align the glint with the projected arc, thinning as it falls.
			vec2 speed = impulse*(1.0-2.0*drag*t) + drift*pickup*(2.0-pickup);
			vec3 velocity = vec3(speed.x, lift-2.0*gravity*t, speed.y);
			vec2 motion = (mat3(MODELVIEW_MATRIX)*velocity).xy;
			vec2 axis = motion / max(0.001, length(motion));
			float width = fine ? 0.057 : 0.071;
			offset = axis*offset.y*(width+0.015*length(motion)) +
					vec2(-axis.y,axis.x)*offset.x*width*(1.0-0.38*age);
		}
		VERTEX += transpose(mat3(MODELVIEW_MATRIX)) * vec3(offset*COLOR.a, 0.0);
	}
}

void fragment() {
	if (UV2.x < 0.0) {
		float r = length(UV-0.5);
		bool mist = UV2.x < -2.0;
		float drop = mist ? 0.12*(1.0-smoothstep(0.0,0.5,r)) : 1.0-smoothstep(0.11,0.5,r);
		ALBEDO = mix(vec3(0.56,0.89,0.96),vec3(0.91,1.0,0.96),1.0-smoothstep(0.0,0.36,r));
		ALPHA = drop*smoothstep(0.0,0.12,age)*(1.0-smoothstep(0.43,0.98,age));
	} else {
		// In the shallows ripples spread across the stream. Past the lip the
		// same travelling pattern stretches as the flow accelerates.
		float t = UV.y;
		float x = UV.x;
		float width = UV2.y;
		float seed = UV2.x;
		float flow = t-time*(0.62+0.09*fract(seed));
		float scale = width > 0.0 ? width : 1.1;
		vec2 p = vec2(x*scale*6.8 + seed, flow*10.0);
		float fold = flow_noise(p*0.68);
		if (t <= -0.39 || t >= 0.74 + 0.24*fold) {
			discard;
		}
		p.x += (fold-0.5)*1.25;
		float tint = flow_noise(p);
		float loose = smoothstep(0.0,0.45,t);
		float ragged = 0.12 + (0.90-fold*0.50-tint*0.32)*loose;
		float edge = min(x,1.0-x) - ragged*(0.025+0.125/(scale+0.25));
		if (edge <= 0.0) {
			discard;
		}
		float fleck = flow_noise(p*vec2(2.4,2.1));
		float vein = flow_noise(p*vec2(3.2,0.65)+vec2(14.1,3.8));
		float wash = 0.43*tint + 0.24*fleck + 0.17*fold + 0.16*vein;
		// Lip displacement is at most 0.085 on either side of t=0.035.
		float rim = 0.0;
		if (t > -0.145 && t < 0.215) {
			float lip = flow_noise(vec2(across*6.4, time*2.7));
			rim = 1.0-smoothstep(0.0,0.095,abs(t-0.035+(lip-0.5)*0.17));
			wash = mix(0.22+lip*0.52,wash,smoothstep(0.0,0.085,abs(t)));
		}
		float foam = smoothstep(0.65,0.77,wash+0.145*rim+0.035*vein);
		float sun = smoothstep(-0.31,0.06,t)*(1.0-smoothstep(0.12,0.75,t));
		vec3 hue = mix(vec3(0.08,0.33,0.43),vec3(0.24,0.77,0.79),sun*0.61+wash*0.67);
		hue = mix(hue,vec3(0.66,0.92,0.89),0.49*rim+0.32*smoothstep(0.52,0.74,wash));
		hue += vec3(0.25,0.29,0.26)*smoothstep(0.66,0.93,vein)*tint;
		ALBEDO = mix(hue,vec3(0.93,1.0,0.96),foam*0.89);
		float opacity = 0.44 + 0.43*wash + 0.34*foam + 0.24*rim;
		opacity *= smoothstep(-0.39,-0.25,t) * smoothstep(0.0,0.092,edge);
		opacity *= 1.0-smoothstep(0.16,0.74+0.24*fold,t);
		ALPHA = min(1.0,opacity);
	}
}
