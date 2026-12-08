extends Control
## admin.gd - the test panel (F10), only in admin builds: an override.cfg next to the game with
##     [high_orbit]
##     admin=true
## (or the command-line argument `admin`). An admin build keeps its own save file, opens every mission, and the
## panel can start any mission at any checkpoint, win or lose it, turn on god mode and endless ammunition, speed the
## game up, call in fleets and Shard waves, and jump anywhere on the map. The game pauses while the panel is open.

const PAL := {"cyan": Color8(110, 225, 255), "amber": Color8(255, 196, 90), "red": Color8(255, 96, 84),
	"green": Color8(130, 255, 175), "grey": Color8(200, 215, 235), "white": Color8(240, 246, 255)}

var open := false
var god := false
var ammo := false
var speed := 1
var pick_level := 0
var pick_cp := 0
var pick_zone := 1
var pending := ""                               # a demo waiting for its moment (step): "launch", "jump", "finale"
var pending_t := 0
var font: Font
var ui := 1.0
var vs := Vector2(1280, 720)
var rows: Array = []                            # [id, label] ("" id = a heading)
var _hit: Array = []                            # [rect, id, side] side: -1 left arrow, 1 right arrow, 0 the row
var _was_paused := false
var _mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = G.hud.font
	rows = [
		["", "DEMO  (SHOWING THE GAME)"], ["enemies", "ENEMIES"],
		["cut_launch", "CUTSCENE: THE PROMETHEUS LAUNCHES"], ["cut_jump", "CUTSCENE: THE FLEET JUMPS FOR TARTARUS"],
		["cut_open", "CUTSCENE: ARRIVAL AT TARTARUS"], ["cut_end", "CUTSCENE: THE HIVE THRONE FALLS"],
		["show_prom", "FLY THE PROMETHEUS (FREE PLAY)"],
		["", "MISSIONS"], ["level", "MISSION"], ["cp", "FROM CHECKPOINT"], ["start", "START IT"],
		["win", "WIN THIS MISSION NOW"], ["lose", "LOSE THIS MISSION NOW"],
		["", "MODES"], ["free", "FREE PLAY"], ["kestrel", "FLY A KESTREL"], ["anvil", "FLY AN ANVIL"],
		["flight", "FREE FLIGHT"], ["skirmish", "SKIRMISH (LAST SET-UP)"],
		["", "CHEATS"], ["god", "GOD MODE"], ["ammo", "ENDLESS AMMUNITION"], ["speed", "GAME SPEED"],
		["", "SPAWN"], ["fleet", "ALIEN FLEET WITH CARRIER"], ["group", "ALIEN BATTLE GROUP"], ["shards", "20 SHARDS"],
		["support", "SUPPORT FLEET NOW"], ["launch", "LAUNCH ALL FIGHTERS"], ["kill", "DESTROY EVERY ALIEN"],
		["", "MAP"], ["zone", "JUMP TO"], ["go", "JUMP NOW (NO LIMITS)"],
		["", "STATIONS (THE PLACE PICKED UNDER MAP)"], ["st_attack", "ALIEN ATTACK ON IT"], ["st_hurt", "DAMAGE IT (SHIELDS DOWN, HULL 40%)"],
		["st_fix", "REPAIR EVERY STATION"],
	]


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F10:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not open:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		toggle()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp: Vector2 = event.position / ui
		for h in _hit:
			if h[0].has_point(mp):
				_do(h[1], h[2])
				break
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


func toggle() -> void:
	open = not open
	if open:
		_was_paused = G.main.paused
		_mouse = Input.mouse_mode
		G.main.paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pick_level = clampi(G.main.last_level, 0, G.mission.LEVELS.size() - 1)
	else:
		G.main.paused = _was_paused
		Input.mouse_mode = _mouse


func _close_into_game() -> void:
	open = false
	G.main.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _do(id: String, side: int) -> void:
	var m = G.main
	var mi = G.mission
	match id:
		"level":
			pick_level = posmod(pick_level + (side if side != 0 else 1), mi.LEVELS.size())
			pick_cp = 0
		"cp":
			pick_cp = posmod(pick_cp + (side if side != 0 else 1), 3)
		"start":
			_close_into_game()
			m.start_mission(pick_level, pick_cp)
		"win", "lose":
			if m.mode == "mission" and mi.running and mi.result == "":
				for o in mi.objectives:
					if id == "win" and o["state"] == 0:
						o["state"] = 1
				mi._end(id == "win", "Admin: mission " + ("won" if id == "win" else "lost"), true)
				_close_into_game()
			else:
				m.say("No mission running")
		"free":
			_close_into_game()
			m.start_free()
		"kestrel", "anvil":
			_close_into_game()
			m.start_pilot(0 if id == "kestrel" else 1)
		"flight":
			_close_into_game()
			m.start_flight(0)
		"skirmish":
			_close_into_game()
			m.start_skirmish(mi.sk)
		"enemies":
			G.fleet.set_enemies(G.no_enemies)
		"cut_launch", "cut_jump", "cut_open", "cut_end":     # the story's big moments, with the enemies off
			_close_into_game()
			if not G.no_enemies:
				G.fleet.set_enemies(false)
			pending = {"cut_launch": "launch", "cut_jump": "jump", "cut_open": "", "cut_end": "finale"}[id]
			pending_t = 0
			match id:
				"cut_launch":
					m.start_mission(8, 2)
				"cut_jump":
					m.start_mission(13, 2)
				"cut_open":
					m.start_mission(14, 0)
				"cut_end":
					m.start_mission(14, 2)
		"show_prom":
			_close_into_game()
			m.start_free()
			G.support.with_prom = true
			G.support.call_in()
		"god":
			god = not god
		"ammo":
			ammo = not ammo
		"speed":
			speed = [1, 2, 4][posmod([1, 2, 4].find(speed) + (side if side != 0 else 1), 3)]
			Engine.time_scale = float(speed)
			Engine.max_physics_steps_per_frame = 8 * speed
		"fleet", "group":
			if m.mode == "menu":
				m.start_free()
			var f = G.fleet
			var war = G.war
			var ahead := Vector3(sin(war.yaw), 0, cos(war.yaw))
			f.enemy_start = war.position + ahead * 26000.0 + Vector3(0, -900, 0)
			f.enemy_rest = war.position + ahead * 12000.0 + Vector3(0, 400, 0)
			if id == "fleet":
				f.start_fleet()
			else:
				f.start_fleet([0, 0, 0, 0, 1, 1], false)
			_close_into_game()
		"shards":
			var at: Vector3 = (G.pilot.craft.p if G.pilot.active and G.pilot.craft != null else G.war.position)
			G.wing.spawn_wave(20, at + G.rand_dir() * 7000.0)
			_close_into_game()
		"support":
			if m.mode == "menu":
				m.start_free()
			if not G.support.active():
				G.support.call_in()
			_close_into_game()
		"launch":
			var sh = G.flag if G.flag.present else G.war
			G.wing.launch(sh)
			_close_into_game()
		"kill":
			_kill_all()
			_close_into_game()
		"zone":
			pick_zone = posmod(pick_zone + (side if side != 0 else 1), G.theatre.ZONES.size())
		"st_attack":                              # a group that attacks the station picked under MAP
			var si: int = G.stations.site_of_zone(pick_zone)
			if si < 0:
				m.say("Pick the shipyard or a relay under MAP")
				return
			if m.mode == "menu":
				m.start_free()
			var f = G.fleet
			var th = G.theatre
			if si == 0:
				f.enemy_start = th.yard_point(Vector3(-16000, 600, 17000))
				f.enemy_rest = th.yard_point(Vector3(-5000, 400, 7200))
				f.start_fleet([0, 0, 0, 0, 1, 1], false)
			else:
				var sp: Vector3 = th.zone_pos(pick_zone)
				f.enemy_start = sp + Vector3(16000, 500, -9000)
				f.enemy_rest = sp + Vector3(4000, 300, -2500)
				f.start_fleet([0, 0, 0], false)
			var yb = th.yard
			for e in f.escorts:
				if e.t < 0:
					e.post = G.stations.sites[si].position
					e.post_on = true
					if si == 0:
						e.post_ax = yb.SHIELD_R.x + 2600.0
						e.post_az = yb.SHIELD_R.z + 2600.0
						e.post_yaw = yb.YAW
			m.say("Admin: alien attack on " + G.stations.sites[si].name)
			_close_into_game()
		"st_hurt":
			var si: int = G.stations.site_of_zone(pick_zone)
			if si < 0:
				m.say("Pick the shipyard or a relay under MAP")
				return
			var sv = G.stations.sites[si]
			sv.shield = 0.0
			sv.down_t = 600
			sv.hull = 40.0
			if sv.yard:
				sv.inner = 0.0
				sv.gens = [0.0, 30.0, 100.0, 60.0]
			sv.calm = 0
			m.say("Admin: " + sv.name + " damaged")
		"st_fix":
			G.stations.reset()
			m.say("Admin: every station repaired")
		"go":
			var th = G.theatre
			if G.war == null or not G.war.present or not G.war.alive:
				m.say("No ship to jump")
			else:
				th.jump_i = pick_zone
				th._jump()
				_close_into_game()


func _kill_all() -> void:
	var f = G.fleet
	for i in f.escorts.size():
		var e = f.escorts[i]
		if e.alive and e.boom_t < 0 and not e.gone:
			f.escort_damage(i, 100000.0, 0.0)
			f.escort_damage(i, 0.0, 100000.0)
	if f.enemy_alive:
		f.hurt_enemy(100000.0, 0.0)
		f.hurt_enemy(0.0, 100000.0)
	for c in G.wing.crafts:
		if c.side == 1 and c.alive():
			c.hull = 0.0
			c.shield = 0.0


## god mode and endless ammunition, after every game step (main.gd)
func step() -> void:
	_pending()
	if god:
		for sh in G.ships:
			if sh.present and sh.alive and not sh.wrecked:
				sh.hull = 100.0
				sh.shield = maxf(sh.shield, 100.0)
		for a in G.support.allies:
			if a.present and a.alive:
				a.hull = 100.0
				a.shield = 100.0
		var w = G.wing
		if w.player != null and w.player.alive():
			w.player.hull = w.T[w.player.type]["hull"]
			if w.player.type == w.ANVIL:
				w.player.shield = w.T[w.ANVIL]["shield"]
	if ammo:
		G.combat.missile_ammo = 168.0
		var p = G.wing.player
		if p != null and p.alive():
			p.msl = maxi(p.msl, 4 if p.type == G.wing.KESTREL else 6)
			if p.type == G.wing.ANVIL:
				p.torps = maxi(p.torps, 2)
				p.bombs = maxi(p.bombs, 4)
			p.heat = 0.0


## the demo buttons: each big moment, once the mission has got to where it can happen
func _pending() -> void:
	if pending == "":
		return
	var mi = G.mission
	pending_t += 1
	if pending_t > 6000 or G.main.mode != "mission":
		pending = ""
		return
	match pending:
		"launch":                                  # PROMETHEUS UNBOUND: she is finished, and the line is clear
			if mi.phase >= 1 and mi.phase < 9:
				mi.prom_pct = 100.0
			if mi.phase == 9:
				pending = ""
		"jump":                                    # GATHERING OF TITANS: the fleet is assembled
			if G.war == G.prom and pending_t > 240:
				mi.prom_bar = 100.0
				mi.phase = 1
				mi.wave = 3
				mi._obj(0, 1)
				mi.jump_ready = true
				mi.go_tartarus()
				pending = ""
		"finale":                                  # TITANOMACHY: everything round the Throne is down; the eye goes
			if mi.phase >= 1 and not G.cut.active and pending_t > 120:
				var ta = G.tartarus
				for q in ta.parts:
					if q.kind != "throne" and q.kind != "eye" and q.alive:
						q.alive = false
						if q.node != null:
							q.node.visible = q.kind == "bastion"
							if q.kind == "bastion":
								q.node.scale = Vector3(1, 0.35, 1)
				for q in ta.parts:
					if q.kind == "eye" and q.alive:
						ta._hurt(q, 99999.0, q.pos, true)
				pending = ""


func _process(_d: float) -> void:
	queue_redraw()


func _value(id: String) -> String:
	var mi = G.mission
	match id:
		"level":
			return "%d  %s" % [pick_level + 1, mi.LEVELS[pick_level]["name"]]
		"cp":
			return "%d" % pick_cp if pick_cp > 0 else "NONE"
		"enemies":
			return "OFF" if G.no_enemies else "ON"
		"god":
			return "ON" if god else "OFF"
		"ammo":
			return "ON" if ammo else "OFF"
		"speed":
			return "x%d" % speed
		"zone":
			return G.theatre.ZONES[pick_zone]["name"]
	return ""


func _text(s: String, pos: Vector2, c: Color, size: int = 13, align: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = 400.0) -> void:
	draw_string(font, pos + Vector2(1, 1), s, align, w, size, Color(0, 0, 0, 0.7 * c.a))
	draw_string(font, pos, s, align, w, size, c)


func _draw() -> void:
	var px := get_viewport_rect().size
	ui = clampf(px.y / 720.0, 1.0, 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ui, ui))
	vs = px / ui
	_hit.clear()
	if not open:
		var tag := "ADMIN BUILD 1.2  -  F10" + ("   /   DEMO  -  ENEMIES OFF" if G.no_enemies else "")
		_text(tag, Vector2(vs.x * 0.5 - 200, vs.y - 6), Color(PAL["green"] if G.no_enemies else PAL["amber"], 0.6), 10, HORIZONTAL_ALIGNMENT_CENTER, 400)
		return
	var w := 440.0
	var x0 := vs.x - w - 20.0
	var r := Rect2(x0, 16, w, vs.y - 32)
	draw_rect(r, Color(0.01, 0.03, 0.07, 0.93))
	draw_rect(r, Color(PAL["amber"], 0.6), false, 1.0)
	_text("ADMIN PANEL", Vector2(x0 + 18, 42), PAL["amber"], 16)
	_text("game paused  -  F10 or ESC closes", Vector2(x0 + 18, 60), Color(PAL["grey"], 0.6), 10)
	var y := 84.0
	var gap := clampf((vs.y - 120.0) / rows.size(), 15.0, 22.0)
	var mp := get_viewport().get_mouse_position() / ui
	for row in rows:
		if row[0] == "":
			_text(row[1], Vector2(x0 + 18, y + 4), Color(PAL["cyan"], 0.8), 10)
			y += gap
			continue
		var rr := Rect2(x0 + 10, y - gap * 0.72, w - 20, gap)
		var hot := rr.has_point(mp)
		if hot:
			draw_rect(rr, Color(PAL["amber"], 0.12))
		var v := _value(row[0])
		_text(row[1], Vector2(x0 + 26, y), PAL["white"] if hot else PAL["grey"], 12)
		if v != "":
			var vx := x0 + w - 200
			_text("<", Vector2(vx, y), PAL["amber"], 12)
			_text(v, Vector2(vx + 14, y), PAL["green"] if v == "ON" else PAL["cyan"], 12, HORIZONTAL_ALIGNMENT_CENTER, 150)
			_text(">", Vector2(vx + 172, y), PAL["amber"], 12)
			_hit.append([Rect2(vx - 6, rr.position.y, 22, gap), row[0], -1])
			_hit.append([Rect2(vx + 166, rr.position.y, 22, gap), row[0], 1])
		_hit.append([rr, row[0], 0])
		y += gap
