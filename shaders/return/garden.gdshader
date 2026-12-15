shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, world_vertex_coords;

#include "res://shaders/return/garden_wind.gdshaderinc"

void fragment() {
	if (in_front_of_slime(FRAGCOORD.xy, UV2.y)) discard;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}
