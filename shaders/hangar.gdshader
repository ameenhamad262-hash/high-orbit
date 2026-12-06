// hangar.gdshader - the inside of a launch bay. UV is in layout units (1 = 1.8 m), the vertex colour is the paint,
// UV2 = (seed, kind):
//   0 = deck plates: 2 x 2 plates, seams, a tie-down ring at every corner, scuffs and skid marks along the bay
//   1 = wall panels: tall panels with rivets along the seams, vent grilles and the odd status light
//   2 = painted structure and props: worn paint, chipped edges
//   3 = grating (catwalks): bars and dark holes; an even tone once the holes are smaller than a pixel
//   4 = hazard stripes, yellow and black, worn
//   5 = ceiling panels: big dark panels with vents
// The bumps (seams, rings, slats) use the slope of a height worked out per pixel.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float lights = 1.0;
uniform float bump = 0.02;

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}

// 1 on a line of half width w (units) at the edges of a cell of size s, softened by the pixel size
float seam(vec2 uv, vec2 s, float w, float px) {
	vec2 f = fract(uv / s) * s;
	float d = min(min(f.x, s.x - f.x), min(f.y, s.y - f.y));
	return 1.0 - smoothstep(w, w + px * 1.2, d);
}

void fragment() {
	vec2 uv = UV;
	float sd = UV2.x;
	float kind = UV2.y;
	float px = max(length(fwidth(uv)), 1e-4);
	vec3 col = COLOR.rgb;
	float rough = 0.55;
	float metal = 0.45;
	vec3 emis = vec3(0.0);
	float hgt = 0.0;
	float grime = n2(uv * 0.18 + sd * 37.0) * 0.6 + n2(uv * 0.7 + sd * 11.0) * 0.4;
	if (kind < 0.5) {
		// deck plates
		vec2 id = floor(uv / 2.0);
		float s = seam(uv, vec2(2.0), 0.025, px);
		col *= 0.9 + 0.18 * h12(id + sd * 7.0);
		vec2 cd = (fract(uv / 2.0 + 0.5) - 0.5) * 2.0;
		float r = length(cd);
		float ring = (1.0 - smoothstep(0.17, 0.17 + px, r)) * smoothstep(0.1, 0.1 + px, r);
		float dot_c = 1.0 - smoothstep(0.05, 0.05 + px, r);
		col *= 1.0 - s * 0.6;
		col = mix(col, col * 0.55, ring);
		col = mix(col, col * 0.35, dot_c);
		// skid marks and scuffs along the bay
		float sk = smoothstep(0.62, 0.9, n2(vec2(uv.x * 2.2, uv.y * 0.05) + sd * 3.0)) * smoothstep(0.3, 0.7, n2(uv * 0.08 + 5.0));
		col *= 1.0 - 0.28 * sk;
		col *= 1.0 - 0.12 * smoothstep(0.55, 0.8, n2(uv * 1.7 + 9.0));
		rough = 0.5 + 0.25 * grime - 0.15 * sk;
		metal = 0.5;
		hgt = -s * 0.5 - ring * 0.35 + dot_c * 0.2;
	} else if (kind < 1.5) {
		// wall panels
		vec2 cs = vec2(4.0, 3.0);
		vec2 id = floor(uv / cs);
		vec2 f = fract(uv / cs) * cs;
		float s = seam(uv, cs, 0.03, px);
		col *= 0.88 + 0.2 * h12(id + sd * 5.0);
		// rivets in rows just inside the horizontal seams
		vec2 rv = vec2(fract(uv.x / 0.5) - 0.5, min(f.y, cs.y - f.y) - 0.16);
		float riv = 1.0 - smoothstep(0.035, 0.035 + px, length(vec2(rv.x * 0.5, rv.y)));
		// a vent grille in some panels, a status light in others
		float pick = h12(id * 1.37 + sd * 3.0);
		vec2 c = f - cs * 0.5;
		float in_v = step(pick, 0.22) * (1.0 - step(1.1, abs(c.x))) * (1.0 - step(0.55, abs(c.y)));
		float slat = smoothstep(0.35, 0.5, abs(fract(uv.y * 7.0) - 0.5) * 2.0);
		col = mix(col, col * mix(0.25, 0.7, slat), in_v);
		float lamp = step(0.93, pick) * (1.0 - smoothstep(0.07, 0.07 + px, length(c - vec2(1.4, -1.0))));
		vec3 lc = h12(id + 2.0) > 0.5 ? vec3(0.2, 1.0, 0.45) : vec3(1.0, 0.6, 0.15);
		emis += lc * lamp * 3.0;
		col *= 1.0 - s * 0.55;
		col = mix(col, col * 1.3, riv);
		rough = 0.5 + 0.25 * grime;
		metal = 0.4;
		hgt = -s * 0.5 + riv * 0.25 - in_v * (1.0 - slat) * 0.4;
	} else if (kind < 2.5) {
		// painted structure: worn paint, bare metal where it has chipped
		col *= 0.9 + 0.2 * n2(uv * 0.9 + sd * 13.0);
		float chip = smoothstep(0.76, 0.82, n2(uv * 3.1 + sd * 21.0)) * smoothstep(0.4, 0.7, grime);
		col = mix(col, vec3(0.42, 0.43, 0.45), chip * 0.45);
		rough = mix(0.5, 0.35, chip);
		metal = mix(0.25, 0.7, chip);
	} else if (kind < 3.5) {
		// grating
		vec2 f = fract(uv * 4.0);
		float bar = max(step(f.x, 0.2), step(f.y, 0.2));
		float far = clamp(px * 4.0 * 1.5 - 0.4, 0.0, 1.0);
		float g = mix(mix(0.08, 1.0, bar), 0.42, far);
		col *= g;
		rough = 0.6;
		metal = 0.6;
		hgt = bar * (1.0 - far) * 0.3;
	} else if (kind < 4.5) {
		// hazard stripes
		float t = fract((uv.x + uv.y) / 1.2);
		float st = smoothstep(0.48, 0.48 + px, t) * (1.0 - smoothstep(0.98, 0.98 + px, t));
		col = mix(vec3(0.85, 0.6, 0.07), vec3(0.03), st);
		float wear = smoothstep(0.6, 0.85, n2(uv * 2.3 + sd * 17.0));
		col = mix(col, vec3(0.3, 0.3, 0.31), wear * 0.6);
		rough = 0.55;
		metal = mix(0.15, 0.7, wear);
	} else {
		// ceiling
		vec2 cs = vec2(6.0, 6.0);
		vec2 id = floor(uv / cs);
		vec2 c = fract(uv / cs) * cs - cs * 0.5;
		float s = seam(uv, cs, 0.05, px);
		col *= 0.85 + 0.25 * h12(id + sd);
		float vent = step(h12(id * 2.1), 0.35) * (1.0 - step(1.8, abs(c.x))) * (1.0 - step(1.8, abs(c.y)));
		float sl = smoothstep(0.3, 0.5, abs(fract(c.x * 3.0) - 0.5) * 2.0);
		col = mix(col, col * mix(0.15, 0.5, sl), vent);
		col *= 1.0 - s * 0.6;
		rough = 0.7;
		metal = 0.35;
		hgt = -s * 0.5 - vent * (1.0 - sl) * 0.4;
	}
	col *= mix(1.0, 0.72, smoothstep(0.45, 0.85, grime) * 0.6);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = emis * lights;
	// bump: tilt the normal along the slope of the height
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(hgt);
	float dhy = dFdy(hgt);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	vec3 nn = abs(det) * NORMAL - grad * bump;
	if (dot(nn, nn) > 1e-14) {
		NORMAL = normalize(nn);
	}
}
