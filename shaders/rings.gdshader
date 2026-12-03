// rings.gdshader - the gas giant's rings: many thin bands of ice and dust (UV.x = 0 inner edge .. 1 outer edge).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, shadows_disabled;

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h11(i), h11(i + 1.0), f);
}

void fragment() {
	float x = UV.x;
	float b = n1(x * 40.0) * 0.5 + n1(x * 130.0) * 0.3 + n1(x * 400.0) * 0.2;
	float gap = smoothstep(0.02, 0.0, abs(x - 0.62)) + smoothstep(0.01, 0.0, abs(x - 0.3)) * 0.8;
	float a = clamp(b * 1.2 - 0.15, 0.0, 1.0) * (1.0 - gap) * smoothstep(0.0, 0.04, x) * smoothstep(1.0, 0.95, x);
	ALBEDO = mix(vec3(0.62, 0.55, 0.45), vec3(0.92, 0.87, 0.76), b);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	ALPHA = a * 0.85;
}
