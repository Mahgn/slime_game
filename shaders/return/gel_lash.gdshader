shader_type spatial;
render_mode unshaded;

uniform vec3 tip;
uniform vec3 bend;
uniform vec3 ripple;
uniform float squash;
uniform bool acid;
varying float end_glow;
varying float base;

// A continuous teardrop at the free end. Its leading edge is the actual
// contact, so thickening the tip never extends the distance of the strike.
float radius(float t, float reach) {
	float tail = (1.0-t)*reach;
	float shaft = 0.073 + 0.260*exp(-2.18*t*reach);
	float bulb = 1.0-smoothstep(0.19, 0.58, tail);
	float cap = clamp(tail/(0.21-0.07*squash), 0.0, 1.0);
	return mix(shaft, 0.162+0.048*squash, bulb)*sqrt(cap*(2.0-cap));
}

void vertex() {
	// Concentrate rings near the end. Use the local tangent and the slope
	// of the profile for a continuous highlight along the curved surface.
	float t = 1.0-pow(clamp(0.5-VERTEX.y, 0.0, 1.0), 1.26);
	float reach = length(tip);
	vec3 center = tip*t + bend*(4.0*t*(1.0-t)) + ripple*sin(TAU*t);
	vec3 velocity = tip + bend*(4.0-8.0*t) + ripple*(TAU*cos(TAU*t));
	vec3 along = normalize(velocity);
	vec3 axis = abs(along.y) > 0.99 ? vec3(1.,0.,0.) : vec3(0.,1.,0.);
	vec3 side = normalize(cross(along,axis));
	vec2 ring = normalize(VERTEX.xz);
	vec3 spoke = ring.x*side + ring.y*cross(side,along);
	float slope = (radius(t+0.001,reach)-radius(t-0.001,reach))/(0.002*length(velocity));
	VERTEX = center + spoke*radius(t,reach);
	NORMAL = t > 0.999 ? along : normalize(spoke - along*slope);
	end_glow = 1.0-smoothstep(0.10,0.55,(1.0-t)*reach);
	base = 1.0-smoothstep(0.33,1.35,t*reach);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 light = normalize(vec3(-0.57,0.78,0.33));
	vec3 eye = normalize(VIEW);
	float rim = 1.0-max(0.0,dot(n,eye));
	float sun = smoothstep(-0.52,0.92,dot(n,light));
	vec3 paint = mix(vec3(0.024,0.17,0.25),vec3(0.11,0.84,0.77),0.23 + 0.77*sun);
	vec3 edge = vec3(0.54,1.0,0.91);
	paint += edge*(0.13*sun + 0.15*end_glow + 0.1*squash);
	paint *= 1.0-0.18*base;
	if (acid) {
		float pool = base*(1.0-smoothstep(-0.62,0.45,n.y));
		paint = mix(paint,vec3(0.78,1.0,0.23),pool*0.90);
	}
	paint = mix(paint,edge,(0.76-0.31*base)*rim*rim);
	float shine = max(0.0,dot(n,normalize(light+eye)));
	paint = mix(paint,vec3(1.0,1.0,0.89),0.69*pow(shine,36.0));
	ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}
