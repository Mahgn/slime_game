shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float wind;
uniform vec3 hero = vec3(0.,-100.,0.);
varying vec3 world;
varying float nearby;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 root = (MODEL_MATRIX*vec4(UV2.x,0.,UV2.y,1.)).xyz;
	nearby = 1. - smoothstep(1.45,4.6,length(hero-root));
}

void fragment() {
	// Cut only in front of the player. A tall tip behind them can be closer
	// to the camera in depth without ever covering the character.
	vec3 diff = world-hero;
	float radius = length(vec2(diff.x,dot(diff.yz,vec2(.788,-.616))));
	if (diff.z > 0. && dot(diff.yz,vec2(.616,.788)) > .14 && radius < 1.07) {
		float pattern = fract(dot(floor(FRAGCOORD.xy),vec2(.75,.4375)));
		float cover = smoothstep(.0,.24,diff.z)*(1.-smoothstep(.68,1.07,radius));
		if (pattern > 1.035-cover) discard;
	}

	// Each face carries its lighting, mineral tint, phase and parent height.
	float face = COLOR.r;
	float hue = COLOR.g;
	float seed = COLOR.b;
	float size = COLOR.a;
	float h = UV.y;
	vec3 deep = mix(vec3(.067,.20,.32),vec3(.18,.115,.35),hue);
	vec3 mid = mix(vec3(.07,.69,.76),vec3(.48,.37,.84),hue);
	vec3 ice = mix(vec3(.67,1.,.90),vec3(.94,.77,1.),hue);
	float light = h*.54+face*.60;
	vec3 gem = mix(deep,mid,smoothstep(.22,.88,light));
	gem = mix(gem,ice,smoothstep(.73,1.18,light));

	// Angular reflections within the stone. Offset the planes on each facet.
	float slope = (seed-.5)*.51 + .19*(face-.54);
	float line = h + slope*UV.x;
	float cut = dot(world.xz,vec2(.42,.67));
	float cleavage = abs(fract(cut + .29*face + seed)-.5);
	float fracture = line*.85-.40+cleavage*.33-seed*.28;
	float flash = smoothstep(-.008,.0,fracture)*(1.-smoothstep(.0,.28,fracture));
	float ridge = h-.12-.42*seed+.21*(1.-UV.x)-.2*cleavage;
	float plane = smoothstep(-.006,.0,ridge)*(1.-smoothstep(.0,.32,ridge));
	gem += size*(flash*vec3(.10,.12,.15)-plane*vec3(.04,.087,.05));
	float seam = abs(fract(cut*1.54 - line*.78 + seed)-.5);
	float film = 1.-smoothstep(.0,.007+fwidth(seam),seam);
	gem += film * size * .17 * plane * vec3(.79,.90,1.);
	gem += smoothstep(.08,.38,h)*(1.-smoothstep(.38,.66,h))*vec3(.06,.14,.16)*cleavage;
	gem += vec3(.16,.045,.15)*smoothstep(.1,.45,h)*(1.-smoothstep(.45,.84,h))*(1.-face);
	float rim = 1. - smoothstep(.0,.27,abs(UV.x-.18-.14*face));
	gem += vec3(.064,.102,.097)*rim*size*smoothstep(.28,.92,h);
	gem *= .58+.42*smoothstep(.0,.42,h);

	// Slow inner caustic. The advancing light grows stronger near the player.
	float t = wind*(1.38+seed*.28)+seed*14.7;
	float wave = sin(t-5.3*line+face*1.1)*.5+.5;
	float edge = min(UV.x,1.-UV.x);
	float sheen = 1.-smoothstep(.0,.016+fwidth(UV.x)*.58,edge);
	float gleam = pow(wave,8.);
	gem += vec3(.36,.79,.92)*(.046+.092*nearby+.17*nearby*gleam)*wave;
	gem += vec3(.65,.97,1.)*sheen*(.106+face*.12+.51*gleam)*smoothstep(.14,.79,h);
	gem += vec3(.78,.89,1.)*flash*gleam*(.074+nearby*.26);
	ALBEDO = gem;
}
