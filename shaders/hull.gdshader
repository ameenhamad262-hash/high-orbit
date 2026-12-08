// hull.gdshader - the warship's painted metal. All the detail is worked out here, per pixel, from the UV (in units of
// 5 m) and a random number per plate (UV2.x), so no two plates look the same and nothing repeats like wallpaper:
// access hatches, vents, rivet rows, small lamps, rows of windows, hazard stripes, stencilled markings, grime,
// streaks and old scorch marks. Each plate picks its own grid size, its own row offset, its own number of features
// (some plates are almost bare, others busy) and its own split into sub-panels of slightly different shades.
//
// style: each class of ship has its own look.
//   0 Meridian class (cruisers): light grey, worn, busy with hatches and windows
//   1 supercarrier (the flagship): dark gunmetal, clean, long raised armour strakes, calm surfaces, rows of windows
//   2 destroyer: blue-grey, battle-worn, small panels, vents, rivets and markings everywhere
// accent (per ship, an instance uniform): its livery colour, painted in two bands round the hull (band_z).
// The bumps (grooves round the hatches, slots of the vents) are done with "bump mapping from derivatives": one height
// value per pixel, and the GPU works out the slope from its neighbours.
//
// UV2.y says what kind of surface it is:
//   0 = hull plate (full detail)      1 = dark layer under the plates (seen in the gaps)
//   2 = fittings, greebles            3 = plain metal (domes, masts)
//   4 = missile pod floor (launch tubes)   5 = hangar door
//
// holes[]: the hangar openings, where the plating is cut away so the room built behind it shows (bay_build.gd).
//
// Battle damage: burns[] are scorched craters with glowing edges (xyz = centre in the ship's own space, w = radius in
// whole units + heat as the fraction). A wreck piece is the same mesh drawn twice with a cut: cut_side +1 keeps the
// part in front of the jagged line at cut_z, -1 the part behind it. Through the cut you see the dark, glowing inside.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 paint : source_color = vec3(0.47, 0.49, 0.53);
uniform float metal = 0.55;
uniform float rough = 0.46;
uniform float detail = 1.0;      // 0 turns the small detail off
uniform float lights = 1.0;      // windows and lamps
uniform float bump = 1.0;
uniform float uv_scale = 1.0;    // a bigger ship: more detail per plate, so a hatch stays the size of a hatch
uniform int style = 0;
uniform vec4 band_z = vec4(0.0);  // livery: two bands round the hull, from x to y and from z to w (ship space z)
uniform vec4 burns[24];
uniform int burn_n = 0;
uniform vec4 holes[36];          // the hangar openings (bay_build.gd): per hole, the centre (w: half the thickness cut),
uniform int hole_n = 0;          // the across axis (w: half width) and the down axis (w: half height), ship space
instance uniform vec4 accent : instance_index(0) = vec4(0.0);   // the ship's livery colour (rgb) and how strongly it is painted
instance uniform float cut_side : instance_index(1) = 0.0;
instance uniform float cut_z : instance_index(2) = 0.0;
instance uniform float ember : instance_index(3) = 0.0;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = h12(i);
	float b = h12(i + vec2(1.0, 0.0));
	float c = h12(i + vec2(0.0, 1.0));
	float d = h12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * vn(p);
		p = p * 2.07 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return s;
}

// 1 inside a thin groove that runs round the edge of a rectangle (q = 0..1 inside it, sz = its size in units)
float groove(vec2 q, vec2 sz, float w, float aa) {
	vec2 d = min(q, 1.0 - q) * sz;
	float e = min(d.x, d.y);
	return (1.0 - smoothstep(w * 0.5, w + aa, e)) * step(0.0, min(q.x, q.y)) * step(max(q.x, q.y), 1.0);
}

float in_rect(vec2 q) {
	return step(0.0, min(q.x, q.y)) * step(max(q.x, q.y), 1.0);
}

// The detail of one plate. Returns (height in units, paint change, roughness change); emis = light it gives off.
vec3 plate_detail(vec2 uv, float sd, float px, out vec3 emis) {
	emis = vec3(0.0);
	float h = 0.0;
	float tone = 0.0;
	float rg = 0.0;
	float fade = clamp(1.6 - px * 2.2, 0.0, 1.0);          // small detail fades out before it is smaller than a pixel

	float k1 = h12(vec2(sd * 3.3 + 0.1, 1.7));
	float k2 = h12(vec2(sd * 5.9 + 0.2, 2.3));
	float k3 = h12(vec2(sd * 7.7 + 0.3, 4.4));

	// --- sub-panels: each plate is split along its length into panels of its own size, each a little different
	float pl = mix(14.0, 34.0, k1) * (style == 1 ? 2.4 : (style == 2 ? 0.75 : 1.0));
	float su = uv.x / pl + sd * 11.0;
	float sdist = min(fract(su), 1.0 - fract(su)) * pl;
	float seam = 1.0 - smoothstep(0.1, 0.1 + px, sdist);
	h -= 0.10 * seam * fade;
	tone += (h12(vec2(floor(su), sd * 3.1)) - 0.5) * (style == 1 ? 0.05 : 0.09);
	if (k2 > 0.55) {                                  // and some across, too
		float pv = mix(8.0, 16.0, k2);
		float sv = uv.y / pv + sd * 5.0;
		float vdist = min(fract(sv), 1.0 - fract(sv)) * pv;
		h -= 0.08 * (1.0 - smoothstep(0.1, 0.1 + px, vdist)) * fade;
	}
	if (style == 1) {                                 // the supercarrier: long raised armour strakes
		float st = fract(uv.y / 19.0 + sd * 0.37);
		float strake = smoothstep(0.0, 0.03, st) * (1.0 - smoothstep(0.30, 0.33, st));
		h += 0.12 * strake * fade;
		tone += 0.035 * strake;
	}

	// --- big cells (every plate has its own size, and the rows are offset), each holds at most one feature
	vec2 cs = vec2(mix(22.0, 42.0, k1), mix(10.0, 19.0, k2));
	if (style == 1) cs *= vec2(1.35, 1.15);
	if (style == 2) cs *= vec2(0.8, 0.85);
	vec2 g = uv / cs + vec2(sd * 17.3, sd * 5.1);
	g.x += floor(g.y) * (0.31 + 0.38 * k3);
	vec2 id = floor(g);
	vec2 q = fract(g);
	float r = h12(id + sd * 91.7);
	float dens = mix(0.35, 1.0, k3) * (style == 1 ? 0.6 : (style == 2 ? 1.15 : 1.0));
	if (h12(id * 0.71 + sd * 3.0 + 17.0) > dens) r = 1.0;      // some plates are almost bare, others busy
	float tH = 0.30;                                  // which feature: hatch, vent, lamp, windows, stripes, rivets, markings
	float tV = 0.42;
	float tL = 0.48;
	float tW = 0.55;
	float tZ = 0.58;
	float tR = 0.68;
	float tM = 0.74;
	if (style == 1) {
		tH = 0.16; tV = 0.22; tL = 0.27; tW = 0.42; tZ = 0.43; tR = 0.54; tM = 0.60;
	} else if (style == 2) {
		tH = 0.20; tV = 0.42; tL = 0.46; tW = 0.48; tZ = 0.56; tR = 0.70; tM = 0.80;
	}
	float r2 = h12(id * 1.37 + sd * 13.1 + 7.0);
	vec2 m0 = vec2(0.06 + 0.22 * h12(id + 3.1), 0.10 + 0.25 * h12(id + 5.3));
	vec2 m1 = vec2(0.06 + 0.22 * h12(id + 7.9), 0.10 + 0.25 * h12(id + 9.4));
	vec2 isz = cs * (1.0 - m0 - m1);
	vec2 qq = (q - m0) / (1.0 - m0 - m1);
	float inside = in_rect(qq);

	if (r < tH) {                                     // access hatch: a groove all round, a different tone
		float gr = groove(qq, isz, 0.28, px);
		h -= 0.22 * gr * fade;
		tone += (r2 - 0.5) * 0.12 * inside;
		vec2 hp = qq * isz;                            // two small screws in opposite corners
		float sc = 1.0 - smoothstep(0.15, 0.32, length(hp - vec2(0.9, 0.9)));
		sc += 1.0 - smoothstep(0.15, 0.32, length(hp - isz + vec2(0.9, 0.9)));
		h += 0.06 * sc * fade * inside;
	} else if (r < tV) {                              // vent: a dark grille of slots
		vec2 v = qq * isz;
		float slots = smoothstep(0.30, 0.42, abs(fract(v.x / 1.1) - 0.5)) * inside;
		float frame = groove(qq, isz, 0.25, px);
		h -= (0.25 * (1.0 - slots) * inside + 0.12 * frame) * fade;
		tone -= 0.35 * (1.0 - slots) * inside * fade;
		rg += 0.2 * inside;
	} else if (r < tL) {                              // a small lamp
		vec2 lp = vec2(0.15 + 0.7 * h12(id + 1.1), 0.2 + 0.6 * h12(id + 2.2)) * cs;
		float d = length(q * cs - lp);
		float lamp = 1.0 - smoothstep(0.25, 0.45, d);
		vec3 lc = r2 < 0.12 ? vec3(1.0, 0.18, 0.12) : (r2 < 0.45 ? vec3(1.0, 0.72, 0.42) : (r2 < 0.55 ? vec3(0.35, 1.0, 0.5) : vec3(0.5, 0.78, 1.0)));
		emis += lc * lamp * 7.0;
		h += 0.08 * (1.0 - smoothstep(0.4, 0.7, d)) * fade;
		tone -= 0.3 * (1.0 - smoothstep(0.4, 0.75, d));
	} else if (r < tW) {                              // a short row of windows
		vec2 v = q * cs - vec2(m0.x * cs.x, cs.y * 0.42);
		float n = floor(v.x / 2.6);
		vec2 wq = vec2(fract(v.x / 2.6), v.y / 1.3);
		float win = in_rect((wq - vec2(0.2, 0.0)) / vec2(0.6, 1.0)) * step(0.0, v.x) * step(v.x, isz.x);
		float lit = step(0.35, h12(vec2(n, id.x + id.y * 7.0 + sd)));
		vec3 wc = mix(vec3(1.0, 0.78, 0.5), vec3(0.6, 0.82, 1.0), step(0.55, r2));
		emis += wc * win * lit * 3.5 * (0.6 + 0.4 * h12(vec2(n, 3.0)));
		tone -= 0.6 * win;
		h -= 0.05 * win * fade;
		rg -= 0.3 * win;
	} else if (r < tZ) {                              // hazard stripes along one edge
		vec2 v = q * cs;
		float band = step(m0.y * cs.y, v.y) * step(v.y, m0.y * cs.y + 1.6) * step(m0.x * cs.x, v.x) * step(v.x, cs.x * (1.0 - m1.x));
		float st = step(0.5, fract((v.x + v.y) / 2.4));
		emis += vec3(0.0);
		tone += band * mix(-0.45, 0.0, st);
		h -= 0.02 * band;
		// (the yellow is added below, through the returned tone being marked with a large value)
		rg += 50.0 * band * st;
	} else if (r < tR) {                              // a row of rivets: a frame under the skin
		vec2 v = q * cs;
		float y0 = cs.y * (0.2 + 0.6 * r2);
		float riv = 1.0 - smoothstep(0.12, 0.24, length(vec2(fract(v.x / 1.4) - 0.5, (v.y - y0) / 1.4) * 1.4));
		h += 0.05 * riv * fade;
		tone += 0.08 * riv;
	} else if (r < tM) {                              // stencilled markings: a short line of painted blocks, like letters
		vec2 v = q * cs - vec2(m0.x * cs.x, cs.y * (0.3 + 0.3 * r2));
		float n = floor(v.x / 1.3);
		vec2 lq = vec2(fract(v.x / 1.3), v.y / 1.6);
		float len = isz.x * (0.25 + 0.45 * h12(id + 4.4));
		float on = step(0.22, h12(vec2(n, id.x * 3.0 + id.y + sd))) * step(0.0, v.x) * step(v.x, len);
		float glyph = in_rect((lq - vec2(0.15, 0.0)) / vec2(0.7, 1.0)) * on;
		glyph *= 1.0 - in_rect((lq - vec2(0.38, 0.33)) / vec2(0.24, 0.34)) * step(0.5, h12(vec2(n, 7.0 + sd)));
		tone += glyph * (r2 < 0.7 ? 0.5 : -0.45) * fade;
	}

	// --- small cells (5 to 9 units), now and then a tiny hatch or a pair of bolts
	vec2 g2 = uv / mix(5.0, 9.0, k2) + vec2(sd * 3.7, sd * 9.3);
	vec2 id2 = floor(g2);
	vec2 q2 = fract(g2);
	float s2 = h12(id2 + sd * 31.0);
	if (s2 < 0.10) {
		vec2 qq2 = (q2 - vec2(0.2)) / 0.6;
		h -= 0.12 * groove(qq2, vec2(4.2), 0.18, px) * fade * fade;
	} else if (s2 < 0.14) {
		float b = 1.0 - smoothstep(0.1, 0.2, length((q2 - vec2(0.3, 0.5)) * 7.0)) + 1.0 - smoothstep(0.1, 0.2, length((q2 - vec2(0.7, 0.5)) * 7.0));
		h += 0.05 * b * fade * fade;
	}
	return vec3(h, tone, rg);
}

// the floor of a missile pod: a grid of launch-tube hatches (13 units), each with a status light
vec3 pod_detail(vec2 uv, float px, out vec3 emis) {
	emis = vec3(0.0);
	vec2 g = uv / 6.5;
	vec2 id = floor(g);
	vec2 q = fract(g);
	float fade = clamp(1.6 - px * 2.2, 0.0, 1.0);
	float gr = groove((q - 0.08) / 0.84, vec2(5.5), 0.22, px);
	float cap = 1.0 - smoothstep(1.7, 1.95, length((q - 0.5) * 6.5));
	float ring = smoothstep(1.55, 1.75, length((q - 0.5) * 6.5)) * cap;
	float h = (-0.3 * gr - 0.1 * ring) * fade;
	float led = 1.0 - smoothstep(0.12, 0.22, length((q - vec2(0.86, 0.14)) * 6.5));
	float st = h12(id);
	emis = (st < 0.85 ? vec3(0.25, 1.0, 0.4) : vec3(1.0, 0.6, 0.15)) * led * 5.0;
	return vec3(h, -0.25 * gr - 0.12 * ring, 0.0);
}

// a hangar door: tall slats, a lit strip along its foot and lights on its edges
vec3 door_detail(vec2 uv, float px, out vec3 emis) {
	emis = vec3(0.0);
	float fade = clamp(1.6 - px * 2.2, 0.0, 1.0);
	float slat = 1.0 - smoothstep(0.08, 0.16 + px, abs(fract(uv.x / 3.2) - 0.5) - 0.38);
	float h = -0.15 * slat * fade;
	float strip = step(abs(uv.y - 1.2), 0.5);
	emis += vec3(1.0, 0.62, 0.28) * strip * 2.5;
	float dots = (1.0 - smoothstep(0.2, 0.35, length(vec2(fract(uv.x / 6.0) - 0.5, (uv.y - 30.5) / 6.0) * 6.0)));
	emis += vec3(1.0, 0.3, 0.2) * dots * 4.0;
	return vec3(h, -0.15 * slat, 0.0);
}

// inside one of the hangar openings: the plating is cut away there, and the room behind it shows (bay_build.gd)
bool in_hole(vec3 p) {
	for (int i = 0; i < hole_n; i++) {
		vec4 c = holes[i * 3];
		vec4 u = holes[i * 3 + 1];
		vec4 v = holes[i * 3 + 2];
		vec3 d = p - c.xyz;
		if (abs(dot(d, u.xyz)) < u.w && abs(dot(d, v.xyz)) < v.w && abs(dot(d, normalize(cross(u.xyz, v.xyz)))) < c.w) {
			return true;
		}
	}
	return false;
}

// the jagged line where a broken ship tore apart (the same for both halves, so they fit together)
float tear(vec2 p) {
	return (vn(p * 0.035) * 2.0 - 1.0) * 30.0 + (vn(p * 0.12 + 7.0) * 2.0 - 1.0) * 10.0;
}

void fragment() {
	if (hole_n > 0 && in_hole(lpos)) discard;
	float edge = 0.0;
	if (cut_side != 0.0) {
		float cz = cut_z + tear(lpos.xy);
		if ((lpos.z - cz) * cut_side < 0.0) discard;
		edge = exp(-abs(lpos.z - cz) / 16.0);
	} else if (!FRONT_FACING) {
		discard;                                      // whole ships: the inside is never seen
	}
	if (!FRONT_FACING) {                              // inside a wreck: dark decks, glowing where it tore
		float fl = 0.7 + 0.3 * vn(lpos.xy * 0.3 + TIME * 2.0);
		ALBEDO = vec3(0.025, 0.022, 0.02);
		ROUGHNESS = 0.9;
		METALLIC = 0.2;
		EMISSION = vec3(1.0, 0.36, 0.08) * (edge * 6.0 + 0.15) * ember * fl;
	} else {
	vec2 uv = UV * uv_scale;
	float sd = UV2.x;
	float kind = UV2.y;
	float px = length(fwidth(uv));
	vec3 emis = vec3(0.0);
	vec3 det = vec3(0.0);
	if (detail > 0.5) {
		if (kind < 0.5 || (kind > 1.5 && kind < 2.5)) det = plate_detail(uv, sd, px, emis);
		else if (kind > 3.5 && kind < 4.5) det = pod_detail(uv, px, emis);
		else if (kind > 4.5) det = door_detail(uv, px, emis);
	}
	vec3 base = paint * COLOR.rgb;
	float hazard = step(25.0, det.z);                   // hazard stripes are marked with a huge roughness value
	if (hazard > 0.5) det.z = 0.0;
	if (kind > 0.5 && kind < 1.5) base = vec3(0.05, 0.055, 0.065);
	// broad tone drift, rolled-metal streaks along the plates, grime and old scorch marks
	float big = fbm(uv * 0.006 + sd * 7.0);
	float streak = fbm(vec2(uv.x * 0.025, uv.y * 0.55) + sd * 3.0);
	float grime = smoothstep(0.42, 0.85, fbm(uv * 0.035 + vec2(7.0 + sd)));
	float scorch = smoothstep(0.66, 0.82, fbm(uv * 0.009 + vec2(21.0, 4.0)));
	float tone = 1.0 + det.y + (big - 0.5) * 0.22 + (streak - 0.5) * (style == 1 ? 0.05 : 0.10);
	vec3 c = base * max(tone, 0.05);
	c = mix(c, vec3(0.78, 0.62, 0.12) * COLOR.rgb, hazard * 0.85);
	// the ship's livery: two bands of its colour round the hull (the destroyers' are chevrons)
	if (accent.a > 0.0 && (kind < 0.5 || (kind > 1.5 && kind < 2.5))) {
		float z = lpos.z;
		float bz = max(step(band_z.x, z) * step(z, band_z.y), step(band_z.z, z) * step(z, band_z.w));
		if (style == 2) bz *= step(0.45, fract((z - abs(lpos.x) * 0.9 - abs(lpos.y) * 0.4) / 12.0));
		c = mix(c, accent.rgb * (0.85 + 0.3 * big) * mix(1.0, COLOR.r, 0.5), bz * accent.a);
	}
	float wg = style == 1 ? 0.22 : (style == 2 ? 0.8 : 0.55);     // how dirty and how scorched each class is
	float ws = style == 1 ? 0.2 : (style == 2 ? 0.8 : 0.55);
	if (kind < 3.5) {
		c *= mix(1.0, 0.70, grime * wg);
		c *= mix(1.0, 0.40, scorch * ws);
	}
	// battle damage: charred craters with a ragged edge, molten in the middle, embers round it
	float burn = 0.0;
	float glow = 0.0;
	for (int i = 0; i < 24; i++) {
		if (i >= burn_n) break;
		vec4 b = burns[i];
		float rad = max(floor(b.w), 1.0);
		float heat = fract(b.w);
		float d = length(lpos - b.xyz) / rad;
		float ns = vn(lpos.xz * 0.11 + lpos.y * 0.07 + float(i) * 7.3);
		float rg = d - ns * 0.45;
		burn = max(burn, 1.0 - smoothstep(0.45, 0.95, rg));
		float core = 1.0 - smoothstep(0.0, 0.28, rg);
		float ring = smoothstep(0.18, 0.34, rg) * (1.0 - smoothstep(0.34, 0.62, rg)) * step(0.55, vn(lpos.xy * 0.4 + float(i)));
		glow = max(glow, (core * 1.0 + ring * 0.55) * heat);
	}
	c = mix(c, vec3(0.022, 0.02, 0.019), burn * 0.92);
	emis *= 1.0 - burn;
	emis += vec3(1.0, 0.38, 0.09) * glow * (4.5 + 2.0 * vn(lpos.xz * 0.6 + TIME * 3.0));
	if (cut_side != 0.0) {                            // the torn edge of a wreck glows and is scorched
		c = mix(c, vec3(0.03), clamp(edge * 1.4, 0.0, 1.0));
		emis += vec3(1.0, 0.36, 0.08) * edge * edge * 5.0 * ember;
	}
	ALBEDO = c;
	METALLIC = mix(metal, 0.1, burn);
	ROUGHNESS = clamp(rough + det.z + grime * 0.18 + scorch * 0.2 - (streak - 0.5) * 0.1 + burn * 0.5, 0.12, 0.95);
	if (kind > 2.5 && kind < 3.5) ROUGHNESS = mix(0.28, 0.9, burn);

	// bump: the height field tilts the normal (screen-space derivatives, so one evaluation is enough)
	float hgt = det.x * bump;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(hgt);
	float dhy = dFdy(hgt);
	vec3 n = NORMAL;
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float dt = dot(dpdx, r1);
	vec3 grad = sign(dt) * (dhx * r1 + dhy * r2);
	vec3 nn = abs(dt) * n - grad;
	if (dot(nn, nn) > 1e-12) {
		nn = normalize(nn);
		float f = dot(nn, VIEW);
		if (f < 0.03) nn = normalize(nn + VIEW * (0.03 - f));
		NORMAL = nn;
	}
	EMISSION = emis * lights;
	}
}
