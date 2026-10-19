shader_type spatial;
render_mode depth_draw_never, ambient_light_disabled;
#include "res://shaders/keepers/dungeon_graphic_masonry.gdshaderinc"
float screen_threshold(vec2 pixel) {
	ivec2 p=ivec2(mod(pixel,4.0));
	int x=p.x; int y=p.y;
	int low=((x & 1) ^ (y & 1))*2+(y & 1);
	int high=(((x >> 1) & 1) ^ ((y >> 1) & 1))*2+((y >> 1) & 1);
	return (float(low*4+high)+0.5)/16.0;
}
void fragment() {
	if (screen_threshold(FRAGCOORD.xy)>0.5) { discard; }
	ALPHA=0.36;
	ALBEDO=graphic_stone();
	EMISSION=ALBEDO*vec3(0.12,0.17,0.25);
	ROUGHNESS=1.0;
}

void light() { DIFFUSE_LIGHT+=graphic_diffuse(NORMAL,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION); }
