extends RefCounted
## alien_build.gd - the meshes of the alien ships: hard, faceted alien metal, not living shells.
##
## Every hull is a "loft": six-sided cross-sections (flat top, flat bottom, a sharp chine on each side) joined into
## flat faces, so the ships catch the light in planes and edges. On top of the hulls: armour slabs, a dorsal spine,
## forked bows, flat blade wings, boxy engine blocks with glowing exhaust slits, weapon emitters, shield-generator
## towers with a crystal at the top, hangar mouths. Every face gets its own seed, so the shader (alien.gdshader)
## paints each one as a separate panel.
##
## Numbers are in sketch space like the human ships (x sideways, +y DOWN, +z forward = the nose). MeshKit turns them
## into Godot space. UV2.y (kit.kind) tells the shader what a face is:
##   0 armour   1 glowing (exhausts, emitters, crystals, hangar lights)   2 dark recess (hangar mouths, vents)
##   3 trim (lighter metal: edges of slabs, emitter housings)
##
## The subsystems the bombers go for sit at fixed places; SUBSYS lists them per ship (sketch space, carrier in its
## 1400-unit build space): [kind, x, y, z]. kind: 0 shield generator, 1 plasma battery, 2 engines, 3 beam lance.

const MeshKit = preload("res://scripts/mesh_kit.gd")

const SUBSYS := {
	"destroyer": [[1, -172, 2, -215], [1, 172, 2, -215], [2, 0, 18, -300]],
	"battleship": [[0, 0, -150, -140], [0, 0, -150, 160], [1, -205, -42, -120], [1, 205, -42, -120],
		[1, -205, -42, 160], [1, 205, -42, 160], [2, 0, 0, -690]],
	"carrier": [[0, -140, -178, -380], [0, 140, -178, -380], [0, -140, -168, 150], [0, 140, -168, 150],
		[1, -360, -56, -200], [1, 360, -56, -200], [1, -360, -56, 120], [1, 360, -56, 120],
		[2, 0, 0, -760], [3, 0, -100, 790]],
}


# ================================================================= shape helpers
## a six-sided section: half width w at the chine (height my), height h, top half width tw, bottom half width bw
static func hexs(w: float, h: float, tw: float, bw: float, my: float = 0.0) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-tw, -h * 0.5), Vector2(tw, -h * 0.5), Vector2(w, my), Vector2(bw, h * 0.5),
		Vector2(-bw, h * 0.5), Vector2(-w, my)])


## joins sections [z, points, (offset)] into flat faces; the end sections are closed
static func loft(kit: MeshKit, secs: Array, caps: bool = true) -> void:
	var c := Vector3.ZERO
	for s in secs:
		var off: Vector2 = s[2] if s.size() > 2 else Vector2.ZERO
		c += Vector3(off.x, off.y, s[0])
	c /= secs.size()
	for i in secs.size() - 1:
		var a: Array = secs[i]
		var b: Array = secs[i + 1]
		var oa: Vector2 = a[2] if a.size() > 2 else Vector2.ZERO
		var ob: Vector2 = b[2] if b.size() > 2 else Vector2.ZERO
		var pa: PackedVector2Array = a[1]
		var pb: PackedVector2Array = b[1]
		var n := pa.size()
		var ci := Vector3(oa.x, oa.y, (a[0] + b[0]) * 0.5)
		for j in n:
			var k := (j + 1) % n
			kit.face_out(Vector3(pa[j].x + oa.x, pa[j].y + oa.y, a[0]), Vector3(pa[k].x + oa.x, pa[k].y + oa.y, a[0]),
				Vector3(pb[k].x + ob.x, pb[k].y + ob.y, b[0]), Vector3(pb[j].x + ob.x, pb[j].y + ob.y, b[0]), ci, 30.0)
	if caps:
		for e in [0, secs.size() - 1]:
			var s: Array = secs[e]
			var o: Vector2 = s[2] if s.size() > 2 else Vector2.ZERO
			var p: PackedVector2Array = s[1]
			var mid := Vector3(o.x, o.y, s[0])
			var inside := mid + Vector3(0, 0, 10.0 if e == 0 else -10.0)
			for j in p.size():
				var k := (j + 1) % p.size()
				kit.face_out(mid, Vector3(p[j].x + o.x, p[j].y + o.y, s[0]), Vector3(p[k].x + o.x, p[k].y + o.y, s[0]), mid,
					inside, 30.0)


## a flat plate (wing, fin) with thickness t: four corners (x, z) at height y
static func slab(kit: MeshKit, pts: Array, y: float, t: float) -> void:
	var top: Array = []
	var bot: Array = []
	var c := Vector3(0, y, 0)
	for p: Vector2 in pts:
		top.append(Vector3(p.x, y - t * 0.5, p.y))
		bot.append(Vector3(p.x, y + t * 0.5, p.y))
		c += Vector3(p.x, 0, p.y) / pts.size()
	kit.face_out(top[0], top[1], top[2], top[3], c, 30.0)
	kit.face_out(bot[0], bot[1], bot[2], bot[3], c, 30.0)
	var keep: float = kit.kind
	kit.kind = 3.0
	for i in 4:
		var j := (i + 1) % 4
		kit.face_out(top[i], top[j], bot[j], bot[i], c, 30.0)
	kit.kind = keep


## a flat upright blade (fin): four corners (y, z) at sideways position x, thickness t
static func vslab(kit: MeshKit, pts: Array, x: float, t: float) -> void:
	var l: Array = []
	var r: Array = []
	var c := Vector3(x, 0, 0)
	for p: Vector2 in pts:
		l.append(Vector3(x - t * 0.5, p.x, p.y))
		r.append(Vector3(x + t * 0.5, p.x, p.y))
		c += Vector3(0, p.x, p.y) / pts.size()
	kit.face_out(l[0], l[1], l[2], l[3], c, 30.0)
	kit.face_out(r[0], r[1], r[2], r[3], c, 30.0)
	var keep: float = kit.kind
	kit.kind = 3.0
	for i in 4:
		var j := (i + 1) % 4
		kit.face_out(l[i], l[j], r[j], r[i], c, 30.0)
	kit.kind = keep


## a box at (x, y, z) w x h x d with the given surface kind
static func block(kit: MeshKit, x: float, y: float, z: float, w: float, h: float, d: float, kd: float = 0.0) -> void:
	var keep: float = kit.kind
	kit.kind = kd
	kit.push()
	kit.translate(x, y, z)
	kit.box(w, h, d, 30.0)
	kit.pop()
	kit.kind = keep


## a double pyramid (a cut crystal) centred at (x, y, z): half sizes r across, hl along y
static func crystal(kit: MeshKit, x: float, y: float, z: float, r: float, hl: float) -> void:
	var keep: float = kit.kind
	kit.kind = 1.0
	var top := Vector3(x, y - hl, z)
	var bot := Vector3(x, y + hl, z)
	var ring: Array = []
	for i in 6:
		var a := TAU * i / 6.0
		ring.append(Vector3(x + cos(a) * r, y, z + sin(a) * r))
	var c := Vector3(x, y, z)
	for i in 6:
		var j := (i + 1) % 6
		kit.face_out(top, ring[i], ring[j], top, c, 20.0)
		kit.face_out(bot, ring[j], ring[i], bot, c, 20.0)
	kit.kind = keep


## an engine block: armoured housing w x h, length d, ending at z0 (its back), with a glowing exhaust face
static func engine(kit: MeshKit, x: float, y: float, z0: float, w: float, h: float, d: float) -> void:
	loft(kit, [[z0, hexs(w * 0.5, h, w * 0.32, w * 0.32), Vector2(x, y)],
		[z0 + d * 0.7, hexs(w * 0.56, h * 1.1, w * 0.36, w * 0.36), Vector2(x, y)],
		[z0 + d, hexs(w * 0.36, h * 0.7, w * 0.2, w * 0.2), Vector2(x, y)]])
	var keep: float = kit.kind
	kit.kind = 1.0                                   # the exhaust: glowing slits behind thin dark vanes
	kit.face_out(Vector3(x - w * 0.42, y - h * 0.4, z0 - 0.6), Vector3(x + w * 0.42, y - h * 0.4, z0 - 0.6),
		Vector3(x + w * 0.42, y + h * 0.4, z0 - 0.6), Vector3(x - w * 0.42, y + h * 0.4, z0 - 0.6), Vector3(x, y, z0 + 5.0), 20.0)
	kit.kind = 3.0
	for i in 3:
		var yy := y - h * 0.4 + h * 0.8 * (i + 1) / 4.0
		block(kit, x, yy, z0 - 1.5, w * 0.86, h * 0.05, 3.0, 3.0)
	kit.kind = keep


## a weapon emitter: a faceted housing pointing forward with a glowing tip
static func emitter(kit: MeshKit, x: float, y: float, z: float, s: float) -> void:
	var keep: float = kit.kind
	kit.kind = 3.0
	loft(kit, [[z - s * 2.0, hexs(s * 0.7, s * 1.0, s * 0.4, s * 0.4), Vector2(x, y)],
		[z + s * 0.8, hexs(s * 0.8, s * 1.1, s * 0.45, s * 0.45), Vector2(x, y)],
		[z + s * 1.8, hexs(s * 0.4, s * 0.5, s * 0.2, s * 0.2), Vector2(x, y)]])
	block(kit, x, y, z + s * 1.95, s * 0.5, s * 0.36, s * 0.3, 1.0)
	kit.kind = keep


## armour slabs laid along a strip of hull (x0..x1 at height y, z0..z1): raised plates with gaps between them
static func plates(kit: MeshKit, x0: float, x1: float, y: float, z0: float, z1: float, n: int, sd: float) -> void:
	var len := (z1 - z0) / n
	for i in n:
		var r := G.hf(sd + i * 1.37)
		var w := (x1 - x0) * (0.55 + 0.4 * r)
		var cx := (x0 + x1) * 0.5 + (x1 - x0) * (G.hf(sd + i * 2.11) - 0.5) * 0.3
		block(kit, cx, y - 1.5, z0 + len * (i + 0.5), w, 3.0, len * 0.82, 3.0 if r > 0.8 else 0.0)



## thin glowing lines along the side chines of a loft (point 2 and point 5 of each hexs section), from section a to b
static func chine_lights(kit: MeshKit, secs: Array, a: int, b: int) -> void:
	var keep: float = kit.kind
	kit.kind = 1.0
	for i in range(a, b):
		var s0: Array = secs[i]
		var s1: Array = secs[i + 1]
		var o0: Vector2 = s0[2] if s0.size() > 2 else Vector2.ZERO
		var o1: Vector2 = s1[2] if s1.size() > 2 else Vector2.ZERO
		for j in [2, 5]:
			var p0: Vector2 = s0[1][j] + o0
			var p1: Vector2 = s1[1][j] + o1
			var out := signf(p0.x - o0.x) * 0.8
			var w := 1.1
			kit.face_out(Vector3(p0.x + out, p0.y - w, s0[0]), Vector3(p1.x + out, p1.y - w, s1[0]),
				Vector3(p1.x + out, p1.y + w, s1[0]), Vector3(p0.x + out, p0.y + w, s0[0]),
				Vector3(o0.x, o0.y, (s0[0] + s1[0]) * 0.5), 20.0)
	kit.kind = keep


# ================================================================= the ships
## The destroyer: a 600-unit (3 km) dart with a forked bow, a dorsal spine, swept blade wings with weapon pods on
## the tips and two engine blocks.
static func destroyer(kit: MeshKit) -> void:
	kit.use("a")
	kit.kind = 0.0
	var secs := [[-292.0, hexs(30, 34, 16, 14)], [-262.0, hexs(56, 54, 30, 24)], [-120.0, hexs(66, 62, 36, 26)],
		[60.0, hexs(56, 54, 30, 22)], [180.0, hexs(38, 38, 18, 14)], [250.0, hexs(20, 20, 8, 6)]]
	loft(kit, secs)
	chine_lights(kit, secs, 1, 4)
	kit.frustum(14, -220, 150, -27, 4, -200, 120, -52)               # the dorsal spine
	kit.frustum(9, -180, 120, 25, 2, -150, 80, 52)                   # the keel blade
	for s in [-1.0, 1.0]:
		kit.push()                                                    # the forked bow: two prongs
		kit.translate(s * 22.0, 2.0, 215.0)
		kit.taper(16, 22, 3, 6, 125)
		kit.pop()
		slab(kit, [Vector2(s * 58, -30), Vector2(s * 66, -175), Vector2(s * 182, -268), Vector2(s * 176, -232)], 6.0, 6.0)
		emitter(kit, s * 172.0, 2.0, -230.0, 13.0)                   # weapon pods on the wing tips
		engine(kit, s * 46.0, 16.0, -300.0, 38.0, 30.0, 120.0)
		emitter(kit, s * 52.0, 0.0, 120.0, 9.0)                      # side emitters
		plates(kit, s * 34.0, s * 56.0, -27.0, -230.0, 40.0, 5, 3.0 + s)
	block(kit, 0, 2, 280, 16, 10, 36, 1.0)                           # the bow emitter between the prongs
	for i in 4:                                                       # sensor vanes on the spine
		block(kit, 0, -58, -150 + i * 70, 3, 10, 26, 3.0)


## The battleship: a 1200-unit (6 km) hull with a hammerhead prow, two outrigger hulls on pylons, two shield
## generator towers, plasma batteries along the outriggers and four engine blocks.
static func battleship(kit: MeshKit) -> void:
	kit.use("a")
	kit.kind = 0.0
	var secs := [[-600.0, hexs(70, 80, 40, 34)], [-540.0, hexs(110, 116, 60, 50)], [-200.0, hexs(128, 130, 70, 56)],
		[220.0, hexs(118, 120, 64, 50)], [430.0, hexs(86, 92, 44, 36)], [520.0, hexs(60, 64, 30, 24)]]
	loft(kit, secs)
	chine_lights(kit, secs, 1, 4)
	loft(kit, [[520.0, hexs(96, 40, 70, 60)], [600.0, hexs(106, 46, 80, 70)], [650.0, hexs(80, 30, 56, 50)]])
	kit.kind = 1.0                                                    # the prow's emitter slits
	for i in 5:
		block(kit, -64 + i * 32, 0, 651, 18, 8, 2, 1.0)
	kit.kind = 0.0
	kit.frustum(40, -460, 380, -64, 14, -420, 300, -92)               # dorsal ridge
	kit.frustum(30, -400, 300, 63, 10, -360, 240, 84)                 # ventral ridge
	for s in [-1.0, 1.0]:
		loft(kit, [[-430.0, hexs(24, 40, 12, 10), Vector2(s * 205, 0)], [-380.0, hexs(40, 60, 22, 18), Vector2(s * 205, 0)],
			[200.0, hexs(40, 60, 22, 18), Vector2(s * 205, 0)], [330.0, hexs(20, 30, 8, 8), Vector2(s * 205, 0)]])
		for z in [-300.0, -20.0, 220.0]:
			block(kit, s * 150.0, 0.0, z, 60.0, 22.0, 46.0, 3.0)          # pylons out to the outriggers
		for z in [-120.0, 160.0]:
			emitter(kit, s * 205.0, -42.0, z, 14.0)                    # plasma batteries on the outriggers
		for z in [-330.0, 60.0]:
			emitter(kit, s * 205.0, -40.0, z, 9.0)
		vslab(kit, [Vector2(-60, -560), Vector2(-150, -640), Vector2(-150, -600), Vector2(-60, -480)], s * 30.0, 6.0)
		vslab(kit, [Vector2(60, -560), Vector2(130, -640), Vector2(130, -605), Vector2(60, -490)], s * 26.0, 6.0)
		plates(kit, s * 70.0, s * 120.0, -60.0, -480.0, 380.0, 9, 7.0 + s)
		plates(kit, s * 20.0, s * 56.0, -64.0, -500.0, 400.0, 12, 17.0 + s)
		for t in [-1.0, 1.0]:
			engine(kit, s * 48.0, t * 38.0, -690.0, 54.0, 44.0, 120.0)
	for z in [-140.0, 160.0]:                                         # shield generator towers with their crystals
		kit.frustum(34, z - 34, z + 34, -92, 12, z - 12, z + 12, -128)
		crystal(kit, 0.0, -150.0, z, 16.0, 24.0)
	block(kit, 0, 66, 0, 80, 4, 150, 2.0)                             # the hangar under the keel (Shards)
	block(kit, 0, 64, 77, 84, 3, 4, 1.0)


## The carrier, built 1400 units long (shown 15 km): a broad armoured hull, two hangar wings on pylons with launch
## mouths at their bows, a raised spine that carries the beam lance over the bow, four shield-generator towers,
## plasma batteries on the wings and a bank of engines. The drive ring is a node of its own (carrier_ring()).
static func carrier(kit: MeshKit) -> void:
	kit.use("a")
	kit.kind = 0.0
	var secs := [[-680.0, hexs(150, 110, 80, 70)], [-600.0, hexs(220, 160, 120, 100)], [-250.0, hexs(260, 180, 140, 110)],
		[200.0, hexs(240, 170, 130, 100)], [430.0, hexs(180, 130, 90, 70)], [560.0, hexs(110, 90, 50, 40)],
		[620.0, hexs(56, 56, 24, 20)]]
	loft(kit, secs)
	chine_lights(kit, secs, 1, 5)
	kit.frustum(80, -560, 500, -86, 34, -520, 470, -118)              # the spine that carries the lance
	kit.frustum(70, -520, 380, 84, 30, -480, 330, 110)                # the keel
	kit.kind = 3.0                                                    # the lance: an eight-sided spar over the bow
	kit.push()
	kit.translate(0, -100, 380)
	kit.cyl(44, 28, 400, 8, 30.0)
	kit.pop()
	for i in 3:                                                       # three focusing prongs round its tip
		var a := PI * 0.5 + TAU * i / 3.0
		kit.push()
		kit.translate(cos(a) * 46.0, -100.0 + sin(a) * 46.0, 740.0)
		kit.taper(16, 16, 4, 4, 150)
		kit.pop()
	block(kit, 0, -100, 782, 40, 40, 8, 1.0)                          # the emitter ring at the tip
	kit.kind = 0.0
	for s in [-1.0, 1.0]:
		var o := Vector2(s * 360, 0)                                  # the hangar wings
		loft(kit, [[-400.0, hexs(56, 64, 36, 32), o], [-340.0, hexs(80, 92, 56, 50), o], [250.0, hexs(80, 92, 56, 50), o],
			[300.0, hexs(66, 74, 44, 38), o]])
		block(kit, s * 360.0, 0.0, 301.0, 110.0, 50.0, 3.0, 2.0)          # the launch mouth: dark, with lights round it
		block(kit, s * 360.0, -27.0, 302.0, 116.0, 4.0, 3.0, 1.0)
		block(kit, s * 360.0, 27.0, 302.0, 116.0, 4.0, 3.0, 1.0)
		for z in [-280.0, -40.0, 190.0]:
			block(kit, s * 270.0, 0.0, z, 70.0, 34.0, 60.0, 3.0)          # pylons
		for z in [-200.0, 120.0]:
			emitter(kit, s * 360.0, -56.0, z, 20.0)                      # big plasma batteries on the wings
		for z in [-320.0, -80.0, 220.0]:
			emitter(kit, s * 360.0, -54.0, z, 11.0)
		plates(kit, s * 330.0, s * 392.0, -46.0, -330.0, 240.0, 7, 11.0 + s)
		plates(kit, s * 90.0, s * 200.0, -90.0, -540.0, 380.0, 11, 21.0 + s)
		engine(kit, s * 360.0, 0.0, -460.0, 70.0, 60.0, 80.0)            # wing engines
		for z in [-380.0, 150.0]:                                      # shield generator towers with crystals
			kit.push()
			kit.translate(s * 140.0, 0, 0)
			kit.frustum(40, z - 40, z + 40, -88, 14, z - 14, z + 14, -150)
			kit.pop()
			crystal(kit, s * 140.0, -170.0, z, 20.0, 28.0)
		block(kit, s * 100.0, 92.0, -40.0, 70.0, 6.0, 300.0, 2.0)         # belly hangar bays
		block(kit, s * 100.0, 90.0, 112.0, 74.0, 4.0, 4.0, 1.0)
		vslab(kit, [Vector2(-90, -560), Vector2(-210, -700), Vector2(-210, -650), Vector2(-90, -470)], s * 60.0, 10.0)
	for x in [-110.0, 0.0, 110.0]:                                    # the main engines
		engine(kit, x, 0.0, -770.0, 90.0, 90.0, 110.0)


## the carrier's drive ring (a node of its own, it turns): 24 armoured segments and six glowing emitter crystals
static func carrier_ring(kit: MeshKit, crystals: MeshKit) -> void:
	kit.use("a")
	kit.kind = 0.0
	var rx := 300.0
	var ry := 210.0
	for j in 24:
		var a0 := TAU * j / 24.0 + 0.04
		var a1 := TAU * (j + 1) / 24.0 - 0.04
		var p0 := Vector2(cos(a0) * rx, sin(a0) * ry)
		var p1 := Vector2(cos(a1) * rx, sin(a1) * ry)
		var q0 := Vector2(cos(a0) * (rx + 34), sin(a0) * (ry + 30))
		var q1 := Vector2(cos(a1) * (rx + 34), sin(a1) * (ry + 30))
		loft(kit, [[-26.0, PackedVector2Array([p0, p1, q1, q0])], [26.0, PackedVector2Array([p0, p1, q1, q0])]])
	crystals.use("a")
	crystal(crystals, 0, 0, 0, 22.0, 34.0)


## The Shard, the alien fighter, built at its real size (14 m = 2.8 units): a faceted dart with two swept blades,
## twin emitter prongs and a glowing core. Built in metres, scaled down to units.
static func shard(kit: MeshKit) -> void:
	kit.use("a")
	kit.kind = 0.0
	kit.push()
	kit.scale3(0.2, 0.2, 0.2)
	loft(kit, [[-7.0, hexs(0.8, 1.0, 0.3, 0.3)], [-5.0, hexs(1.5, 1.6, 0.6, 0.5)], [2.0, hexs(1.2, 1.4, 0.5, 0.4)],
		[7.0, hexs(0.2, 0.3, 0.05, 0.05)]])
	for s in [-1.0, 1.0]:
		slab(kit, [Vector2(s * 1.1, 1.5), Vector2(s * 1.2, -2.8), Vector2(s * 6.2, -5.8), Vector2(s * 6.0, -4.4)], 0.2, 0.25)
		kit.push()
		kit.translate(s * 0.7, 0.2, 2.5)
		kit.taper(0.5, 0.5, 0.15, 0.15, 5.0)
		kit.pop()
		block(kit, s * 6.1, 0.2, -5.0, 0.3, 0.5, 1.6, 1.0)
	block(kit, 0, -0.75, -0.5, 0.45, 0.2, 4.0, 1.0)                    # the glowing core along the back
	block(kit, 0, 0, -7.05, 1.0, 0.7, 0.1, 1.0)                        # the engine
	kit.pop()
