// Neighbouring cells must agree exactly on their shared corners. Hash integer
// lattice coordinates before interpolation, even far along the time axis.
float flow_noise(vec2 p) {
	ivec2 cell = ivec2(floor(p));
	ivec4 corners = ivec4(cell.x + 157 * cell.y) + ivec4(0, 1, 157, 158);
	uvec4 bits = uvec4(corners);
	bits = (bits ^ (bits >> 16u)) * 0x7feb352du;
	bits = (bits ^ (bits >> 15u)) * 0x846ca68bu;
	vec4 h = vec4(bits >> 8u) * (1.0 / 16777216.0);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
