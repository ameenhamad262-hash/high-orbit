// cut.gdshaderinc - the jagged tear of a broken ship, shared by the window, light-strip, engine and gun shaders.
// (hull.gdshader has the same line built in.) A wreck piece is the whole ship's mesh drawn with a cut:
// cut_side +1 keeps what lies in front of the tear at cut_z, -1 what lies behind it, 0 keeps everything.
// (fixed instance indices, the same as in hull.gdshader, so a mesh that mixes the shaders has one set of values)
instance uniform float cut_side : instance_index(1) = 0.0;
instance uniform float cut_z : instance_index(2) = 0.0;
varying vec3 lpos;

float c_h12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float c_vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(c_h12(i), c_h12(i + vec2(1.0, 0.0)), f.x), mix(c_h12(i + vec2(0.0, 1.0)), c_h12(i + vec2(1.0, 1.0)), f.x), f.y);
}

bool cut_away(vec3 p, float side, float z) {
	if (side == 0.0) return false;
	float cz = z + (c_vn(p.xy * 0.035) * 2.0 - 1.0) * 30.0 + (c_vn(p.xy * 0.12 + 7.0) * 2.0 - 1.0) * 10.0;
	return (p.z - cz) * side < 0.0;
}
