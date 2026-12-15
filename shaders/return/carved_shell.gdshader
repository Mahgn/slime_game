shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform bool live;
uniform bool caught;
uniform float warning;
uniform float phase;

// The same divided carapace as the player's guard. Keep the centre and
// the moving glints on the stone so neither can shear through the floor.
void fragment() {
	vec2 p = (UV - 0.5) * 3.8;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float aa = max(fwidth(r), 0.008);
	vec2 q = vec2(abs(p.x), p.y);
	float shell = max(length(vec2(q.x*1.17,q.y+0.07))-0.552, 0.81*q.x+q.y-0.575);
	float arch = q.x*(0.29+0.65*q.x);
	float groove = min(q.x, min(abs(p.y+arch+0.01), abs(p.y+arch-0.29)));
	float plates = smoothstep(0.004, 0.021+aa, groove)*(1.-smoothstep(-0.012, aa, shell));
	float crest = 1.-smoothstep(0.0, aa, shell-0.022);

	// Arch stones outside the inlay, four lozenges at the compass points.
	float rim = abs(r - 1.235);
	float point = abs(sin(2.*a));
	float gem = rim + point*0.49;
	float channel = min(rim - 0.018, gem - 0.146);
	float gold = 1.-smoothstep(-0.005, aa, channel);
	float cut = 1.-smoothstep(0.025, 0.025+aa, channel);
	float orbit = 1.-smoothstep(0., aa, abs(r - 0.96)-0.011);
	float ray = pow(max(cos(4.*a), 0.), 18.);
	float ribs = (1.-smoothstep(0.72, 0.95, r))*smoothstep(0.51, 0.83, r)*ray;
	float stone = max(cut, crest);
	float inlay = max(gold, plates);
	float gleam = 0.5+0.5*sin(phase*2.35-3.*a);
	float pulse = 0.53+0.47*sin(phase*2.7-r*5.7);
	float power = live ? 0.78 + 0.14*pulse + warning*0.38 : (caught ? 0.81 : 0.0);
	vec3 hue = caught ? vec3(0.24, 0.97, 0.86) : vec3(1., 0.69, 0.22);
	vec3 tint = mix(vec3(0.33, 0.43, 0.58), hue, min(1., power*1.32));
	float spill = exp(-rim*7.)*(0.25+gleam*0.22)+exp(-max(0.,shell)*3.9)*0.43;
	spill += orbit*0.52 + ribs*0.5;
	float heat = max(inlay, power*spill);
	vec3 color = mix(vec3(0.11, 0.15, 0.24), tint, mix(1., inlay, stone));
	float edge = 1.-smoothstep(0.0,0.12,min(groove,-shell));
	float light = (0.18 + gleam*0.12)*gold + plates*(0.22+0.22*edge-p.y*0.41-p.x*0.18);
	color *= 1.-plates*(0.09+0.18*p.y);
	ALBEDO = mix(color, vec3(1.0, 0.97, 0.77), light*power);
	ALPHA = clamp(max(stone*0.76,heat)*(live || caught ? 1. : 0.61),0.,1.);
}
