shader_type spatial;
render_mode cull_disabled, unshaded, world_vertex_coords;

#include "res://shaders/return/garden_wind.gdshaderinc"

void fragment() {
	if (in_front_of_slime(FRAGCOORD.xy, UV2.y)) discard;
	ALBEDO = COLOR.rgb;
}
