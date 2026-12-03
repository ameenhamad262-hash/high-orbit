// glowstrip.gdshader - thin light lines along the hull with bright pulses running along them (UV.x in units).
// power 0..1: the lines go dark on a dead ship.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://shaders/cut.gdshaderinc"

uniform vec3 color : source_color = vec3(0.16, 0.5, 0.8);
uniform vec3 pulse_color : source_color = vec3(0.8, 0.95, 1.0);
uniform float speed = 3.0;
uniform float spacing = 120.0;
uniform float t = 0.0;
uniform float power = 1.0;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	if (cut_away(lpos, cut_side, cut_z)) discard;
	float x = UV.x - t * speed * 60.0 * UV2.y;            // UV2.y = direction (+1 / -1)
	float p = fract(x / spacing);
	float pulse = smoothstep(0.0, 0.05, p) * (1.0 - smoothstep(0.08, 0.16, p));
	ALBEDO = mix(vec3(0.03), color * 1.2 + pulse_color * pulse * 5.0, power);
}
