// planet.gdshader - planets and moons, worked out from 3D noise on the sphere (no seams, no image files).
// kind: 0 home world (oceans, continents, ice caps, city lights on the night side, a blue haze at the edge)
//       1 moon (grey rock and craters)   2 gas giant (bands and storms)   3 red desert world   4 ice world
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform int kind = 0;
uniform float seed = 0.0;
uniform vec3 sun_world = vec3(-0.5, 0.33, 0.66);    // direction towards the sun
uniform vec3 haze : source_color = vec3(0.35, 0.6, 1.0);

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
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(h13(i), h13(i + vec3(1, 0, 0)), f.x);
	float b = mix(h13(i + vec3(0, 1, 0)), h13(i + vec3(1, 1, 0)), f.x);
	float c = mix(h13(i + vec3(0, 0, 1)), h13(i + vec3(1, 0, 1)), f.x);
	float d = mix(h13(i + vec3(0, 1, 1)), h13(i + vec3(1, 1, 1)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

float fbm(vec3 p, int oct) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 8; i++) {
		if (i >= oct) break;
		s += a * n3(p);
		p = p * 2.02 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

// craters: distance to the nearest random crater centre in a 3D grid; returns height (bowl and rim)
float craters(vec3 p, float scale) {
	vec3 q = p * scale;
	vec3 c = floor(q);
	float h = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 cell = c + vec3(float(x), float(y), float(z));
				float r = h13(cell * 1.3 + 4.0);
				if (r < 0.45) {
					vec3 ctr = cell + vec3(h13(cell), h13(cell + 1.7), h13(cell + 3.1));
					float rad = 0.18 + 0.32 * h13(cell + 8.0);
					float d = length(q - ctr) / rad;
					if (d < 1.4) {
						float bowl = -(1.0 - smoothstep(0.0, 1.0, d)) * 0.6;
						float rim = exp(-pow((d - 1.0) / 0.18, 2.0)) * 0.35;
						h += (bowl + rim) * (0.5 + r);
					}
				}
			}
		}
	}
	return h;
}

void fragment() {
	vec3 p = sp;
	vec3 sun_v = normalize((VIEW_MATRIX * vec4(sun_world, 0.0)).xyz);
	float day = dot(NORMAL, sun_v);
	vec3 c = vec3(0.5);
	float rgh = 0.9;
	float spec = 0.3;
	float hgt = 0.0;
	vec3 emis = vec3(0.0);
	if (kind == 0) {
		vec3 q = p * 1.7 + vec3(seed);
		float warp = fbm(q * 2.0, 4);
		float h = fbm(q + vec3(warp * 0.7), 7);
		float land = smoothstep(0.505, 0.525, h);
		float lat = abs(p.y);
		float ice = smoothstep(0.80, 0.88, lat + (fbm(q * 5.0, 3) - 0.5) * 0.16);
		vec3 ocean = mix(vec3(0.005, 0.03, 0.10), vec3(0.02, 0.14, 0.26), smoothstep(0.40, 0.505, h));
		float dry = fbm(q * 3.1 + vec3(11.0), 5);
		vec3 green = vec3(0.09, 0.19, 0.06);
		vec3 brown = vec3(0.30, 0.24, 0.14);
		vec3 sand = vec3(0.60, 0.50, 0.33);
		vec3 lc = mix(green, brown, smoothstep(0.45, 0.62, dry));
		lc = mix(lc, sand, smoothstep(0.58, 0.72, dry) * (1.0 - lat));
		lc = mix(lc, vec3(0.42, 0.40, 0.38), smoothstep(0.62, 0.70, h));
		c = mix(ocean, lc, land);
		c = mix(c, vec3(0.92, 0.95, 1.0), ice);
		rgh = mix(0.28, 0.92, max(land, ice));
		spec = mix(0.65, 0.25, land);
		hgt = land * (h - 0.52) * 12.0;
		float city = land * (1.0 - ice) * smoothstep(0.58, 0.74, fbm(q * 18.0 + vec3(5.0), 4)) * smoothstep(0.5, 0.56, h);
		emis = vec3(1.0, 0.70, 0.36) * city * smoothstep(0.02, -0.2, day) * 3.0;
	} else if (kind == 1) {
		vec3 q = p * 2.0 + vec3(seed);
		float h = fbm(q * 2.0, 5);
		float cr = craters(p, 7.0) + craters(p + 3.3, 17.0) * 0.5;
		c = mix(vec3(0.30, 0.30, 0.31), vec3(0.62, 0.61, 0.59), smoothstep(0.3, 0.7, h));
		c *= 1.0 + cr * 0.25;
		hgt = cr * 3.0 + h * 2.0;
		rgh = 0.95;
		spec = 0.15;
	} else if (kind == 2) {
		float turb = fbm(p * 3.0 + vec3(seed), 5);
		float lat = p.y * 7.0 + (turb - 0.5) * 1.6;
		float b = 0.5 + 0.5 * sin(lat * 3.1);
		float b2 = 0.5 + 0.5 * sin(lat * 7.3 + 1.0);
		c = mix(vec3(0.62, 0.45, 0.30), vec3(0.93, 0.85, 0.70), b);
		c = mix(c, vec3(0.50, 0.32, 0.22), b2 * 0.35);
		float storm = 1.0 - smoothstep(0.08, 0.16, length(vec2(atan(p.z, p.x) - 1.2, (p.y + 0.32) * 2.0)));
		c = mix(c, vec3(0.75, 0.38, 0.25), storm * 0.8);
		rgh = 0.85;
		spec = 0.2;
	} else if (kind == 3) {
		vec3 q = p * 2.0 + vec3(seed);
		float h = fbm(q * 1.8, 6);
		float cr = craters(p, 9.0);
		c = mix(vec3(0.36, 0.13, 0.07), vec3(0.78, 0.45, 0.26), smoothstep(0.3, 0.72, h));
		c = mix(c, vec3(0.92, 0.9, 0.88), smoothstep(0.9, 0.94, abs(p.y)));
		hgt = cr * 2.0 + h * 3.0;
		rgh = 0.92;
		spec = 0.15;
	} else {
		vec3 q = p * 2.5 + vec3(seed);
		float h = fbm(q, 6);
		float cracks = 1.0 - smoothstep(0.0, 0.025, abs(fbm(q * 3.0, 4) - 0.5));
		c = mix(vec3(0.55, 0.78, 0.88), vec3(0.90, 0.97, 1.0), smoothstep(0.35, 0.7, h));
		c = mix(c, vec3(0.25, 0.48, 0.6), cracks * 0.7);
		rgh = 0.4;
		spec = 0.5;
		hgt = h * 2.0;
	}
	// a little relief from the height (screen-space derivatives)
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(hgt);
	float dhy = dFdy(hgt);
	vec3 n = NORMAL;
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float dt = dot(dpdx, r1);
	float relief = smoothstep(0.02, 0.25, clamp(dot(n, VIEW), 0.0, 1.0));    // none at the very edge of the disc
	vec3 nn = abs(dt) * n - sign(dt) * (dhx * r1 + dhy * r2) * relief;
	if (dot(nn, nn) > 1e-12) {
		nn = normalize(nn);
		float f = dot(nn, VIEW);                  // never let the bumped normal face away from us (the light maths breaks)
		if (f < 0.05) nn = normalize(nn + VIEW * (0.05 - f));
		NORMAL = nn;
	}
	// haze towards the edge of the disc (home world only), brighter on the sunny side
	if (kind == 0) {
		float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 4.0);
		c = mix(c, haze * 0.6, edge * 0.4);
		emis += haze * edge * clamp(day + 0.2, 0.0, 1.0) * 0.15;
	}
	ALBEDO = c;
	ROUGHNESS = rgh;
	SPECULAR = spec;
	EMISSION = emis;
}
