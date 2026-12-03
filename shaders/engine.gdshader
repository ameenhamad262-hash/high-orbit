// engine.gdshader - the inside of an engine bell: white-hot at the throat, fading to blue towards the exit.
// UV.y = 0 at the throat, 1 at the exit (see MeshKit.cyl_in). thrust (0..1) comes from the throttle; power 0 = dead.
shader_type spatial;
render_mode cull_back, diffuse_burley;

#include "res://shaders/cut.gdshaderinc"

uniform float thrust = 0.3;
uniform float t = 0.0;
uniform float power = 1.0;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	if (cut_away(lpos, cut_side, cut_z)) discard;
	float y = clamp(UV.y, 0.0, 1.0);
	if (UV2.y > 8.5) y = 0.0;                             // the throat disc
	float flick = 0.92 + 0.08 * sin(t * 37.0 + UV.x * 40.0) * sin(t * 23.0);
	vec3 hot = vec3(0.85, 0.92, 1.0) * 3.2;
	vec3 blue = vec3(0.18, 0.32, 1.0) * 0.7;
	vec3 e = mix(hot, blue, pow(y, 0.45)) * (1.0 - y * 0.75);
	ALBEDO = vec3(0.05);
	METALLIC = 0.8;
	ROUGHNESS = 0.5;
	EMISSION = e * (0.35 + 0.65 * thrust) * flick * power;
}
