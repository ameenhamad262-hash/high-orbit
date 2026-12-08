extends Node3D
## support.gd - the human support fleet. U (or typing "support") calls it: six Lance class destroyers and two
## Meridian class cruisers drop out of slipspace first, then the supercarrier ESV DAWNBREAKER arrives last with a
## flash that lights up the planet. The camera watches them come in; then the player takes command of the flagship
## (G.war). The escorts keep station round it and fight on their own: gun rounds, missile volleys, the destroyers'
## rail guns and the cruisers' main guns.
##
## Each escort is a copy of a model ship's parts (copied once, frozen, with their own materials): the cruisers of
## the Meridian herself (they are sister ships), the destroyers of a hidden destroyer (G.dd_proto). Every ship has its
## own name, hull number and livery colour.
## Class: Ally. Like the warships, an Ally can be targeted by the aliens: position, inside_shield(), shield_struck(),
## beam_point(), beam_burn().

const Warship = preload("res://scripts/warship.gd")

# class (0 Meridian class cruiser 5 km, 1 Lance class destroyer 2.6 km), name, hull number, station (world units, in
# the flagship's frame: +z ahead), jump frame, livery colour
const ALLIES := [
	[1, "DD LANCE", "21", Vector3(-1400, 250, 2400), 0, Color(0.66, 0.10, 0.07)],
	[1, "DD RAPIER", "22", Vector3(1400, -150, 2500), 12, Color(0.66, 0.10, 0.07)],
	[1, "DD SABRE", "23", Vector3(-2700, -100, 1200), 24, Color(0.72, 0.42, 0.06)],
	[1, "DD VALIANT", "24", Vector3(2800, 200, 1300), 36, Color(0.72, 0.42, 0.06)],
	[1, "DD TEMPEST", "25", Vector3(-800, 700, 3400), 48, Color(0.55, 0.12, 0.40)],
	[1, "DD HALBERD", "26", Vector3(900, -550, 3500), 60, Color(0.55, 0.12, 0.40)],
	[0, "ESV HALCYON", "12", Vector3(-2000, 80, -1100), 78, Color(0.80, 0.40, 0.10)],
	[0, "ESV ORISON", "15", Vector3(2050, 320, -900), 96, Color(0.10, 0.58, 0.48)],
]
const FLAG_JUMP := 150                      # frames after the call: the flagship arrives
const ARRIVE := 170                         # frames from dropping out to stopping at its station
const HANDOVER := 420                       # frames after the call: the player takes command

var called_t := -1                          # frames since the call (-1 = not called)
var face_to := Vector3.INF                  # the fleet arrives facing this point (INF: the alien fleet, or +x)
var with_prom := false                      # the Prometheus comes too (from mission 10, and in free play once she is
                                            # launched): she drops out last, and the player takes command of her
var prom_rest := Vector3.ZERO
var prom_start := Vector3.ZERO
const PROM_JUMP := 250                      # frames after the call: the Prometheus arrives
var allies: Array = []
var flag_rest := Vector3.ZERO
var flag_start := Vector3.ZERO
var flag_yaw := 0.0
var from_dir := Vector3(1, 0, 0)
var templates := {}                         # class -> the escorts' model: their model ship's parts, copied
var plume_mats: Array = []
var maps := {}                              # class -> {model ship's material: the escorts' copy}


class Ally:
	var kind: int                               # 0 cruiser, 1 destroyer
	var name: String
	var hull_no: String
	var src                                     # the model ship (its shape and where its guns are)
	var accent: Color
	var ks: float
	var slot: Vector3
	var jump_at: int
	var t := -1
	var present := false
	var alive := true
	var wrecked := false
	var position := Vector3.ZERO
	var start := Vector3.ZERO
	var rest := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var shield := 100.0
	var shield_down := 0
	var hull := 100.0
	var toughness := 0.6
	var firepower := 0.45
	var flash := 0.0
	var hits: Array = []
	var hit_next := 0
	var fire_t := 0
	var missile_t := 0
	var gun_t := 0
	var gun_charge := 0.0
	var since_gun := 999
	var boom_t := -1
	var fires: Array = []
	var node: Node3D
	var shield_mi: MeshInstance3D
	var shield_mat: ShaderMaterial
	var plume_nodes: Array = []
	var repair_at := Vector3.INF                # sent to mend a relay (stations.gd): it goes there instead

	var sh := Vector3(175, 165, 610)
	var sh_cy := 30.0
	const ARRIVE_T := 170

	func _init(row: Array, model) -> void:
		kind = row[0]
		name = row[1]
		hull_no = row[2]
		slot = row[3]
		jump_at = row[4]
		accent = row[5]
		src = model
		sh = model.sh
		sh_cy = model.sh_cy
		ks = 1.0
		toughness = 0.55 if kind == 0 else 0.7
		firepower = 0.5 if kind == 0 else 0.4
		fire_t = 60 + jump_at
		missile_t = 240 + jump_at * 3
		gun_t = 500 + jump_at * 5
		for i in 8:
			hits.append(Vector4(0, 1, 0, -100))

	func basis() -> Basis:
		return Basis(Vector3.UP, yaw)

	func lw(v: Vector3) -> Vector3:
		return position + basis() * (v * ks)

	func wl(w: Vector3) -> Vector3:
		return (basis().inverse() * (w - position)) / ks

	func forward() -> Vector3:
		return Vector3(sin(yaw), 0, cos(yaw))

	func inside_shield(w: Vector3) -> bool:
		if not present or not alive:
			return false
		var l := wl(w)
		var k := 1.0 if shield_up() else 0.7
		return pow(l.x / (sh.x * k), 2) + pow((l.y - sh_cy) / (sh.y * k), 2) + pow(l.z / (sh.z * k), 2) < 1.0

	func shield_up() -> bool:
		return shield > 0.0 and shield_down == 0

	func shield_struck(w: Vector3, dmg: float) -> void:
		if not alive:
			return
		dmg *= toughness
		if shield_up():
			var take := minf(shield, dmg)
			shield -= take
			ripple(w)
			G.fx.blast(w, 90 * ks + 30, 24, Color8(120, 200, 255))
			G.sfx.play_at("shield", w, 0.0, 0.9)
			if shield <= 0.0:
				shield_down = 360
				G.main.say(name + ": shield down")
				if dmg - take > 0.5:
					hull_hit(w, dmg - take)
		else:
			hull_hit(w, dmg)

	func ripple(w: Vector3) -> void:
		flash = 1.0
		var l := wl(w) - Vector3(0, sh_cy, 0)
		var u := Vector3(l.x / sh.x, l.y / sh.y, l.z / sh.z).normalized()
		hits[hit_next] = Vector4(u.x, u.y, u.z, G.tick / 60.0)
		hit_next = (hit_next + 1) % hits.size()

	func hull_hit(w: Vector3, dmg: float) -> void:
		var l: Vector3 = src.surface_local(wl(w))
		var at := lw(l)
		G.fx.blast(at, (70.0 + dmg * 10.0) * sqrt(ks), 30, Color8(255, 185, 110))
		G.fx.shards(at, 5, 2.5, sqrt(ks))
		G.sfx.play_at("boom_m", at, 0.0)
		if randf() < 0.5 and fires.size() < 16:
			var life := randi_range(600, 1200)
			fires.append([l, randf_range(14, 24), life, life, randf()])
		hull = maxf(0.0, hull - dmg)
		if hull <= 0.0:
			die()

	func beam_point(k: float, sd: float, from: Vector3) -> Vector3:
		if shield_up():
			var d := wl(from) - Vector3(0, sh_cy, 0)
			var u := Vector3(d.x / sh.x, d.y / sh.y, d.z / sh.z).normalized()
			return lw(Vector3(u.x * sh.x, sh_cy + u.y * sh.y, u.z * sh.z) * 0.98)
		var lf := wl(from)
		var side := signf(lf.x) if absf(lf.x) > 1.0 else 1.0
		var z := (lerpf(-0.6, 0.6, G.hf(sd)) + lerpf(-0.2, 0.2, k)) * sh.z * 0.8
		return lw(src.surface_local(Vector3(side * 500.0, 0.0, z)))

	func beam_burn(at: Vector3, frame: int) -> void:
		if not alive:
			return
		var dm: float = G.fleet.dmg_mul
		if shield_up():
			shield = maxf(0.0, shield - 0.85 * toughness * dm)
			if shield <= 0.0:
				shield_down = 360
			flash = maxf(flash, 0.6)
			if frame % 6 == 0:
				ripple(at)
			if frame % 10 == 0:
				G.fx.blast(at, 120 * sqrt(ks), 22, Color8(150, 255, 230))
			return
		if frame % 7 == 0:
			G.fx.blast(at, randf_range(90, 180) * sqrt(ks), 28, Color8(255, 190, 120))
			G.fx.shards(at, 3, 3.0, sqrt(ks))
		if frame % 30 == 0:
			G.sfx.play_at("boom_m", at, 1.0)
		hull = maxf(0.0, hull - 0.3 * toughness * dm)
		if hull <= 0.0:
			die()

	func die() -> void:
		alive = false
		boom_t = 0
		var big := 1.0 if kind == 0 else 0.55
		G.fx.blast(position, 1100 * big, 120, Color8(255, 235, 200))
		G.fx.blast(position, 600 * big, 90, Color8(150, 205, 255))
		G.fx.explode(position, int(160 * big), int(8 * big), 1.2, 700 * big, yaw, 0.6 * big)
		G.fx.shards(position, int(120 * big), 6.0, 1.6 * big)
		G.sfx.play_at("nuke" if kind == 0 else "boom_l", position, 4.0, 0.9)
		G.main.say(name + " has been destroyed")

	## follows its station next to the flagship and fights: rail guns, missiles, and (cruisers) the main gun
	func update(sup) -> void:
		if not present:
			if sup.called_t >= jump_at:
				present = true
				t = 0
				position = start
				node.visible = true
				node.reset_physics_interpolation()
				G.sfx.play_at("jump", start, 2.0 if kind == 0 else -2.0, 0.9 if kind == 0 else 1.15)
			return
		t += 1
		flash *= 0.9
		for i in range(fires.size() - 1, -1, -1):
			fires[i][2] -= 1
			if fires[i][2] <= 0:
				fires.remove_at(i)
		if not alive:
			if boom_t >= 0:
				boom_t += 1
			return
		if shield_down > 0:
			shield_down -= 1
		else:
			shield = minf(100.0, shield + 0.03)
		var flag = sup.lead()                    # the flagship the fleet keeps station on (the Prometheus once she leads)
		var sk: float = sup.slot_k()
		if t <= ARRIVE_T:                        # out of slipspace: fast at first, slowing down at its station
			var e := 1.0 - pow(1.0 - float(t) / ARRIVE_T, 3)
			var np := start.lerp(rest, e)
			vel = np - position
			position = np
		else:
			var goal: Vector3 = position
			var cap := 18.0
			var look := INF
			if flag.present and flag.alive:
				goal = flag.position + Basis(Vector3.UP, flag.yaw) * slot * sk
			if repair_at != Vector3.INF:             # mending a relay
				goal = repair_at
				cap = 22.0
			# the destroyers - the fastest ships in the fleet - go out ahead to meet an enemy coming at the flagship,
			# and stand off between it and her; the cruisers keep their station on her flanks
			elif kind == 1 and hull > 35.0 and flag.present and flag.alive:
				var ti: int = sup.nearest_alien(flag.position)
				if ti != -2:
					var tp: Vector3 = G.fleet.target_pos(ti)
					var dd: float = tp.distance_to(flag.position)
					if dd < 70000.0 and dd > 9000.0:
						var toward: Vector3 = (flag.position - tp).normalized()
						var side := Vector3(-toward.z, 0, toward.x)
						goal = tp + toward * (6500.0 + absf(slot.x) * 0.6) + side * slot.x * 0.9 + Vector3(0, slot.y, 0)
						cap = 24.0
						look = atan2(tp.x - position.x, tp.z - position.z)
			var want: Vector3 = (goal - position) * 0.02
			if want.length() > cap:
				want = want.normalized() * cap
			vel = vel.lerp(want, 0.05)
			position += vel
			var face: float = atan2(vel.x, vel.z) if vel.length() > 3.0 else (flag.yaw if flag.present else yaw)
			if look != INF and vel.length() < 6.0:
				face = look
			yaw = lerp_angle(yaw, face, 0.02)
		_fight(sup)

	func _fight(sup) -> void:
		if t < 120:
			return
		var ti: int = sup.nearest_alien(position)
		since_gun += 1
		if ti == -2:
			gun_charge = 0.0
			return
		var tp: Vector3 = G.fleet.target_pos(ti)
		if position.distance_to(tp) > 22000.0:
			return
		fire_t -= 1
		if fire_t <= 0:                          # a gun round from one of its turrets, at the target
			var guns: Array = src.batteries.filter(func(b): return b.kind == 1)
			var b = guns[randi() % guns.size()]
			var from := lw(b.pivot() + Vector3(0, 0, b.s * 5.0))
			var dir := (tp - from).normalized() + G.rand_dir() * 0.01
			G.combat.ally_rail(from, dir, firepower * 0.25)
			fire_t = randi_range(35, 60) if kind == 0 else randi_range(45, 70)
		missile_t -= 1
		if missile_t <= 0:                       # a volley of missiles out of its pods
			var n := 4 if kind == 0 else 3
			for i in n:
				var p = src.pods[randi() % (src.pods.size() - 1)]
				var from := lw(p.pos + p.n * 6.0)
				var dir: Vector3 = (basis() * (p.n + Vector3(randf_range(-0.2, 0.2), randf_range(-0.1, 0.1), randf_range(0.0, 0.4)))).normalized()
				G.combat.ally_missile(from, dir, firepower)
			missile_t = randi_range(300, 420)
		gun_t -= 1
		if kind == 0:                            # the cruisers' main gun: it charges, then fires
			if gun_t <= 100:
				gun_charge = clampf((100.0 - gun_t) / 100.0, 0.0, 1.0)
			if gun_t <= 0:
				var m := lw(src.muzzle_l)
				G.combat.ally_slug(m, (tp - m).normalized(), firepower)
				gun_charge = 0.0
				since_gun = 0
				gun_t = randi_range(800, 1100)
		elif gun_t <= 0:                         # the destroyers' twin rail guns
			for b in src.batteries:
				if b.kind == 0:
					var m := lw(b.muzzle())
					G.combat.ally_rail(m, (tp - m).normalized() + G.rand_dir() * 0.004, firepower * 1.2)
			since_gun = 0
			gun_t = randi_range(240, 360)


# ================================================================= building (once, at the start)
func build() -> void:
	templates[0] = _make_template(G.meridian)
	templates[1] = _make_template(G.dd_proto)
	var layers := [[Color(0.85, 0.92, 1.0), 2.2, 1.0], [Color(0.45, 0.62, 1.0), 0.9, 0.6], [Color(0.22, 0.32, 0.9), 0.35, 0.0]]
	for l in layers:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/plume.gdshader")
		m.set_shader_parameter("color", l[0])
		m.set_shader_parameter("intensity", l[1])
		m.set_shader_parameter("diamonds", l[2])
		plume_mats.append(m)


## an escort class's model: every visible part of its model ship (hull, gun, turrets, batteries, doors) copied once,
## with copies of its materials, so the escorts never show the model ship's damage or its lights going out
func _make_template(m) -> Node3D:
	var map := {}
	for src in [m.mat_hull, m.mat_window, m.mat_engine, m.mat_strip, m.mat_ring, m.mat_bore, m.mat_bayin, m.mat_field]:
		map[src] = src.duplicate()
	map[m.mat_engine].set_shader_parameter("thrust", 0.55)
	maps[m] = map
	var root := Node3D.new()
	_copy_into(m, m, root, map)
	return root


func _copy_into(m, src: Node, dst: Node3D, map: Dictionary) -> void:
	var skip: Array = [m.shield_mi]
	for pl in m.plumes:
		skip.append(pl[0])
	for c in src.get_children():
		if c in skip or c is Light3D or c is Label3D:
			continue
		if c is MultiMeshInstance3D:
			var src_mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = src_mm.mesh
			mm.instance_count = src_mm.instance_count
			for i in src_mm.instance_count:
				mm.set_instance_transform(i, src_mm.get_instance_transform(i))
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.transform = c.transform
			dst.add_child(n)
		elif c is MeshInstance3D:
			var n := MeshInstance3D.new()
			var mesh: Mesh = (c as MeshInstance3D).mesh
			n.mesh = mesh
			n.transform = c.transform
			for i in mesh.get_surface_count():
				var sm := mesh.surface_get_material(i)
				if map.has(sm):
					n.set_surface_override_material(i, map[sm])
			dst.add_child(n)
		elif c is Node3D:
			var n := Node3D.new()
			n.transform = c.transform
			dst.add_child(n)
			_copy_into(m, c, n, map)


func _make_ally(row: Array) -> Ally:
	var m = G.meridian if row[0] == 0 else G.dd_proto
	var a := Ally.new(row, m)
	a.node = Node3D.new()
	add_child(a.node)
	var model: Node3D = templates[row[0]].duplicate()
	a.node.add_child(model)
	for mi in model.find_children("*", "MeshInstance3D", true, false):    # its own livery colour
		if (mi as MeshInstance3D).mesh == m.hull_mi.mesh:
			(mi as MeshInstance3D).set_instance_shader_parameter("accent", Vector4(a.accent.r, a.accent.g, a.accent.b, 0.9))
	for e in m.builder.engines_t:              # exhaust plumes
		var pn := Node3D.new()
		pn.position = Vector3(e[0], -e[1], m.builder.stern_z() - e[4] + 2.0)
		a.node.add_child(pn)
		var dims := [[0.38, 0.12, 0.55], [0.85, 0.55, 0.85], [1.05, 1.5, 1.0]]
		for li in 3:
			var mi := MeshInstance3D.new()
			mi.mesh = Warship.cone(e[3] * dims[li][0], e[3] * dims[li][1], dims[li][2], 20)
			mi.material_override = plume_mats[li]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pn.add_child(mi)
		pn.scale = Vector3(1, 1, (110.0 + 360.0 * 0.45) * sqrt(e[3] / 27.0))
		a.plume_nodes.append(pn)
	a.shield_mat = ShaderMaterial.new()                # its own shield
	a.shield_mat.shader = load("res://shaders/shield.gdshader")
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 48
	sm.rings = 24
	a.shield_mi = MeshInstance3D.new()
	a.shield_mi.mesh = sm
	a.shield_mi.material_override = a.shield_mat
	a.shield_mi.scale = a.sh
	a.shield_mi.position = Vector3(0, a.sh_cy, 0)
	a.shield_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	a.shield_mi.visible = false
	a.node.add_child(a.shield_mi)
	for l: Label3D in m.labels:                         # its own name and hull number, where the model ship has them
		var c: Label3D = l.duplicate()
		c.text = a.name if l.font_size == 96 else a.hull_no
		a.node.add_child(c)
	a.node.visible = false
	return a


# ================================================================= the call
## quiet: no alarm and no message (the title screen's fleet)
func call_in(quiet: bool = false) -> void:
	if called_t >= 0:
		G.main.say("The support fleet is already here")
		return
	var flag = G.flag
	var base: Vector3 = G.meridian.position
	var enemy: Vector3 = G.fleet.enemy_rest if G.fleet.fleet_t >= 0 else base + Vector3(10000, 0, 0)
	if face_to != Vector3.INF:                  # (a mission says which way the fleet should face)
		enemy = face_to
	var d := enemy - base
	d.y = 0.0
	from_dir = d.normalized()
	var side := Vector3(-from_dir.z, 0, from_dir.x)
	flag_rest = base - from_dir * 3000.0 + side * 4600.0 + Vector3(0, 500, 0)
	flag_rest.y = clampf(flag_rest.y, -600.0, 2500.0)
	flag_start = flag_rest - from_dir * 7500.0
	flag_yaw = atan2(from_dir.x, from_dir.z)
	var b := Basis(Vector3.UP, flag_yaw)
	for row in ALLIES:
		var a := _make_ally(row)
		a.yaw = flag_yaw
		a.rest = flag_rest + b * a.slot
		a.start = a.rest - from_dir * 4500.0
		a.position = a.start
		allies.append(a)
	called_t = 0
	flag.reset()
	if with_prom:                               # she takes the place astern of the Dawnbreaker, above the escorts
		prom_rest = base - from_dir * 9500.0 - side * 3000.0 + Vector3(0, 1400, 0)
		prom_start = prom_rest - from_dir * 16000.0
		G.prom.reset()
		G.titans.reset()
	if not quiet:
		G.main.say("Support fleet inbound: slipspace ruptures detected")
		G.sfx.play_at("alarm", G.cam.global_position, -6.0, 1.3)


func active() -> bool:
	return called_t >= 0


## the flagship the fleet forms on: the Prometheus when she leads it, otherwise the Dawnbreaker
func lead():
	var p = G.prom
	if with_prom and p.present and p.alive and not p.wrecked:
		return p
	return G.flag


## how much wider the formation is round the lead (she is more than twice the Dawnbreaker's size)
func slot_k() -> float:
	return 2.2 if lead() == G.prom else 1.0


func step() -> void:
	if called_t < 0:
		return
	called_t += 1
	for a in allies:
		a.update(self)
	var flag = G.flag
	var ft := called_t - FLAG_JUMP
	if ft == 0:                                    # the flagship drops out of slipspace
		flag.present = true
		flag.visible = true
		flag.yaw = flag_yaw
		flag.position = flag_start
		flag.speed = 0.0
		flag.rotation = Vector3(0, flag_yaw, 0)
		flag.reset_physics_interpolation()
		G.sfx.play_at("jump", flag_start, 10.0, 0.62)
		G.main.flash = maxf(G.main.flash, 0.55)
		G.main.say("ESV DAWNBREAKER has arrived")
	if ft >= 0 and ft <= ARRIVE:
		var e := 1.0 - pow(1.0 - float(ft) / ARRIVE, 3)
		flag.position = flag_start.lerp(flag_rest, e)
		flag.stretch = 1.0 + 4.0 * pow(maxf(0.0, 1.0 - ft / 60.0), 2)
		if ft < 50:
			G.main.hit_shake = maxf(G.main.hit_shake, 9.0 * (1.0 - ft / 50.0))
	if with_prom:
		var pr = G.prom
		var pt := called_t - PROM_JUMP
		if pt == 0:                                # the Prometheus: a bigger rupture, and a longer stop
			pr.present = true
			pr.visible = true
			pr.yaw = flag_yaw
			pr.position = prom_start
			pr.speed = 0.0
			pr.rotation = Vector3(0, flag_yaw, 0)
			pr.reset_physics_interpolation()
			G.sfx.play_at("jump", prom_start, 12.0, 0.45)
			G.main.flash = maxf(G.main.flash, 0.7)
			G.main.say("ESV PROMETHEUS has arrived")
		if pt >= 0 and pt <= ARRIVE + 60:
			var e := 1.0 - pow(1.0 - float(pt) / (ARRIVE + 60), 3)
			pr.position = prom_start.lerp(prom_rest, e)
			pr.stretch = 1.0 + 3.0 * pow(maxf(0.0, 1.0 - pt / 70.0), 2)
			if pt < 70:
				G.main.hit_shake = maxf(G.main.hit_shake, 12.0 * (1.0 - pt / 70.0))
	if called_t == HANDOVER + (PROM_JUMP - FLAG_JUMP if with_prom else 0) and G.main.mode != "menu":
		G.main.give_command(G.prom if with_prom else flag)


## the nearest alien ship to p (-1 the carrier, 0.. an escort, -2 none)
func nearest_alien(p: Vector3) -> int:
	var f = G.fleet
	var best := -2
	var bd := 1e18
	for i in f.target_ids():
		if not f.target_hurtable(i):
			continue
		var d: float = p.distance_squared_to(f.target_pos(i))
		if d < bd:
			bd = d
			best = i
	return best


## the shipyard sends out a new ship for one the fleet has lost (the first lost, in the order of ALLIES): it starts at
## `at`, already out of the slips, and takes its old station. Returns its name ("" = none lost).
func replace_lost(at: Vector3, yw: float) -> String:
	for i in allies.size():
		var old: Ally = allies[i]
		if old.alive or not old.present or old.boom_t < 60:
			continue
		var row: Array = []
		for r in ALLIES:
			if r[1] == old.name:
				row = r
		if row.is_empty():
			continue
		old.node.queue_free()
		var a := _make_ally(row)
		a.present = true
		a.t = ARRIVE + 1
		a.position = at
		a.yaw = yw
		a.node.visible = true
		a.node.position = at
		a.node.reset_physics_interpolation()
		allies[i] = a
		return a.name
	return ""


## where the camera looks while the fleet arrives: from the side of the arrival path
func camera_view() -> Array:
	var side := Vector3(-from_dir.z, 0, from_dir.x)
	var eye := flag_rest + side * 4400.0 + from_dir * 2700.0 + Vector3(0, 800, 0)
	var flag = G.flag
	var look: Vector3 = flag.position if flag.present else flag_rest - from_dir * 3200.0
	return [eye, look]


# ================================================================= the picture
func sync() -> void:
	var now := G.tick / 60.0
	for a in allies:
		if not a.present or a.kind == 2:            # (the Titans: titans.gd)
			continue
		var vis: bool = a.alive or a.boom_t < 2
		a.node.visible = vis
		if not vis:
			continue
		var st := 1.0
		if a.t < 60:
			st = 1.0 + 4.0 * pow(1.0 - a.t / 60.0, 2)
		a.node.position = a.position + Vector3(0, 4.0 * sin(G.tick * 0.02 + a.jump_at), 0)
		a.node.rotation = Vector3(0, a.yaw, 0)
		a.node.scale = Vector3(a.ks, a.ks, a.ks * st)
		var show: bool = a.flash > 0.02
		for h in a.hits:
			if now - h.w < 2.0:
				show = true
		a.shield_mi.visible = show and a.alive
		if a.shield_mi.visible:
			a.shield_mat.set_shader_parameter("flash", a.flash)
			a.shield_mat.set_shader_parameter("now", now)
			a.shield_mat.set_shader_parameter("hits", a.hits)
	for m in plume_mats:
		m.set_shader_parameter("t", now)
	for mdl in maps:
		maps[mdl][mdl.mat_engine].set_shader_parameter("t", now)
		maps[mdl][mdl.mat_strip].set_shader_parameter("t", now)


func glow(fx) -> void:
	var ft := called_t - FLAG_JUMP
	if ft >= 0 and ft <= 80:
		fx.jump_flash(flag_start, ft, 2.2)
	for a in allies:
		if not a.present or a.kind == 2:
			continue
		if a.t <= 80:
			fx.jump_flash(a.start, a.t, 0.75 if a.kind == 0 else 0.4)
		if not a.alive:
			continue
		var k: float = a.ks
		var m = a.src
		var sz: float = m.builder.stern_z()
		for e in m.builder.engines_t:              # nozzle glows
			var p: Vector3 = a.lw(Vector3(e[0], -e[1], sz - e[4]))
			fx.spr(p, 50.0 * e[3] / 62.0 * k, Color8(170, 205, 255), 200, 1.2)
		var sd: Vector3 = m.nav["side"]
		if G.tick % 80 < 40:
			fx.spr(a.lw(Vector3(-sd.x, sd.y, sd.z)), 9 * k, Color8(255, 50, 50), 230, 3.0)
			fx.spr(a.lw(sd), 9 * k, Color8(50, 255, 90), 230, 3.0)
		if (G.tick + a.jump_at) % 90 < 5:
			fx.spr(a.lw(m.nav["stern"]), 20 * k, Color8(255, 255, 255), 240, 3.0)
			fx.spr(a.lw(m.nav["mast"]), 16 * k, Color8(255, 60, 60), 240, 3.0)
		if a.gun_charge > 0.0:
			fx.spr(a.lw(m.muzzle_l), (40 + 140 * a.gun_charge) * k, Color8(255, 170, 80), 220 * a.gun_charge, 2.5)
		if a.since_gun < 25:
			var f: float = 1.0 - a.since_gun / 25.0
			if a.kind == 0:
				fx.spr(a.lw(m.muzzle_l), 220 * k * f, Color8(255, 200, 120), 255 * f, 3.0)
			else:
				for b in m.batteries:
					if b.kind == 0:
						fx.spr(a.lw(b.muzzle()), 70 * f, Color8(150, 205, 255), 240 * f, 3.0)
		for fr in a.fires:
			var fade: float = clampf(fr[2] / 120.0, 0.0, 1.0)
			var fl := 0.8 + 0.3 * sin(G.tick * 0.37 + fr[4] * 40.0)
			var w: Vector3 = a.lw(fr[0])
			fx.spr(w, fr[1] * 2.2 * k * fl, Color8(255, 120, 40), 150 * fade, 2.0, 2, fr[4] + G.tick * 0.004)
			fx.spr(w, fr[1] * 0.9 * k * fl, Color8(255, 210, 140), 220 * fade, 3.0)


func reset() -> void:
	for a in allies:
		if a.kind != 2:                            # (the Titans are titans.gd's)
			a.node.queue_free()
	allies.clear()
	called_t = -1
	with_prom = false
	face_to = Vector3.INF


func _exit_tree() -> void:
	allies.clear()
	for k in templates:
		templates[k].free()
	templates.clear()
