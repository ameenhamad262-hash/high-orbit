// earth.gdshader - the home world at its real size, seen from orbit. Everything comes from 3D noise on the sphere:
// continents shaped by warped noise, mountain ridges, coasts with shallow water, deserts and forests by latitude
// and moisture, ice caps, a sun glint on the oceans, cities that light up on the night side, the shadows of the
// clouds above, and the blue haze of the air towards the horizon.
// Detail is added octave by octave until it is smaller than a pixel, so it stays sharp from low orbit and calm from
// far away.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform float seed = 3.0;
uniform vec3 sun_world = vec3(-0.5, 0.33, 0.66);     // towards the sun
uniform vec3 haze : source_color = vec3(0.36, 0.6, 1.0);
uniform float cloud_turn = 0.0;                      // how far the clouds have turned relative to the ground (radians)
uniform float cloud_seed = 4.0;
uniform float alien = 0.0;                          // 1: TARTARUS - hive-green continents with glowing veins, violet seas, green hive cities

varying vec3 sp;

void vertex() {
	sp = normalize(VERTEX);
}

float h13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = mix(h13(i), h13(i + vec3(1, 0, 0)), f.x);
	float b = mix(h13(i + vec3(0, 1, 0)), h13(i + vec3(1, 1, 0)), f.x);
	float c = mix(h13(i + vec3(0, 0, 1)), h13(i + vec3(1, 0, 1)), f.x);
	float d = mix(h13(i + vec3(0, 1, 1)), h13(i + vec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

// fbm that stops adding octaves once they are smaller than a pixel (px = size of a pixel on the unit sphere)
float fbm_px(vec3 p, float f0, float px, int most) {
	float s = 0.0;
	float a = 0.5;
	float f = f0;
	float norm = 0.0;
	for (int i = 0; i < 14; i++) {
		if (i >= most) break;
		float fade = clamp(1.6 - f * px * 2.2, 0.0, 1.0);
		if (fade <= 0.0) break;
		s += a * n3(p * f) * fade + a * 0.5 * (1.0 - fade);
		norm += a;
		f *= 2.03;
		a *= 0.5;
		p += vec3(1.7, 9.2, 3.1);
	}
	return s / max(norm, 1e-4);
}

float ridged(vec3 p, float f0, float px) {
	float s = 0.0;
	float a = 0.5;
	float f = f0;
	float norm = 0.0;
	for (int i = 0; i < 9; i++) {
		float fade = clamp(1.6 - f * px * 2.2, 0.0, 1.0);
		if (fade <= 0.0) break;
		float r = 1.0 - abs(n3(p * f) * 2.0 - 1.0);
		s += a * r * r * fade;
		norm += a;
		f *= 2.1;
		a *= 0.5;
		p += vec3(3.1, 1.7, 7.9);
	}
	return s / max(norm, 1e-4);
}

// the cloud cover at a point (the same sum the cloud layer draws), for the shadows on the ground
float cloud_at(vec3 p, float px) {
	float c = cos(cloud_turn);
	float s = sin(cloud_turn);
	vec3 q = vec3(c * p.x + s * p.z, p.y, -s * p.x + c * p.z);
	vec3 w = vec3(fbm_px(q + cloud_seed, 2.0, px, 4), fbm_px(q + cloud_seed + 7.3, 2.0, px, 4), 0.0);
	float d = fbm_px(q + w * 0.9 + cloud_seed, 3.0, px, 8);
	float lat = abs(q.y);
	float belt = 0.85 + 0.2 * smoothstep(0.0, 0.25, lat) - 0.25 * smoothstep(0.25, 0.4, lat) * (1.0 - smoothstep(0.5, 0.7, lat));
	return smoothstep(0.52, 0.68, d * belt);
}

void fragment() {
	vec3 p = sp;
	float px = max(length(fwidth(sp)), 1e-6);
	vec3 sun_v = normalize((VIEW_MATRIX * vec4(sun_world, 0.0)).xyz);
	float day = dot(NORMAL, sun_v);
	vec3 q = p + vec3(seed);
	// continents: big warped shapes; the sea level sits so that about 35% is land
	vec3 w = vec3(fbm_px(q, 1.2, px, 4), fbm_px(q + 5.2, 1.2, px, 4), fbm_px(q + 9.7, 1.2, px, 4));
	float h = fbm_px(q + (w - 0.5) * 1.3, 1.7, px, 13);
	float sea = 0.515;
	float land = smoothstep(sea, sea + 0.004, h);
	float alt = clamp((h - sea) / 0.2, 0.0, 1.0);
	float rid = ridged(q + w * 0.6, 5.0, px);
	float mount = smoothstep(0.55, 0.85, rid) * smoothstep(0.02, 0.25, alt + rid * 0.2) * land;
	float lat = abs(p.y);
	float moist = fbm_px(q * 1.3 + 21.0, 2.2, px, 7);
	// climate: wet near the equator, dry belts at 15-35 degrees, cold near the poles
	float dry = smoothstep(0.26, 0.36, lat) * (1.0 - smoothstep(0.46, 0.56, lat));
	float wetness = clamp(moist + 0.55 - dry * 0.5 - alt * 0.2, 0.0, 1.0);
	vec3 forest = vec3(0.045, 0.1, 0.035);
	vec3 grass = vec3(0.13, 0.2, 0.05);
	vec3 savanna = vec3(0.3, 0.25, 0.1);
	vec3 desert = vec3(0.55, 0.4, 0.22);
	vec3 rock = vec3(0.3, 0.27, 0.24);
	vec3 tundra = vec3(0.3, 0.3, 0.26);
	vec3 lc = mix(desert, savanna, smoothstep(0.25, 0.45, wetness));
	lc = mix(lc, grass, smoothstep(0.45, 0.6, wetness));
	lc = mix(lc, forest, smoothstep(0.6, 0.75, wetness));
	lc = mix(lc, tundra, smoothstep(0.74, 0.86, lat));
	lc = mix(lc, rock, mount * 0.8);
	float fine = fbm_px(q * 7.0, 8.0, px, 6);
	lc *= 0.8 + 0.4 * fine;
	float snow = smoothstep(0.75, 0.9, mount + lat * 0.6 - 0.25) * land;
	float ice = smoothstep(0.9, 0.94, lat + (fbm_px(q, 6.0, px, 5) - 0.5) * 0.1);
	// the sea: deep blue, lighter over the shelves near the coast
	float shelf = smoothstep(sea - 0.05, sea, h);
	vec3 ocean = mix(vec3(0.004, 0.025, 0.075), vec3(0.02, 0.13, 0.22), shelf * shelf);
	if (alien > 0.0) {                              // Tartarus: violet seas, hive growth over the land
		ocean = mix(ocean, mix(vec3(0.03, 0.006, 0.05), vec3(0.11, 0.03, 0.16), shelf * shelf), alien);
		lc = mix(lc, mix(vec3(0.05, 0.16, 0.07), vec3(0.2, 0.36, 0.14), rid), alien);
	}
	vec3 c = mix(ocean, lc * 0.55, land);
	c = mix(c, vec3(0.9, 0.93, 0.97), max(snow * 0.85, ice));
	float rough = mix(0.16, 0.9, max(land, ice));
	float spec = mix(0.7, 0.2, max(land, ice));
	// cloud shadows (the clouds sit a little above, so the shadow falls a little away from the sun)
	vec3 sw = normalize((inverse(MODEL_MATRIX) * vec4(sun_world, 0.0)).xyz);
	float shade = cloud_at(normalize(p + sw * 0.004), px);
	c *= 1.0 - shade * 0.45;
	// relief from the height
	float hgt = land * (alt * 4.0 + rid * mount * 6.0) + (1.0 - land) * (h - sea) * 2.0;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(hgt);
	float dhy = dFdy(hgt);
	vec3 n = NORMAL;
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float dt = dot(dpdx, r1);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float relief = smoothstep(0.02, 0.25, ndv);
	vec3 nn = abs(dt) * n - sign(dt) * (dhx * r1 + dhy * r2) * relief * 0.6;
	if (dot(nn, nn) > 1e-12) {
		nn = normalize(nn);
		float f = dot(nn, VIEW);
		if (f < 0.05) nn = normalize(nn + VIEW * (0.05 - f));
		NORMAL = nn;
	}
	// cities on the night side, along coasts and in the lowlands
	float coast = 1.0 - smoothstep(0.0, 0.06, h - sea);
	// where people live (coasts and lowlands), in clusters of towns made of points of light; each scale blends to its
	// average once it is smaller than a pixel
	float region = smoothstep(0.5, 0.64, fbm_px(q * 2.0 + 40.0, 4.0, px, 3) + coast * 0.2 - alt * 0.4);
	float f0 = 150.0;
	float f1 = 900.0;
	float f2 = 2700.0;
	float c0 = mix(pow(smoothstep(0.66, 0.92, n3(q * f0 + 5.0)), 1.5), 0.06, clamp(px * f0 * 1.5 - 0.5, 0.0, 1.0));
	float d1 = mix(smoothstep(0.6, 0.8, n3(q * f1 + 11.0)), 0.25, clamp(px * f1 * 1.5 - 0.5, 0.0, 1.0));
	float d2 = mix(smoothstep(0.6, 0.8, n3(q * f2 + 23.0)), 0.3, clamp(px * f2 * 1.5 - 0.5, 0.0, 1.0));
	float city = land * (1.0 - ice) * (1.0 - mount) * region * c0 * (0.35 + 0.65 * d1) * (0.5 + 0.5 * d2);
	float night = smoothstep(0.05, -0.15, day);
	vec3 emis = mix(vec3(1.0, 0.58, 0.2), vec3(0.4, 1.0, 0.7), alien) * city * night * 5.0 * (1.0 - shade * 0.8);
	if (alien > 0.0) {                              // the veins of the hive glow, day and night
		float vein = smoothstep(0.9, 0.97, rid) * land;
		emis += vec3(0.3, 1.0, 0.6) * vein * alien * (0.6 + 1.4 * night);
	}
	// the night side gets no sky light either
	float sunlit = smoothstep(-0.18, 0.08, day);
	c *= mix(0.05, 1.0, sunlit);
	spec *= sunlit;
	// the air: a blue haze that thickens towards the horizon, warm at the line between day and night
	float edge = pow(1.0 - ndv, 5.0);
	float lit = clamp(day * 1.2 + 0.2, 0.0, 1.0);
	c = mix(c, haze * 0.45, edge * 0.3 * lit);
	emis += haze * edge * lit * 0.12;
	emis += vec3(1.0, 0.45, 0.2) * pow(1.0 - abs(day), 12.0) * edge * 0.25;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = emis;
}
