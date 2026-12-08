extends RefCounted
## titan_build.gd - the Titan class laser destroyer (design sheet 05): 3 km long, twelve built in the Forge to ride
## under the Prometheus. Built at its real size (1 unit = 5 m), +z forward, in sketch space (+y down) like the other
## builders.
##   * a six-sided armoured hull; the bow splits into two square prongs, and the TITAN LANCE (its laser) fires down the
##     slot between them from an emitter in the hull's front face
##   * the saddle on its back that the Prometheus' clamps hold it by, a small bridge behind it
##   * three engines; the livery band round the hull ahead of the prongs is each ship's own colour (the hull shader's
##     accent band, set per ship)
##   * four swept fins in an X, built as a separate mesh (fin()), so each can slide out of its slot along the hull's
##     corner: in their slots while the ship is clamped, out once it has dropped clear
## A distance along the ship in km from its stern, x, is z = (x - 1.6) * 200.

const MeshKit = preload("res://scripts/mesh_kit.gd")
const BayBuild = preload("res://scripts/bay_build.gd")

const KM := 200.0
const LENGTH := 600.0
const FIN_ANGLES := [0.834, 2.308, -0.927, -2.214]   # where the hull's corners are (front view, from +x, y up)
const FIN_ROOT := 52.0                               # how far out from the middle a fin's root sits
const FIN_OUT := 84.0                                # how far a fin slides out
const BAND := Vector2(88.0, 104.0)                   # the livery band (z)
const NAMES := [["KRONOS", Color(0.91, 0.45, 0.16)], ["RHEA", Color(0.88, 0.44, 0.6)], ["HYPERION", Color(0.95, 0.79, 0.3)],
	["THEIA", Color(0.5, 0.83, 1.0)], ["OCEANUS", Color(0.23, 0.56, 0.94)], ["TETHYS", Color(0.34, 0.8, 0.95)],
	["COEUS", Color(0.73, 0.42, 0.85)], ["PHOEBE", Color(0.85, 0.87, 0.89)], ["CRIUS", Color(0.92, 0.34, 0.34)],
	["IAPETUS", Color(0.79, 0.64, 0.42)], ["THEMIS", Color(0.44, 0.81, 0.59)], ["MNEMOSYNE", Color(0.65, 0.55, 0.98)]]


static func Z(x: float) -> float:
	return (x - 1.6) * KM


## a six-sided section (sketch space): top y and half-width, middle y and half-width, bottom y and half-width (km, up +)
static func _hex(t: float, tw: float, m: float, mw: float, b: float, bw: float) -> Array:
	return [Vector2(tw * KM, -t * KM), Vector2(mw * KM, -m * KM), Vector2(bw * KM, -b * KM), Vector2(-bw * KM, -b * KM),
		Vector2(-mw * KM, -m * KM), Vector2(-tw * KM, -t * KM)]


## join a list of [z, section] into a skin of plates (the hull shader paints them)
static func _loft(kit: MeshKit, secs: Array, tone: Color, plate: float = 46.0) -> void:
	kit.use("hull")
	var n: int = secs[0][1].size()
	var cen := Vector2.ZERO
	for p: Vector2 in secs[0][1]:
		cen += p / n
	for i in secs.size() - 1:
		var za: float = secs[i][0]
		var zb: float = secs[i + 1][0]
		var sa: Array = secs[i][1]
		var sb: Array = secs[i + 1][1]
		var pieces := maxi(1, roundi((zb - za) / plate))
		for e in n:
			var e2 := (e + 1) % n
			var edge: Vector2 = sa[e2] - sa[e]
			var nrm := Vector3(edge.y, -edge.x, 0).normalized()
			var mid: Vector2 = (sa[e] + sa[e2]) * 0.5
			if nrm.dot(Vector3(mid.x - cen.x, mid.y - cen.y, 0)) < 0.0:
				nrm = -nrm
			for k in pieces:
				var t0 := float(k) / pieces
				var t1 := float(k + 1) / pieces
				var p0: Vector2 = sa[e].lerp(sb[e], t0)
				var p1: Vector2 = sa[e2].lerp(sb[e2], t0)
				var p2: Vector2 = sa[e2].lerp(sb[e2], t1)
				var p3: Vector2 = sa[e].lerp(sb[e], t1)
				var z0 := lerpf(za, zb, t0)
				var z1 := lerpf(za, zb, t1)
				kit.seed = G.hf(e * 3.7 + i * 1.3 + k * 0.91 + za * 0.01)
				var v := 0.92 + 0.12 * G.hf(kit.seed * 7.0)
				kit.tint = Color(tone.r * v, tone.g * v, tone.b * v)
				kit.kind = 0.0
				var w := p0.distance_to(p1)
				kit.quad(Vector3(p0.x, p0.y, z0), Vector3(p1.x, p1.y, z0), Vector3(p2.x, p2.y, z1), Vector3(p3.x, p3.y, z1), nrm,
					Vector2(z0, 0), Vector2(z0, w), Vector2(z1, w), Vector2(z1, 0))


## a flat face across a section at z (a fan), facing along dz
static func _cap(kit: MeshKit, sec: Array, z: float, dz: float) -> void:
	var c := Vector2.ZERO
	for p: Vector2 in sec:
		c += p / sec.size()
	var n := Vector3(0, 0, dz)
	for i in sec.size():
		var p: Vector2 = sec[i]
		var q: Vector2 = sec[(i + 1) % sec.size()]
		kit.tri(Vector3(c.x, c.y, z), Vector3(p.x, p.y, z), Vector3(q.x, q.y, z), n, n, n, c, p, q)


## the hull without its fins
static func build(kit: MeshKit) -> void:
	var gun := Color(0.62, 0.66, 0.72)
	kit.auto_seed = false
	# the hull, stern to the fork
	_loft(kit, [[Z(0.3), _hex(0.19, 0.14, 0.0, 0.2, -0.19, 0.12)], [Z(0.62), _hex(0.22, 0.2, 0.0, 0.27, -0.24, 0.18)],
		[Z(1.95), _hex(0.22, 0.2, 0.0, 0.27, -0.24, 0.18)], [Z(2.12), _hex(0.16, 0.22, 0.01, 0.3, -0.13, 0.2)],
		[Z(2.25), _hex(0.15, 0.22, 0.01, 0.3, -0.12, 0.2)]], gun)
	kit.kind = 2.0
	kit.paint(120, 126, 136)
	_cap(kit, _hex(0.19, 0.14, 0.0, 0.2, -0.19, 0.12), Z(0.3), -1.0)
	_cap(kit, _hex(0.15, 0.22, 0.01, 0.3, -0.12, 0.2), Z(2.25), 1.0)
	# the two prongs of the bow
	for s in [-1.0, 1.0]:
		var pr := func(t: float, o: float, b: float) -> Array:
			var pts := [Vector2(0.1, -t), Vector2(o - 0.03, -t), Vector2(o, -(t + b) * 0.5), Vector2(o - 0.03, -b), Vector2(0.1, -b)]
			var out: Array = []
			for p: Vector2 in pts:
				out.append(Vector2(s * p.x * KM, p.y * KM))
			if s < 0:
				out.reverse()
			return out
		var secs := [[Z(2.1), pr.call(0.16, 0.3, -0.12)], [Z(2.94), pr.call(0.095, 0.23, -0.065)], [Z(3.0), pr.call(0.07, 0.17, -0.04)]]
		_loft(kit, secs, gun * 0.95, 40.0)
		kit.kind = 2.0
		kit.paint(110, 116, 126)
		_cap(kit, secs[2][1], Z(3.0), 1.0)
	# the emitter at the back of the slot: it glows while the lance charges
	kit.use("gunring")
	kit.seed = 1.0
	kit.paint(170, 180, 196)
	kit.push()
	kit.translate(0, -0.01 * KM, Z(2.25) + 0.5)
	kit.disc(0.07 * KM, 0.0, 24, 1)
	kit.pop()
	# the saddle the clamps hold, with the three sockets, and the bridge behind it
	kit.use("hull")
	kit.kind = 2.0
	kit.plated_box(Vector3(0, -0.275 * KM, (Z(0.95) + Z(1.75)) * 0.5), 0.28 * KM, 0.11 * KM, Z(1.75) - Z(0.95), Vector2(30, 8),
		Color(0.7, 0.72, 0.76), MeshKit.FC_ALL - MeshKit.FC_BOT)
	kit.plated_box(Vector3(0, -0.265 * KM, (Z(0.62) + Z(0.9)) * 0.5), 0.24 * KM, 0.09 * KM, Z(0.9) - Z(0.62), Vector2(20, 8),
		Color(0.93, 0.9, 0.82), MeshKit.FC_ALL - MeshKit.FC_BOT)
	kit.use("bayin")
	kit.kind = BayBuild.STRUCT
	kit.paint(24, 26, 30)
	for u in [1.1, 1.35, 1.6]:
		kit.quad(Vector3(-8, -0.331 * KM, Z(u) - 8), Vector3(8, -0.331 * KM, Z(u) - 8), Vector3(8, -0.331 * KM, Z(u) + 8),
			Vector3(-8, -0.331 * KM, Z(u) + 8), Vector3(0, -1, 0), Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	kit.kind = BayBuild.HAZARD
	kit.paint(205, 160, 40)
	for s in [-1.0, 1.0]:
		var x: float = s * (0.14 * KM + 0.3)
		kit.quad(Vector3(x, -0.235 * KM, Z(0.95)), Vector3(x, -0.235 * KM, Z(1.75)), Vector3(x, -0.25 * KM, Z(1.75)),
			Vector3(x, -0.25 * KM, Z(0.95)), Vector3(s, 0, 0), Vector2(0, 0), Vector2(160, 0), Vector2(160, 3), Vector2(0, 3))
	# the fin slots: dark lines along the corners the fins come out of
	kit.kind = BayBuild.STRUCT
	kit.paint(14, 15, 18)
	for a: float in FIN_ANGLES:
		var d := Vector2(cos(a), -sin(a))
		var r := _corner_r(a) + 0.6
		var p := d * r
		var side := Vector2(-d.y, d.x) * 2.2
		kit.quad(Vector3(p.x - side.x, p.y - side.y, Z(0.3) + 2), Vector3(p.x + side.x, p.y + side.y, Z(0.3) + 2),
			Vector3(p.x + side.x, p.y + side.y, Z(0.8)), Vector3(p.x - side.x, p.y - side.y, Z(0.8)), Vector3(d.x, d.y, 0),
			Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	# windows along both sides and on the bridge
	kit.use("window")
	kit.tint = Color(1, 1, 1)
	for s in [-1.0, 1.0]:
		var x: float = s * (0.235 * KM + 0.4)
		kit.seed = 0.3 + s * 0.1
		kit.quad(Vector3(x, -0.13 * KM, Z(0.7)), Vector3(x, -0.13 * KM, Z(1.9)), Vector3(x, -0.07 * KM, Z(1.9)),
			Vector3(x, -0.07 * KM, Z(0.7)), Vector3(s, -0.3, 0).normalized(), Vector2(0, 12), Vector2(240, 12), Vector2(240, 0), Vector2(0, 0))
	kit.quad(Vector3(-0.1 * KM, -0.3 * KM, Z(0.9) + 0.4), Vector3(0.1 * KM, -0.3 * KM, Z(0.9) + 0.4), Vector3(0.1 * KM, -0.24 * KM, Z(0.9) + 0.4),
		Vector3(-0.1 * KM, -0.24 * KM, Z(0.9) + 0.4), Vector3(0, 0, 1), Vector2(0, 12), Vector2(40, 12), Vector2(40, 0), Vector2(0, 0))
	# two turrets under the keel
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(160, 166, 176)
	for u in [1.25, 1.65]:
		kit.push()
		kit.translate(0, 0.25 * KM, Z(u))
		kit.box(0.14 * KM, 0.05 * KM, 0.16 * KM, 16)
		for s in [-1.0, 1.0]:
			kit.push()
			kit.translate(s * 5.0, 2.0, 0.17 * KM)
			kit.box(2.5, 2.5, 0.2 * KM, 16)
			kit.pop()
		kit.pop()
	# three engines
	for e in [[0.0, -0.13], [-0.1, 0.06], [0.1, 0.06]]:
		_bell(kit, e[0] * KM, e[1] * KM, 0.045 * KM, 0.058 * KM, Z(0.3) - Z(0.04))
	kit.kind = 0.0
	kit.auto_seed = true


static func _corner_r(a: float) -> float:
	return 0.297 * KM if sin(a) > 0.0 else 0.3 * KM


## an engine bell at (x, y) on the stern face, length l back from it
static func _bell(kit: MeshKit, x: float, y: float, r0: float, r1: float, l: float) -> void:
	kit.push()
	kit.translate(x, y, Z(0.3) - l)
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(96, 100, 108)
	kit.cyl(r1 + 1.5, r0 + 3.0, l, 20, 24, false)
	kit.use("engine")
	kit.kind = 0.0
	var inner := PackedVector2Array()
	for k in 7:
		var t := k / 6.0
		inner.append(Vector2(lerpf(r1, r0, pow(t, 0.7)), t * l))
	kit.lathe(inner, 20, false)
	kit.kind = 9.0
	kit.disc(r0, l - 1.0, 20, -1)
	kit.kind = 0.0
	kit.pop()


## One fin, in its own frame: x out from its root, z along the ship, y its thickness. Root chord from x 0.3 to 0.8 km
## along the ship, swept back to a shorter tip FIN_OUT further out, whose edge glows ember.
static func fin(kit: MeshKit) -> void:
	var r0 := Vector3(0, 0, Z(0.3))
	var r1 := Vector3(0, 0, Z(0.8))
	var t1 := Vector3(FIN_OUT, 0, Z(0.42))
	var t0 := Vector3(FIN_OUT, 0, Z(0.12))
	var th := 3.0
	kit.use("hull")
	kit.kind = 2.0
	kit.auto_seed = false
	kit.seed = 0.37
	kit.paint(98, 78, 84)
	for s in [-1.0, 1.0]:
		var o := Vector3(0, s * th, 0)
		var ot := Vector3(0, s * th * 0.6, 0)
		kit.quad(r0 + o, r1 + o, t1 + ot, t0 + ot, Vector3(0, s, 0), Vector2(r0.z, 0), Vector2(r1.z, 0), Vector2(t1.z, FIN_OUT), Vector2(t0.z, FIN_OUT))
	kit.paint(120, 96, 102)
	for e in [[r1, t1], [t0, r0]]:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var nn := (b - a).cross(Vector3(0, 1, 0)).normalized()
		if nn.dot(Vector3(0, 0, (a.z + b.z) * 0.5 - Z(0.45))) < 0.0:
			nn = -nn
		kit.quad(a + Vector3(0, -th, 0), b + Vector3(0, -th * 0.6, 0), b + Vector3(0, th * 0.6, 0), a + Vector3(0, th, 0), nn,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	kit.use("bayin")                                # the tip glows ember with the heat it sheds
	kit.kind = BayBuild.LAMP
	kit.tint = Color(1.0, 0.45, 0.14)
	kit.quad(t0 + Vector3(0.3, -th * 0.6, 0), t1 + Vector3(0.3, -th * 0.6, 0), t1 + Vector3(0.3, th * 0.6, 0), t0 + Vector3(0.3, th * 0.6, 0),
		Vector3(1, 0, 0), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	kit.kind = 0.0
	kit.auto_seed = true


## where a fin sits on the hull (ship space, Godot axes), out by f (0 in its slot .. 1 fully out)
static func fin_transform(i: int, f: float) -> Transform3D:
	var a: float = FIN_ANGLES[i]
	var x := Vector3(cos(a), sin(a), 0)
	var y := Vector3(-sin(a), cos(a), 0)
	var r := FIN_ROOT - FIN_OUT * (1.0 - clampf(f, 0.0, 1.0))
	return Transform3D(Basis(x, y, Vector3(0, 0, 1)), x * r)


## the materials a Titan is drawn with (shared by all twelve; each ship's colour is its own accent)
static func materials() -> Dictionary:
	var hull := ShaderMaterial.new()
	hull.shader = load("res://shaders/hull.gdshader")
	hull.set_shader_parameter("style", 1)
	hull.set_shader_parameter("paint", Color(0.42, 0.45, 0.5))
	hull.set_shader_parameter("band_z", Vector4(BAND.x, BAND.y, BAND.x, BAND.x))
	var win := ShaderMaterial.new()
	win.shader = load("res://shaders/windows.gdshader")
	var eng := ShaderMaterial.new()
	eng.shader = load("res://shaders/engine.gdshader")
	var ring := ShaderMaterial.new()
	ring.shader = load("res://shaders/gunring.gdshader")
	ring.set_shader_parameter("glow", Color(0.45, 0.72, 1.0))
	var room := ShaderMaterial.new()
	room.shader = load("res://shaders/bayroom.gdshader")
	return {"hull": hull, "window": win, "engine": eng, "gunring": ring, "bayin": room}


## the hull mesh and the fin mesh (built once)
static func meshes(mats: Dictionary) -> Array:
	var kit := MeshKit.new()
	build(kit)
	var hull := kit.commit(mats)
	var fk := MeshKit.new()
	fin(fk)
	return [hull, fk.commit(mats)]


## one Titan: its hull and four fins (children 1..4), fins out by f; i picks its name and colour
static func make(ms: Array, i: int, f: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Titan%02d" % (i + 1)
	var mi := MeshInstance3D.new()
	mi.mesh = ms[0]
	var c: Color = NAMES[i % NAMES.size()][1]
	mi.set_instance_shader_parameter("accent", Vector4(c.r, c.g, c.b, 0.95))
	root.add_child(mi)
	for k in 4:
		var fm := MeshInstance3D.new()
		fm.mesh = ms[1]
		fm.transform = fin_transform(k, f)
		root.add_child(fm)
	return root


static func set_fins(node: Node3D, f: float) -> void:
	for k in 4:
		(node.get_child(k + 1) as Node3D).transform = fin_transform(k, f)
