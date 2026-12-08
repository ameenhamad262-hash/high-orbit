extends Node3D
## titans.gd - the twelve Titan class laser destroyers that ride under the Prometheus (G.titans).
##
##   clamped  held in their saddles under her keel, fins in their slots; they are repaired and recharged there
##   drop     Z (with the Prometheus under command): released in pairs, bow to stern. The clamps open, thrusters push
##            each one down; once it is clear its four fins slide out into their X, then its engines light
##   fly      they take station in a wide line ahead of her and go for any alien warship within 225 km of her:
##            turn on to it and fire the TITAN LANCE, a short blue-white beam down the slot between the prongs
##   return   SHIFT + Z: back to the saddles; the fins go back into their slots before the clamps close
## Each Titan is also one of our ships to the rest of the game (an Ally in G.support.allies: the aliens shoot at it,
## the display and the map show it, the yard repairs it).

const Support = preload("res://scripts/support.gd")
const TitanBuild = preload("res://scripts/titan_build.gd")

const PAIR_GAP := 40                            # frames between pairs as they drop
const DROP_T := 170                             # frames from release to engines lit
const LANCE_CHARGE := 110
const LANCE_FRAMES := 50
const LANCE_RANGE := 34000.0                    # 170 km
const ENGAGE := 45000.0                         # they go for aliens this close to her (225 km)

var mats: Dictionary
var meshes: Array = []
var titans: Array = []


## what a Titan looks like to the code it shares with the support fleet: its shield, engines and lights
class Model:
	var sh := Vector3(90, 70, 330)
	var sh_cy := 0.0
	var batteries: Array = []
	var pods: Array = []
	var muzzle_l := Vector3(0, 0, 140)
	var nav := {"side": Vector3(64, 0, -40), "stern": Vector3(0, 30, -262)}
	var builder := Eng.new()

	func surface_local(v: Vector3) -> Vector3:
		var u := Vector3(v.x / 55.0, v.y / 46.0, v.z / 280.0)
		return v / maxf(u.length(), 0.001)


class Eng:
	var engines_t := [[0.0, -26.0, 9.0, 11.6, 52.0], [-20.0, 12.0, 9.0, 11.6, 52.0], [20.0, 12.0, 9.0, 11.6, 52.0]]

	func stern_z() -> float:
		return -260.0


class Titan extends Support.Ally:
	var idx := 0
	var state := "clamped"
	var st := 0                                 # frames in this state
	var fins := 0.0
	var slot_l := Vector3.ZERO                  # its saddle (the Prometheus' ship space)
	var charge := -1                            # frames the lance has been charging (-1: not)
	var aim := Vector3.FORWARD
	var lance_cool := 0
	var engines := 0.0
	var wait := 0                               # frames before it drops (its pair's turn)

	func update(_sup) -> void:                  # (titans.gd moves them, not the support fleet)
		pass

	func beam_from() -> Vector3:
		return lw(Vector3(0, 2.0, 150.0))

	func beam_dir() -> Vector3:
		return aim


func build() -> void:
	mats = TitanBuild.materials()
	meshes = TitanBuild.meshes(mats)
	reset()


## all twelve back in their saddles, repaired (called after the support fleet is reset)
func reset() -> void:
	for t in titans:
		if is_instance_valid(t.node):
			t.node.queue_free()
		if is_instance_valid(t.shield_mi):
			t.shield_mi.queue_free()
	titans.clear()
	var P = G.prom
	var slots: Array = P.builder.titan_slots()
	var model := Model.new()
	for i in slots.size():
		var nm: Array = TitanBuild.NAMES[i]
		var c: Color = nm[1]
		var t := Titan.new([2, "DD " + String(nm[0]), "T%02d" % (i + 1), Vector3.ZERO, 0, c], model)
		t.idx = i
		t.slot_l = slots[i][0]
		t.toughness = 0.5
		t.firepower = 0.35
		t.ks = 1.0
		t.node = TitanBuild.make(meshes, i, 0.0)
		add_child(t.node)
		t.node.visible = false
		var sm := SphereMesh.new()                 # its shield bubble (shown when hit)
		sm.radius = 1.0
		sm.height = 2.0
		t.shield_mi = MeshInstance3D.new()
		t.shield_mi.mesh = sm
		t.shield_mat = ShaderMaterial.new()
		t.shield_mat.shader = load("res://shaders/shield.gdshader")
		t.shield_mi.material_override = t.shield_mat
		t.shield_mi.scale = model.sh
		t.shield_mi.visible = false
		t.node.add_child(t.shield_mi)
		titans.append(t)
	register()


## put them in the support fleet's list (it is emptied when the support fleet is reset)
func register() -> void:
	for t in titans:
		if not G.support.allies.has(t):
			G.support.allies.append(t)


func any_out() -> bool:
	for t in titans:
		if t.alive and t.state != "clamped":
			return true
	return false


## Z: release them in pairs, bow to stern
func drop_all() -> int:
	var n := 0
	for t in titans:
		if t.alive and t.state == "clamped":
			t.state = "drop"
			t.st = 0
			var pair: int = (titans.size() / 2 - 1) - t.idx / 2
			t.wait = pair * PAIR_GAP + (t.idx % 2) * 8
			n += 1
	if n > 0:
		G.dialog.say("navarro", "Clamps open. Titans away - all twelve of us." if n == 12 else "Clamps open. Titans away.")
	return n


## SHIFT + Z: back to the saddles
func recall_all() -> int:
	var n := 0
	for t in titans:
		if t.alive and (t.state == "fly" or t.state == "drop"):
			t.state = "return"
			t.st = 0
			t.charge = -1
			n += 1
	if n > 0:
		G.dialog.say("navarro", "Coming home. Ready the clamps.")
	return n


func step() -> void:
	var P = G.prom
	for t in titans:
		t.present = P.present and (t.alive or t.boom_t < 300)
		if not t.present:
			continue
		t.flash *= 0.9
		for fi in range(t.fires.size() - 1, -1, -1):
			t.fires[fi][2] -= 1
			if t.fires[fi][2] <= 0:
				t.fires.remove_at(fi)
		if not t.alive:
			if t.boom_t >= 0:
				t.boom_t += 1
			continue
		if t.shield_down > 0:
			t.shield_down -= 1
		else:
			t.shield = minf(100.0, t.shield + (0.2 if t.state == "clamped" else 0.03))
		t.st += 1
		t.t += 1
		if t.lance_cool > 0:
			t.lance_cool -= 1
		match t.state:
			"clamped":
				_hold(t, P)
				t.hull = minf(100.0, t.hull + 0.03)
				t.engines = 0.0
				t.fins = 0.0
			"drop":
				if t.wait > 0:
					t.wait -= 1
					t.st = 0
					_hold(t, P)
					continue
				var k := clampf(float(t.st) / DROP_T, 0.0, 1.0)
				var down: float = 900.0 * k * k * (3.0 - 2.0 * k)
				var home: Vector3 = P.lw(t.slot_l)
				var up: Vector3 = P.global_basis.y.normalized()
				t.position = home - up * down + P.forward() * (P.speed * t.st * 0.0)
				t.yaw = P.yaw
				t.fins = clampf((t.st - 70.0) / 80.0, 0.0, 1.0)
				t.engines = clampf((t.st - 120.0) / 40.0, 0.0, 1.0)
				if t.st == 1:
					G.sfx.play_at("pd", t.position, 2.0, 0.5)
				if t.st >= DROP_T:
					t.state = "fly"
					t.st = 0
					t.vel = P.forward() * maxf(P.speed, 2.0)
			"fly":
				t.fins = 1.0
				t.engines = 1.0
				_fly(t, P)
			"return":
				t.charge = -1
				var home: Vector3 = P.lw(t.slot_l) - P.global_basis.y.normalized() * 600.0
				if t.st > 2 and t.position.distance_to(home) < 160.0:
					t.fins = maxf(0.0, t.fins - 1.0 / 60.0)
					t.position = t.position.lerp(P.lw(t.slot_l), 0.04)
					t.yaw = lerp_angle(t.yaw, P.yaw, 0.1)
					if t.fins <= 0.0 and t.position.distance_to(P.lw(t.slot_l)) < 30.0:
						t.state = "clamped"
						t.st = 0
						G.sfx.play_at("pd", t.position, 0.0, 0.4)
				else:
					_steer(t, home, 30.0, NAN)


## held in its saddle: it moves with her
func _hold(t, P) -> void:
	t.position = P.lw(t.slot_l)
	t.yaw = P.yaw
	t.vel = Vector3.ZERO


## station ahead of her, or the nearest alien warship within ENGAGE of her: close to lance range and fire
func _fly(t, P) -> void:
	var side := -1.0 if t.idx % 2 == 0 else 1.0
	var rank: int = t.idx / 2
	var station: Vector3 = P.position + Basis(Vector3.UP, P.yaw) * Vector3(side * (5500.0 + rank * 1300.0), -900.0 + (rank % 2) * 700.0,
		9000.0 - rank * 1200.0)
	var ti: int = G.support.nearest_alien(P.position)
	var tp := Vector3.INF
	if ti != -2:
		tp = G.fleet.target_pos(ti)
		if tp.distance_to(P.position) > ENGAGE:
			tp = Vector3.INF
	if tp == Vector3.INF:
		t.charge = -1
		_steer(t, station, 26.0, NAN)
		return
	var d: float = t.position.distance_to(tp)
	var toward: Vector3 = (tp - t.position).normalized()
	var goal: Vector3 = tp - toward * 14000.0 + Vector3(side * rank * 700.0, (rank % 3 - 1) * 600.0, 0)
	if d < 20000.0:                              # in range: stand off and face it
		goal = t.position.lerp(goal, 0.3)
	_steer(t, goal, 30.0, atan2(tp.x - t.position.x, tp.z - t.position.z))
	var facing: float = absf(angle_difference(t.yaw, atan2(tp.x - t.position.x, tp.z - t.position.z)))
	if d < LANCE_RANGE * 0.95 and facing < 0.12 and t.lance_cool == 0:
		if t.charge < 0:
			t.charge = 0
		t.charge += 1
		if t.charge >= LANCE_CHARGE:
			t.aim = (tp - t.beam_from()).normalized()
			G.combat.lance(t, LANCE_FRAMES, LANCE_RANGE, t.firepower, 0.32)
			G.sfx.play_at("beam", t.beam_from(), 0.0, 1.3)
			t.charge = -1
			t.lance_cool = randi_range(420, 560)
	else:
		t.charge = maxi(-1, t.charge - 2)


func _steer(t, goal: Vector3, cap: float, face: float) -> void:
	var want: Vector3 = (goal - t.position) * 0.02
	if want.length() > cap:
		want = want.normalized() * cap
	t.vel = t.vel.lerp(want, 0.04)
	t.position += t.vel
	var f: float = face if not is_nan(face) else (atan2(t.vel.x, t.vel.z) if t.vel.length() > 3.0 else t.yaw)
	if not is_nan(face) and t.vel.length() > 12.0 and t.position.distance_to(goal) > 6000.0:
		f = atan2(t.vel.x, t.vel.z)
	t.yaw = lerp_angle(t.yaw, f, 0.03)


## their nodes: in the saddle they take her whole turn; flying, their own heading
func sync() -> void:
	var P = G.prom
	var now := G.tick / 60.0
	for t in titans:
		var vis: bool = t.present and (t.alive or t.boom_t < 2)
		t.node.visible = vis
		if not vis:
			continue
		if t.state == "clamped" or (t.state == "drop" and t.wait > 0):
			t.node.global_transform = Transform3D(P.global_basis.orthonormalized(), P.lw(t.slot_l))
		else:
			t.node.global_transform = Transform3D(Basis(Vector3.UP, t.yaw), t.position)
		TitanBuild.set_fins(t.node, t.fins)
		var show: bool = t.flash > 0.02
		for h in t.hits:
			if now - h.w < 2.0:
				show = true
		t.shield_mi.visible = show and t.alive
		if t.shield_mi.visible:
			t.shield_mat.set_shader_parameter("flash", t.flash)
			t.shield_mat.set_shader_parameter("now", now)
			t.shield_mat.set_shader_parameter("hits", t.hits)


## engine glows, the lance's charge, running lights
func glow(fx) -> void:
	for t in titans:
		if not t.present or not t.alive:
			continue
		if t.engines > 0.02:
			for e in [Vector3(0, 26, -300), Vector3(-20, -12, -300), Vector3(20, -12, -300)]:
				fx.spr(t.lw(e), 70.0 * t.engines, Color8(150, 200, 255), 220 * t.engines, 1.6)
		if t.charge > 0:
			var k := float(t.charge) / LANCE_CHARGE
			fx.spr(t.beam_from(), 60.0 + 200.0 * k, Color8(150, 210, 255), 230 * k, 2.6)
		if t.state != "clamped" and G.tick % 90 < 45:
			fx.spr(t.lw(Vector3(-64, 0, -40)), 14, Color8(255, 50, 50), 220, 3.0)
			fx.spr(t.lw(Vector3(64, 0, -40)), 14, Color8(50, 255, 90), 220, 3.0)
