extends RefCounted
## warship_build.gd - builds the meshes of the human warship ESV MERIDIAN (about 950 units = 5 km long).
## flagship_build.gd builds the 15 km flagship with the same code: it only changes the tables and a few parts.
##
## The numbers come from the Processing version, in its ship space: x sideways, +y DOWN, +z forward. MeshKit turns
## them into Godot space (+y up) as it stores them. So here "the deck" has a negative y, like in the old sketch.
##
## The hull is a "loft": a cross-section (the ship sliced across) that changes along the length - full in the middle,
## a sharp knife-edge bow at the front - joined up into long faces. Every face is cut into long metal plates with thin
## dark gaps between them, and every plate gets its own random number, so the hull shader paints each one differently.

const MeshKit = preload("res://scripts/mesh_kit.gd")

# z, deck half-width, deck y, beam (half-width), upper knuckle y, lower knuckle y, keel half-width, keel y,
# gun channel half-width, gun channel depth
const HULL := [
	[-470.0, 66.0, -64.0, 98.0, -42.0, 40.0, 56.0, 66.0, 0.0, 0.0],
	[-440.0, 78.0, -72.0, 106.0, -46.0, 38.0, 50.0, 68.0, 0.0, 0.0],
	[-400.0, 84.0, -76.0, 112.0, -48.0, 38.0, 44.0, 68.0, 0.0, 0.0],
	[-344.0, 84.0, -76.0, 112.0, -48.0, 38.0, 44.0, 68.0, 0.0, 0.0],
	[-336.0, 84.0, -76.0, 112.0, -48.0, 38.0, 44.0, 68.0, 26.0, 30.0],
	[200.0, 84.0, -76.0, 112.0, -48.0, 38.0, 44.0, 68.0, 26.0, 30.0],
	[260.0, 80.0, -75.0, 104.0, -47.0, 36.0, 40.0, 64.0, 26.0, 30.0],
	[300.0, 72.0, -72.0, 94.0, -45.0, 32.0, 34.0, 58.0, 26.0, 29.0],
	[340.0, 60.0, -67.0, 80.0, -42.0, 27.0, 26.0, 50.0, 26.0, 25.0],
	[380.0, 46.0, -60.0, 63.0, -38.0, 21.0, 18.0, 40.0, 26.0, 18.0],
	[410.0, 34.0, -54.0, 48.0, -35.0, 16.0, 11.0, 31.0, 22.0, 10.0],
	[430.0, 24.0, -50.0, 36.0, -32.0, 12.0, 7.0, 24.0, 0.0, 0.0],
	[455.0, 14.0, -44.0, 22.0, -30.0, 7.0, 4.0, 16.0, 0.0, 0.0],
	[480.0, 4.0, -36.0, 6.0, -27.0, 2.0, 1.0, 8.0, 0.0, 0.0],
]
# how bright each of the 12 faces is painted: deck, upper chamfer, side, lower chamfer, keel ... gun channel
const FACE_TONE := [1.04, 0.98, 0.92, 0.80, 0.70, 0.80, 0.92, 0.98, 1.04, 0.55, 0.48, 0.55]
const GUN_Y := -70.0            # the main gun's axis (sketch space)
const GUN_Z0 := -330.0          # its back end
const GUN_LEN := 875.0
# engines: x, y (sketch space), throat radius, exit radius, length
const ENGINES := [[0.0, -12.0, 46.0, 62.0, 80.0], [-62.0, 40.0, 20.0, 27.0, 52.0], [62.0, 40.0, 20.0, 27.0, 52.0]]
const HANGAR_Z := [-130.0, 140.0]
const WINDOW_Z := [[-404.0, -40.0], [170.0, 335.0]]
const DOMES := [[55.0, -205.0, 10.0], [-55.0, -205.0, 10.0], [55.0, 95.0, 8.0], [-55.0, 95.0, 8.0]]
const GREEBLES := 260

# the tables the code below works from (the flagship puts its own in)
var hull_t: Array = HULL
var engines_t: Array = ENGINES
var hangar_z: Array = HANGAR_Z
var hangar_size := Vector2(42, 82)              # height, length of a hangar door frame
var hangar_y := -2.0
var window_z: Array = WINDOW_Z
var window_s := Vector2(0.047, 0.186)           # where the window bands sit across the side face
var domes_t: Array = DOMES
var greeble_n := GREEBLES
var greeble_z := Vector2(-430, 400)             # small parts on the deck and keel go between these
var greeble_side := Vector2(-400, 200)          # and on the sides between these
var plate_row := 17.0                           # how wide a row of hull plates is
var plate_len := Vector2(48, 120)               # the shortest plate, and how much longer one can be
var plate_gap := 0.7                            # half the seam between two plates
var plate_var := 0.12                           # how much the plates differ in shade
var plate_odd := 0.07                           # how many plates are clearly darker or lighter
var strip_z := Vector2(-400, 200)               # light strips along the sides
var strip_y := [-46.0, 36.0]
var rail_collar_z := 418.0
var ext_gun := true                             # the Meridian's main gun lies on the deck, in a channel

var war                          # the warship node (its turrets, guns and pods are placed before the hull is built)
var keep_out: Array = []         # boxes (sketch space) where no small parts may go
var _zs := PackedFloat32Array()
var _sec: Array = []


func _init(warship) -> void:
	war = warship


# ================================================================= the shape of the hull
func hp(k: int, z: float) -> float:                     # column k of the table at any z (straight lines between rows)
	var t_: Array = hull_t
	if z <= t_[0][0]:
		return t_[0][k]
	for i in t_.size() - 1:
		if z <= t_[i + 1][0]:
			var t: float = (z - t_[i][0]) / (t_[i + 1][0] - t_[i][0])
			return lerpf(t_[i][k], t_[i + 1][k], t)
	return t_[t_.size() - 1][k]


func stern_z() -> float:
	return hull_t[0][0]


func bow_z() -> float:
	return hull_t[hull_t.size() - 1][0]


## the cross-section at z: 12 corners (x, y), round from the top of the gun channel on the +x side
func section(z: float) -> Array:
	var dw := hp(1, z)
	var yt := hp(2, z)
	var w := hp(3, z)
	var y1 := hp(4, z)
	var y2 := hp(5, z)
	var kw := hp(6, z)
	var yk := hp(7, z)
	var cw := hp(8, z)
	var cd := hp(9, z)
	return [Vector2(cw, yt), Vector2(dw, yt), Vector2(w, y1), Vector2(w, y2), Vector2(kw, yk), Vector2(-kw, yk),
		Vector2(-w, y2), Vector2(-w, y1), Vector2(-dw, yt), Vector2(-cw, yt), Vector2(-cw, yt + cd), Vector2(cw, yt + cd)]


func _stations() -> void:                                # the z of every slice (never more than 30 apart)
	var l: Array = []
	for i in hull_t.size() - 1:
		var z0: float = hull_t[i][0]
		var z1: float = hull_t[i + 1][0]
		var n := maxi(1, ceili((z1 - z0) / 30.0))
		for k in n:
			l.append(z0 + (z1 - z0) * k / n)
	l.append(hull_t[hull_t.size() - 1][0])
	_zs = PackedFloat32Array(l)
	_sec.clear()
	for z in _zs:
		_sec.append(section(z))


## a point on face (a -> b): s across the face (0 at a, 1 at b), at z. j = the slice just behind z.
func _face_at(a: int, b: int, s: float, z: float, j: int) -> Vector4:
	var t := (z - _zs[j]) / (_zs[j + 1] - _zs[j])
	var pa: Vector2 = _sec[j][a].lerp(_sec[j + 1][a], t)
	var pb: Vector2 = _sec[j][b].lerp(_sec[j + 1][b], t)
	var p := pa.lerp(pb, s)
	return Vector4(p.x, p.y, z, pa.distance_to(pb))


func _face_normal(a: int, b: int, j: int) -> Vector3:
	var e: Vector2 = _sec[j][b] - _sec[j][a]
	if absf(e.x) + absf(e.y) < 0.01:
		e = _sec[j + 1][b] - _sec[j + 1][a]
	var f := Vector3(_sec[j + 1][a].x - _sec[j][a].x, _sec[j + 1][a].y - _sec[j][a].y, _zs[j + 1] - _zs[j])
	var n := Vector3(e.x, e.y, 0).cross(f)
	if n.length_squared() < 1e-10:
		return Vector3.ZERO
	return n.normalized()


# ================================================================= everything that never moves
func build_static(kit: MeshKit) -> void:
	_stations()
	hull_skin(kit)
	command_tower(kit)
	engines(kit)
	hull_fittings(kit)
	weapon_mounts(kit)
	window_bands(kit)
	deck_domes(kit)
	light_lines(kit)
	turret_mounts(kit)
	greebles(kit)


# ---------------------------------------------------------------- hull skin: plates with gaps over a dark layer
func hull_skin(kit: MeshKit) -> void:
	for f in 12:
		_hull_backing(kit, f)
		_hull_panels(kit, f, plate_gap)
	_hull_caps(kit)


func _hull_backing(kit: MeshKit, f: int) -> void:
	kit.use("hull")
	kit.kind = 1.0
	kit.tint = Color(1, 1, 1)
	var a := f
	var b := (f + 1) % 12
	for j in _zs.size() - 1:
		var n := _face_normal(a, b, j)
		if n == Vector3.ZERO:
			continue
		var d := 0.8
		var p0 := Vector3(_sec[j][a].x, _sec[j][a].y, _zs[j]) - n * d
		var p1 := Vector3(_sec[j][b].x, _sec[j][b].y, _zs[j]) - n * d
		var p2 := Vector3(_sec[j + 1][b].x, _sec[j + 1][b].y, _zs[j + 1]) - n * d
		var p3 := Vector3(_sec[j + 1][a].x, _sec[j + 1][a].y, _zs[j + 1]) - n * d
		kit.quad(p0, p1, p2, p3, n, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	kit.kind = 0.0


## One face cut into rows of long plates. The joints are staggered from row to row like real hull plating.
func _hull_panels(kit: MeshKit, f: int, g: float) -> void:
	kit.use("hull")
	kit.auto_seed = false
	var a := f
	var b := (f + 1) % 12
	var wmax := 0.0
	for j in _zs.size():
		wmax = maxf(wmax, _sec[j][a].distance_to(_sec[j][b]))
	if wmax < 1.0:
		kit.auto_seed = true
		return
	var rows := maxi(1, roundi(wmax / plate_row))
	for r in rows:
		var s0 := float(r) / rows
		var s1 := float(r + 1) / rows
		var sd := f * 31.7 + r * 7.13
		var z: float = _zs[0] - G.hf(sd) * 90.0
		var n := 0
		while z < _zs[_zs.size() - 1]:
			var length := plate_len.x + G.hf(sd + n * 3.91) * plate_len.y
			var za := maxf(z, _zs[0])
			var zb := minf(z + length, _zs[_zs.size() - 1])
			if zb - za > 2.0 * g + 1.0:
				_hull_plate(kit, f, a, b, s0, s1, za, zb, g, sd + n * 1.37, r, rows)
			z += length
			n += 1
	kit.auto_seed = true


func _hull_plate(kit: MeshKit, f: int, a: int, b: int, s0: float, s1: float, za: float, zb: float, g: float,
		sd: float, row: int, rows: int) -> void:
	var k: float = FACE_TONE[f] * (1.0 - plate_var * 0.58 + plate_var * G.hf(sd * 1.3))
	var q := G.hf(sd * 2.9)
	if q < plate_odd:
		k *= 0.8                                   # a few darker plates
	elif q > 1.0 - plate_odd * 0.57:
		k *= 1.08                                  # and a few lighter ones
	if (f == 2 and row == 0) or (f == 6 and row == rows - 1):
		k *= 0.62                                  # a dark stripe along the top of each side
	kit.tint = Color(k, k, k * 1.02)
	kit.seed = G.hf(sd * 0.61 + 0.17)
	var u0 := G.hf(sd * 5.7) * 400.0
	var v0 := G.hf(sd * 8.1) * 300.0
	var z_a := za + g
	var z_b := zb - g
	var j := 0
	while j < _zs.size() - 2 and _zs[j + 1] <= z_a:
		j += 1
	var zc := z_a
	while zc < z_b - 0.001 and j < _zs.size() - 1:
		var zn := minf(z_b, _zs[j + 1])
		_plate_piece(kit, a, b, s0, s1, zc, zn, j, g, u0 + (zc - za), u0 + (zn - za), v0)
		zc = zn
		j += 1


## the part of one plate between two slices (so the plate bends with the hull)
func _plate_piece(kit: MeshKit, a: int, b: int, s0: float, s1: float, z0: float, z1: float, j: int, g: float,
		ua: float, ub: float, v0: float) -> void:
	var w0 := _face_at(a, b, 0.0, z0, j).w
	var w1 := _face_at(a, b, 0.0, z1, j).w
	if w0 < 2.0 * g + 0.4 and w1 < 2.0 * g + 0.4:
		return
	var i00 := clampf(s0 + g / maxf(w0, 0.01), 0.0, 1.0)
	var i01 := clampf(s1 - g / maxf(w0, 0.01), 0.0, 1.0)
	var i10 := clampf(s0 + g / maxf(w1, 0.01), 0.0, 1.0)
	var i11 := clampf(s1 - g / maxf(w1, 0.01), 0.0, 1.0)
	i01 = maxf(i01, i00)
	i11 = maxf(i11, i10)
	var p0 := _face_at(a, b, i00, z0, j)
	var p1 := _face_at(a, b, i01, z0, j)
	var p2 := _face_at(a, b, i11, z1, j)
	var p3 := _face_at(a, b, i10, z1, j)
	var q0 := Vector3(p0.x, p0.y, p0.z)
	var q1 := Vector3(p1.x, p1.y, p1.z)
	var q2 := Vector3(p2.x, p2.y, p2.z)
	var q3 := Vector3(p3.x, p3.y, p3.z)
	var e := q1 - q0
	if e.length_squared() < 1e-4:
		e = q2 - q3
	var n := e.cross(q3 - q0)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	var nf := _face_normal(a, b, j)                 # make sure it faces out of the hull
	if n.dot(nf) < 0.0:
		n = -n
	kit.quad(q0, q1, q2, q3, n, Vector2(ua, v0 + i00 * w0), Vector2(ua, v0 + i01 * w0),
		Vector2(ub, v0 + i11 * w1), Vector2(ub, v0 + i10 * w1))


## the flat ends of the hull: the stern plate (the engines stand on it) and the tiny tip of the bow
func _hull_caps(kit: MeshKit) -> void:
	_cap(kit, 0)
	_cap(kit, 1)


func _cap(kit: MeshKit, e: int) -> void:
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(150, 154, 162)
	var j := 0 if e == 0 else _zs.size() - 1
	var c := Vector2.ZERO
	for i in 12:
		c += _sec[j][i] / 12.0
	var n := Vector3(0, 0, -1 if e == 0 else 1)
	for i in 12:
		var p: Vector2 = _sec[j][i]
		var p2: Vector2 = _sec[j][(i + 1) % 12]
		kit.tri(Vector3(c.x, c.y, _zs[j]), Vector3(p.x, p.y, _zs[j]), Vector3(p2.x, p2.y, _zs[j]), n, n, n,
			c, p, p2)
	kit.kind = 0.0


## A picture laid on face f, just above it: z0..z1 along the ship, s0..s1 across the face (windows).
func face_decal(kit: MeshKit, f: int, z0: float, z1: float, s0: float, s1: float) -> void:
	var a := f
	var b := (f + 1) % 12
	var j := 0
	while j < _zs.size() - 2 and _zs[j + 1] <= z0:
		j += 1
	var zc := z0
	kit.seed = G.hf(f * 3.1 + z0 * 0.01)
	while zc < z1 - 0.001 and j < _zs.size() - 1:
		var zn := minf(z1, _zs[j + 1])
		var n := _face_normal(a, b, j)
		var p0 := _face_at(a, b, s0, zc, j)
		var p1 := _face_at(a, b, s1, zc, j)
		var p2 := _face_at(a, b, s1, zn, j)
		var p3 := _face_at(a, b, s0, zn, j)
		var d := 0.35
		var h0 := (s1 - s0) * p0.w
		var h1 := (s1 - s0) * p3.w
		kit.quad(Vector3(p0.x, p0.y, p0.z) + n * d, Vector3(p1.x, p1.y, p1.z) + n * d,
			Vector3(p2.x, p2.y, p2.z) + n * d, Vector3(p3.x, p3.y, p3.z) + n * d, n,
			Vector2(zc - z0, h0), Vector2(zc - z0, 0), Vector2(zn - z0, 0), Vector2(zn - z0, h1))
		zc = zn
		j += 1


# ---------------------------------------------------------------- the command tower (towards the stern)
func command_tower(kit: MeshKit) -> void:
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(205, 210, 220)
	kit.frustum(40, -432, -350, -73, 28, -424, -362, -132, 512)      # the main block: every side slopes in
	kit.paint(186, 191, 201)
	kit.frustum(31, -424, -362, -131, 23, -418, -370, -149, 512)     # the bridge deck on top
	kit.kind = 0.0
	kit.use("window")
	kit.tint = Color(1, 1, 1)
	_frustum_band(kit, 31, -424, -362, -131, 23, -418, -370, -149, 0.15, 0.85)
	_frustum_band(kit, 40, -432, -350, -73, 28, -424, -362, -132, 0.55, 0.75)
	kit.use("hull")
	kit.kind = 3.0
	kit.paint(170, 176, 188)
	kit.push()                                    # antenna masts (rotate_x turns the +z cylinder upright)
	kit.translate(-14, -149, -404)
	kit.rotate_x(PI / 2)
	kit.cyl(2.6, 1.0, 78, 8, 20)
	kit.pop()
	kit.push()
	kit.translate(12, -149, -386)
	kit.rotate_x(PI / 2)
	kit.cyl(2.0, 0.8, 52, 8, 20)
	kit.pop()
	kit.push()                                    # a sensor dish leaning back
	kit.translate(10, -158, -410)
	kit.rotate_x(-PI / 2 + 0.5)
	kit.cyl(2.5, 13, 7, 16, 24)
	kit.pop()
	kit.kind = 0.0


## a band of windows round the front and both sides of a frustum, from height fraction ta to tb
func _frustum_band(kit: MeshKit, bx: float, bz0: float, bz1: float, by: float, tw: float, tz0: float, tz1: float,
		ty: float, ta: float, tb: float) -> void:
	var xa := lerpf(bx, tw, ta)
	var xb := lerpf(bx, tw, tb)
	var ya := lerpf(by, ty, ta)
	var yb := lerpf(by, ty, tb)
	var fa := lerpf(bz1, tz1, ta)
	var fb := lerpf(bz1, tz1, tb)
	var ka := lerpf(bz0, tz0, ta)
	var kb := lerpf(bz0, tz0, tb)
	var inside := Vector3(0, (by + ty) * 0.5, (bz0 + bz1) * 0.5)
	_decal_quad(kit, Vector3(-xa, ya, fa), Vector3(xa, ya, fa), Vector3(xb, yb, fb), Vector3(-xb, yb, fb), inside)
	_decal_quad(kit, Vector3(xa, ya, fa), Vector3(xa, ya, ka), Vector3(xb, yb, kb), Vector3(xb, yb, fb), inside)
	_decal_quad(kit, Vector3(-xa, ya, ka), Vector3(-xa, ya, fa), Vector3(-xb, yb, fb), Vector3(-xb, yb, kb), inside)


func _decal_quad(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3) -> void:
	var n := (b - a).cross(d - a).normalized()
	if n.dot((a + c) * 0.5 - inside) < 0.0:
		n = -n
	var o := n * 0.3
	var lu := a.distance_to(b)
	var lv := a.distance_to(d)
	kit.seed = G.hf(a.x * 0.3 + a.z * 0.07)
	kit.quad(a + o, b + o, c + o, d + o, n, Vector2(0, lv), Vector2(lu, lv), Vector2(lu, 0), Vector2(0, 0))


# ---------------------------------------------------------------- the engines: one big one, two smaller ones
func engines(kit: MeshKit) -> void:
	for i in engines_t.size():
		var e: Array = engines_t[i]
		_engine_bell(kit, e[0], e[1], e[2], e[3], e[4], 40 if i == 0 else 28)


## A bell-shaped nozzle standing out of the stern plate: dark burnt metal outside, the glowing inside is the "engine"
## material. Six actuators round the outside steer it.
func _engine_bell(kit: MeshKit, x: float, y: float, r0: float, r1: float, length: float, seg: int) -> void:
	kit.push()
	kit.translate(x, y, stern_z())
	kit.rotate_y(PI)                              # from here on +z points backwards, out of the ship
	kit.use("hull")
	kit.kind = 3.0
	kit.paint(118, 122, 130)
	kit.cyl(r0 + 6, r0 + 4, 10, seg, 40, false)   # collar where the bell meets the hull
	kit.paint(70, 72, 80)
	var prof := PackedVector2Array()              # the outside of the bell: a curve, not a straight cone
	for k in 9:
		var t := k / 8.0
		prof.append(Vector2(lerpf(r0 + 3, r1 + 3, pow(t, 0.7)), t * length))
	kit.lathe(prof, seg, true)
	kit.push()                                    # the lip
	kit.translate(0, 0, length - 5)
	kit.paint(150, 154, 162)
	kit.cyl(r1 + 6, r1 + 6, 5, seg, 30, false)
	kit.ring(r1 + 0.5, r1 + 6, 5, seg, 1)
	kit.pop()
	kit.paint(150, 156, 166)
	kit.kind = 2.0
	for k in 6:                                   # actuators
		kit.push()
		kit.rotate_z(k * TAU / 6 + PI / 6)
		kit.translate(r0 + 10, 0, length * 0.32)
		kit.box(5, 5, length * 0.55, 24)
		kit.pop()
	kit.use("engine")
	kit.kind = 0.0
	var inner := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		inner.append(Vector2(lerpf(r0, r1, pow(t, 0.7)), t * length))
	kit.lathe(inner, seg, false)                  # inside of the bell (UV.y: 0 at the throat .. 1 at the exit)
	kit.kind = 9.0                                # (the engine shader lights kind 9 fully: the throat)
	kit.disc(r0, 1.0, seg, 1)                     # the throat
	kit.kind = 0.0
	kit.pop()


# ---------------------------------------------------------------- fittings on the hull
func hull_fittings(kit: MeshKit) -> void:
	var hh := hangar_size.x * 0.5 - 4.0
	var hl := hangar_size.y * 0.5 - 5.0
	for s in [-1, 1]:
		for z in hangar_z:                        # hangar doors on the flanks
			kit.use("hull")
			kit.kind = 2.0
			kit.paint(170, 176, 186)
			kit.push()
			kit.translate(s * (hp(3, z) + 0.5), hangar_y, z)
			kit.box(3, hangar_size.x, hangar_size.y, 48, MeshKit.FC_ALL - (MeshKit.FC_XN if s > 0 else MeshKit.FC_XP))
			kit.kind = 5.0
			kit.paint(150, 156, 166)
			kit.translate(s * 1.8, 0, 0)
			var x := 0.0
			var n := Vector3(s, 0, 0)
			kit.quad(Vector3(x, -hh, -hl), Vector3(x, -hh, hl), Vector3(x, hh, hl), Vector3(x, hh, -hl), n,
				Vector2(0, hh * 2), Vector2(hl * 2, hh * 2), Vector2(hl * 2, 0), Vector2(0, 0))
			kit.pop()
	if not ext_gun:
		return
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(120, 126, 136)
	for k in 7:                                   # cradles holding the gun in its channel
		kit.push()
		kit.translate(0, -48, -280 + k * 95)
		kit.box(34, 4, 12, 24, MeshKit.FC_ALL - MeshKit.FC_BOT)
		kit.pop()
	kit.kind = 0.0


# ---------------------------------------------------------------- window bands, name plates, domes
func window_bands(kit: MeshKit) -> void:
	kit.use("window")
	kit.tint = Color(1, 1, 1)
	for w in window_z:
		face_decal(kit, 2, w[0], w[1], window_s.x, window_s.y)               # +x side: the face runs from the upper knuckle down
		face_decal(kit, 6, w[0], w[1], 1.0 - window_s.y, 1.0 - window_s.x)   # -x side: it runs upwards


func deck_domes(kit: MeshKit) -> void:
	kit.use("hull")
	kit.kind = 3.0
	for d in domes_t:
		var x: float = d[0]
		var z: float = d[1]
		var r: float = d[2]
		var y := hp(2, z)
		kit.push()
		kit.translate(x, y, z)
		kit.rotate_x(PI / 2)
		kit.paint(196, 202, 212)
		kit.cyl(r + 2.5, r + 2.5, 2.5, 20, 24)
		kit.pop()
		kit.push()
		kit.translate(x, y - 2.5, z)
		kit.paint(226, 230, 238)
		kit.dome(r, 20)
		kit.pop()
	kit.kind = 0.0


## thin light strips along the sides and the gun channel (the "glowstrip" shader runs pulses along them)
func light_lines(kit: MeshKit) -> void:
	kit.use("strip")
	kit.auto_seed = false
	var z0 := strip_z.x
	var z1 := strip_z.y
	for s in [-1, 1]:
		for y in strip_y:
			kit.kind = 1.0 if y < 0 else -1.0             # UV2.y = which way the pulses run
			var x: float = s * (hp(3, z0) + 0.4)
			kit.quad(Vector3(x, y - 0.6, z0), Vector3(x, y - 0.6, z1), Vector3(x, y + 0.6, z1), Vector3(x, y + 0.6, z0),
				Vector3(s, 0, 0), Vector2(z0, 0), Vector2(z1, 0), Vector2(z1, 1), Vector2(z0, 1))
		if not ext_gun:
			continue
		kit.kind = 1.0
		kit.quad(Vector3(s * 18 - 0.6, -46.5, -330), Vector3(s * 18 + 0.6, -46.5, -330), Vector3(s * 18 + 0.6, -46.5, 200),
			Vector3(s * 18 - 0.6, -46.5, 200), Vector3(0, -1, 0), Vector2(-330, 0), Vector2(-330, 1), Vector2(200, 1), Vector2(200, 0))
	kit.auto_seed = true
	kit.kind = 0.0


# ---------------------------------------------------------------- mounts for the guns, turrets and missile pods
func turret_mounts(kit: MeshKit) -> void:
	kit.use("hull")
	kit.kind = 2.0
	for t in war.turrets:
		var p := Vector3(t.pos.x, -t.pos.y, t.pos.z)          # back to sketch space
		var n := Vector3(t.n.x, -t.n.y, t.n.z)
		kit.paint(150, 156, 168)
		kit.push()
		kit.translate(p.x - n.x * 4, p.y - n.y * 4, p.z - n.z * 4)      # a low plinth, sunk into the hull
		if absf(n.x) > 0.5:
			kit.box(12, 22, 22, 24)
		else:
			kit.box(22, 12, 22, 24)
		kit.pop()
		kit.paint(175, 182, 194)
		kit.push()                                # the ring the turret turns on
		kit.translate(p.x, p.y, p.z)
		kit.rotate_y(atan2(n.x, n.z))
		kit.rotate_x(-asin(clampf(n.y, -1, 1)))
		kit.cyl(2.3 * t.s, 1.9 * t.s, 0.9 * t.s, 14, 24)
		kit.pop()
	kit.kind = 0.0


func weapon_mounts(kit: MeshKit) -> void:
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(150, 156, 168)
	for b in war.batteries:
		if b.kind != 1:
			continue
		if b.n.y > 0.5:                           # a deck turret (the destroyers'): a round barbette
			kit.push()
			kit.translate(b.pos.x, -b.pos.y + 3.0, b.pos.z)
			kit.rotate_x(PI / 2)
			kit.paint(160, 166, 178)
			kit.cyl(b.s * 2.3, b.s * 2.1, b.s * 1.1 + 3.0, 32, 40)
			kit.pop()
			continue
		kit.push()                                # the base a broadside turret stands on, bolted to the side
		kit.translate(b.pos.x - b.n.x * 2, -b.pos.y, b.pos.z)
		kit.box(12, 30, 36, 24, MeshKit.FC_ALL - (MeshKit.FC_XN if b.n.x > 0 else MeshKit.FC_XP))
		kit.pop()
	for b in war.batteries:                       # where the bow rail tubes leave the hull: a heavy collar
		if b.kind != 0:
			continue
		if not ext_gun:                            # the flagship's guns are inside the hull
			continue
		kit.push()
		kit.translate(b.pos.x, -b.pos.y, rail_collar_z)
		kit.paint(140, 146, 158)
		kit.cyl(11, 10, 14, 18, 24)
		kit.pop()
	for p in war.pods:
		_pod_frame(kit, p)
	kit.kind = 0.0


## the floor full of launch tubes you see when a pod's doors are open, and a thin frame round the opening
func _pod_frame(kit: MeshKit, p) -> void:
	var pos := Vector3(p.pos.x, -p.pos.y, p.pos.z)              # sketch space
	var n := Vector3(p.n.x, -p.n.y, p.n.z)
	var a := Vector3(p.a.x, -p.a.y, p.a.z)
	var b := Vector3(p.b.x, -p.b.y, p.b.z)
	kit.use("hull")
	kit.kind = 4.0
	kit.paint(235, 238, 246)
	var c0: Vector3 = pos - a * p.wa * 0.5 - b * p.wb * 0.5 + n * 0.25
	var c1: Vector3 = pos + a * p.wa * 0.5 - b * p.wb * 0.5 + n * 0.25
	var c2: Vector3 = pos + a * p.wa * 0.5 + b * p.wb * 0.5 + n * 0.25
	var c3: Vector3 = pos - a * p.wa * 0.5 + b * p.wb * 0.5 + n * 0.25
	kit.quad(c0, c1, c2, c3, n, Vector2(0, 0), Vector2(p.wa, 0), Vector2(p.wa, p.wb), Vector2(0, p.wb))
	kit.kind = 2.0
	kit.paint(132, 138, 148)
	for e in [-1, 1]:
		_frame_bar(kit, pos, n, b, a, e * (p.wb * 0.5 + 1.2), p.wa + 4.8, 2.4)
		_frame_bar(kit, pos, n, a, b, e * (p.wa * 0.5 + 1.2), p.wb, 2.4)


func _frame_bar(kit: MeshKit, pos: Vector3, n: Vector3, across: Vector3, along: Vector3, off: float, length: float, thick: float) -> void:
	kit.push()
	var c := pos + across * off + n * 0.5
	kit.translate(c.x, c.y, c.z)
	kit.box(absf(along.x) * length + absf(across.x) * thick + absf(n.x) * 1.2,
		absf(along.y) * length + absf(across.y) * thick + absf(n.y) * 1.2,
		absf(along.z) * length + absf(across.z) * thick + absf(n.z) * 1.2, 24)
	kit.pop()


# ---------------------------------------------------------------- small parts on the hull ("greebles")
func no_parts(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:     # sketch space
	keep_out.append([minf(x0, x1), maxf(x0, x1), minf(y0, y1), maxf(y0, y1), minf(z0, z1), maxf(z0, z1)])


func _clear_of(x: float, y: float, z: float, r: float) -> bool:
	for b in keep_out:
		if x > b[0] - r and x < b[1] + r and y > b[2] - r and y < b[3] + r and z > b[4] - r and z < b[5] + r:
			return false
	return true


func greebles(kit: MeshKit) -> void:
	kit.use("hull")
	kit.kind = 2.0
	for i in GREEBLES:
		var w := 4.0 + G.hf(i * 5.13) * 12.0
		var d := 4.0 + G.hf(i * 7.77) * 16.0
		var hh := 2.5 + G.hf(i * 11.3) * 7.0
		var s := -1 if G.hf(i * 1.37) < 0.5 else 1
		var z := greeble_z.x + G.hf(i * 2.71) * (greeble_z.y - greeble_z.x)
		var kind := i % 3
		var x := 0.0
		var y := 0.0
		if kind == 0:                             # on the deck, pointing up
			var dw := hp(1, z)
			var cw := maxf(hp(8, z), 0.0)
			var lo := cw + 6 + w / 2
			var hi := dw - 6 - w / 2
			if hi <= lo:
				continue
			x = s * lerpf(lo, hi, G.hf(i * 0.7))
			y = hp(2, z)
			if not _clear_of(x, y, z, maxf(w, d) / 2 + 3):
				continue
			kit.push()
			kit.translate(x, y, z)
		elif kind == 1:                           # on the sides, pointing out
			if z < greeble_side.x or z > greeble_side.y:
				continue
			y = lerpf(hp(4, z) + 8.0, hp(5, z) - 8.0, G.hf(i * 4.9))
			x = s * hp(3, z)
			if not _clear_of(x, y, z, maxf(hh, d) / 2 + 4):
				continue
			kit.push()
			kit.translate(x, y, z)
			kit.rotate_z(s * PI / 2)
		else:                                     # under the keel, pointing down
			var kw := hp(6, z)
			if kw < 14:
				continue
			x = s * lerpf(4, kw - 6, G.hf(i * 3.1))
			y = hp(7, z)
			if not _clear_of(x, y, z, maxf(w, d) / 2 + 3):
				continue
			kit.push()
			kit.translate(x, y, z)
			kit.rotate_x(PI)
		_greeble(kit, i, w, d, hh)
		kit.pop()
	kit.kind = 0.0


## one small part; its local -y axis points away from the hull, so the same code works on top, on the sides and under
func _greeble(kit: MeshKit, i: int, w: float, d: float, hh: float) -> void:
	var shape := int(G.hf(i * 9.1) * 6)
	var br := 165 + 55 * G.hf(i * 2.2)
	kit.paint(br, br + 5, br + 15)
	if shape <= 1:                                # plain block
		kit.translate(0, -hh / 2, 0)
		kit.box(w, hh, d, 24, MeshKit.FC_ALL - MeshKit.FC_BOT)
	elif shape == 2:                              # stepped block
		kit.push()
		kit.translate(0, -hh * 0.3, 0)
		kit.box(w, hh * 0.6, d, 24, MeshKit.FC_ALL - MeshKit.FC_BOT)
		kit.pop()
		kit.translate(w * 0.15, -hh * 0.8, 0)
		kit.box(w * 0.5, hh * 0.4, d * 0.6, 24, MeshKit.FC_ALL - MeshKit.FC_BOT)
	elif shape == 3:                              # vent stack
		kit.rotate_x(PI / 2)
		kit.cyl(w * 0.3, w * 0.25, hh * 1.2, 8, 16)
	elif shape == 4:                              # thin antenna
		kit.rotate_x(PI / 2)
		kit.cyl(0.7, 0.35, hh * 2 + 6, 5, 12, false)
	else:                                         # wedge
		kit.translate(0, -hh / 2, -d / 2)
		kit.taper(w, hh, w * 0.7, hh * 0.15, d, 24)


# ================================================================= the parts that move (each built once)

## the main gun: a long hollow tube of polished black metal with accelerator collars (the collars glow while it charges)
func build_main_gun(kit: MeshKit) -> void:
	kit.use("gun")
	kit.paint(255, 255, 255)
	kit.tube(20, 13, GUN_LEN, 40, 80)
	kit.use("gunring")
	kit.auto_seed = false
	for k in 10:                                  # accelerator collars: UV2.x = which one (the shader lights them in turn)
		kit.seed = k / 10.0
		kit.push()
		kit.translate(0, 0, 90 + k * 76)
		kit.paint(205, 210, 222)
		kit.cyl(22.5, 22.5, 9, 40, 80, false)
		kit.ring(20.2, 22.5, 0, 40, -1)
		kit.ring(20.2, 22.5, 9, 40, 1)
		kit.pop()
	kit.seed = 1.0
	kit.push()                                    # muzzle collar
	kit.translate(0, 0, GUN_LEN - 30)
	kit.paint(225, 230, 240)
	kit.cyl(25, 23.5, 24, 40, 80, false)
	kit.ring(20.2, 23.5, 24, 40, 1)
	kit.pop()
	kit.auto_seed = true
	kit.use("bore")                               # the bore's lining: it glows from the back while the gun charges
	kit.push()
	kit.translate(0, 0, 2)
	kit.cyl_in(12.8, 12.8, GUN_LEN - 4, 32, 80)
	kit.pop()


## a bow rail cannon: a black tube with three collars (built along +z from its back end)
func build_rail(kit: MeshKit) -> void:
	kit.use("gun")
	kit.paint(255, 255, 255)
	kit.tube(8, 5, 190, 24, 50)
	kit.use("hull")
	kit.kind = 3.0
	for k in 3:
		kit.push()
		kit.translate(0, 0, 110 + k * 26)
		kit.paint(210, 215, 226)
		kit.cyl(9.6, 9.6, 6, 24, 50, false)
		kit.ring(8, 9.6, 0, 24, -1)
		kit.ring(8, 9.6, 6, 24, 1)
		kit.pop()
	kit.kind = 0.0


## the head of a broadside battery (s = its size): an armoured block with a sloped cap
func build_battery_head(kit: MeshKit, s: float) -> void:
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(176, 182, 194)
	kit.box(2.4 * s, 1.8 * s, 2.6 * s, 30)
	kit.push()
	kit.translate(0, -0.45 * s, 1.3 * s)
	kit.taper(2.4 * s, 0.9 * s, 1.8 * s, 0.2 * s, 0.8 * s, 30)
	kit.pop()
	kit.kind = 0.0


func build_battery_barrel(kit: MeshKit, s: float) -> void:
	kit.use("gun")
	kit.paint(255, 255, 255)
	kit.tube(0.32 * s, 0.2 * s, 6.6 * s, 16, 40)


## a point-defence turret head (size 1): a block with twin barrels, pointing along +z
func build_turret_head(kit: MeshKit) -> void:
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(175, 182, 194)
	kit.push()
	kit.translate(0, 0, 0.4)
	kit.box(1.8, 1.5, 2.0, 20)
	for k in [-1, 1]:
		kit.push()
		kit.translate(k * 0.55, 0, 2.0)
		kit.box(0.38, 0.38, 3.0, 16)
		kit.pop()
	kit.pop()
	kit.kind = 0.0


## one blast door: part of the hull plating, so it uses the hull material (sizes in Godot axes)
func build_door(kit: MeshKit, size: Vector3, sd: float) -> void:
	kit.use("hull")
	kit.kind = 0.0
	kit.auto_seed = false
	kit.seed = sd
	kit.paint(196, 201, 211)
	kit.box(size.x, size.y, size.z, 512)
	kit.auto_seed = true
