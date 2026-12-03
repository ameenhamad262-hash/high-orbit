// windows.gdshader - bands of windows on the hull and the tower. UV is in units along the band (x) and up it (y).
// Each window is lit or dark at random; whole sections of the ship are warm or cool light.
// lights: 1 normal, flickers and goes out when the ship is dying. uv_scale: more windows on a bigger ship.
shader_type spatial;
render_mode cull_back, diffuse_burley;

#include "res://shaders/cut.gdshaderinc"

uniform float lights = 1.0;
uniform float uv_scale = 1.0;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	if (cut_away(lpos, cut_side, cut_z)) discard;
	vec2 uv = UV * uv_scale;
	vec2 cell = vec2(2.8, 3.2);
	vec2 id = floor(uv / cell);
	vec2 q = fract(uv / cell);
	float win = step(0.2, q.x) * step(q.x, 0.8) * step(0.3, q.y) * step(q.y, 0.75);
	float lit = step(0.32, c_h12(id + UV2.x * 17.0));
	float section = c_h12(vec2(floor(uv.x / 46.0), UV2.x * 3.0 + 1.0));
	vec3 warm = vec3(1.0, 0.78, 0.52);
	vec3 cool = vec3(0.62, 0.82, 1.0);
	vec3 lc = mix(warm, cool, step(0.62, section)) * (0.55 + 0.45 * c_h12(id + 3.0));
	// far away a window is smaller than a pixel: use the average instead (no flicker)
	float px = fwidth(uv.x);
	float far = smoothstep(0.6, 1.6, px);
	float w = mix(win * lit, 0.68 * 0.27, far);
	ALBEDO = mix(vec3(0.16, 0.17, 0.19), vec3(0.02, 0.025, 0.03), mix(win, 0.27, far));
	METALLIC = 0.4;
	ROUGHNESS = mix(0.45, 0.12, mix(win, 0.27, far));
	EMISSION = lc * w * 4.0 * lights;
}
