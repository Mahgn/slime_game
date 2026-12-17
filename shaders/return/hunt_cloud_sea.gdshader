shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_always;

#include "res://shaders/return/clouds.gdshaderinc"

uniform sampler2D opaque_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D skyline : filter_linear, repeat_disable;
uniform vec2 scroll;
uniform float front;
uniform vec2 range_m;
uniform float lift;

void vertex() {
	// Leave the near garden and actors in front of the cloud sea. Writing
	// this plane also hides the transparent lights on the distant platforms.
	POSITION = vec4(VERTEX.x,-VERTEX.y,mix(CLIP_SPACE_FAR,1.0,front),1.0);
}

void fragment() {
	// The orthographic depth buffer is linear and reversed. Feather the
	// garden into the very same sky and filtered skyline behind it.
	float metres = range_m.x - texture(opaque_depth,SCREEN_UV).r*range_m.y;
	vec2 pixel = 1.0/vec2(textureSize(skyline,0));
	vec4 ridge = texture(skyline,(UV-scroll)*(1.0-2.0*pixel)+pixel);
	vec3 sky = ridge.rgb + clamp(cloudscape(UV),0.0,1.0)*(1.0-ridge.a);
	vec2 field = (UV+drift*0.52)*vec2(6.7,9.1)-vec2(wind*0.057,0.0);
	float swell = billows(field);
	float bank = UV.y+0.36*swell;
	float mist = smoothstep(0.34,0.69,bank)*(1.0-smoothstep(0.69,0.94,bank));
	float crest = 1.0-smoothstep(0.01,0.13,abs(bank-0.64));
	ALBEDO = sky+vec3(0.11,0.12,0.17)*(mist+0.42*crest);
	ALPHA = lift*smoothstep(30.9,38.5,metres+1.6*swell);
}
