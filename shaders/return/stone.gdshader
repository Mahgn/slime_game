shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Paving and bridges never open a camera cutout. Keep early depth testing.
#include "res://shaders/return/stone_surface.gdshaderinc"
