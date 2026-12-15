shader_type canvas_item;
render_mode unshaded;

// Logical canvas coordinates. One small quad for the whole row. The key
// and the seed count are drawn by the parent with the normal UI font.
uniform float life;
uniform float acid;
uniform int echo;
uniform float readiness;
uniform int seeds;
uniform bool casting;
uniform float phase;
uniform float hurt;

const vec3 shadow = vec3(.035,.12,.19);
const vec3 ice = vec3(.78,1.,.98);

float edge(float d, float aa) {
	return 1. - smoothstep(-aa,aa,d);
}

// Distance to the lens where two arcs meet.
float leaf(vec2 p, vec2 stem) {
	vec2 q = vec2(dot(p,stem), dot(p,vec2(-stem.y,stem.x)));
	return length(vec2(q.x,abs(q.y)+5.5))-8.1;
}

vec4 paint(float d, vec3 tint, float aa, float intensity) {
	float opacity = edge(d,aa);
	float shade = .72*(1.-smoothstep(-2.,5.,d));
	return vec4(mix(shadow,tint,opacity),mix(shade,intensity,opacity));
}

// The crest is bright at the tip, with light gathered in its lower lip.
vec3 jelly(vec2 p, float d, vec3 base, vec3 glow) {
	float top = clamp(.4-.055*p.y-.029*p.x,.0,1.);
	vec3 gel = mix(base,glow,top);
	gel = mix(gel,glow,smoothstep(3.,10.,p.y));
	gel = mix(gel,glow,smoothstep(-4.,-1.,d)*.58);
	gel = mix(gel,ice,smoothstep(-1.6,.1,d)*.78);
	vec2 glint = p+vec2(4.,4.7);
	glint.y += glint.x*.76;
	gel += vec3(.65)*(1.-smoothstep(.75,2.,length(glint*vec2(.65,1.))));
	gel += vec3(.5)*(1.-smoothstep(.25,1.4,length(p-vec2(6.,3.))));
	return gel;
}

vec4 drop(vec2 p, float id, float aa) {
	bool full = id < life;
	if (id==0.) {
		vec2 tip = p-vec2(4.,-13.);
		float sprout = leaf(tip,vec2(.72,-.694));
		float bud = leaf((p-vec2(-4.,-11.))*1.4,vec2(.958,.287));
		if (min(sprout,bud)<1.5 && p.y < -9.) {
			vec3 tint = sprout < bud ? mix(vec3(.32,.68,.26),vec3(.9,1.,.65),smoothstep(-3.,3.,-tip.y))
			                       : vec3(1.,.8,.4);
			return paint(min(sprout,bud),tint,aa,1.);
		}
	}
	if (life == 1. && full) {
		p *= .97 + .05*sin(phase*4.);
	}
	p.x *= .94-.021*p.y;
	float d = length(p)-10.;
	if (full) {
		return paint(d,jelly(p,d,vec3(.0,.30,.39),vec3(.24,1.,.9)),aa,1.);
	}
	vec3 gel = mix(vec3(.13,.25,.31),vec3(.52,.72,.74),smoothstep(-2.,.3,d));
	if (id==life && hurt>0.) {
		gel = mix(gel,jelly(p,d,vec3(.67,.14,.12),vec3(1.,.69,.39)),hurt);
	}
	return paint(d,gel,aa,.78);
}

// Fill each ability silhouette from the bottom. While recharging, the
// receding surface remains legible even against light stone.
vec4 fill_icon(vec2 p, float d, vec3 tint, float amount, float height, float aa, bool active) {
	float surface = p.y + (amount*2.-1.)*height + .85*sin(.42*p.x+phase*6.);
	float lit = smoothstep(-aa,aa,surface);
	float relief = dot(tint,vec3(.26,.65,.09));
	vec3 spent = mix(vec3(.04,.10,.19)+.21*relief,vec3(.65,.75,.81),smoothstep(-2.,.3,d));
	vec3 color = mix(spent,tint,lit) + vec3(.36)*(1.-smoothstep(.0,1.35,abs(surface)));
	vec4 icon = paint(d,color,aa,.92+.08*lit);
	if (active) {
		float glow = 1.-smoothstep(.2,3.8,abs(d));
		vec3 rim = echo==2 ? vec3(1.,.74,.22) : vec3(.79,.58,1.);
		icon.rgb = mix(icon.rgb,rim+.18*glow,glow);
		icon.a = max(icon.a,glow);
	}
	return icon;
}

vec4 spit(vec2 p, float aa) {
	vec2 q = vec2(.8*p.x+.6*p.y,-.6*p.x+.8*p.y);
	q.y -= 2.;
	q.x *= max(.9,1.-.085*q.y);
	float d = length(q*vec2(1.,q.y>0. ? 1. : .6))-9.;
	d = min(d, min(length(p-vec2(-9.,-9.))-2.3,length(p-vec2(10.,6.))-1.55));
	vec3 gel = jelly(p-vec2(-2.,2.),d,vec3(.25,.56,.07),vec3(.85,1.,.32));
	return fill_icon(p,d,gel,acid,12.,aa,false);
}

vec4 crystal(vec2 p, float aa) {
	vec2 q = vec2(abs(p.x),p.y);
	float central = max(q.x + abs(q.y)*.33-4.9,abs(q.y)-14.);
	vec2 side = vec2(q.x-.47*(9.-q.y)-5.,q.y-3.);
	float outer = max(abs(side.x)+abs(side.y)*.4-3.85,abs(side.y)-9.);
	float d = min(central,outer);
	float facet = central < .1 ? p.x : side.x;
	vec3 tint = mix(vec3(.46,.19,.77),vec3(.93,.81,1.),clamp(.53-.035*p.y-.23*sign(facet),.0,1.));
	tint = mix(tint,vec3(1.,.92,1.),smoothstep(-1.65,.15,d));
	return fill_icon(p,d,tint,readiness,15.,aa,casting);
}

vec4 carapace(vec2 p, float aa) {
	vec2 q = vec2(abs(p.x),p.y);
	float d = max(length(vec2(q.x+4.,q.y+4.))-17.,.036*q.x*q.x-q.y-12.);
	d = max(d,q.x-.09*q.y-12.);
	float seam = min(abs(q.y+.041*q.x*q.x+1.),abs(q.y+.041*q.x*q.x-5.8));
	seam = min(seam,q.x);
	vec3 tint = mix(vec3(.89,.39,.09),vec3(1.,.96,.6),clamp(.58-.042*p.y-.025*p.x,.0,1.));
	tint *= .59+.41*smoothstep(.15,1.6,seam);
	tint = mix(tint,vec3(1.,.96,.73),smoothstep(-2.2,-.8,d));
	return fill_icon(p,d,tint,readiness,13.,aa,casting);
}

vec4 seed(vec2 p, float aa) {
	if (seeds==6 && p.y < -7.) {
		float tip = leaf(p-vec2(6.,-10.),vec2(.81,-.586));
		if (tip < 2.) {
			return paint(tip,vec3(.84,1.,.51),aa,1.);
		}
	}
	p.x += p.y*.38;
	float d = length(p*vec2(1.,.7))-6.2;
	vec3 tint = mix(vec3(.96,.54,.12),vec3(1.,.97,.56),smoothstep(-6.,4.,-p.y-p.x));
	tint += vec3(.49)*(1.-smoothstep(.0,1.85,abs(p.x+.04*p.y*p.y-1.6)));
	return paint(d,mix(tint,vec3(1.,.96,.73),smoothstep(-1.6,.0,d)),aa,1.);
}

void fragment() {
	vec2 p = UV*vec2(260.,62.) - vec2(36.,37.);
	float aa = max(.26,.69*fwidth(p.y));
	vec4 result = vec4(0.);
	if (p.x<94.) {
		float id = clamp(floor(p.x/25.+.5),0.,3.);
		result = drop(p-vec2(25.*id,0.),id,aa);
	} else if (p.x<140. && acid>=0.) {
		result = spit(p-vec2(119.,0.),aa);
	} else if (p.x<184. && echo>=0) {
		vec2 q = p-vec2(161.,0.);
		if (echo==2) {
			result = carapace(q,aa);
		} else if (echo==1) {
			result = crystal(q,aa);
		} else {
			result = paint(length(q)-6.,mix(vec3(.4,.55,.69),ice,smoothstep(-2.,5.,-q.y-q.x)),aa,.85);
		}
	} else if (p.x>=184. && seeds>0) {
		result = seed(p-vec2(204.,0.),aa);
	}
	COLOR = result;
}
