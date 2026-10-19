shader_type spatial;
render_mode ambient_light_disabled;
#include "res://shaders/keepers/dungeon_graphic_masonry.gdshaderinc"
void fragment() {
	ALBEDO=graphic_stone();
	EMISSION=ALBEDO*vec3(0.12,0.17,0.25);
	ROUGHNESS=1.0;
}

void light() { DIFFUSE_LIGHT+=graphic_diffuse(NORMAL,LIGHT,ALBEDO,LIGHT_COLOR,ATTENUATION); }
