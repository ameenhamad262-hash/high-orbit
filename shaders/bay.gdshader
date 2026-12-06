// bay.gdshader - a hangar opening with a room behind it. The room is not modelled: the shader works out what you
// would see through the opening (interior mapping), so a flat face on the hull becomes a deep, lit hangar or a long
// launch tube from every angle.
//   UV    = where in the opening (0..1 across, 0..1 up)
//   UV2   = the opening's size in units (width, height)
//   COLOR = r: the room's depth / 1000, g: style (0 hangar bay, 0.5 launch tube, 1 recovery bay), b: light colour
//           (0 cool white, 1 amber)
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://shaders/cut.gdshaderinc"

uniform float lights = 1.0;
uniform float t = 0.0;

void vertex() {
	lpos = VERTEX;
}

float box_edge(vec2 p, vec2 c, vec2 hs) {
	vec2 d = abs(p - c) - hs;
	return max(d.x, d.y);
}

void fragment() {
	if (cut_away(lpos, cut_side, cut_z)) discard;
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 dir = normalize(lpos - cam);
	// the opening's own axes, from how the position and UV change across the face
	vec3 dp1 = dFdx(lpos);
	vec3 dp2 = dFdy(lpos);
	vec2 du1 = dFdx(UV);
	vec2 du2 = dFdy(UV);
	vec3 n = normalize(cross(dp1, dp2));
	if (dot(n, cam - lpos) < 0.0) n = -n;
	vec3 p2p = cross(dp2, n);
	vec3 p1p = cross(n, dp1);
	vec3 T = normalize(p2p * du1.x + p1p * du2.x);
	vec3 B = normalize(p2p * du1.y + p1p * du2.y);
	float W = UV2.x;
	float H = UV2.y;
	float D = COLOR.r * 1000.0;
	float style = COLOR.g;
	vec3 lc = mix(vec3(0.75, 0.88, 1.0), vec3(1.0, 0.68, 0.3), COLOR.b);
	vec3 p = vec3(UV.x * W, UV.y * H, 0.0);
	vec3 d = vec3(dot(dir, T), dot(dir, B), dot(dir, -n));
	d.z = max(d.z, 0.02);
	float tx = d.x > 0.0 ? (W - p.x) / d.x : -p.x / min(d.x, -1e-5);
	float ty = d.y > 0.0 ? (H - p.y) / d.y : -p.y / min(d.y, -1e-5);
	float tz = (D - p.z) / d.z;
	float tt = min(min(tx, ty), tz);
	vec3 h = p + d * tt;
	float depth = h.z / D;
	vec3 col;
	if (tt == tz) {
		// the far wall: lit panels (a hangar) or the bright end of the tube
		vec2 q = h.xy / vec2(W, H);
		float win = step(0.5, fract(h.x / 9.0)) * step(0.3, q.y) * step(q.y, 0.75);
		col = vec3(0.03, 0.035, 0.045) + lc * (style > 0.3 && style < 0.7 ? 0.9 * (1.0 - smoothstep(0.0, 0.5, length(q - 0.5))) : 0.35 + 0.6 * win);
	} else if (tt == ty) {
		if (d.y < 0.0) {
			// the floor: dark deck, a lit guide line down the middle, crosswise markings; parked fighters (dark shapes)
			col = vec3(0.025, 0.028, 0.034);
			float cx = abs(h.x - W * 0.5);
			col += lc * (1.0 - smoothstep(0.4, 1.2, cx)) * 0.9;
			col += lc * step(fract(h.z / 30.0), 0.06) * 0.25 * step(cx, W * 0.42);
			if (style < 0.3) {
				for (int i = 0; i < 4; i++) {
					float zc = D * (0.25 + 0.17 * float(i));
					float sx = (i % 2 == 0) ? 0.25 : 0.75;
					vec2 rel = vec2(h.x - W * sx, h.z - zc);
					float wing = abs(rel.x) * 1.6 + rel.y;
					if (wing < 5.0 && rel.y > -5.0 && abs(rel.x) < 6.0) col = vec3(0.012, 0.013, 0.016) + lc * 0.04;
				}
			}
		} else {
			// the ceiling: rows of lights running in
			float row = 1.0 - smoothstep(0.08, 0.2, abs(fract(h.x / (W * 0.25)) - 0.5));
			col = vec3(0.02, 0.022, 0.028) + lc * row * 0.9 * step(0.35, fract(h.z / 12.0));
		}
	} else {
		// a side wall: panels with a lit stripe
		float stripe = 1.0 - smoothstep(0.02, 0.06, abs(h.y / H - 0.82));
		col = vec3(0.04, 0.045, 0.055) * (0.8 + 0.4 * step(0.5, fract(h.z / 24.0))) + lc * stripe * 0.6;
	}
	if (style > 0.3 && style < 0.7) {
		// a launch tube: rings of light every few tens of units, getting brighter towards the far end
		float ring = 1.0 - smoothstep(0.0, 0.08, abs(fract(h.z / 40.0) - 0.5) - 0.42);
		col += lc * ring * 0.55;
	}
	if (style > 0.8) {
		// the recovery bay: amber landing lights pulsing in towards the deck
		float pulse = step(0.85, fract(h.z / 50.0 - t * 0.6));
		col += vec3(1.0, 0.6, 0.2) * pulse * 0.8 * step(tt, min(tx, tz) + 0.001);
	}
	col *= mix(1.0, 0.25, depth);
	// a dark lip just inside the frame
	float lip = smoothstep(0.0, 0.03, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	ALBEDO = col * lights * mix(0.3, 1.0, lip);
}
