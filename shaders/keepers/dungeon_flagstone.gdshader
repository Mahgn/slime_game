shader_type spatial;
uniform vec4 tile_color : source_color = vec4(0.45,0.40,0.30,1.0);
uniform int room_kind = 0;
varying vec3 room_at;
varying vec3 face_direction;
#include "res://shaders/keepers/facility_flagstone.gdshaderinc"
void vertex() { room_at = VERTEX; face_direction = NORMAL; }
void fragment() {
	if (face_direction.y < 0.5) { discard; }
	vec2 p = room_at.xz;
	vec2 slab = vec2(1.45,1.16);
	vec3 tone = tile_color.rgb;
	if (room_kind == 0) { slab = vec2(1.4,1.35); }
	if (room_kind == 3) { slab = vec2(1.4,1.05); }
	if (room_kind == 7) { slab = vec2(1.8,1.5); }
	vec3 stone; float joint; float relief;
	dressed_floor(p+vec2(float(room_kind)*8.13,2.7),slab,tone,stone,joint,relief);
	float wet = 0.0;
	if (room_kind == 3) { wet = 1.0-smoothstep(0.8,1.4,length(p/vec2(3.3,3.4))); }
	if (room_kind == 1) { wet = (1.0-smoothstep(0.4,2.4,length(p-vec2(3.0,-3.0))))*0.7; }
	if (room_kind == 4) { wet = smoothstep(2.4,4.2,abs(p.x))*0.7; }
	wet *= 0.4+noise(p*1.6)*0.6;
	stone = mix(stone,vec3(0.18,0.255,0.18),wet*0.5);
	ALBEDO = mix(tone*0.48,stone,joint);
	NORMAL = stone_normal(relief,NORMAL,VERTEX);
	ROUGHNESS = 0.95-wet*0.22;
	AO = 0.84+joint*0.16;
}
