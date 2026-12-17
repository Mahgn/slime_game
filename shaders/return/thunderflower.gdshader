shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float clock;
uniform float charge;
uniform float opened;
uniform float hit;
uniform float healed;
uniform float nectar;
uniform float wilt = 0.;
uniform vec3 hero = vec3(0., -10., 0.);
varying vec3 world;
varying float heat;
varying float tip;

void vertex() {
	// Each vertex has both a tightly furled position and a resting position.
	vec3 spread = vec3(UV.x, UV2.x, UV.y);
	float phase = UV2.y;
	float petal = smoothstep(.1,.3,COLOR.a) * (1.-smoothstep(.65,.8,COLOR.a));
	float heart = step(.95,COLOR.a);
	float start = (.06 + .05*sin(phase) + .13*step(.5,COLOR.a)) * petal;
	float u = smoothstep(start,.95 + .05*cos(phase),opened);
	float a = 4.*u*(1.-u);
	float swing = petal * a * smoothstep(.1,2.1,VERTEX.y);
	float height = VERTEX.y;
	VERTEX = mix(VERTEX,spread,u);
	VERTEX.y += swing*.63;
	VERTEX.xz *= 1. + swing*.24;
	float breath = sin(clock*2.7 + phase*.46 - height*.93);
	float pulse = sin(clock*11. - 2.4*height);
	float lift = smoothstep(.0,1.65,height);
	VERTEX.y += (breath*.056 + charge*pulse*.047)*lift;
	VERTEX.xz *= 1. + (.028*breath + charge*charge*(.15+.05*pulse))*lift;
	VERTEX.y += (.049*sin(clock*4.8) + .10*a)*heart;
	VERTEX.x += .048*sin(clock*1.7)*lift;
	VERTEX.y *= 1. - .12*charge - hit*.28 + hit*(1.-hit)*.63 - healed*.22;
	VERTEX.xz *= 1. + .11*hit;
	// Light rises from the calyx into the petal tips before the wave.
	heat = exp(-4.2*abs(height - 2.42*charge))*smoothstep(.0,.56,charge);
	tip = smoothstep(1.46,2.24,height)*petal;
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	// Keep the garden's painted colour ramps, with facet lighting on both faces.
	vec3 n = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	n = n.z < 0. ? -n : n;
	float key = dot(n,vec3(-.57,.79,.24));
	float seed = step(.8,COLOR.a);
	float heart = step(.95,COLOR.a);
	float flower = smoothstep(.1,.3,COLOR.a);
	vec3 paint = COLOR.rgb * (.93 + .24*key + seed*.03);
	float rim = pow(1.-clamp(n.z,0.,1.),3.);
	paint += vec3(.14,.08,.05)*rim*flower;
	paint += vec3(.86,.76,.42)*smoothstep(.92,.99,key)*seed;
	paint += vec3(.20,.15,.08)*heart*(.5+.5*sin(clock*4.8));
	paint = mix(paint,vec3(.76,1.,.18)*(.94+.14*key),nectar*tip);
	paint = mix(paint,paint*vec3(1.09,.49,.61),charge*flower);
	paint += vec3(1.,.55,.12)*(heat+.23*charge*charge)*mix(.25,1.,flower);
	paint = mix(paint,paint.gbr*vec3(.75,1.1,1.)+vec3(.3,.28,.05),healed*flower*.78);
	// The quiet seed keeps a cool, faceted surface under the green halo.
	vec3 jade = mix(vec3(.16,.42,.55),vec3(.69,.94,.79),smoothstep(-.8,.93,key));
	paint = mix(paint,jade+vec3(.18,.12,.08)*rim,healed*heart*.90);
	paint = mix(paint,vec3(.21,.24,.39)*(.94+.31*key)+vec3(.12,.06,.12)*rim,wilt);
	ALBEDO = mix(paint,vec3(1.,.97,.78),smoothstep(.55,1.,hit));
	vec3 diff = world-hero;
	float distance_to_hero = length(vec2(diff.x,dot(diff.yz,vec2(.788,-.616))));
	if (dot(diff.yz,vec2(.616,.788)) > .14 && distance_to_hero < 1.05) {
		float pattern = fract(dot(floor(FRAGCOORD.xy),vec2(.75,.4375)));
		if (pattern > .09 + smoothstep(.62,1.05,distance_to_hero)) discard;
	}
}
