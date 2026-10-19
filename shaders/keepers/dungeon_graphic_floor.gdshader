shader_type spatial;
render_mode ambient_light_disabled;
uniform float ink_light_gain = 1.22;
varying vec3 room_at;
varying vec3 face_direction;

float tile_hash(vec2 p) { return fract(sin(dot(p,vec2(7.13,3.71)))*157.31); }

void vertex() { room_at=VERTEX; face_direction=NORMAL; }

void fragment() {
	if (face_direction.y<0.5) { discard; }
	vec2 p=room_at.xz;
	// Irregular large flags, without the old high-frequency stone relief.
	float course=floor(p.y/3.0);
	float split_y=1.5*(0.78+tile_hash(vec2(course,91.0))*0.44);
	float upper=step(split_y,mod(p.y,3.0));
	float row=course*2.0+upper;
	float height=mix(split_y,3.0-split_y,upper);
	float v=(mod(p.y,3.0)-upper*split_y)/height;
	float px=(p.x+tile_hash(vec2(row,17.0))*2.0)/4.0;
	float group=floor(px);
	float split_x=0.36+tile_hash(vec2(group,row))*0.28;
	if (tile_hash(vec2(group,row)+3.91)>0.84) { split_x=1.0; }
	float right=step(split_x,fract(px));
	float width=mix(split_x,1.0-split_x,right)*4.0;
	float u=(fract(px)-right*split_x)*4.0/width;
	vec2 edge=min(vec2(u,v),1.0-vec2(u,v))*vec2(width,height);
	float joint=smoothstep(0.008,0.023,min(edge.x,edge.y));
	float variation=0.96+tile_hash(vec2(group*2.0+right,row))*0.08;
	ALBEDO=mix(vec3(0.16,0.19,0.22),vec3(0.60,0.60,0.56)*variation,joint);
	// Restrained cool bounce keeps actual cast shadows readable. Illumination
	// now comes entirely from real lights; no painted world-position masks.
	EMISSION=ALBEDO*vec3(0.12,0.17,0.25);
	ROUGHNESS=1.0;
}

void light() {
	float n=max(dot(NORMAL,LIGHT),0.0);
	float band=0.22+0.38*smoothstep(0.20,0.32,n)+0.40*smoothstep(0.64,0.76,n);
	DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*band*ATTENUATION*ink_light_gain/PI;
}
