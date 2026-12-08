extends Node3D
## tartarus.gd - TARTARUS, the aliens' world (design sheet 07), where the last mission is fought (G.tartarus).
## Everything here is grown, not built: dark violet-bronze facets and teal-green light.
##
##   3 BASTIONS ..... on the inner orbit: an 8 km spire with a PLASMA LANCE that reaches a capital ship 300 km out, and
##                    three SHIELD CRYSTALS round it - break all three and the spire can be hurt
##   2 HIVE YARDS ... on the outer orbit: eight pylons round a CORE; they print new destroyers in light every half
##                    minute until the core is destroyed
##   THE HIVE THRONE  50 km, over the north pole: four SHIELD SPIRES feed its shield (they cannot be hurt while a
##                    Bastion still stands), two BEAM HORNS sweep their beams across our fleet, and when the spires
##                    and the horns are gone THE EYE opens: only PYRPHOROS can kill it
## Parts are hit by gun rounds, missiles and warheads (combat.gd asks hit()) and by the great beams (lance_hit()).
## The Titans go for them too.

const MeshKit = preload("res://scripts/mesh_kit.gd")
const AB = preload("res://scripts/alien_build.gd")

const CENTRE := Vector3(200000, 0, 150000)      # where the fleet jumps in (world)
const LANCE_RANGE := 60000.0
const GREEN := Color8(110, 255, 190)

var built := false
var active := false                             # the last mission is on: the parts fight
var root: Node3D
var parts: Array = []                           # Part
var beams: Array = []                           # [from, to, frames left, width]
var sweeps: Array = []                          # a horn's sweep: [part, a, b, frame, frames]
var mat: ShaderMaterial
var _t := 0


class Part:
	var kind := ""                              # crystal, bastion, pylon, core, spire, horn, eye, throne
	var name := ""
	var pos := Vector3.ZERO
	var r := 400.0                              # how close a hit must be
	var hp := 100.0
	var max_hp := 100.0
	var alive := true
	var group := 0                              # which Bastion / Hive Yard
	var needs: Array = []                       # parts that must be gone before this one can be hurt
	var node: Node3D
	var cool := 0
	var flash := 0.0

	func open() -> bool:
		for n in needs:
			if n.alive:
				return false
		return true


func w(p: Vector3) -> Vector3:
	return CENTRE + p


func build() -> void:
	if built:
		return
	built = true
	mat = (G.fleet.mat_alien as ShaderMaterial).duplicate()     # darker than the ships: old, grown metal
	mat.set_shader_parameter("base", Color(0.15, 0.12, 0.19))
	mat.set_shader_parameter("base2", Color(0.25, 0.15, 0.29))
	mat.set_shader_parameter("trim", Color(0.33, 0.27, 0.36))
	root = Node3D.new()
	root.name = "Tartarus"
	add_child(root)
	root.visible = false
	_bastions()
	_hive_yards()
	_throne()


func reset() -> void:
	active = false
	if G.space.alien_world:
		G.space.set_world(false)
	if not built:
		return
	root.visible = false
	beams.clear()
	sweeps.clear()
	for p in parts:
		p.alive = true
		p.hp = p.max_hp
		p.flash = 0.0
		if p.node != null:
			p.node.visible = true


## the last mission: the planet turns into Tartarus and its defences appear (they fight once `active` is set)
func show_world(on: bool) -> void:
	build()
	root.visible = on
	G.space.set_world(on)


# ---------------------------------------------------------------- the pieces
## a faceted spire: a tall six-sided column narrowing to a point (sketch space, +y down), with glowing seams
static func spire(kit: MeshKit, x: float, y: float, z: float, h: float, r: float) -> void:
	kit.push()
	kit.translate(x, y, z)
	kit.rotate_x(PI / 2)                        # the loft runs along z: stand it up (sketch -y is up)
	var lsecs: Array = []
	for k in 5:
		var t := k / 4.0
		var rr := r * (1.0 - t * 0.82)
		lsecs.append([h * t, AB.hexs(rr, rr, rr * 0.55, rr * 0.55)])
	kit.kind = 0.0
	AB.loft(kit, lsecs)
	kit.pop()
	AB.crystal(kit, x, y - h - r * 0.4, z, r * 0.3, r * 0.6)
	kit.kind = 0.0


func _part(kind: String, name: String, pos: Vector3, r: float, hp: float, group: int, node: Node3D) -> Part:
	var p := Part.new()
	p.kind = kind
	p.name = name
	p.pos = w(pos)
	p.r = r
	p.hp = hp
	p.max_hp = hp
	p.group = group
	p.node = node
	parts.append(p)
	return p


func _mesh(kit: MeshKit, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = kit.commit({"a": mat})
	mi.position = w(at)
	mi.visibility_range_end = 400000.0
	root.add_child(mi)
	return mi


func _bastions() -> void:
	var where := [Vector3(18000, 0, -12000), Vector3(24000, 2500, 0), Vector3(18000, -1500, 12000)]
	for b in 3:
		var c: Vector3 = where[b]
		var kit := MeshKit.new()
		kit.use("a")
		spire(kit, 0, 0, 0, 1600, 380)                   # the spire, 8 km
		for k in 6:                                      # its docking skirt round the foot
			var a := TAU * k / 6.0
			AB.block(kit, cos(a) * 380, 40, sin(a) * 380, 220, 60, 120)
		kit.kind = 1.0
		AB.crystal(kit, 0, -1660, 0, 60, 80)             # the lance's tip
		kit.kind = 0.0
		var sp := _part("bastion", "BASTION %s" % ["ALPHA", "BETA", "GAMMA"][b], c + Vector3(0, 800, 0), 700.0, 420.0, b, _mesh(kit, c))
		for k in 3:                                      # three shield crystals round it
			var a := TAU * k / 3.0 + 0.4
			var o := Vector3(cos(a) * 1100.0, 900.0 + k * 140.0, sin(a) * 1100.0)
			var ck := MeshKit.new()
			ck.use("a")
			ck.kind = 1.0
			AB.crystal(ck, 0, 0, 0, 90, 220)
			ck.kind = 0.0
			AB.block(ck, 0, 260, 0, 40, 120, 40)
			var cp := _part("crystal", "SHIELD CRYSTAL", c + o, 360.0, 120.0, b, _mesh(ck, c + o))
			sp.needs.append(cp)


func _hive_yards() -> void:
	var where := [Vector3(12000, -2000, -26000), Vector3(14000, 1800, 26000)]
	for y in 2:
		var c: Vector3 = where[y]
		var kit := MeshKit.new()
		kit.use("a")
		for k in 8:                                      # eight pylons round an oval
			var a := TAU * k / 8.0 + PI / 8.0
			spire(kit, cos(a) * 1800.0, 300, sin(a) * 700.0, 520, 70)
		var core := MeshKit.new()
		core.use("a")
		core.kind = 1.0
		AB.crystal(core, 0, 0, 0, 260, 380)
		core.kind = 0.0
		for k in 4:
			var a := TAU * k / 4.0
			AB.block(core, cos(a) * 300, 0, sin(a) * 300, 120, 80, 120)
		_mesh(kit, c)
		_part("core", "HIVE YARD %s CORE" % ["ONE", "TWO"][y], c + Vector3(0, -400, 0), 500.0, 520.0, y, _mesh(core, c + Vector3(0, -400, 0)))


func _throne() -> void:
	var c := Vector3(44000, -3400, 0)                  # (its eye low enough for the Prometheus to reach: she flies 30-40 km up at most)
	var kit := MeshKit.new()
	kit.use("a")
	AB.block(kit, 0, 0, 0, 3400, 600, 3400)            # the base, and a terrace on it
	AB.block(kit, 0, -500, 0, 2400, 400, 2400)
	spire(kit, 0, -650, 0, 7400, 1500)                  # the great central spire with the eye
	for k in 4:                                          # four buttress spires leaning on it
		var a := TAU * k / 4.0
		spire(kit, cos(a) * 1500.0, -600, sin(a) * 1500.0, 4200, 520)
	for k in 8:                                          # a skirt of blades round the base
		var a := TAU * k / 8.0 + PI / 8.0
		AB.block(kit, cos(a) * 1900.0, 100, sin(a) * 1900.0, 500, 900, 260)
	for k in 9:                                          # the crown of thorns
		var a := -PI + k * PI / 8.0
		spire(kit, cos(a) * 900, -6400 + sin(a) * 200, sin(a) * 900 * 0.3, 1400, 90)
	var throne := _part("throne", "THE HIVE THRONE", c + Vector3(0, 3000, 0), 2200.0, 1.0, 0, _mesh(kit, c))
	throne.alive = true
	var needs: Array = []
	for k in 4:                                          # four shield spires
		var a := TAU * k / 4.0 + PI / 4.0
		var o := Vector3(cos(a) * 2600.0, 0, sin(a) * 2600.0)
		var sk := MeshKit.new()
		sk.use("a")
		spire(sk, 0, 0, 0, 3600 if k % 2 == 0 else 5200, 260)
		var sp := _part("spire", "SHIELD SPIRE", c + o + Vector3(0, 1600, 0), 700.0, 260.0, 0, _mesh(sk, c + o))
		needs.append(sp)
	for s in [-1.0, 1.0]:                                # the two beam horns, out to the sides
		var hk := MeshKit.new()
		hk.use("a")
		AB.block(hk, 0, 0, s * 1500.0, 420, 300, 2200)
		AB.block(hk, 0, -260, s * 2500.0, 300, 520, 300)
		AB.crystal(hk, 0, -700, s * 2600.0, 160, 260)
		var hp := _part("horn", "BEAM HORN", c + Vector3(0, 4300, s * 2600.0), 700.0, 300.0, 0, _mesh(hk, c + Vector3(0, 3600, 0)))
		needs.append(hp)
	var ek := MeshKit.new()
	ek.use("a")
	ek.kind = 1.0
	AB.crystal(ek, 0, 0, 0, 420, 420)
	ek.kind = 0.0
	var eye := _part("eye", "THE EYE", c + Vector3(-560, 5600, 0), 800.0, 1200.0, 0, _mesh(ek, c + Vector3(-560, 5600, 0)))
	eye.needs = needs
	throne.needs = [eye]


# ---------------------------------------------------------------- in the fight
func bastions_left() -> int:
	return parts.filter(func(p): return p.kind == "bastion" and p.alive).size()


func yards_left() -> int:
	return parts.filter(func(p): return p.kind == "core" and p.alive).size()


func eye_alive() -> bool:
	for p in parts:
		if p.kind == "eye":
			return p.alive
	return false


## can this part be hurt now? (the Throne's spires only once the Bastions are silenced; the eye only by PYRPHOROS)
func vulnerable(p) -> bool:
	if not p.alive or p.kind == "throne" or not p.open():
		return false
	if p.kind == "spire" and bastions_left() > 0:
		return false
	return true


## can the guns pick this part? (G.fleet target ids at and below PART0)
func targetable(k: int) -> bool:
	if not active or k < 0 or k >= parts.size():
		return false
	var q = parts[k]
	return q.alive and q.kind != "throne" and (q.kind != "eye" or vulnerable(q))


## the part a round at w has run into (-1: none): its shield while it has one, otherwise the part itself
func inside(w: Vector3) -> int:
	for k in parts.size():
		var q = parts[k]
		if q.alive and q.kind != "throne" and q.pos.distance_to(w) < q.r:
			return k
	return -1


## a hit on part k (fleet.escort_strike / escort_damage): it only hurts if nothing guards the part
func strike(k: int, at: Vector3, dmg: float) -> void:
	var q = parts[k]
	if not q.alive:
		return
	var fx_on := at != Vector3.INF
	if vulnerable(q) and q.kind != "eye":
		_hurt(q, dmg, at if fx_on else q.pos, fx_on)
	elif fx_on and G.tick % 3 == 0:
		G.fx.blast(at, 120, 20, GREEN)              # the shield takes it


## a warhead goes off at `at`: every part close to it takes hull damage (if nothing guards it)
func blast(at: Vector3, reach: float, dmg: float) -> void:
	for q in parts:
		if q.alive and vulnerable(q) and q.kind != "eye":
			var d: float = at.distance_to(q.pos) - q.r
			if d < reach:
				_hurt(q, dmg * (1.0 - 0.5 * maxf(d, 0.0) / reach), q.pos, true)


## a great beam from a to b (combat.gd lances): PYRPHOROS (power above 1) can hurt the eye
func lance_hit(a: Vector3, b: Vector3, r: float, power: float, frame: int) -> void:
	if not active:
		return
	for q in parts:
		if not q.alive or q.kind == "throne":
			continue
		var c := Geometry3D.get_closest_point_to_segment(q.pos, a, b)
		if c.distance_to(q.pos) < q.r + r:
			if vulnerable(q) and (q.kind != "eye" or power > 1.5):
				_hurt(q, 1.5 * power, c, frame % 4 == 0)
			elif frame % 10 == 0:
				G.fx.blast(c, 300, 20, GREEN)


func _hurt(q, dmg: float, at: Vector3, show: bool) -> void:
	q.hp -= dmg
	q.flash = 1.0
	if show:
		G.fx.blast(at, 160 + q.r * 0.2, 24, Color8(255, 190, 120))
	if q.hp <= 0.0:
		q.alive = false
		G.fx.blast(q.pos, q.r * 3.0, 90, Color8(255, 235, 200))
		G.fx.blast(q.pos, q.r * 2.0, 70, GREEN)
		G.fx.shards(q.pos, 80, 6.0, 1.6)
		G.sfx.play_at("boom_l", q.pos, 6.0, 0.8)
		G.main.say(q.name + " destroyed")
		if q.node != null and q.kind != "bastion":
			q.node.visible = false
		if q.kind == "bastion":
			q.node.scale = Vector3(1, 0.35, 1)          # the spire breaks off
		if q.kind == "eye":
			for t in parts:
				if t.kind == "throne":
					t.alive = false


## the nearest part that can be hurt now, for the Titans and the bot (null: none)
func nearest(p: Vector3) -> Variant:
	var best = null
	var bd := 1e12
	for q in parts:
		if vulnerable(q) and q.kind != "eye":
			var d: float = q.pos.distance_to(p)
			if d < bd:
				bd = d
				best = q
	return best


func step() -> void:
	if built and root.visible:
		mat.set_shader_parameter("t", G.fleet.mat_alien.get_shader_parameter("t"))
	if not active:
		return
	_t += 1
	for q in parts:
		q.flash *= 0.92
	var f = G.fleet
	for q in parts:
		if not q.alive or G.no_enemies:            # (ENEMIES off: the defences stand quiet)
			continue
		if q.cool > 0:
			q.cool -= 1
			continue
		match q.kind:
			"bastion":                                 # the plasma lance: at the nearest capital ship in reach
				var tgt = _nearest_ship(q.pos, LANCE_RANGE)
				if tgt != null:
					var from: Vector3 = q.pos + Vector3(0, 900, 0)
					var at: Vector3 = tgt.beam_point(randf(), randf(), from)
					beams.append([from, at, 45, 1.0])
					tgt.shield_struck(at, 34.0 * f.dmg_mul)
					G.sfx.play_at("beam", from, 4.0, 0.8)
					q.cool = randi_range(520, 700)
			"core":                                    # print a destroyer in light
				if f.fleet_t >= 0:
					var p: Vector3 = q.pos + Vector3(randf_range(-1500, 1500), 300, randf_range(-500, 500))
					f.add_group([0], p, p + (w(Vector3(6000, 0, 0)) - p).normalized() * 6000.0, 0)
					beams.append([q.pos, p, 60, 2.5])
					G.main.say(q.name.replace(" CORE", "") + " has printed a new destroyer")
				q.cool = randi_range(2400, 3000)
			"horn":                                    # a sweep across our fleet
				var tgt = _nearest_ship(q.pos, LANCE_RANGE * 1.2)
				if tgt != null:
					var dir: Vector3 = (tgt.position - q.pos).normalized()
					var side := Vector3.UP.cross(dir).normalized()
					sweeps.append([q, tgt.position - side * 9000.0, tgt.position + side * 9000.0, 0, 150])
					G.sfx.play_at("beam", q.pos, 8.0, 0.6)
					if randi() % 3 == 0:
						G.dialog.say("choir", "We see you. We see all of you.")
					q.cool = randi_range(780, 980)
	for bi in range(beams.size() - 1, -1, -1):
		beams[bi][2] -= 1
		if beams[bi][2] <= 0:
			beams.remove_at(bi)
	for si in range(sweeps.size() - 1, -1, -1):
		var s: Array = sweeps[si]
		s[3] += 1
		var hpart = s[0]
		if s[3] > s[4] or not hpart.alive:
			sweeps.remove_at(si)
			continue
		var to: Vector3 = (s[1] as Vector3).lerp(s[2], float(s[3]) / s[4])
		for sh in _ships():
			var c := Geometry3D.get_closest_point_to_segment(sh.position, hpart.pos, to)
			if c.distance_to(sh.position) < 1200.0 * sh.ks and s[3] % 5 == 0:
				sh.shield_struck(c, 3.0 * f.dmg_mul)


func _ships() -> Array:
	var l: Array = []
	for s in G.ships:
		if s.present and s.alive and not s.wrecked:
			l.append(s)
	for a in G.support.allies:
		if a.present and a.alive:
			l.append(a)
	return l


func _nearest_ship(p: Vector3, reach: float) -> Variant:
	var best = null
	var bd := reach
	for s in _ships():
		var d: float = s.position.distance_to(p)
		if d < bd:
			bd = d
			best = s
	return best


func glow(fx) -> void:
	if not active:
		return
	for q in parts:
		if not q.alive:
			continue
		var k := 1.0 if vulnerable(q) else 0.5
		match q.kind:
			"crystal", "core":
				fx.spr(q.pos, q.r * 1.3, GREEN, 150 * k + 80 * q.flash, 2.4)
			"eye":
				var open: bool = vulnerable(q)
				fx.spr(q.pos, q.r * (2.8 if open else 1.2), GREEN if open else Color8(120, 160, 140), 220, 3.0)
				if open:
					fx.spr(q.pos, q.r, Color8(255, 255, 255), 255, 4.0)
			"bastion":
				fx.spr(q.pos + Vector3(0, 900, 0), 220, GREEN, 230, 3.0)
				for c in q.needs:                    # its shield: a faint dome while a crystal stands
					if c.alive:
						fx.spr(q.pos, 2600, GREEN, 30, 1.5)
						break
			"horn":
				fx.spr(q.pos, 300, GREEN, 200, 3.0)
			"spire":
				fx.spr(q.pos + Vector3(0, 1800, 0), 200, GREEN, 160 * k, 2.6)
	for b in beams:
		var k: float = clampf(b[2] / 10.0, 0.0, 1.0)
		fx.ribbon(b[0], b[1], 380.0 * b[3], GREEN, 120 * k, 2.4)
		fx.ribbon(b[0], b[1], 110.0 * b[3], Color8(230, 255, 245), 240 * k, 4.0)
		fx.spr(b[1], 500 * b[3], GREEN, 220 * k, 3.0)
	for s in sweeps:
		var to: Vector3 = (s[1] as Vector3).lerp(s[2], float(s[3]) / s[4])
		fx.ribbon(s[0].pos, to, 700.0, GREEN, 110, 2.4)
		fx.ribbon(s[0].pos, to, 200.0, Color8(230, 255, 245), 240, 4.0)
		fx.spr(to, 1200, GREEN, 200, 3.0)
