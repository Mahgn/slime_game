shader_type spatial;
render_mode unshaded, depth_draw_always;

// Colours are specified in the painted ramp's sRGB space. Light direction
// stays in view space, so the small faces read even under a dark canopy.
uniform sampler2D scenery : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 shade;
uniform vec3 paint;
uniform vec3 light;
uniform float flash = 0.0;
uniform vec3 contact = vec3(0.0);
uniform float acidity = 0.0;
uniform vec3 pool_depth;
uniform vec3 pool_crest;
uniform float pulse = 0.0;
uniform float flare = 0.0;
// Openness, absorption, effort, ascent. The menu adds a look offset and
// a slow, contented squint. Neither relies on the renderer's wall clock.
uniform vec4 expression = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec3 attention = vec3(0.0);
// View-space position of the moth in the menu. Off for all gameplay materials.
uniform vec4 visitor = vec4(0.0);
uniform vec2 trail = vec2(0.0);
uniform float spread = 0.0;
uniform float curl = 0.0;
// World-space liquid lag rotated into this drop's local frame.
uniform vec3 slosh = vec3(0.0);
varying vec3 view_local;
varying vec3 local_point;
// Projected radii in screen UV and the strength of the small-scale treatment.
varying flat vec3 footprint;

void vertex() {
	local_point = VERTEX;
	// Clip w is 1 on the trail and the distance along the camera axis in
	// the perspective menu. Use the body's origin for a stable footprint.
	float clip_w = max(0.001, (PROJECTION_MATRIX * MODELVIEW_MATRIX[3]).w);
	vec2 radius = vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1])
		* length(MODEL_MATRIX[0].xyz) * (0.25 / clip_w);
	footprint = vec3(radius, 1.0 - smoothstep(0.055, 0.115, abs(radius.y)));
	// Trace the interior through the rig's squash and shear.
	vec3 axis = PROJECTION_MATRIX[3][3] == 0.0 ? -MODELVIEW_MATRIX[3].xyz : vec3(0.0,0.0,1.0);
	view_local = normalize(inverse(mat3(MODELVIEW_MATRIX)) * axis);
	// Blend the lower rings into the moving foot without displacing
	// the face. Transform normals by the inverse transpose of that bend.
	float t = clamp(VERTEX.y/0.54, 0.0, 1.0);
	float weight = 1.0 - t*t*(3.0-2.0*t);
	float slope = -6.0*t*(1.0-t)/0.54;
	vec2 p = VERTEX.xz;
	vec2 shift = trail + p*spread;
	// In flight the perimeter pulls up around the lowest point.
	float lift = 0.46*curl*dot(p,p);
	vec2 gradient = 0.92*curl*p*weight;
	float scale = 1.0+spread*weight;
	vec2 bend = shift*slope/scale;
	float ny = (NORMAL.y-dot(NORMAL.xz,bend)) / (1.0+lift*slope-dot(gradient,bend));
	vec2 lateral = (NORMAL.xz-ny*gradient)/scale;
	NORMAL = normalize(vec3(lateral.x, ny, lateral.y));
	VERTEX.xz += shift*weight;
	VERTEX.y += lift*weight;
}

float droplet(vec2 point, vec2 center, float size) {
	return 1.0 - smoothstep(size*0.52, size, distance(point, center));
}

// Air is suspended in the volume. Project each inclusion onto the ray,
// attenuating the far side instead of painting dots onto the surface.
float bead(vec3 p, vec3 center, float radius) {
	vec3 d = p - center;
	float depth = dot(d, view_local);
	vec3 q = (d - depth * view_local) / radius;
	float r = length(q);
	float film = 0.21 + 0.52*smoothstep(0.52, 0.89, r) - 0.21*q.y;
	float spark = 1.0 - smoothstep(0.0, 0.57, length(q - vec3(-0.25, 0.54, 0.0)));
	float edge = clamp(fwidth(r)*0.55, 0.085, 0.44);
	return (film + 0.85*spark) * (1.0 - smoothstep(1.0-edge, 1.0+edge, r))
		* smoothstep(0.0, 0.09, depth) * (1.0 - smoothstep(0.25, 0.80, depth));
}

// Draw directly in the skin coordinates. Both lids keep their shape at
// grazing angles and cannot detach or sink into a stretched or sheared pose.
float eyes(vec3 p) {
	vec2 q = p.xy - vec2(0.0, 0.590) - attention.xy;
	float happy = max(attention.z, smoothstep(0.39, 0.95, expression.y));
	float open_eye = expression.x * (1.0 - happy);
	q.x = abs(q.x) - (0.134 - 0.012 * expression.z);
	q.y -= 0.013 * expression.w + q.x * (0.26 * expression.z - 0.26 * flash);
	vec2 size = vec2(mix(0.061, 0.037, open_eye), 0.0105 + 0.055 * open_eye);
	q.y += happy * (0.029 * pow(min(1.0, abs(q.x / size.x)), 2.0) - 0.012);
	float dist = length(q / size) - 1.0;
	float aa = max(0.035, 0.55*fwidth(dist));
	return (1.0 - smoothstep(-aa, aa, dist)) * smoothstep(0.24, 0.31, p.z);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 eye = normalize(VIEW);
	vec3 key = normalize(vec3(-0.57, 0.78, 0.33));
	float facing = max(0.0, dot(n, eye));
	float turn = 1.0 - facing;
	float sun = dot(n, key);
	float shine = max(0.0, dot(n, normalize(key + eye)));
	vec3 p = local_point;
	float top = smoothstep(0.44, 0.96, p.y);
	float face = 1.0 - smoothstep(0.13, 0.36, length((p.xy - attention.xy - vec2(0.0, 0.59))*vec2(0.80, 1.12)));
	face *= smoothstep(0.17, 0.38, p.z);
	float rim = smoothstep(0.52, 0.95, turn);
	float sweep = smoothstep(-0.57, 0.92, sun);
	vec3 col = mix(shade, paint, 0.055 + 0.23*sweep + 0.13*top + 0.27*turn);
	col += light * (0.16*pow(shine, 6.0) + 0.13*top*sweep);
	col += paint * (0.15*flare + 0.10*top);

	// Sample two depths of a curling wave. The far fold travels behind
	// the near one on turns. The low pool climbs the walls on landing.
	float distant = footprint.z;
	float chord = 0.92*facing;
	vec3 near_p = p - view_local * (0.16*chord);
	vec3 far_p = p - view_local * (0.57*chord);
	float t = pulse * 0.57;
	vec3 flow = slosh * (1.0 + 0.32*distant);
	float tilt = dot(flow.xz, p.xz);
	float heave = flow.y * (0.22 - 2.4*dot(p.xz, p.xz));
	float tide = sin(5.1*near_p.x + 3.9*near_p.z + t + 0.6*sin(1.36*t-4.3*near_p.z));
	float ripple = sin(5.9*far_p.z - 4.7*far_p.x + 1.31*t + tide*0.52);
	float pool = near_p.y - tilt - heave - (0.078 + 0.026*distant)*tide - 0.040*ripple - 0.38*dot(near_p.xz,near_p.xz);
	float fold = far_p.y - dot(flow.xz, far_p.xz)*1.25 - (0.11 + 0.045*distant)*ripple - 0.08*tide + 0.31*flow.y;
	float lobe = smoothstep(0.44, 0.63, length(p.xz));
	float depth = smoothstep(0.07, 0.58, facing);
	float far_glow = smoothstep(-0.12, 0.24, fold) * (1.0-smoothstep(0.28, 0.45, fold));
	float near_glow = (1.0 - smoothstep(0.13, 0.26, pool)) * smoothstep(-0.07, 0.115, pool);
	// Broader, contrasting bands keep the two depths distinct at ~65 px.
	float wave = exp((8.0*distant - 24.0)*abs(fold - 0.32)) * (0.67 + 0.32*tide);
	float crest = exp((10.0*distant - 32.0)*abs(pool - 0.17)) * (0.63 - 0.35*ripple);
	vec3 cool = mix(paint, vec3(0.22 + 0.10*distant, 0.45 - 0.16*distant, 1.0), 0.83);
	vec3 warm = mix(light, vec3(0.50, 1.0, 0.45), 0.72);
	// The little sun-coloured spirits carry apricot and honey in the same currents.
	float coral = smoothstep(0.48, 0.85, paint.r);
	cool = mix(cool, vec3(1.0, 0.30, 0.23), coral);
	warm = mix(warm, vec3(1.0, 0.86, 0.34), coral);
	col += paint * (0.13*coral);
	col += cool * ((0.33 + 0.10*distant)*far_glow + (0.36 + 0.25*distant)*wave) * depth;
	col += warm * ((0.16 + 0.08*tide + 0.12*lobe)*near_glow + (0.42 + 0.24*distant)*crest);
	col += paint * (0.085*near_glow + 0.12*lobe + 0.13*smoothstep(-0.18, 0.08, pool)*(1.0-top));
	float thread = pool - 0.052 + 0.031*sin(11.0*near_p.z + 7.0*p.x + 1.65*t + ripple);
	col += mix(cool, warm, 0.48+0.45*tide) * exp((22.0*distant - 55.0)*abs(thread)) * (0.13 + 0.105*ripple);
	col = mix(col, shade + 0.13*paint, face*0.88);

	// The liquid and its rim carry the equipped skill. Keep the face clear.
	float d = pool - 0.207 - (0.21 + 0.12*flare)*p.x*p.x;
	float inside = acidity*(1.0-face);
	float juice = inside * (1.0 - smoothstep(-0.075, 0.10, d));
	float current = 0.20 + 0.34*smoothstep(-0.45, 0.91, tide) + 0.32*near_glow;
	col = mix(col, mix(pool_depth, pool_crest, current), juice*0.92);
	col += pool_crest * inside * ((0.33+0.17*flare)*exp(-27.0*abs(d)) + 0.31*crest);

	vec3 drift = 0.19*slosh + vec3(0.017*sin(t), 0.033*sin(t*1.35), 0.022*cos(t));
	float air = bead(p, vec3(-0.351, 0.449, 0.197) + drift, 0.031)
		+ bead(p, vec3(-0.307, 0.353, 0.245) + drift*0.72, 0.014)
		+ bead(p, vec3(0.356, 0.501, 0.18) - drift*0.72, 0.022)
		+ bead(p, vec3(0.205, 0.433,-0.312) + drift*0.85, 0.033)
		+ bead(p, vec3(-0.288, 0.540,-0.235) - drift, 0.018);
	vec3 edge = mix(mix(light, vec3(0.78, 1.0, 0.98), 0.56), pool_crest, juice);
	col += edge * air * (0.71 + 0.23*acidity) * (1.0-face);

	// A thin skylight breaks along the crown. The stem interrupts it.
	vec2 sky = vec2(n.x*0.80 - 0.60*n.y, n.x*0.60 + n.y*0.80);
	float streak = length((sky - vec2(-0.74, 0.18 + 0.081*visitor.w))*vec2(1.0, 0.33));
	float glint = 1.0 - smoothstep(0.018, 0.074, streak);
	glint += 0.57*droplet(sky, vec2(-0.646,0.43 + 0.074*visitor.w), 0.043);
	glint *= (1.0-smoothstep(0.18, 0.77, face))*smoothstep(0.38, 0.60, p.y);
	glint *= 1.0 - smoothstep(0.817, 0.889, p.y);
	col = mix(col, vec3(1.0, 0.998, 0.89), glint*0.78);
	col *= 1.0 - 0.19*smoothstep(0.872, 0.951, p.y);
	col += edge * turn*turn*0.17;
	col = mix(col, edge, rim*0.89);
	float foot = (1.0-curl)*(1.0-smoothstep(0.02,0.103,p.y));
	col = mix(col, shade, 0.40*foot);
	if (visitor.w > 0.0) {
		vec3 to_light = visitor.xyz - VERTEX;
		float glow = 1.0 / (1.0 + 4.0 * dot(to_light, to_light));
		vec3 ray = normalize(to_light);
		float glint = pow(max(0.0, dot(n, normalize(eye + ray))), 18.0);
		col += vec3(1.0, 0.51, 0.18) * glow * (0.39 * max(dot(n, ray), 0.0) + 0.52 * glint) * (1.0 - 0.92 * face);
		col += vec3(0.46, 0.18, 0.08) * top * smoothstep(0.15, 0.80, turn);
	}
	// Warm light spreads from the struck side, leaving the eyes readable.
	float lit = smoothstep(-0.31, 0.42, dot(p.xz, contact.xz));
	vec3 hit = mix(vec3(1.0, 0.39, 0.19), vec3(1.0, 0.95, 0.72), lit*lit);
	col = mix(col, hit, flash * (0.27 + 0.66*lit) * (1.0 - 0.88*face));
	vec3 ivory = mix(vec3(1.0, 0.88, 0.54), vec3(1.0, 1.0, 0.97), smoothstep(0.52, 0.65, p.y - attention.y));
	float lids = eyes(p);
	col = mix(col, ivory, lids);
	// Bend the transmitted image inwards, with a soft footprint proportional
	// to projected size. Avoid pulling scenery from outside the silhouette.
	vec2 radius = footprint.xy;
	vec2 bend = -n.xy * (0.19 + 0.20*facing) + vec2(tide, ripple)*0.048*depth;
	vec2 uv = SCREEN_UV + radius * bend * vec2(1.0,-1.0);
	vec2 tap = radius * (0.018 + 0.027*facing);
	vec3 behind = texture(scenery, uv).rgb * 0.28;
	behind += (texture(scenery, uv+tap).rgb + texture(scenery, uv-tap).rgb
		+ texture(scenery, uv+vec2(tap.x,-tap.y)).rgb
		+ texture(scenery, uv+vec2(-tap.x,tap.y)).rgb) * 0.18;

	float clarity = 0.385 + distant*(0.073 - 0.14*wave - 0.11*crest) - 0.174*facing + 0.055*lobe - 0.077*near_glow;
	clarity *= (1.0 - 0.84*face)*(1.0 - 0.75*rim)*(1.0 - 0.65*juice);
	clarity *= (1.0 - lids)*(1.0 - 0.75*flash)*(1.0 - 0.81*glint);
	vec3 gel = OUTPUT_IS_SRGB ? col : pow(max(col, vec3(0.0)), vec3(2.2));
	ALBEDO = mix(gel, behind * vec3(0.74, 0.98, 1.0), clarity);
	// Also admit a little light from transparent objects drawn behind us.
	ALPHA = 1.0 - 0.16*clarity;
}
