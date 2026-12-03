// plume.gdshader - engine exhaust: a glowing cone that is brightest along its middle and at the nozzle, with bright
// "shock diamonds" and a flickering, turbulent edge. Additive, so it only ever adds light.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.5, 0.65, 1.0);
uniform float intensity = 2.0;
uniform float t = 0.0;
uniform float diamonds = 1.0;

float h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1, 0)), f.x), mix(h12(i + vec2(0, 1)), h12(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float y = clamp(UV.y, 0.0, 1.0);                     // 0 at the nozzle, 1 at the far end
	float side = abs(dot(NORMAL, VIEW));                 // looking at the middle of the cone, not its edge
	float core = pow(side, 1.6);
	float n = vn(vec2(UV.x * 10.0, y * 9.0 - t * 7.0)) * 0.6 + vn(vec2(UV.x * 23.0, y * 21.0 - t * 13.0)) * 0.4;
	float along = pow(1.0 - y, 1.4);
	float shock = 1.0 + diamonds * 0.8 * pow(max(cos(y * 31.0), 0.0), 6.0) * (1.0 - y);
	float a = core * along * shock * (0.65 + 0.7 * n);
	ALBEDO = color * intensity;
	ALPHA = clamp(a, 0.0, 1.0);
}
