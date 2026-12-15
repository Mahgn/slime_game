shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 hue: source_color;
void vertex(){
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment(){
	float d = length(UV*2.0-1.0);
	ALBEDO = hue.rgb;
	ALPHA = pow(max(1.-d,0.),2.7)*hue.a;
}
