shader_type spatial;
render_mode unshaded, cull_disabled;

// All movement is driven by the caller, including the bioluminescence.
uniform vec3 flight; // elapsed seconds, jaw opening, progress of the swallow
varying vec3 rest;
varying float surge;
varying flat int part;
varying flat float side;

mat2 turn(float a) {
	float s = sin(a);
	float c = cos(a);
	return mat2(vec2(c,s), vec2(-s,c));
}

void vertex() {
	rest = VERTEX;
	part = int(UV2.x + 0.5);
	side = UV2.y;
	float t = flight.x;
	// One impulse travels under the opaque skin, branching into the fins.
	// The distant pass holds progress at 1, with no residual light.
	float lag = 0.42*abs(rest.z) - 0.25*rest.y;
	float wake = 3.2 - 11.6*flight.z - rest.x + lag;
	float fade = smoothstep(0.0,0.12,flight.z)*(1.0-smoothstep(0.83,1.0,flight.z));
	surge = fade * (exp(-1.41*wake*wake) + 0.30*exp(-0.74*(wake+1.24)*(wake+1.24)));
	if (part <= 2) {
		// The joint slides forward as the throat expands. Keep the two
		// halves of the back together, including the base of the tail.
		float x = max(0.0, VERTEX.x - 0.87);
		float angle = side * flight.y * smoothstep(0.0, 1.31, x) * (side > 0.0 ? 0.61 : 0.78);
		mat2 jaw = turn(angle);
		float height = VERTEX.y + 0.13;
		float bend = 1.0 - 0.30*smoothstep(0.0, 1.44, abs(height));
		VERTEX.xy += (jaw * vec2(x,height) - vec2(x,height)) * bend;
		NORMAL.xy = turn(angle*bend) * NORMAL.xy;
		if (part == 0) {
			float throat = smoothstep(-1.84,-0.6,rest.x)*(1.0-smoothstep(0.32,0.85,rest.x));
			VERTEX.yz *= 1.0 + throat*(0.012*sin(t*2.7) + 0.06*surge);
		}
	}
	if (part == 3) {
		float span = UV.y;
		float beat = 2.18*t - 1.56*span + 0.56*UV.x*(1.0-span) + 0.08*side;
		float angle = -side*span*(0.48*sin(beat) + 0.055*sin(2.0*beat) - 0.018);
		VERTEX.yz = turn(angle) * (VERTEX.yz - vec2(0.0,side*0.8)) + vec2(0.0,side*0.8);
		NORMAL.yz = turn(angle*1.6) * NORMAL.yz;
	}
	if (part == 0 || part == 4 || part == 5) {
		float tail = smoothstep(0.9,5.7,-rest.x);
		float wave = 2.37*t + 0.99*rest.x;
		VERTEX.yz += tail*vec2(0.78*sin(wave), 0.32*cos(0.86*wave));
		NORMAL.xy = turn(0.58*tail*cos(wave)) * NORMAL.xy;
	}
	if (part == 6) {
		VERTEX.y += 0.26*UV.x*sin(3.4*t - 5.7*UV.x + side);
		VERTEX.z += 0.24*UV.x*cos(2.7*t - 4.5*UV.x);
	}
}

float stroke(float d, float half_width) {
	float aa = max(0.58*fwidth(d),0.001);
	return 1.0 - smoothstep(half_width-aa, half_width+aa, abs(d));
}

vec3 lantern(vec3 skin, float d, float width, float power) {
	vec3 glow = mix(vec3(0.24,0.95,0.94),vec3(0.77,1.0,0.57),0.72*surge);
	skin += glow * (0.32*exp(-abs(d)*0.44/width)*power);
	return mix(skin, glow*power + vec3(0.16,0.07,0.03), stroke(d,width));
}

// Irregular lights fixed to the skin. Use a separate pulse for each cluster.
float stars(vec2 p) {
	vec2 id = floor(p);
	vec3 seed = fract(vec3(id.xyx)*vec3(0.1031,0.1030,0.0973));
	seed += dot(seed,seed.yzx+33.33);
	vec3 rnd = fract((seed.xxy+seed.yzz)*seed.zyx);
	vec2 q = fract(p) - (0.18 + 0.64*rnd.xy);
	float size = 0.022+0.095*rnd.z*rnd.z;
	float d = length(q);
	float twinkle = 0.61+0.27*sin(flight.x*2.7 + 37.0*rnd.x) + 0.32*surge;
	return (stroke(d,size) + 0.43*exp(-d*0.62/size))*twinkle;
}

vec3 mantle(vec3 col, vec3 p, float a, float pulse) {
	float x = p.x;
	// A sweep of light leads from the eye to the flukes.
	float line = 0.49 + 0.135*sin(2.3*x) + 0.22*smoothstep(0.25,2.7,x);
	float stripe = a - line;
	float fade = smoothstep(-4.67,-3.6,x)*(1.0-smoothstep(0.9,1.75,x));
	float dust = stars(vec2(x*3.1, stripe*4.1 + 1.7));
	float scatter = smoothstep(-3.87,-2.36,x)*(1.0-smoothstep(0.34,1.13,x));
	scatter *= smoothstep(0.08,0.33,abs(stripe))*(1.0-smoothstep(1.08,1.46,a));
	col += vec3(0.31,0.8,0.79)*dust*scatter;
	float width = 0.082 + 0.044*sin(x*3.4);
	col += vec3(0.07,0.25,0.27)*stroke(stripe-width,width)*fade;
	col = mix(col, lantern(col, stripe, 0.029, pulse*0.89), fade);
	float bead = length(vec2((fract(1.67*x+0.13*sin(3.4*x))-0.5)*0.66, stripe+0.19));
	col = mix(col, lantern(col, bead, 0.037, pulse), fade);
	float ridge = a - (0.83 + 0.12*cos(3.1*x));
	col += vec3(0.06,0.25,0.31)*stroke(ridge,0.035)*fade;
	// A pair of narrow, tapered accents on the forehead.
	float crest = a - (0.14 + 0.30*sin(2.1*x-2.37));
	float crown = smoothstep(1.3,1.94,x)*(1.0-smoothstep(2.17,2.65,x));
	col += vec3(0.14,0.54,0.56)*stroke(crest,0.038*crown)*crown;
	col += vec3(0.12,0.38,0.44)*stroke(crest-0.103,0.017*crown)*crown;
	// Burnished furrows fan out behind the eye.
	for (int i=0; i<3; i++) {
		float u = float(i);
		float y = p.y-0.36-0.055*u;
		float arc = x - 0.95 - 0.21*u - 0.92*y*y + 0.27*y;
		float w = 1.0-smoothstep(0.13,0.51-0.042*u,abs(y));
		col *= 1.0-0.68*stroke(arc+0.037,0.078*w)*w;
		col = mix(col, lantern(col,arc,0.034,pulse),w);
	}
	// The gold eye is painted directly on the moving cheek.
	vec2 q = p.xy - vec2(1.97,0.52);
	q.y += 0.20*q.x;
	vec2 iris = vec2(q.x*0.89, q.y*1.07);
	float d = length(iris);
	float socket = length(vec2(q.x*0.66,q.y)) + 0.05*q.x;
	col = mix(col, vec3(0.016,0.033,0.114),1.0-smoothstep(0.24,0.35,socket));
	float blink = smoothstep(0.994, 1.0, sin(flight.x*1.52-2.0))*(1.0-flight.y);
	iris.y /= 1.0-0.96*blink;
	float r = length(iris);
	col += vec3(0.54,0.19,0.03)*exp(-9.0*d)*(1.0-blink);
	vec3 gold = mix(vec3(1.0,1.0,0.63),vec3(1.0,0.43,0.10),smoothstep(0.05,0.185,r));
	gold += vec3(0.0,0.3,0.4)*stroke(r-0.166,0.014);
	gold = mix(gold,vec3(0.085,0.038,0.12),stroke(length((iris-vec2(0.029,-0.024))*vec2(2.4,1.0)),0.125));
	gold += vec3(1.0)*stroke(length(iris-vec2(-0.02,0.071)),0.035);
	gold += vec3(0.76,0.88,1.0)*stroke(length(iris-vec2(0.074,-0.063)),0.014);
	col = mix(col,gold,stroke(r,0.19));
	float brow = q.y - 0.219 + 0.68*q.x*q.x;
	float taper = smoothstep(-0.54,-0.21,q.x)*(1.0-smoothstep(0.13,0.4,q.x));
	col = mix(col,vec3(0.25,0.75,0.68),stroke(brow,0.052*taper)*taper);
	return col;
}

vec3 palate(vec3 p, float v) {
	float across = abs(v);
	float depth = p.x + 0.34*across*across;
	float lit = smoothstep(1.35,3.3,depth);
	vec3 col = mix(vec3(0.055,0.015,0.119),vec3(0.65,0.14,0.29),lit);
	float arch = depth*4.6 - 0.22*cos(across*4.0);
	float pleats = sin(arch*4.3);
	col += vec3(0.064,0.018,0.026)*pleats*lit;
	col += vec3(0.28,0.086,0.092)*smoothstep(2.57,3.2,depth);
	col *= 1.0 - 0.63*smoothstep(0.81,1.0,across);
	// A little reflected light in the folds, fading to violet in the throat.
	float fold = depth*2.9 + 0.19*sin(depth*2.71 + across*3.2);
	float line = 0.5 + 0.5*cos(fold*6.2831853);
	float rim = smoothstep(1.08,1.72,depth)*(1.0-smoothstep(2.06,2.89,depth));
	col += vec3(0.52,0.22,0.49) * rim * (0.08 + 0.41*(1.0-smoothstep(0.0,0.18,line)));
	col += vec3(0.33,0.15,0.19)*stroke(across-0.89,0.022)*lit;
	return col;
}

vec3 fins(vec3 col, vec2 uv, float pulse) {
	float u = uv.x;
	float v = uv.y;
	float vein = v*5.0 + 0.52*sin(3.0*u + v) + 0.29*u*u;
	float ribs = abs(fract(vein)-0.5);
	float lace = 1.0-smoothstep(0.0,0.76,u);
	col = mix(col,vec3(0.21,0.13,0.39),lace*0.88);
	col += vec3(0.14,0.30,0.38) * lace * (0.31+0.66*stroke(ribs,0.037));
	float bow = 0.37 + 0.28*sin(3.7*v-0.37);
	float line = u - bow;
	col = lantern(col,line,0.024,pulse);
	col += vec3(0.13,0.35,0.34)*stroke(line-0.115,0.049);
	vec2 q = vec2((line + 0.16)*1.47, (fract(vein)-0.5)*0.22);
	col = lantern(col,length(q),0.043,pulse);
	float trim = min(u,1.0-u);
	col = mix(col,vec3(0.43,0.87,0.78),0.81*stroke(trim,0.009));
	float tip = v - 0.051*sin(8.0*u);
	col = mix(col,vec3(1.0,0.75,0.32),smoothstep(0.806,1.0,tip)*0.94);
	col += vec3(0.38,0.81,0.75)*stars(uv*vec2(6.7,11.4))*smoothstep(0.66,0.84,u);
	return col;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 key = normalize(vec3(-0.57,0.78,0.33));
	float sun = dot(n,key);
	float edge = 1.0-max(0.0,dot(n,VIEW));
	float shine = max(0.0,dot(n,normalize(key+VIEW)));
	vec3 low = vec3(0.035,0.055,0.15);
	vec3 mid = vec3(0.036,0.189,0.307);
	vec3 high = vec3(0.066,0.509,0.57);
	vec3 col = mix(low,mid,smoothstep(-0.64,0.19,sun));
	col = mix(col,high, 0.84*smoothstep(0.10,0.97,sun));
	col += vec3(0.22,0.28,0.32) * (pow(shine,27.0) + 0.4*edge*edge);
	float pulse = 0.78 + 0.15*sin(flight.x*2.6 + rest.x*2.7 - abs(rest.z)) + 0.55*surge;
	if (part == 0) {
		if (side > 0.0) {
			col = mantle(col,rest,abs(UV.y),pulse);
		} else {
			float ribs = fract(4.86*rest.z/(4.0-rest.x))-0.5;
			float groove = 0.17*stroke(ribs,0.048)-0.078*stroke(ribs-0.119,0.064);
			float ivory = smoothstep(-3.44,0.24,rest.x)*(1.0-smoothstep(1.22,1.56,abs(UV.y)));
			col = mix(col, vec3(0.67,0.91,0.84),ivory*(0.62+0.21*sun-groove));
		}
		float lip = 1.57-abs(UV.y);
		float cheek = smoothstep(0.85,1.65,rest.x);
		col = mix(col, vec3(0.79,0.97,0.83), stroke(lip-0.11,0.037)*cheek);
		col = mix(col, low*0.4, stroke(lip,0.064)*cheek);
	} else if (part == 1) {
		col = palate(rest,UV.y);
	} else if (part == 2) {
		if (flight.y < 0.1) {
			discard;
		}
		col = mix(vec3(0.81,0.50,0.30),vec3(1.0,1.0,0.87),smoothstep(0.13,0.77,UV.x) + 0.24*sun);
	} else if (part <= 5) {
		col = fins(col,UV,pulse);
	} else {
		col = mix(col,vec3(0.53,1.0,0.88),0.85*smoothstep(0.01,0.61,UV.x));
		col = mix(col,vec3(1.0,0.79,0.31),smoothstep(0.82,0.89,UV.x));
	}
	col = mix(col,low,0.53*smoothstep(0.67,0.98,edge));
	col += surge * (vec3(0.065,0.31,0.17) + vec3(0.62,0.34,0.22)*col.g*col.g);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col,vec3(0.0)),vec3(2.2));
}
