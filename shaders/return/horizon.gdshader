shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/return/clouds.gdshaderinc"

uniform float clarity = 0.5;
uniform vec2 scroll;
varying vec2 world;

void vertex() {
	world = VERTEX;
	// Whitewater bends in the breeze, trees move about their roots.
	if (UV.x == 1.0) {
		VERTEX.x += UV.y*UV.y*(25.0+6.0*sin(wind*1.28-UV.y*5.0+world.x*0.072));
	} else if (UV.x == 2.0) {
		VERTEX.x += UV.y*(1.9*sin(wind*1.32+world.x*0.024)+0.8*sin(wind*2.8+world.y*0.03));
	}
}

void fragment() {
	vec2 sky_uv = SCREEN_UV + scroll;
	vec3 fog = cloudscape(sky_uv);
	// Shared mist and cloud shadows over both layers. The outer cliffs
	// disappear in the folds of a lower cloud bank.
	vec2 p = (sky_uv+drift*0.72)*vec2(4.0,10.0)-vec2(wind*0.031,0.0);
	float cloud = flow_noise(p);
	float wisp = flow_noise(p*vec2(2.16,4.07));
	float y = sky_uv.y + (cloud-0.5)*0.27 + (wisp-0.5)*0.065;
	float distance_fade = 1.0-smoothstep(0.39,0.91,y);
	float thin_air = 0.62+0.38*smoothstep(-0.02,0.27,y);
	// Wind breaks up the hard silhouettes. In a squall the islands sit
	// deeper in the cloud while lit windows still show through.
	float bank = smoothstep(0.35,0.82,cloud*0.79+wisp*0.21);
	float air = clarity*thin_air*distance_fade*(1.0-0.31*bank-0.08*weather.z);
	if (UV.x >= 4.0) {
		// Local glow is translucent, so it can also soften the silhouette.
		vec2 q = UV-vec2(5.0,0.0);
		float halo = max(0.0,1.0-length(q));
		COLOR = vec4(COLOR.rgb,halo*halo*distance_fade*clarity*COLOR.a);
	} else {
		vec3 stone = COLOR.rgb;
		stone += evening*vec3(0.066,0.005,0.054) + weather.x*vec3(0.06,0.015,0.07);
		stone += weather.y*vec3(-0.01,0.047,0.04);
		stone *= 0.82+0.29*cloud+0.11*wisp;
		if (UV.x == 1.0) {
			float fall = flow_noise(world*vec2(0.42,0.047)-vec2(0.0,wind*6.2));
			stone *= 0.79+0.48*fall;
		}
		float veil = (1.0-distance_fade)*(1.0-thin_air*0.2);
		stone *= 1.0-0.4*veil;
		float alpha = UV.x == 1.0 ? 1.0-smoothstep(0.24,0.99,UV.y) : 1.0;
		// Fade the lower silhouettes into the sky, including its rain curtains.
		alpha *= COLOR.a*smoothstep(0.0,0.37,distance_fade);
		float light = smoothstep(0.65,0.98,COLOR.r);
		COLOR = vec4(mix(fog,stone,air+light*distance_fade*clarity*0.36),alpha);
	}
}
