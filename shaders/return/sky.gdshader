shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never;

uniform vec2 scroll;
uniform sampler2D skyline : filter_linear, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.x,-VERTEX.y, CLIP_SPACE_FAR + 0.0001, 1.0);
}

#include "res://shaders/return/clouds.gdshaderinc"

// Tiny pinpricks of light rise in the nursery. In the tide gardens these
// become translucent air bubbles. The clock stops with the game.
float glints(vec2 p, float tide) {
	ivec2 cell = ivec2(floor(p));
	float seed = flow_corners(cell.x + 157 * cell.y).x;
	if (seed <= 0.37) return 0.;
	vec2 q = fract(p) - vec2(0.17,0.19) - vec2(0.66,0.62)*fract(vec2(19.43,37.2)*seed);
	// Reject empty cells before computing the wind offset.
	if (abs(q.x)>0.155 || abs(q.y)>0.147) return 0.;
	q += vec2(0.063,0.055)*sin(wind*vec2(1.0,1.27)+seed*91.0);
	// Even the widest bubble fades out at radius 0.079 + 0.012.
	if (dot(q,q) > 0.0084) return 0.;
	float r = length(q);
	float radius = 0.018 + 0.061*fract(17.3*seed);
	float ring = abs(r - radius);
	float bubble = (1.0-smoothstep(0.0,0.012,ring)) * clamp(0.27-3.1*q.y,0.0,1.0);
	bubble += 0.48*(1.0-smoothstep(0.0,0.014,length(q+vec2(0.45,0.47)*radius)));
	float star = 1.0-smoothstep(0.0,0.024,r);
	star += 0.24*(1.0-smoothstep(0.0,0.072,abs(q.x)+abs(q.y)));
	return mix(star,bubble,tide) * smoothstep(0.37,0.89,seed) * (0.66+0.32*sin(wind*1.27+seed*71.0));
}

void fragment() {
	vec2 aspect = vec2(16.0/9.0,1.0);
	vec2 st = UV*aspect;
	vec2 parallax = drift*aspect;
	vec2 near_uv = st + parallax*0.64;
	vec3 sky = cloudscape(UV);
	if (weather.x+weather.y>0.0) {
		vec2 rising = near_uv*7.0 + vec2(0.05*sin(wind*0.6+st.y*7.0),wind*0.23);
		sky += glints(rising,weather.y)*vec3(0.71,0.88,1.0)*(weather.x+weather.y);
	}
	if (weather.z>0.0) {
		// Distant rain curtains between the cloud layers.
		vec2 curtain = vec2(near_uv.x+st.y*0.24+wind*0.021,near_uv.y-wind*0.17);
		float mist = flow_noise(curtain*vec2(8.7,1.6));
		float veil = flow_noise(curtain*vec2(43.0,2.1));
		sky += vec3(0.047,0.074,0.12)*weather.z*smoothstep(0.24,0.93,mist*0.75+veil*0.25);
	}
	// The skyline is premultiplied and has a one-texel guard band.
	vec2 pixel = 1.0/vec2(textureSize(skyline,0));
	vec2 uv = (UV - scroll)*(1.0 - 2.0*pixel) + pixel;
	vec4 haze = texture(skyline,uv);
	ALBEDO = haze.rgb + clamp(sky,0.0,1.0)*(1.0-haze.a);
	ALPHA = 1.0;
}
