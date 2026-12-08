extends Node
## pilot.gd - you, in a Kestrel from the Dawnbreaker.
##
## You start in launch bay 03 on the catapult (hangar_build.gd), which sits behind one of the flagship's launch tubes
## and moves with her. SPACE fires the catapult and you are out in the battle. Fly with the mouse: it points where
## you want to go and the fighter turns to follow (W / S throttle, SHIFT boost - the cruise drive when you are more
## than 30 km from the enemy - A / D roll). Guns on the left button or SPACE, a Viper on the right button once the
## seeker has locked your target (F picks the next one). C switches between the cockpit and the chase view, R flies you
## home to land and rearm. If you are shot down you start again in the hangar.
## In an Anvil (the heavy fighter, with a shield) F picks an alien warship instead: the right button fires a torpedo
## once the seeker has it (a Shrike when the torpedoes are gone), and E drops bombs on a close pass.

const HangarBuild = preload("res://scripts/hangar_build.gd")
const PilotHud = preload("res://scripts/pilot_hud.gd")
const PreviewModels = preload("res://scripts/preview_models.gd")
const BayBuild = preload("res://scripts/bay_build.gd")
const TUBE := 2                         # your launch tube on the flagship
const EYE := Vector3(0, 1.08, 2.1) * 0.2

var active := false
var craft = null
var stage := "off"                      # hangar, catapult, fly, down
var stage_t := 0
var hangar: Node3D
var hud
var layer: CanvasLayer
var aim := Vector3.FORWARD              # where you want to fly (a direction), steered with the mouse
var throttle := 0.75
var tgt = null                          # the Shard you have targeted
var lock_t := 0
var view := 1                           # 1 cockpit, 2 chase (third person)
var view_k := 0.0                       # the camera's place between them: 0 in the cockpit, 1 behind the fighter
var _guns := false
var _boost := false
var ctype := 0                          # what you fly: 0 Kestrel, 1 Anvil
var ship_tgt := -2                      # Anvil: the alien warship you have targeted (fleet index, -2 none)
var downs := 0                          # times shot down (the missions count them)
var landings := 0
var _tube_in := 0.0                     # how far inside the tube's mouth your hangar's door is (world units)


func begin(type: int = 0) -> void:
	active = true
	ctype = type
	downs = 0
	landings = 0
	ship_tgt = -2
	view = G.profile.pilot_view
	view_k = 0.0 if view == 1 else 1.0
	layer = CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	hud = PilotHud.new()
	layer.add_child(hud)
	G.hud.show_hud = false
	_to_hangar()


func end() -> void:
	if not active:
		return
	active = false
	G.cam.pilot_view = 0
	G.cam.near = 0.5
	G.hud.show_hud = true
	if hangar != null:
		hangar.queue_free()
		hangar = null
	if layer != null:
		layer.queue_free()
		layer = null
	if craft != null:
		craft.player = false
		if craft.state == "hangar":
			craft.state = "docked"
	G.wing.player = null
	craft = null
	stage = "off"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## back in the hangar with a fresh Kestrel, on the catapult
func _to_hangar() -> void:
	var w = G.wing
	if craft != null:
		craft.player = false
	craft = null
	for c in w.crafts:
		if c.home == G.flag and c.type == ctype and c.state == "docked":
			craft = c
			break
	if craft == null:
		craft = w.Craft.new()
		craft.type = ctype
		craft.home = G.flag
		w.crafts.append(craft)
	w._arm(craft)
	craft.player = true
	craft.state = "hangar"
	craft.t = 0
	craft.speed = 0.0
	craft.v = Vector3.ZERO
	w.player = craft
	tgt = null
	throttle = 0.75
	stage = "hangar"
	stage_t = 0
	if hangar == null:
		var pm = PreviewModels.new()
		hangar = HangarBuild.scene(pm.fighter_mats(), pm._kestrel_mesh(), pm._anvil_mesh(), false)
		G.main.add_child(hangar)
	_place_hangar()
	G.cam.pilot_view = view
	G.main.say("Launch bay 03: SPACE to launch")


## the hangar sits in your launch tube, just inside the field across its mouth (bay_build.gd), and moves with the ship
func _place_hangar() -> Transform3D:
	var sh = G.flag
	var bay: Array = G.wing.bays(sh)["launch"][TUBE]
	var mouth: Vector3 = sh.lw(bay[0] - bay[1] * (2.0 + BayBuild.FIELD_Z + 0.4))
	var dir: Vector3 = (sh.lw(bay[0] + bay[1]) - sh.lw(bay[0])).normalized()
	_tube_in = mouth.distance_to(sh.lw(bay[0]))
	var up: Vector3 = sh.global_transform.basis.y.normalized()
	up = (up - dir * up.dot(dir)).normalized()
	var t := Transform3D(Basis.looking_at(-dir, up), mouth - dir * (HangarBuild.L * HangarBuild.HS + 0.5) - up * (HangarBuild.DH * 0.5 * HangarBuild.HS))
	if hangar != null:
		hangar.global_transform = t
	return t


func step() -> void:
	if not active or craft == null:
		return
	stage_t += 1
	var w = G.wing
	match stage:
		"hangar", "catapult":
			var t := _place_hangar()
			var z := HangarBuild.CAT_Z * HangarBuild.HS
			if stage == "catapult":
				z += 0.012 * stage_t * stage_t
			craft.p = t * Vector3(0, 0.75 * HangarBuild.HS + 0.17, z)
			craft.b = t.basis
			aim = t.basis.z
			if stage == "catapult":
				craft.speed = 0.024 * stage_t
				if z > HangarBuild.L * HangarBuild.HS + 6.0 + _tube_in:
					stage = "fly"
					stage_t = 0
					craft.state = "fly"
					craft.v = t.basis.z * maxf(craft.speed, 3.0)
					craft.speed = maxf(craft.speed, 3.0)
					G.main.say("Clear of the ship. Mouse to fly, SHIFT boost, C camera, R to land")
		"fly":
			if hangar != null and stage_t > 240:
				hangar.queue_free()
				hangar = null
			if craft.state == "dead":
				stage = "down"
				stage_t = 0
				downs += 1
				return
			if craft.state == "docked":
				landings += 1
				G.main.say("Landed: rearmed and refuelled")
				_to_hangar()
				return
			if craft.state == "fly":
				var st: Dictionary = w.T[craft.type]
				craft.boosting = _boost
				var sp: float = st["bst"] if _boost else st["sp"] * throttle
				w.fly(craft, aim, sp)
				craft.roll_in = (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
				if Input.is_key_pressed(KEY_W):
					throttle = minf(1.0, throttle + 0.01)
				if Input.is_key_pressed(KEY_S):
					throttle = maxf(0.15, throttle - 0.01)
				if _guns or Input.is_key_pressed(KEY_SPACE):
					w._guns(craft, craft.p + craft.b.z * 600.0)
				if ctype == w.ANVIL:
					_ship_seeker()
				else:
					_seeker()
		"down":
			if stage_t == 1:
				G.main.say("You were shot down - back to the hangar")
			if stage_t > 180:
				_to_hangar()


## the missile seeker: it locks a target that stays in front of you and within reach for 0.75 s
func _seeker() -> void:
	var w = G.wing
	if tgt != null and (not tgt.alive() or tgt.p.distance_to(craft.p) > 30000.0):
		tgt = null
	if tgt == null:
		tgt = _pick(false)
	if tgt == null:
		lock_t = 0
		return
	var d: float = tgt.p.distance_to(craft.p)
	var ang: float = craft.b.z.angle_to(tgt.p - craft.p)
	if d < w.VIPER_RANGE and d > 300.0 and ang < 0.3:
		lock_t += 1
	else:
		lock_t = 0


## Anvil: the seeker holds an alien warship that stays in front of you, within torpedo range, for 0.75 s
func _ship_seeker() -> void:
	var f = G.fleet
	var w = G.wing
	if not f.target_ok(ship_tgt):
		ship_tgt = _pick_ship(false)
	if ship_tgt == -2:
		lock_t = 0
		return
	var tp: Vector3 = f.target_pos(ship_tgt)
	var d: float = tp.distance_to(craft.p) - f.target_len(ship_tgt) * 0.3
	if d < w.TORP_RANGE and craft.b.z.angle_to(tp - craft.p) < 0.35:
		lock_t += 1
	else:
		lock_t = 0


## the alien warship nearest the middle of your view (or the one after the current one)
func _pick_ship(next: bool) -> int:
	var f = G.fleet
	var list: Array = []
	for i in f.target_ids():
		if f.target_ok(i) and f.target_pos(i).distance_to(craft.p) < 400000.0:
			list.append(i)
	if list.is_empty():
		return -2
	list.sort_custom(func(a, b): return craft.b.z.angle_to(f.target_pos(a) - craft.p) < craft.b.z.angle_to(f.target_pos(b) - craft.p))
	if next and ship_tgt in list:
		return list[(list.find(ship_tgt) + 1) % list.size()]
	return list[0]


## the next Shard: the one nearest the middle of your view (or, with next, the one after the current target)
func _pick(next: bool):
	var w = G.wing
	var list: Array = []
	for c in w.crafts:
		if c.side == 1 and c.alive() and c.p.distance_to(craft.p) < 30000.0:
			list.append(c)
	if list.is_empty():
		return null
	list.sort_custom(func(a, b): return craft.b.z.angle_to(a.p - craft.p) < craft.b.z.angle_to(b.p - craft.p))
	if next and tgt != null:
		var i := list.find(tgt)
		return list[(i + 1) % list.size()]
	return list[0]


func handle(event: InputEvent) -> bool:
	if not active:
		return false
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and stage == "fly":
			var m := event as InputEventMouseMotion
			var cb: Basis = G.cam.global_transform.basis
			var k := 0.0022
			aim = aim.rotated(cb.y, -m.relative.x * k).rotated(cb.x, -m.relative.y * k).normalized()
			if craft != null and aim.angle_to(craft.b.z) > 1.0:              # keep it within 57 degrees of the nose
				var ax: Vector3 = craft.b.z.cross(aim).normalized()
				aim = craft.b.z.rotated(ax, 1.0)
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_guns = mb.pressed
			if mb.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_missile()
		return true
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.keycode == KEY_SHIFT:
			_boost = k.pressed
			return true
		if not k.pressed or k.echo:
			return k.keycode in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE]
		match k.keycode:
			KEY_SPACE:
				if stage == "hangar":
					stage = "catapult"
					stage_t = 0
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
					G.sfx.play_at("rail", craft.p, -6.0, 1.6)
				return true
			KEY_C:
				view = 2 if view == 1 else 1
				G.profile.pilot_view = view
				G.profile.save_file()
				return true
			KEY_F:
				if ctype == G.wing.ANVIL:
					ship_tgt = _pick_ship(true)
				else:
					tgt = _pick(true)
				lock_t = 0
				return true
			KEY_E:
				_bomb()
				return true
			KEY_R:
				if stage == "fly" and craft.state == "fly":
					craft.state = "home"
					craft.t = 0
					craft.run = 0
					G.main.say("Autopilot: flying you home to land")
				return true
			KEY_W, KEY_S, KEY_A, KEY_D:
				return true
	return false


func _missile() -> void:
	var w = G.wing
	if stage != "fly" or craft.state != "fly":
		return
	if ctype == w.ANVIL:
		if not G.fleet.target_ok(ship_tgt):
			G.main.say("No target: F picks an alien warship")
		elif lock_t < 45:
			G.main.say("No lock: keep the ship in front of you, within 40 km")
		elif craft.torps > 0:
			w._fire(craft, 3, null, ship_tgt)
			craft.torps -= 1
			lock_t = 20
		elif craft.msl > 0:
			w._fire(craft, 2, null, ship_tgt)
			craft.msl -= 1
			lock_t = 30
		else:
			G.main.say("Torpedoes and Shrikes gone: E for bombs, R to land and rearm")
		return
	if craft.msl <= 0:
		G.main.say("No Vipers left: R to land and rearm")
	elif lock_t < 45:
		G.main.say("No lock: keep the target in front of you")
	else:
		w._fire(craft, 1, tgt, -2)
		craft.msl -= 1
		lock_t = 0


## Anvil: a bomb, when you are skimming the target's hull
func _bomb() -> void:
	var w = G.wing
	if ctype != w.ANVIL or stage != "fly" or craft.state != "fly" or craft.msl_cd > 0:
		return
	if craft.bombs <= 0:
		G.main.say("No bombs left: R to land and rearm")
		return
	var f = G.fleet
	if not f.target_ok(ship_tgt) or f.target_pos(ship_tgt).distance_to(craft.p) - f.target_len(ship_tgt) * 0.36 > w.BOMB_RANGE * 1.5:
		G.main.say("Too far for bombs: within 3 km of the target")
		return
	w._fire(craft, 4, null, ship_tgt)
	craft.bombs -= 1
	craft.msl_cd = 6


## after the camera has moved for the frame: put it in the cockpit or behind the fighter, and fill in the display
func render() -> void:
	if not active or craft == null:
		return
	var cam: Camera3D = G.cam
	var b: Basis = craft.b
	view_k = move_toward(view_k, 0.0 if view == 1 else 1.0, 0.05)       # C swings the camera over in a third of a second
	var k := smoothstep(0.0, 1.0, view_k)
	var in_t := Transform3D(b * Basis(Vector3.UP, PI), craft.p + b * EYE)
	var back: Vector3 = aim if stage == "fly" else b.z
	var eye: Vector3 = craft.p - back * 9.0 + b.y * 2.4
	if stage == "hangar" or stage == "catapult":             # in the bay: up over the blast deflector, under the roof
		eye = craft.p - back * 4.2 + b.y * 2.7
	var out_t := Transform3D(Basis.looking_at(craft.p + back * 40.0 - eye, b.y), eye)
	if k <= 0.0:
		cam.global_transform = in_t
	elif k >= 1.0:
		cam.global_transform = out_t
	else:
		cam.global_transform = Transform3D(in_t.basis.slerp(out_t.basis, k).orthonormalized(), in_t.origin.lerp(out_t.origin, k))
	G.cam.pilot_view = 1 if view_k < 0.35 else 2
	cam.near = 0.01 if view_k < 0.35 else 0.05
	cam.fov = lerpf(70.0, 72.0, k)
	_fill_hud()


func _fill_hud() -> void:
	var w = G.wing
	var cam: Camera3D = G.cam
	var vp: Vector2 = cam.get_viewport().get_visible_rect().size
	var ui := vp.y / 900.0
	hud.speed = craft.speed * 300.0
	hud.throttle = 1.0 if _boost else throttle
	hud.boost = craft.boost
	var f: Vector3 = craft.b.z
	hud.heading = fposmod(rad_to_deg(atan2(f.x, f.z)), 360.0)
	hud.hull = clampf(craft.hull, 0.0, 1.0)
	hud.shield = -1.0
	var gun_ok: bool = craft.heat < 0.95
	var lk: String = "YES" if lock_t >= 45 else ("..." if lock_t > 0 else "-")
	if ctype == w.ANVIL:
		hud.shield = clampf(craft.shield / w.T[w.ANVIL]["shield"], 0.0, 1.0)
		hud.hull = clampf(craft.hull / w.T[w.ANVIL]["hull"], 0.0, 1.0)
		hud.weapons = [["GUNS", "%d%%" % roundi((1.0 - craft.heat) * 100) if gun_ok else "HOT", true],
			["TORPEDO", craft.torps, false], ["SHRIKE", craft.msl, false], ["BOMBS  E", craft.bombs, false], ["LOCK", lk, false]]
	else:
		hud.weapons = [["CANNON", "%d%%" % roundi((1.0 - craft.heat) * 100) if gun_ok else "HOT", true],
			["VIPER", craft.msl, false], ["LOCK", lk, false]]
	var c := vp * 0.5
	hud.fpm = Vector2.ZERO
	if craft.v.length() > 0.2 and not cam.is_position_behind(craft.p + craft.v.normalized() * 2000.0):
		hud.fpm = (cam.unproject_position(craft.p + craft.v.normalized() * 2000.0) - c) / ui
	hud.aim_pt = Vector2(-1, -1)
	if stage == "fly" and not cam.is_position_behind(craft.p + aim * 2000.0):
		hud.aim_pt = cam.unproject_position(craft.p + aim * 2000.0)
	var shards := 0
	for o in w.crafts:
		if o.side == 1 and o.alive():
			shards += 1
	match stage:
		"hangar":
			hud.objective = "LAUNCH BAY 03  -  SPACE TO LAUNCH"
		"catapult":
			hud.objective = "CATAPULT"
		"down":
			hud.objective = "SHOT DOWN"
		_:
			var mt: String = G.mission.pilot_text() if G.mission.running else ""
			if craft.cruising:
				hud.objective = "CRUISE DRIVE  -  %d KM/S" % roundi(craft.speed * 0.3)
			elif craft.state == "home":
				hud.objective = "AUTOPILOT: RETURNING TO LAND"
			elif mt != "":
				hud.objective = mt
			elif G.main.mode == "flight":
				hud.objective = "FREE FLIGHT  -  %s" % G.theatre.area_name(craft.p)
			else:
				hud.objective = "PROTECT THE FLEET  -  %d SHARDS IN THE BATTLE" % shards
	var t: Array = []
	if tgt != null and tgt.alive() and not cam.is_position_behind(tgt.p):
		var col := 2 if lock_t >= 45 else 1
		t.append([cam.unproject_position(tgt.p), 18.0 * ui, "SHARD", "%.1f KM" % (tgt.p.distance_to(craft.p) * 0.005), col])
	var fl = G.fleet
	if ctype == w.ANVIL and fl.target_ok(ship_tgt) and not cam.is_position_behind(fl.target_pos(ship_tgt)):
		var tp: Vector3 = fl.target_pos(ship_tgt)
		t.append([cam.unproject_position(tp), 30.0 * ui, fl.target_name(ship_tgt), "%.1f KM" % (tp.distance_to(craft.p) * 0.005), 2 if lock_t >= 45 else 1])
	if G.flag.present and not cam.is_position_behind(G.flag.position) and G.flag.position.distance_to(craft.p) > 4000.0:
		t.append([cam.unproject_position(G.flag.position), 26.0 * ui, "DAWNBREAKER", "%.0f KM" % (G.flag.position.distance_to(craft.p) * 0.005), 3])
	hud.targets = t
