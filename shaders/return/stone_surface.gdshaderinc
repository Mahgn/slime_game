varying vec3 world;
varying vec2 contact_uv;
varying vec3 base;
uniform float wind;
#ifdef CARVED_STONE
uniform vec4 limestone : source_color = vec4(0.0);
uniform vec4 ornament : source_color = vec4(0.0);
uniform vec4 glow_color : source_color = vec4(0.0);
uniform vec3 hero = vec3(0.,-100.,0.);
#endif
uniform sampler2D contacts : hint_default_black, filter_linear, repeat_disable;
uniform vec2 light_origin;
uniform float light_size = 1.0;
uniform int flight_count = 0;
uniform vec4 flights[8];  // World-space roost and horizontal offset of each moving light.

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v += dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float noise(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);
}
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	contact_uv = (VERTEX.xz-light_origin)/light_size;
#ifdef CARVED_STONE
	base = mix(COLOR.rgb,limestone.rgb,limestone.a);
#else
	base = COLOR.rgb;
#endif
}
void fragment() {
	ROUGHNESS = 1.;
#ifdef CARVED_STONE
	// Match the camera-space opening in the canopy, including the arch pendant.
	vec3 diff = world-hero;
	float radius = length(vec2(diff.x,dot(diff.yz,vec2(.788,-.616))));
	if (dot(diff.yz,vec2(.616,.788)) > .14 && radius < 1.28) {
		float pattern = fract(dot(floor(FRAGCOORD.xy),vec2(.75,.4375)));
		if (pattern > .035 + smoothstep(.72,1.28,radius)) discard;
	}
	if (ornament.a > 0.) {
		ALBEDO = ornament.rgb;
		EMISSION = glow_color.rgb;
	} else {
#else
	{
#endif
		vec2 uv = world.xz + world.y * vec2(.37,.79);
		float patch = noise(uv*1.35);
		float worn = .52 * patch + .31*noise(uv*5.8) + .17*noise(uv*23.4);
		float dirt = smoothstep(.57,.74,worn);
		vec3 col = base * (.80 + worn*.34);
		col = mix(col, col*vec3(.53,.73,.60),dirt*.77);
		float shadow = noise((world.xz+vec2(-.87,.42)*world.y)*.265+vec2(.04,-.03)*wind);
		float canopy = smoothstep(.32,.68,shadow+.08*worn);
		col = mix(col*vec3(.62,.76,.95),col*vec3(1.09,1.04,.99),canopy);
		vec4 pools = texture(contacts,contact_uv);
		float moss = (1.0 - pools.a) * COLOR.a;
		float growth = smoothstep(.16,.86,moss + (worn-.5)*.84) * smoothstep(.0,.32,moss);
		col *= mix(vec3(1.), vec3(.53,.87,.61), growth);
		vec2 light = pools.rg;
		for (int i = 0; i < flight_count; i++) {
			vec2 home = world.xz - flights[i].xy;
			vec2 shift = flights[i].zw;
			float travel = length(shift);
			float old_pool = 1.0 - smoothstep(0.20,1.46,length(home));
			float new_pool = 1.0 - smoothstep(0.20,1.46,length(home-shift));
			light.g += smoothstep(0.0,0.22,travel) * (new_pool / (1.0 + travel * 0.48) - old_pool);
		}
		light = clamp(light,0.0,1.0) * COLOR.a;
		col *= 1.0-vec3(.63,.56,.37)*light.r;
		float glow = light.g*(1.0-light.r)*(0.65+0.50*worn);
		float mist = smoothstep(0.,5.2,-world.y+.4);
		ALBEDO = col*(1.-mist*.93);
		// Keep the facets of submerged rock visible in the blue haze.
		vec3 haze = vec3(.083,.147,.238) * (.61 + col.b*1.25 + .16*worn);
		EMISSION = haze*mist + vec3(.205,.118,.027)*glow*(1.-mist);
		if (pools.b > .005) {
			float beat = .5+.5*sin(wind*1.4+dot(uv,vec2(1.64,.42)));
			float shards = abs(fract(uv.x*1.5+uv.y*.73+beat*.16)-.5);
			float caustic = smoothstep(.30,.49,shards)*smoothstep(.33,.71,patch);
#ifdef CARVED_STONE
			float response = 1.-smoothstep(1.0,4.0,length(diff));
#else
			float response = 0.;
#endif
			vec3 hue = mix(vec3(.085,.04,.16),vec3(.01,.17,.22),canopy);
			EMISSION += hue*pools.b*COLOR.a*(.46+.28*beat+caustic+.72*response)*(1.-mist);
		}
	}
}
