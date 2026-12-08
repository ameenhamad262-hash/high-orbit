extends "res://scripts/warship_build.gd"
## flagship_build.gd - the meshes of the flagship ESV DAWNBREAKER. It is built about 980 units long, like the
## Meridian, and shown three times bigger (its node is scaled by 3), so it is about 15 km long.
##
## It uses all of the Meridian's building code (warship_build.gd) with its own tables, and adds what the Meridian
## does not have:
##   * the main gun is INSIDE the hull: its muzzle opens in the armoured bow face, under a pointed prow that reaches
##     out over it, and the accelerator coils that drive the shell show along a trench on the spine (they light up
##     from the back while the gun charges)
##   * two secondary MAC guns, also inside the hull: their muzzles open in the corners of the bow face, one on each
##     side of the main gun, each with a ring of blue light
##   * dark gunmetal plating in long panels with thin seams, a three-tier command tower, five engines
## Numbers are in sketch space (+y DOWN), like warship_build.gd.

# z, deck half-width, deck y, beam, upper knuckle y, lower knuckle y, keel half-width, keel y, trench half-width, depth
const F_HULL := [
	[-480.0, 76.0, -84.0, 104.0, -52.0, 40.0, 50.0, 70.0, 0.0, 0.0],
	[-450.0, 82.0, -88.0, 110.0, -50.0, 36.0, 48.0, 72.0, 0.0, 0.0],
	[-410.0, 84.0, -90.0, 114.0, -44.0, 30.0, 46.0, 74.0, 0.0, 0.0],
	[-350.0, 84.0, -90.0, 150.0, -40.0, 28.0, 46.0, 74.0, 0.0, 0.0],
	[-300.0, 84.0, -90.0, 150.0, -40.0, 28.0, 46.0, 74.0, 0.0, 0.0],
	[-292.0, 84.0, -90.0, 150.0, -40.0, 28.0, 46.0, 74.0, 12.0, 10.0],
	[120.0, 84.0, -90.0, 150.0, -40.0, 28.0, 46.0, 74.0, 12.0, 10.0],
	[200.0, 82.0, -88.0, 150.0, -40.0, 28.0, 45.0, 72.0, 12.0, 10.0],
	[260.0, 78.0, -84.0, 104.0, -50.0, 34.0, 42.0, 68.0, 12.0, 10.0],
	[310.0, 72.0, -80.0, 96.0, -50.0, 35.0, 40.0, 64.0, 12.0, 10.0],
	[390.0, 62.0, -72.0, 84.0, -44.0, 31.0, 36.0, 56.0, 12.0, 9.0],
	[440.0, 56.0, -66.0, 76.0, -40.0, 28.0, 33.0, 50.0, 12.0, 8.0],
	[456.0, 54.0, -63.0, 73.0, -38.0, 27.0, 32.0, 48.0, 0.0, 0.0],
	[500.0, 48.0, -56.0, 64.0, -33.0, 24.0, 28.0, 42.0, 0.0, 0.0],
]
# x, y, throat radius, exit radius, length: one big engine in the middle and four round it
const F_ENGINES := [[0.0, -6.0, 40.0, 50.0, 96.0], [-82.0, -42.0, 20.0, 26.0, 58.0], [82.0, -42.0, 20.0, 26.0, 58.0],
	[-80.0, 36.0, 18.0, 24.0, 54.0], [80.0, 36.0, 18.0, 24.0, 54.0]]
const MUZZLE_R := 22.0           # the main gun's bore
const MUZZLE_Y := -2.0           # its centre in the bow face (sketch space)
const BORE_LEN := 190.0          # how far back into the bow you can see down the bore
const MAC_X := 47.0              # the secondary MACs: their muzzles beside the main gun
const MAC_R := 9.0
const PROW_TIP := 582.0          # the prow reaches out this far over the muzzles, to its triangular cut face
const COIL_Z := Vector2(-270, 420)
const COILS := 16
const TOWER := [58.0, -462.0, -330.0]     # half-width, back and front of the tower's foot

# the same measurements as variables, so a smaller class (cruiser_build.gd) can put in its own
var muzzle_r := MUZZLE_R
var muzzle_cy := MUZZLE_Y
var bore_len := BORE_LEN
var mac_x := MAC_X
var mac_r := MAC_R
var prow_tip := PROW_TIP
var prow_top := Vector2(24.0, -46.0)       # the nose: the top corners of its triangular cut face (x, y)
var cut_bottom := -30.0                    # ... and the bottom point of that face
var chin_top_x := 14.0                     # how wide the chin under the muzzles is at its front
var chin_len := 44.0
var coil_z := COIL_Z
var coils := COILS
var coil_r := 18.0
var trench_w := 12.0                       # the coil trench's half-width (the light lines run along its edges)
var tower := TOWER
var three_tier := true                     # the flagship's three-tier tower (a cruiser keeps the Meridian's own)
var has_macs := false                      # secondary MACs in the bow face (the cruisers; the carrier refit lost hers)
var carrier_decks := true                  # the flagship's flight decks along both flanks

# the flight decks are part of the hull: between DECK_Z0 and DECK_ZF the hull is DECK_XO wide (sketch space). The
# recovery bays sit in the slope behind them (z RAMP_A..DECK_Z0), the launch tubes in the slope ahead (DECK_ZF..RAMP_F).
const DECK_Z0 := -350.0
const DECK_ZF := 200.0
const RAMP_A := -410.0
const RAMP_F := 260.0
const DECK_XO := 150.0
const DECK_YT := -40.0
const DECK_YB := 28.0


func _init(warship) -> void:
	super(warship)
	hull_t = F_HULL
	engines_t = F_ENGINES
	hangar_z = [-170.0, 90.0]
	hangar_size = Vector2(50, 110)
	hangar_y = -4.0
	window_z = [[-440.0, -250.0], [150.0, 330.0]]
	domes_t = [[40.0, -105.0, 10.0], [-40.0, -105.0, 10.0], [40.0, 255.0, 9.0], [-40.0, 255.0, 9.0]]
	greeble_n = 520
	greeble_z = Vector2(-450, 430)
	greeble_side = Vector2(-440, 120)
	plate_row = 22.0                               # long, wide panels with thin seams
	plate_len = Vector2(120, 260)
	plate_gap = 0.28
	plate_var = 0.05
	plate_odd = 0.03
	strip_z = Vector2(-400, 120)
	strip_y = [-50.0, 32.0]
	ext_gun = false
	hangar_z = []                                  # the flight decks are her hangars now
	window_z = [[-290.0, -170.0], [-110.0, 70.0], [110.0, 190.0]]
	window_s = Vector2(0.06, 0.2)
	greeble_side = Vector2(-470, 300)
	strip_z = Vector2(-344, 194)
	strip_y = [-36.0, 24.0]


## the centre of the muzzle in the bow face (sketch space)
func muzzle_y() -> float:
	return muzzle_cy


func build_static(kit: MeshKit) -> void:
	super.build_static(kit)
	casemates(kit)
	bow_muzzle(kit)
	if has_macs:
		mac_muzzles(kit)
	prow(kit)
	spine_coils(kit)
	if carrier_decks:
		flight_decks(kit)


# ---------------------------------------------------------------- the bow: an armoured face with the muzzle in it
## The bow cap is not a plain fan like the Meridian's: it is a ring round the muzzle opening.
func _cap(kit: MeshKit, e: int) -> void:
	if e == 0:
		super._cap(kit, e)
		return
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(150, 154, 162)
	var j := _zs.size() - 1
	var z: float = _zs[j]
	var c := Vector2(0, muzzle_y())
	var poly: Array = _sec[j]
	var angles: Array = []                         # samples round the circle, plus the angle of every corner
	for i in 64:
		angles.append(TAU * i / 64.0)
	for p: Vector2 in poly:
		angles.append(fposmod(atan2(p.y - c.y, p.x - c.x), TAU))
	angles.sort()
	var n := Vector3(0, 0, 1)
	for i in angles.size():
		var a0: float = angles[i]
		var a1: float = angles[(i + 1) % angles.size()] + (TAU if i == angles.size() - 1 else 0.0)
		if a1 - a0 < 1e-4:
			continue
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var q0 := c + d0 * muzzle_r
		var q1 := c + d1 * muzzle_r
		var p0 := _ray_poly(c, d0, poly)
		var p1 := _ray_poly(c, d1, poly)
		kit.quad(Vector3(q0.x, q0.y, z), Vector3(q1.x, q1.y, z), Vector3(p1.x, p1.y, z), Vector3(p0.x, p0.y, z), n,
			q0, q1, p1, p0)
	kit.kind = 0.0


## where a ray from c going along d leaves the cross-section polygon
func _ray_poly(c: Vector2, d: Vector2, poly: Array) -> Vector2:
	var best := 1e9
	for i in poly.size():
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		var e := b - a
		var den := d.cross(e)
		if absf(den) < 1e-9:
			continue
		var t := (a - c).cross(e) / den
		var u := (a - c).cross(d) / den
		if t > 0.0 and u >= -1e-4 and u <= 1.0001 and t < best:
			best = t
	return c + d * (best if best < 1e8 else muzzle_r)


## the bore going back into the bow (it glows from the back while the gun charges), the heavy muzzle collar and the
## armour blocks round it
func bow_muzzle(kit: MeshKit) -> void:
	var z := bow_z()
	var cy := muzzle_y()
	kit.push()
	kit.translate(0, cy, z - bore_len)
	kit.use("bore")
	kit.tint = Color(1, 1, 1)
	kit.cyl_in(muzzle_r, muzzle_r, bore_len, 48, 80)
	kit.use("gunring")
	kit.auto_seed = false
	kit.seed = 0.0
	kit.paint(120, 124, 132)
	kit.disc(muzzle_r, 0.5, 48, 1)                # the breech: the first thing to glow
	for k in 5:                                    # rings inside the bore, glowing one after the other
		kit.seed = 0.55 + k * 0.08
		kit.push()
		kit.translate(0, 0, bore_len * (0.35 + k * 0.13))
		kit.paint(70, 74, 82)
		kit.ring(muzzle_r - 2.2, muzzle_r, 0, 48, 1)
		kit.ring(muzzle_r - 2.2, muzzle_r, 0, 48, -1)
		kit.pop()
	kit.seed = 1.0                                 # the muzzle collar, set into the bow face
	kit.push()
	kit.translate(0, 0, bore_len - 2.0)
	kit.paint(120, 126, 138)
	kit.cyl(muzzle_r + 7.0, muzzle_r + 6.0, 6.0, 48, 80, false)
	kit.ring(muzzle_r, muzzle_r + 6.0, 6.0, 48, 1)
	kit.pop()
	kit.auto_seed = true
	kit.pop()
	_light_ring(kit, Vector3(0, cy, z + 1.5), muzzle_r + 8.5, 1.0)


# ---------------------------------------------------------------- the spine: the trench of accelerator coils
func spine_coils(kit: MeshKit) -> void:
	kit.use("gunring")
	kit.auto_seed = false
	for k in coils:
		var z := lerpf(coil_z.x, coil_z.y, float(k) / (coils - 1))
		var floor_y := hp(2, z) + hp(9, z)
		kit.seed = 0.9 * k / coils                 # the gun shader lights them in this order: back to front
		kit.push()
		kit.translate(0, floor_y + 3.0, z - 4.0)
		kit.paint(196, 202, 214)
		kit.cyl(coil_r, coil_r, 8, 32, 60, false)
		kit.ring(coil_r * 0.75, coil_r, 0, 32, -1)
		kit.ring(coil_r * 0.75, coil_r, 8, 32, 1)
		kit.pop()
	kit.auto_seed = true
	kit.use("hull")                                # the floor of the trench: two rails and cross ties
	kit.kind = 2.0
	kit.paint(120, 126, 138)
	for s in [-1, 1]:
		kit.push()
		kit.translate(s * 7.0, hp(2, 0.0) + hp(9, 0.0) - 1.0, (coil_z.x + coil_z.y) * 0.5)
		kit.box(3, 2, coil_z.y - coil_z.x + 30, 48, MeshKit.FC_ALL - MeshKit.FC_BOT)
		kit.pop()
	kit.kind = 0.0


## the light lines of the Meridian, plus two along the edges of the trench
func light_lines(kit: MeshKit) -> void:
	super.light_lines(kit)
	kit.use("strip")
	kit.auto_seed = false
	kit.kind = 1.0
	for s in [-1, 1]:                              # in short pieces, so the lines follow the deck down to the bow
		var x: float = s * (trench_w + 3.0)
		var za: float = coil_z.x - 20.0
		var zend: float = coil_z.y + 5.0
		while za < zend:
			var zb := minf(za + 30.0, zend)
			var ya := hp(2, za) - 0.4
			var yb := hp(2, zb) - 0.4
			kit.quad(Vector3(x - 0.7, ya, za), Vector3(x + 0.7, ya, za), Vector3(x + 0.7, yb, zb), Vector3(x - 0.7, yb, zb),
				Vector3(0, -1, 0), Vector2(za, 0), Vector2(za, 1), Vector2(zb, 1), Vector2(zb, 0))
			za = zb
	kit.auto_seed = true
	kit.kind = 0.0


# ---------------------------------------------------------------- the secondary MACs: muzzles in the corners of the bow
## The barrels are inside the hull; what shows is a black, polished bore with a heavy collar, set into the bow face
## on each side of the main gun, ringed with blue light.
func mac_muzzles(kit: MeshKit) -> void:
	var z := bow_z()
	for s in [-1, 1]:
		kit.push()
		kit.translate(s * mac_x, muzzle_cy, z - 1.0)
		kit.use("gun")
		kit.paint(255, 255, 255)
		kit.cyl(mac_r + 5.0, mac_r + 4.0, 7.0, 32, 60, false)
		kit.ring(mac_r, mac_r + 4.0, 7.0, 32, 1)
		kit.cyl_in(mac_r, mac_r, 7.0, 32, 60)
		kit.push()
		kit.translate(0, 0, 1.5)
		kit.disc(mac_r, 0.0, 32, 1)                # the dark breech, a little way in
		kit.pop()
		kit.pop()
		_light_ring(kit, Vector3(s * mac_x, muzzle_cy, z + 0.8), mac_r + 6.0, -1.0 * s)


## a thin ring of light round a muzzle, on the bow face
func _light_ring(kit: MeshKit, c: Vector3, r: float, dir: float) -> void:
	kit.use("strip")
	kit.auto_seed = false
	kit.kind = dir
	var n := 40
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := c + Vector3(cos(a0) * r, sin(a0) * r, 0)
		var p1 := c + Vector3(cos(a1) * r, sin(a1) * r, 0)
		var q0 := c + Vector3(cos(a0) * (r + 1.3), sin(a0) * (r + 1.3), 0)
		var q1 := c + Vector3(cos(a1) * (r + 1.3), sin(a1) * (r + 1.3), 0)
		var u0 := a0 * r
		var u1 := a1 * r
		kit.quad(p0, p1, q1, q0, Vector3(0, 0, 1), Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1))
	kit.auto_seed = true
	kit.kind = 0.0


# ---------------------------------------------------------------- the prow: a pointed armour beak over the muzzles
## A wedge that carries the deck on past the bow face, and a shorter chin under the muzzles, so the guns sit in a
## recess. The wedge does not end in a point: it is cut off square across the front by a flat triangular face
## (wide at the top, a point at the bottom), so from above the bow is a triangle with its tip cut away.
func prow(kit: MeshKit) -> void:
	var z0 := bow_z()
	var tip := prow_tip
	var dw := hp(1, z0)
	var yt := hp(2, z0)
	var w := hp(3, z0)
	var y1 := hp(4, z0)
	var yb := muzzle_cy - muzzle_r - 12.0          # the flat underside, just above the main gun's collar
	var xb := dw + (w - dw) * (yb - yt) / (y1 - yt)
	var tt := prow_top                             # the cut face: two top corners and a point below them
	var cb := Vector3(0.0, cut_bottom, tip)
	kit.use("hull")
	kit.kind = 0.0
	kit.auto_seed = false
	kit.seed = 0.431
	kit.paint(196, 200, 210)
	_face(kit, [Vector3(-dw, yt, z0), Vector3(dw, yt, z0), Vector3(tt.x, tt.y, tip), Vector3(-tt.x, tt.y, tip)], Vector3(0, -1, 0.3))
	kit.paint(168, 172, 182)
	_face(kit, [Vector3(dw, yt, z0), Vector3(xb, yb, z0), cb, Vector3(tt.x, tt.y, tip)], Vector3(1, -0.2, 0.3))
	_face(kit, [Vector3(-dw, yt, z0), Vector3(-tt.x, tt.y, tip), cb, Vector3(-xb, yb, z0)], Vector3(-1, -0.2, 0.3))
	kit.paint(120, 124, 134)
	_face(kit, [Vector3(-xb, yb, z0), cb, Vector3(xb, yb, z0)], Vector3(0, 1, 0))
	kit.paint(92, 96, 106)                         # the cut face itself, darker, with a frame of light round it
	_face(kit, [Vector3(-tt.x, tt.y, tip), Vector3(tt.x, tt.y, tip), cb], Vector3(0, 0, 1))
	# the chin under the muzzles
	var y2 := hp(5, z0)
	var kw := hp(6, z0)
	var yk := hp(7, z0)
	var ct := muzzle_cy + muzzle_r + 11.0
	var xc := w + (kw - w) * (ct - y2) / (yk - y2)
	var ctip := z0 + chin_len
	var c_t := Vector2(chin_top_x, ct + 2.0)
	var c_b := Vector2(c_t.x - (xc - kw) * (yk - 4.0 - c_t.y) / (yk - ct), yk - 4.0)
	kit.seed = 0.733
	kit.paint(120, 124, 134)
	_face(kit, [Vector3(-xc, ct, z0), Vector3(-c_t.x, c_t.y, ctip), Vector3(c_t.x, c_t.y, ctip), Vector3(xc, ct, z0)], Vector3(0, -1, 0.2))
	kit.paint(160, 164, 174)
	_face(kit, [Vector3(xc, ct, z0), Vector3(c_t.x, c_t.y, ctip), Vector3(c_b.x, c_b.y, ctip), Vector3(kw, yk, z0)], Vector3(1, 0.3, 0.3))
	_face(kit, [Vector3(-xc, ct, z0), Vector3(-kw, yk, z0), Vector3(-c_b.x, c_b.y, ctip), Vector3(-c_t.x, c_t.y, ctip)], Vector3(-1, 0.3, 0.3))
	_face(kit, [Vector3(-kw, yk, z0), Vector3(kw, yk, z0), Vector3(c_b.x, c_b.y, ctip), Vector3(-c_b.x, c_b.y, ctip)], Vector3(0, 1, 0.3))
	_face(kit, [Vector3(-c_t.x, c_t.y, ctip), Vector3(-c_b.x, c_b.y, ctip), Vector3(c_b.x, c_b.y, ctip), Vector3(c_t.x, c_t.y, ctip)], Vector3(0, 0, 1))
	kit.auto_seed = true
	# light lines along the top edges of the prow
	kit.use("strip")
	kit.auto_seed = false
	kit.kind = 1.0
	for s in [-1, 1]:
		var a := Vector3(s * (dw - 1.0), yt - 0.4, z0)
		var b := Vector3(s * (tt.x + 0.4), tt.y - 0.4, tip - 2.0)
		var side := Vector3(0.7, 0, 0)
		kit.quad(a - side, a + side, b + side, b - side, Vector3(0, -1, 0.3), Vector2(z0, 0), Vector2(z0, 1), Vector2(tip, 1), Vector2(tip, 0))
		var e0 := Vector3(s * (tt.x - 1.5), tt.y + 1.2, tip + 0.3)            # down the cut face's slanted edges
		var e1 := Vector3(0.0, cb.y - 1.6, tip + 0.3)
		var ew := Vector3(0, 0.8, 0)
		kit.quad(e0 - ew, e0 + ew, e1 + ew, e1 - ew, Vector3(0, 0, 1), Vector2(0, 0), Vector2(0, 1), Vector2(30, 1), Vector2(30, 0))
	kit.auto_seed = true
	kit.kind = 0.0


## Each broadside battery on the side of the hull sits in an armoured casemate: a faceted blister that swells out of
## the plating, wide where it meets the hull and narrower where the gun's ring sits on it, so the battery is part of
## the ship instead of a turret stuck on her side. A dark slot along its top takes the ammunition hoists.
func casemates(kit: MeshKit) -> void:
	kit.use("hull")
	kit.kind = 0.0
	kit.auto_seed = false
	for b in war.batteries:
		if b.kind != 1 or absf(b.n.x) < 0.5:
			continue
		var s: float = b.s
		var sx: float = signf(b.n.x)
		var xo: float = absf(b.pos.x) + 0.2 * s              # the outer face, under the sponson's ring
		var xi: float = absf(b.pos.x) - 7.0                  # a little inside the plating
		var y: float = -b.pos.y                              # back to sketch space
		var z: float = b.pos.z
		var hi := [y - 1.9 * s, y + 2.6 * s, 3.6 * s]       # at the hull: top, bottom, half-length
		var ho := [y - 0.9 * s, y + 1.5 * s, 2.2 * s]       # at the outer face
		var P := func(x: float, yy: float, zz: float) -> Vector3: return Vector3(sx * x, yy, zz)
		var i_tf: Vector3 = P.call(xi, hi[0], z + hi[2])
		var i_tb: Vector3 = P.call(xi, hi[0], z - hi[2])
		var i_bf: Vector3 = P.call(xi, hi[1], z + hi[2])
		var i_bb: Vector3 = P.call(xi, hi[1], z - hi[2])
		var o_tf: Vector3 = P.call(xo, ho[0], z + ho[2])
		var o_tb: Vector3 = P.call(xo, ho[0], z - ho[2])
		var o_bf: Vector3 = P.call(xo, ho[1], z + ho[2])
		var o_bb: Vector3 = P.call(xo, ho[1], z - ho[2])
		kit.seed = G.hf(z * 0.37 + sx)
		kit.paint(172, 177, 188)
		_face(kit, [i_tb, i_tf, o_tf, o_tb], Vector3(sx * 0.5, -1, 0))        # the sloped top
		kit.paint(150, 155, 166)
		_face(kit, [o_tb, o_tf, o_bf, o_bb], Vector3(sx, 0, 0))               # the face the gun stands out from
		kit.paint(128, 133, 144)
		_face(kit, [i_bf, i_bb, o_bb, o_bf], Vector3(sx * 0.5, 1, 0))         # the sloped underside
		kit.paint(160, 165, 176)
		_face(kit, [i_tf, i_bf, o_bf, o_tf], Vector3(sx * 0.3, 0, 1))         # the faceted ends
		_face(kit, [i_bb, i_tb, o_tb, o_bb], Vector3(sx * 0.3, 0, -1))
		kit.paint(60, 64, 72)                                                 # the hoist slot along the top
		var a: Vector3 = P.call(xi + (xo - xi) * 0.25 + 0.4, hi[0] + (ho[0] - hi[0]) * 0.25 - 0.4, z - ho[2] * 0.8)
		var c: Vector3 = P.call(xi + (xo - xi) * 0.25 + 0.4, hi[0] + (ho[0] - hi[0]) * 0.25 - 0.4, z + ho[2] * 0.8)
		var t: Vector3 = P.call(0.35 * s, -0.25 * s, 0.0) - P.call(0, 0, 0)
		_face(kit, [a, c, c + t, a + t], Vector3(sx * 0.5, -1, 0))
	kit.auto_seed = true


## one flat face (3 or 4 corners) whose outside is roughly along `out`; UV in units across the face
func _face(kit: MeshKit, p: Array, out: Vector3) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	if n.dot(out) < 0.0:
		n = -n
	var ax: Vector3 = (p[1] - p[0]).normalized()
	var ay := n.cross(ax)
	var uv: Array = []
	for q: Vector3 in p:
		uv.append(Vector2((q - p[0]).dot(ax), (q - p[0]).dot(ay)))
	if p.size() == 3:
		kit.tri(p[0], p[1], p[2], n, n, n, uv[0], uv[1], uv[2])
	else:
		kit.quad(p[0], p[1], p[2], p[3], n, uv[0], uv[1], uv[2], uv[3])


# ---------------------------------------------------------------- the flight decks (the carrier refit)
## Two flight decks built into the hull: amidships the hull swells out into broad armoured shoulders, 4.5 km across,
## and the slopes where it narrows again carry the openings. Ahead of each deck, in the slope facing forwards and
## out: five launch tubes one above the other. Behind it, in the slope facing aft: the recovery bay. Each opening is a
## real hole in the plating with its room behind it and a field across it (bay_build.gd).
func flight_decks(kit: MeshKit) -> void:
	for s in [-1.0, 1.0]:
		# the forward slope: from (beam at DECK_ZF) to (beam at RAMP_F); its edges are upright, so it is flat
		var fa := Vector3(s * hp(3, DECK_ZF), 0.0, DECK_ZF)
		var fb := Vector3(s * hp(3, RAMP_F), 0.0, RAMP_F)
		var nf := Vector3(s * (RAMP_F - DECK_ZF), 0.0, hp(3, DECK_ZF) - hp(3, RAMP_F)).normalized()
		for r in 5:
			var v0 := 0.06 + r * 0.19
			_ramp_bay(kit, s, DECK_ZF, RAMP_F, 0.14, 0.8, v0, v0 + 0.13, nf, {"style": "tube", "depth": 80.0})
		# the aft slope: the recovery bay
		var na := Vector3(s * (DECK_Z0 - RAMP_A), 0.0, -(hp(3, DECK_Z0) - hp(3, RAMP_A))).normalized()
		_ramp_bay(kit, s, RAMP_A, DECK_Z0, 0.12, 0.86, 0.12, 0.86, na, {"style": "recovery", "depth": 100.0, "rim": 3.0,
			"craft": 1.0, "grow": Vector2(6.0, 8.0)})
		_deck_strip(kit, fa + Vector3(0, hp(4, DECK_ZF) + 2.5, 0) + nf * 0.6, fb + Vector3(0, hp(4, RAMP_F) + 2.5, 0) + nf * 0.6, nf, 0.5)
	kit.kind = 0.0
	kit.tint = Color(1, 1, 1)


## one opening in the slope between z0 and z1 on side s: u0..u1 along the slope, v0..v1 down the side band (measured
## half way along it, where the fighters' launch and landing points are worked out: wing.gd bays())
func _ramp_bay(kit: MeshKit, s: float, z0: float, z1: float, u0: float, u1: float, v0: float, v1: float, n: Vector3,
		spec: Dictionary) -> void:
	var za := lerpf(z0, z1, u0)
	var zb := lerpf(z0, z1, u1)
	var pa := Vector3(s * hp(3, za), 0.0, za)
	var pb := Vector3(s * hp(3, zb), 0.0, zb)
	var zm := lerpf(z0, z1, (u0 + u1) * 0.5)
	var top := lerpf(hp(4, zm), hp(5, zm), v0)
	var bot := lerpf(hp(4, zm), hp(5, zm), v1)
	var c := (pa + pb) * 0.5 + Vector3(0, (top + bot) * 0.5, 0)
	var w := pa.distance_to(pb)
	var h := bot - top
	var grow: Vector2 = spec.get("grow", Vector2.ZERO)
	spec["hall"] = Vector2(w, h) + grow
	BayBuild.opening(kit, holes, c, (pb - pa).normalized(), -n, w, h, spec)


## a thin light line from a to b on a face with normal n (the glowstrip shader)
func _deck_strip(kit: MeshKit, a: Vector3, b: Vector3, n: Vector3, w: float) -> void:
	kit.use("strip")
	kit.auto_seed = false
	kit.kind = 1.0
	var up := Vector3(0, w, 0)
	kit.quad(a - up, b - up, b + up, a + up, n, Vector2(a.z, 0), Vector2(b.z, 0), Vector2(b.z, 1), Vector2(a.z, 1))
	kit.auto_seed = true
	kit.kind = 0.0


# ---------------------------------------------------------------- the command tower: three tiers
func command_tower(kit: MeshKit) -> void:
	if not three_tier:
		super.command_tower(kit)
		return
	var bx: float = tower[0]
	var z0: float = tower[1]
	var z1: float = tower[2]
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(200, 205, 216)
	kit.frustum(bx, z0, z1, -84, bx - 12, z0 + 10, z1 - 10, -150, 512)
	kit.paint(190, 195, 206)
	kit.frustum(bx - 14, z0 + 12, z1 - 12, -149, bx - 24, z0 + 20, z1 - 20, -185, 512)
	kit.paint(182, 187, 198)
	kit.frustum(bx - 28, z0 + 22, z1 - 22, -184, bx - 34, z0 + 26, z1 - 28, -204, 512)
	for s in [-1, 1]:                              # sensor blisters on the sides of the middle tier
		kit.push()
		kit.translate(s * (bx - 18), -168, (z0 + z1) * 0.5 - 20)
		kit.rotate_y(PI / 2 * s)
		kit.paint(220, 224, 232)
		kit.cyl(9, 7, 8, 18, 24)
		kit.pop()
	kit.kind = 0.0
	kit.use("window")
	kit.tint = Color(1, 1, 1)
	_frustum_band(kit, bx - 28, z0 + 22, z1 - 22, -184, bx - 34, z0 + 26, z1 - 28, -204, 0.18, 0.82)
	_frustum_band(kit, bx - 14, z0 + 12, z1 - 12, -149, bx - 24, z0 + 20, z1 - 20, -185, 0.45, 0.7)
	_frustum_band(kit, bx, z0, z1, -84, bx - 12, z0 + 10, z1 - 10, -150, 0.62, 0.76)
	if carrier_decks:                              # the flight-control gallery: glass all round, looking out over the bow
		kit.use("hull")
		kit.kind = 2.0
		kit.paint(186, 191, 202)
		kit.frustum(bx - 10, z1 - 30, z1 + 18, -150, bx - 16, z1 - 26, z1 + 10, -176, 512)
		kit.use("window")
		kit.tint = Color(1, 1, 1)
		_frustum_band(kit, bx - 10, z1 - 30, z1 + 18, -150, bx - 16, z1 - 26, z1 + 10, -176, 0.2, 0.85)
	kit.use("hull")
	kit.kind = 3.0
	kit.paint(170, 176, 188)
	kit.push()                                    # two tall masts and a sensor dish
	kit.translate(-16, -204, -404)
	kit.rotate_x(PI / 2)
	kit.cyl(3.0, 1.0, 90, 8, 20)
	kit.pop()
	kit.push()
	kit.translate(14, -204, -384)
	kit.rotate_x(PI / 2)
	kit.cyl(2.4, 0.9, 60, 8, 20)
	kit.pop()
	kit.push()
	kit.translate(12, -213, -416)
	kit.rotate_x(-PI / 2 + 0.5)
	kit.cyl(2.8, 16, 8, 18, 24)
	kit.pop()
	kit.kind = 0.0


## the flagship has no gun lying on its deck: its main gun is part of the hull mesh, so the moving "gun" is empty
func build_main_gun(_kit: MeshKit) -> void:
	pass


## the secondary MACs are inside the hull (their muzzles are part of the hull mesh): nothing moves
func build_rail(_kit: MeshKit) -> void:
	pass
