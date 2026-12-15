shader_type spatial;
render_mode ambient_light_disabled;
uniform float ink_light_gain = 1.22;
varying vec3 room_at;
varying vec3 face_direction;

float tile_hash(vec2 p) { return fract(sin(dot(p,vec2(7.13,3.71)))*157.31); }
float mineral_noise(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(tile_hash(i),tile_hash(i+vec2(1,0)),f.x),mix(tile_hash(i+vec2(0,1)),tile_hash(i+vec2(1,1)),f.x),f.y);
}

void vertex() { room_at=VERTEX; face_direction=NORMAL; }

void fragment() {
	if (face_direction.y<0.5) { discard; }
	vec2 p=room_at.xz;
	p+=vec2(mineral_noise(p*3.0),mineral_noise(p*3.0+17.0))*0.035;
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
	float joint=smoothstep(0.006,0.020,min(edge.x,edge.y));
	float variation=0.86+tile_hash(vec2(group*2.0+right,row))*0.23;
	vec2 tile_uv=vec2(u,v);
	float crack=abs(v-(0.24+u*0.37+sin(u*8.0)*0.025+(mineral_noise(p*7.0)-0.5)*0.06));
	float worn=(1.0-smoothstep(0.003,0.012,crack))*step(0.60,tile_hash(vec2(group,row)+17.0));
	worn*=smoothstep(0.08,0.24,tile_uv.x)*(1.0-smoothstep(0.72,0.90,tile_uv.x));
	// Damp mineral patina follows the room perimeter. It is a surface property,
	// not a painted pool of light: the actual room lights still shade it.
	float grain=mineral_noise(p*1.3);
	float distance_to_wall=min(5.9-abs(p.x),6.125-abs(p.y));
	float damp=1.0-smoothstep(0.15,1.8+grain*0.8,distance_to_wall);
	vec3 stone=mix(vec3(0.47,0.48,0.47),vec3(0.28,0.39,0.41),damp*0.72);
	stone*=variation*(0.92+grain*0.12);
	float vein=1.0-smoothstep(0.015,0.045,abs(mineral_noise(p*0.75)-0.47));
	stone=mix(stone,vec3(0.61,0.60,0.59),vein*damp*0.16);
	ALBEDO=mix(vec3(0.17,0.21,0.24),stone*(1.0-worn*0.45),joint);
	EMISSION=ALBEDO*vec3(0.11,0.12,0.22);
	ROUGHNESS=mix(0.94,0.62,damp);
}

void light() {
	float n=max(dot(NORMAL,LIGHT),0.0);
	float band=0.22+0.38*smoothstep(0.20,0.32,n)+0.40*smoothstep(0.64,0.76,n);
	DIFFUSE_LIGHT+=ALBEDO*LIGHT_COLOR*band*ATTENUATION*ink_light_gain/PI;
	vec3 halfway=normalize(VIEW+LIGHT);
	SPECULAR_LIGHT+=LIGHT_COLOR*pow(max(dot(NORMAL,halfway),0.0),48.0)*(1.0-ROUGHNESS)*ATTENUATION*0.12;
}
