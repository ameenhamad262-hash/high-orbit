extends Control
## menu.gd - the title screen and every other menu: the campaign's missions, free play, controls, settings, the pause
## menu and the result screen after a mission. It is drawn in the style of the cockpit display, over the live 3D
## scene (the support fleet drops out of slipspace behind the title).
##
## Keys: UP/DOWN (or W/S) move, LEFT/RIGHT change a setting, ENTER or SPACE choose, ESC goes back. The mouse works too.
## Screens: "main", "missions", "skirmish", "controls", "settings", "pause", "result".

const PAL := [Color8(110, 225, 255), Color8(255, 196, 90), Color8(255, 96, 84), Color8(130, 255, 175), Color8(200, 215, 235),
	Color8(255, 255, 255)]
const CYAN := 0
const AMBER := 1
const RED := 2
const GREEN := 3
const GREY := 4
const WHITE := 5

const CONTROLS := [
	["FLYING", [["W  /  S", "more / less thrust (S backs off)"], ["A  /  D", "turn left / right"], ["R  /  F", "climb / dive"],
		["MOUSE", "look round the ship"], ["WHEEL", "zoom"], ["C", "cinematic cameras"]]],
	["WEAPONS", [["CLICK  /  M", "missile salvo"], ["SPACE", "main gun (charges, then fires ahead)"], ["V", "bow guns (Meridian)  /  all lasers on target (Dawnbreaker)"],
		["HOLD  B", "every broadside on your target (they fire on their own)"], ["HOLD  G", "point-defence guns on your target"], ["P", "pod barrage"], ["N", "warhead"],
		["T", "next target"]]],
	["FIGHTERS", [["L  /  SHIFT L", "launch / recall the ship's fighters"], ["MOUSE   W  S", "flying one: steer, throttle"],
		["SHIFT   A  D", "boost (cruise drive far out), roll"], ["CLICK   R-CLICK", "guns, Viper missile (when locked)"],
		["F   C   R", "next target, cockpit / chase view, land"]]],
	["MAP", [["TAB", "the tactical map"], ["1 - 5", "pick a place (on the map)"], ["J", "jump the fleet there (on the map)"],
		["E", "Anvil: drop bombs on a close pass"]]],
	["GAME", [["ESC", "pause menu"], ["U", "call the support fleet (when it can jump)"], ["Q", "graphics quality"], ["K", "sound on / off"],
		["+  /  -", "display bigger / smaller"], ["F1", "hide the display"]]],
	["FREE PLAY ONLY", [["J", "the alien fleet jumps in"], ["U", "the support fleet jumps in"], ["H", "automatic show"], ["X", "reset the battle"],
		["ENTER", "type a command"]]],
]

var screen := "main"
var back_to := "main"                          # where ESC goes from controls / settings
var sel := 0
var mission_sel := 0
var items: Array = []                          # [id, text, description, enabled]
var _rects: Array = []                         # where each item was drawn (display units)
var _arrows: Array = []                        # settings: [left rect, right rect] for each row
var font: Font
var ui := 1.0
var vs := Vector2(1600, 900)
var open_t := 0
var _confirm_reset := false
var _up_state := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Avenir Next", "Helvetica Neue", "DejaVu Sans", "Liberation Sans", "Arial"])
	sf.multichannel_signed_distance_field = true
	sf.msdf_pixel_range = 8
	font = sf


func _process(_d: float) -> void:
	if visible:
		open_t += 1
		queue_redraw()
		if screen == "main" and G.updater.state != _up_state:     # the update offer changed: redo the list
			_up_state = G.updater.state
			var keep := sel
			_build()
			sel = clampi(keep, 0, items.size() - 1)


# ================================================================= opening screens
func open(s: String) -> void:
	screen = s
	visible = true
	open_t = 0
	_confirm_reset = false
	_build()
	sel = 0
	if s == "missions":
		sel = mission_sel
	_skip_disabled(1)


func open_main() -> void:
	open("main")
	G.patch.started_ok()
	G.updater.check()


func open_pause() -> void:
	back_to = "pause"
	open("pause")
	G.main.paused = true


func open_result() -> void:
	open("result")


func close() -> void:
	visible = false
	back_to = "main"


func _build() -> void:
	items.clear()
	var p = G.profile
	match screen:
		"main":
			var started: bool = p.started()
			var nm: int = p.next_mission()
			var cont := "CONTINUE CAMPAIGN" if started else "START CAMPAIGN"
			var nd: String = "Mission %d  -  %s" % [nm + 1, G.mission.LEVELS[nm]["name"].capitalize()]
			items.append(["campaign", cont, nd, true])
			items.append(["missions", "MISSIONS", "Choose any mission you have reached", true])
			items.append(["skirmish", "SKIRMISH", "Set up a battle: your fleet, the enemy, where, how hard", true])
			items.append(["free", "FREE PLAY", "The open battle: call the alien fleet and the support fleet when you like", true])
			items.append(["pilot", "FLY A FIGHTER", "Pick a Kestrel or an Anvil and launch from the Dawnbreaker's hangar into the battle", true])
			items.append(["flight", "FREE FLIGHT", "No enemy anywhere: your pick of fighter, the cruise drive and the whole map", true])
			items.append(["controls", "CONTROLS", "Every key in the game", true])
			items.append(["settings", "SETTINGS", "Graphics, display size, sound", true])
			var up = G.updater
			match up.state:
				"available":
					items.append(["update", "UPDATE TO %s" % up.latest, "Download and install version %s in place. Your progress is kept." % up.latest, true])
				"downloading":
					items.append(["update", "DOWNLOADING %s" % up.latest, "The game restarts into the new version when it is done", true])
				"ready":
					items.append(["update", "RESTART INTO %s" % up.latest, "The update is downloaded and checked", true])
				"manual":
					items.append(["update", "VERSION %s IS OUT" % up.latest, "This one needs the new installer: opens its download page", true])
			items.append(["quit", "QUIT", "Back to the desktop", true])
		"missions":
			for i in G.mission.LEVELS.size():
				var d: Dictionary = G.mission.LEVELS[i]
				items.append(["m%d" % i, d["name"], d["kind"], true])
			items.append(["back", "BACK", "", true])
		"fighter":
			items.append(["fk", "KESTREL", "VF-11 Dawn Talons", true])
			items.append(["fa", "ANVIL", "VA-27 Hammerfall", true])
			items.append(["back", "BACK", "", true])
		"skirmish":
			items.append(["sk_ship", "YOUR FLEET", "", true])
			items.append(["sk_enemy", "ENEMY", "", true])
			items.append(["sk_fighters", "ALIEN FIGHTERS", "", true])
			items.append(["sk_where", "WHERE", "", true])
			items.append(["sk_diff", "DIFFICULTY", "", true])
			items.append(["sk_start", "START THE BATTLE", "", true])
			items.append(["back", "BACK", "", true])
		"controls":
			items.append(["back", "BACK", "", true])
		"settings":
			items.append(["quality", "GRAPHICS", "", true])
			items.append(["hud", "DISPLAY SIZE", "", true])
			items.append(["volume", "VOLUME", "", true])
			items.append(["fullscreen", "FULLSCREEN", "", true])
			items.append(["shake", "CAMERA SHAKE", "", true])
			items.append(["updates", "CHECK FOR UPDATES", "", true])
			if back_to == "main":
				items.append(["reset", "RESET CAMPAIGN", "Lock every mission again", true])
			items.append(["back", "BACK", "", true])
		"pause":
			items.append(["resume", "RESUME", "", true])
			if G.main.mode == "mission":
				items.append(["restart", "RESTART MISSION", "", true])
			else:
				items.append(["reset_battle", "RESET THE BATTLE", "", true])
			items.append(["controls", "CONTROLS", "", true])
			items.append(["settings", "SETTINGS", "", true])
			items.append(["menu", "QUIT TO MAIN MENU", "", true])
		"result":
			var m = G.mission
			if m.result == "win" and m.is_campaign() and m.level < m.LEVELS.size() - 1:
				items.append(["next", "NEXT MISSION", G.mission.LEVELS[m.level + 1]["name"], true])
			if m.result != "win" and m.checkpoint > 0 and m.is_campaign():
				items.append(["cp", "RETRY FROM CHECKPOINT %d" % m.checkpoint, "", true])
			items.append(["restart", "RETRY" if m.result != "win" else "PLAY AGAIN", "", true])
			if m.level == m.SKIRMISH:
				items.append(["skirmish", "SKIRMISH SETUP", "", true])
			else:
				items.append(["missions", "MISSIONS", "", true])
			items.append(["menu", "MAIN MENU", "", true])


func _skip_disabled(dir: int) -> void:
	for k in items.size():
		if items[sel][3]:
			return
		sel = posmod(sel + dir, items.size())


# ================================================================= input
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed:
		var k := (event as InputEventKey).keycode
		match k:
			KEY_UP, KEY_W:
				_move(-1)
			KEY_DOWN, KEY_S:
				_move(1)
			KEY_LEFT, KEY_A:
				_change(-1)
			KEY_RIGHT, KEY_D:
				_change(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if not event.echo:
					_activate(sel)
			KEY_ESCAPE, KEY_BACKSPACE:
				if not event.echo:
					_back()
			KEY_E:                                 # admin builds: the ENEMIES switch, for showing the game
				if G.admin and screen == "missions" and not event.echo:
					G.fleet.set_enemies(G.no_enemies)
					_tick()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mp: Vector2 = (event as InputEventMouseMotion).position / ui
		for i in _rects.size():
			if _rects[i].has_point(mp) and items[i][3]:
				if sel != i:
					sel = i
					_tick()
					if screen == "missions" and i < G.mission.LEVELS.size():
						mission_sel = i
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.pressed and b.button_index == MOUSE_BUTTON_LEFT:
			var mp := b.position / ui
			for i in _arrows.size():
				var ar: Array = _arrows[i]
				if ar.size() == 2:
					if ar[0].has_point(mp):
						sel = i
						_change(-1)
						get_viewport().set_input_as_handled()
						return
					if ar[1].has_point(mp):
						sel = i
						_change(1)
						get_viewport().set_input_as_handled()
						return
			for i in _rects.size():
				if _rects[i].has_point(mp) and items[i][3]:
					sel = i
					_activate(i)
					break
			if screen == "missions" and _launch_rect.has_point(mp):
				_launch(mission_sel)
			if screen == "missions" and G.admin and _enemy_rect.has_point(mp):
				G.fleet.set_enemies(G.no_enemies)
				_tick()
		elif b.pressed and b.button_index == MOUSE_BUTTON_RIGHT:
			_back()
		get_viewport().set_input_as_handled()


func _tick() -> void:
	if G.sfx != null:
		G.sfx.play_at("tick", G.cam.global_position, -14.0, 1.8)


func _click() -> void:
	if G.sfx != null:
		G.sfx.play_at("door", G.cam.global_position, -10.0, 1.5)


func _move(d: int) -> void:
	if items.is_empty():
		return
	_confirm_reset = false
	for k in items.size():
		sel = posmod(sel + d, items.size())
		if items[sel][3]:
			break
	if screen == "missions" and sel < G.mission.LEVELS.size():
		mission_sel = sel
	_tick()


func _back() -> void:
	_click()
	match screen:
		"main":
			pass
		"missions", "skirmish", "fighter":
			open("main")
		"controls", "settings":
			G.profile.save_file()
			if back_to == "pause":
				open("pause")
			else:
				open("main")
		"pause":
			_resume()
		"result":
			G.main.to_menu()


func _resume() -> void:
	close()
	G.main.paused = false


func _activate(i: int) -> void:
	if i < 0 or i >= items.size() or not items[i][3]:
		return
	var id: String = items[i][0]
	_click()
	match id:
		"campaign":
			mission_sel = G.profile.next_mission()
			open("missions")
		"missions":
			open("missions")
		"free":
			G.main.start_free()
		"pilot", "flight":
			fighter_for = items[sel][0]
			open("fighter")
		"fk", "fa":
			var ft: int = 0 if items[sel][0] == "fk" else 1
			if fighter_for == "flight":
				G.main.start_flight(ft)
			else:
				G.main.start_pilot(ft)
		"skirmish":
			open("skirmish")
		"sk_start":
			G.main.start_skirmish(G.mission.sk)
		"sk_ship", "sk_enemy", "sk_fighters", "sk_where", "sk_diff":
			_change(1)
		"cp":
			G.main.start_mission(G.main.last_level, G.mission.checkpoint)
		"controls":
			back_to = "pause" if screen == "pause" else "main"
			open("controls")
		"settings":
			back_to = "pause" if screen == "pause" else "main"
			open("settings")
		"quit":
			G.profile.save_file()
			get_tree().quit()
		"back":
			_back()
		"resume":
			_resume()
		"restart":
			G.main.start_mission(G.main.last_level)
		"reset_battle":
			G.main.reset_all()
			_resume()
		"menu":
			G.main.to_menu()
		"next":
			mission_sel = G.mission.level + 1
			G.main.start_mission(mission_sel)
		"reset":
			if _confirm_reset:
				var p = G.profile
				p.unlocked = 1
				for k in p.done.size():
					p.done[k] = false
					p.bonus[k] = false
					p.best[k] = 0
				p.save_file()
				_confirm_reset = false
				G.main.say("Campaign reset")
			else:
				_confirm_reset = true
		"update":
			match G.updater.state:
				"available":
					G.updater.download()
				"ready":
					G.updater.restart()
				"manual":
					G.updater.open_page()
			_build()
		"quality", "hud", "volume", "fullscreen", "shake", "updates":
			_change(1)
		_:
			if id.begins_with("m"):
				if mission_sel == i:
					_launch(i)
				mission_sel = i


func _launch(i: int) -> void:
	if G.profile.is_open(i):
		G.main.start_mission(i)


## LEFT / RIGHT on a settings row
func _change(d: int) -> void:
	if (screen != "settings" and screen != "skirmish") or sel >= items.size():
		return
	var p = G.profile
	var sk: Dictionary = G.mission.sk
	match items[sel][0]:
		"sk_ship":                                 # the Prometheus once she is launched
			var n := 3 if G.profile.prom_ready() else 2
			sk["ship"] = posmod(sk["ship"] + d, n)
			_tick()
			return
		"sk_enemy":
			sk["enemy"] = posmod(sk["enemy"] + d, G.mission.SK_ENEMY.size())
			_tick()
			return
		"sk_fighters":
			sk["fighters"] = not sk["fighters"]
			_tick()
			return
		"sk_where":
			sk["where"] = posmod(sk["where"] + 1 + d, 5) - 1
			_tick()
			return
		"sk_diff":
			sk["diff"] = posmod(sk["diff"] + d, 3)
			_tick()
			return
		"quality":
			p.quality = posmod(p.quality + d, 3)
		"hud":
			p.hud_mul = clampf(snappedf(p.hud_mul + d * 0.1, 0.1), 0.6, 2.2)
		"volume":
			p.volume = clampf(snappedf(p.volume + d * 0.1, 0.1), 0.0, 1.0)
		"fullscreen":
			p.fullscreen = not p.fullscreen
		"shake":
			p.shake = not p.shake
		"updates":
			p.check_updates = not p.check_updates
		_:
			return
	p.apply()
	_tick()


func _value(id: String) -> String:
	var p = G.profile
	match id:
		"quality":
			return ["FAST", "HIGH", "CINEMATIC"][p.quality]
		"hud":
			return "%d%%" % roundi(p.hud_mul * 100)
		"volume":
			return "%d%%" % roundi(p.volume * 100)
		"fullscreen":
			return "ON" if p.fullscreen else "OFF"
		"shake":
			return "ON" if p.shake else "OFF"
		"updates":
			return "ON" if p.check_updates else "OFF"
		"sk_ship":
			return ["MERIDIAN ALONE", "DAWNBREAKER GROUP", "PROMETHEUS GROUP"][G.mission.sk["ship"]]
		"sk_enemy":
			return G.mission.SK_ENEMY[G.mission.sk["enemy"]][0]
		"sk_fighters":
			return "ON" if G.mission.sk["fighters"] else "OFF"
		"sk_where":
			var w: int = G.mission.sk["where"]
			return "HIGH ORBIT" if w < 0 else G.theatre.ZONES[w]["name"]
		"sk_diff":
			return ["EASY", "NORMAL", "HARD"][G.mission.sk["diff"]]
	return ""


# ================================================================= drawing helpers
func _c(p: int, a: float) -> Color:
	var c: Color = PAL[p]
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))


func text(s: String, pos: Vector2, p: int, a: float, size: int, align: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = 1400.0) -> void:
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	draw_string(font, Vector2(x + 1, pos.y + 1.5), s, align, w, size, Color(0, 0, 0, a * 0.75))
	draw_string(font, Vector2(x, pos.y), s, align, w, size, _c(p, a))


## letters spread apart (titles)
func spaced(s: String, pos: Vector2, p: int, a: float, size: int, gap: float) -> float:
	var x := pos.x
	for ch in s:
		draw_string(font, Vector2(x + 1, pos.y + 2), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, a * 0.6))
		draw_string(font, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _c(p, a))
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + gap
	return x - gap


## a paragraph broken into lines that fit `w`; returns the y under the last line
func para(s: String, pos: Vector2, w: float, p: int, a: float, size: int, lh: float) -> float:
	var y := pos.y
	var line := ""
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and line != "":
			text(line, Vector2(pos.x, y), p, a, size)
			y += lh
			line = word
		else:
			line = t
	if line != "":
		text(line, Vector2(pos.x, y), p, a, size)
		y += lh
	return y


func keycap(k: String, pos: Vector2, a: float, size: int = 12) -> float:
	var w := font.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14.0
	var r := Rect2(pos.x, pos.y - size - 4, w, size + 10)
	draw_rect(r, Color(0.05, 0.08, 0.11, 0.85 * a))
	draw_rect(r, _c(CYAN, 0.75 * a), false, 1.0)
	draw_line(Vector2(r.position.x + 2, r.end.y - 1), Vector2(r.end.x - 2, r.end.y - 1), _c(CYAN, 0.35 * a), 2.0)
	text(k, Vector2(pos.x + 7, pos.y), WHITE, a, size)
	return w


func panel(r: Rect2, a: float) -> void:
	draw_rect(r, Color(0.02, 0.035, 0.05, 0.82 * a))
	draw_rect(r, _c(CYAN, 0.22 * a), false, 1.0)
	var k := 12.0                                 # bright corners
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx := 1.0 if c.x == r.position.x else -1.0
		var sy := 1.0 if c.y == r.position.y else -1.0
		draw_line(c, c + Vector2(sx * k, 0), _c(CYAN, 0.9 * a), 1.5)
		draw_line(c, c + Vector2(0, sy * k), _c(CYAN, 0.9 * a), 1.5)


func left_shade(w: float, a: float) -> void:
	var cols := PackedColorArray([Color(0, 0.01, 0.02, 0.88 * a), Color(0, 0.01, 0.02, 0.0), Color(0, 0.01, 0.02, 0.0),
		Color(0, 0.01, 0.02, 0.88 * a)])
	draw_rect(Rect2(0, 0, w * 0.55, vs.y), Color(0, 0.01, 0.02, 0.88 * a))
	draw_polygon(PackedVector2Array([Vector2(w * 0.55, 0), Vector2(w * 1.3, 0), Vector2(w * 1.3, vs.y), Vector2(w * 0.55, vs.y)]), cols)


# ================================================================= the screens
func _draw() -> void:
	var px := get_viewport_rect().size
	ui = clampf(px.y / 720.0, 1.0, 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ui, ui))
	vs = px / ui
	_rects.clear()
	_arrows.clear()
	_launch_rect = Rect2()
	var a := clampf(open_t / 14.0, 0.0, 1.0)
	match screen:
		"main":
			_draw_main(a)
		"missions":
			_draw_missions(a)
		"controls":
			_draw_controls(a)
		"settings":
			_draw_settings(a)
		"skirmish":
			_draw_skirmish(a)
		"fighter":
			_draw_fighter(a)
		"pause":
			_draw_pause(a)
		"result":
			_draw_result(a)


func _title(x: float, y: float, a: float, big: bool) -> void:
	var size := 64 if big else 34
	var end := spaced("HIGH ORBIT", Vector2(x, y), WHITE, a, size, 10.0 if big else 6.0)
	var glow := 0.55 + 0.25 * sin(open_t * 0.03)
	draw_line(Vector2(x, y + 16), Vector2(end, y + 16), _c(AMBER, glow * a), 2.0)
	draw_line(Vector2(x, y + 16), Vector2(x + 60, y + 16), _c(AMBER, a), 4.0)
	if big:
		spaced("HUMANITY'S LAST STAND", Vector2(x + 2, y + 42), GREY, 0.85 * a, 14, 5.0)


## a column of menu items; returns the y under it
func _list(x: float, y: float, a: float, size: int = 20, gap: float = 42.0, w: float = 330.0) -> float:
	for i in items.size():
		var it: Array = items[i]
		var on := i == sel
		var enabled: bool = it[3]
		var r := Rect2(x - 14, y - size - 6, w, size + 18)
		_rects.append(r)
		if on:
			draw_rect(r, Color(0.43, 0.88, 1.0, 0.08 * a))
			draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), _c(AMBER, a))
		var p := WHITE if on else (GREY if enabled else GREY)
		var al := a * (1.0 if on else (0.78 if enabled else 0.3))
		text(it[1], Vector2(x, y), p, al, size)
		y += gap
	return y


func _footer(a: float, keys: String) -> void:
	text(keys, Vector2(vs.x - 40, vs.y - 30), GREY, 0.6 * a, 12, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_main(a: float) -> void:
	left_shade(560, a)
	var x := 70.0
	var ty := clampf(vs.y * 0.235, 110.0, 170.0)
	_title(x, ty, a, true)
	var ly := ty + 108.0
	var gap := clampf((vs.y - 120.0 - ly) / maxf(items.size(), 1.0), 22.0, 42.0)  # ten rows still clear the lines below
	var y := _list(x, ly, a, 20 if gap >= 38.0 else (17 if gap >= 28.0 else 15), gap)
	if sel < items.size() and items[sel][2] != "":
		text(items[sel][2], Vector2(x, y + 10), CYAN, 0.8 * a, 13)
	var p = G.profile
	var won := 0
	var stars := 0
	for i in p.done.size():
		won += 1 if p.done[i] else 0
		stars += 1 if p.bonus[i] else 0
	text("CAMPAIGN  %d / %d    BONUS  %d / %d" % [won, p.done.size(), stars, p.done.size()], Vector2(x, vs.y - 58), GREY, 0.6 * a, 12)
	var up = G.updater
	var note := ""
	match up.state:
		"checking":
			note = "   /   LOOKING FOR UPDATES"
		"downloading":
			note = "   /   DOWNLOADING %s  %d%%" % [up.latest, roundi(up.progress() * 100)]
		"failed":
			if up.url != "":                  # (a failed check when offline is not worth a line; a failed download is)
				note = "   /   UPDATE: " + up.error.to_upper()
	if G.patch.skipped != "":
		note += "   /   UPDATE %s DID NOT START, SET ASIDE" % G.patch.skipped
	text("VERSION %s%s   /   EVERY SHIP, PLANET, TEXTURE AND SOUND IS MADE IN CODE   /   GODOT 4.7" % [G.patch.version(), note], Vector2(x, vs.y - 34), GREY, 0.45 * a, 11)
	_footer(a, "UP / DOWN  move      ENTER  choose")


func _draw_missions(a: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0.01, 0.02, 0.45 * a))
	left_shade(460, a)
	var x := 70.0
	_title(x, 92, a, false)
	text("MISSIONS", Vector2(x, 140), AMBER, a, 15)
	var p = G.profile
	var y := 196.0
	var rh := clampf((vs.y - 290.0) / G.mission.LEVELS.size(), 30.0, 52.0)       # fifteen missions: the rows close up
	var fs := 18 if rh >= 44.0 else (16 if rh >= 36.0 else 14)
	var big := rh >= 44.0
	for i in items.size():
		var it: Array = items[i]
		var on := i == sel
		var is_m: bool = i < G.mission.LEVELS.size()
		var r := Rect2(x - 14, y - (26 if big else fs + 4), 360, (rh - 8.0) if is_m else 34)
		_rects.append(r)
		if on:
			draw_rect(r, Color(0.43, 0.88, 1.0, 0.08 * a))
			draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), _c(AMBER, a))
		elif is_m and i == mission_sel:
			draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), _c(CYAN, 0.6 * a))
		if is_m:
			var open: bool = p.is_open(i)
			text("%d" % (i + 1), Vector2(x, y), AMBER if open else GREY, a * (1.0 if open else 0.35), fs)
			text(it[1], Vector2(x + 30, y), WHITE if on else GREY, a * (1.0 if open else 0.35), fs)
			var st := "LOCKED"
			var sc := GREY
			if p.done[i]:
				st = "COMPLETE" + ("   BONUS" if p.bonus[i] else "")
				sc = GREEN
			elif open:
				st = it[2]
				sc = CYAN
			text(st, Vector2(x + 30, y + (15 if big else 12)), sc, 0.75 * a * (1.0 if open else 0.6), 10 if big else 9)
			y += rh
		else:
			y += 14
			r.position.y = y - 22
			_rects[i] = r
			if on:
				draw_rect(r, Color(0.43, 0.88, 1.0, 0.08 * a))
				draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), _c(AMBER, a))
			text(it[1], Vector2(x, y), WHITE if on else GREY, a * (1.0 if on else 0.78), 18)
	_mission_card(mission_sel, a)
	_footer(a, "UP / DOWN  choose      ENTER  launch      ESC  back")


var _launch_rect := Rect2()
var _enemy_rect := Rect2()


func _mission_card(i: int, a: float) -> void:
	var d: Dictionary = G.mission.LEVELS[i]
	var p = G.profile
	var open: bool = p.is_open(i)
	var cx := maxf(500.0, vs.x * 0.42)
	var r := Rect2(cx, 70, minf(640.0, vs.x - cx - 50), vs.y - 150)
	panel(r, a)
	var x := r.position.x + 30
	var w := r.size.x - 60
	var y := r.position.y + 46
	text("MISSION %d   /   %s" % [i + 1, d["kind"]], Vector2(x, y), AMBER, a, 13)
	y += 38
	spaced(d["name"], Vector2(x, y), WHITE, a, 30, 4.0)
	y += 24
	text(d["where"] + "      " + d["ship"], Vector2(x, y), GREY, 0.75 * a, 11)
	y += 22
	if i < G.mission.LADDER.size():               # PROJECT TITAN: how far along the Prometheus is
		var lad: Array = G.mission.LADDER[i]
		text("PROJECT TITAN  /  ESV PROMETHEUS  %d%%   %s" % [lad[1], lad[2]], Vector2(x, y), AMBER, 0.8 * a, 11)
		draw_rect(Rect2(x, y + 6, 220, 4), _c(GREY, 0.3 * a))
		draw_rect(Rect2(x, y + 6, 220 * lad[1] / 100.0, 4), _c(AMBER, 0.85 * a))
		y += 18
	else:
		text("ESV PROMETHEUS  /  IN SERVICE", Vector2(x, y), GREEN, 0.8 * a, 11)
		y += 18
	y += 12
	y = para(d["brief"], Vector2(x, y), w, WHITE, 0.88 * a, 14, 21)
	y += 14
	text("OBJECTIVES", Vector2(x, y), CYAN, a, 12)
	y += 22
	for g in d["goals"]:
		draw_rect(Rect2(x, y - 9, 8, 8), _c(CYAN, 0.8 * a), false, 1.0)
		text(g, Vector2(x + 18, y), WHITE, 0.85 * a, 13)
		y += 20
	draw_colored_polygon(PackedVector2Array([Vector2(x + 4, y - 11), Vector2(x + 9, y - 5), Vector2(x + 4, y + 1), Vector2(x - 1, y - 5)]),
		_c(GREEN if p.bonus[i] else AMBER, 0.9 * a))
	text("BONUS   " + d["bonus"], Vector2(x + 18, y), GREEN if p.bonus[i] else AMBER, 0.85 * a, 13)
	y += 30
	y = para("TIP   " + d["tip"], Vector2(x, y), w, GREY, 0.75 * a, 12, 18)
	if p.best[i] > 0:
		text("BEST TIME  " + G.mission.time_text(p.best[i]), Vector2(x, y + 10), GREY, 0.75 * a, 12)
	var br := Rect2(x - 4, r.end.y - 62, 250, 40)
	if open:
		_launch_rect = br
		var pulse := 0.75 + 0.25 * sin(open_t * 0.08)
		draw_rect(br, Color(1.0, 0.77, 0.35, 0.16 * a * pulse))
		draw_rect(br, _c(AMBER, a), false, 1.5)
		text("LAUNCH MISSION   ENTER", Vector2(br.position.x + 18, br.position.y + 26), AMBER, a, 15)
		if G.admin:                                # the demo switch: a mission with no aliens, to show it off
			var er := Rect2(br.end.x + 16, br.position.y, 250, 40)
			_enemy_rect = er
			var on: bool = not G.no_enemies
			draw_rect(er, Color(0.4, 1.0, 0.6, 0.08 * a) if not on else Color(1, 0.4, 0.35, 0.08 * a))
			draw_rect(er, _c(GREEN if not on else RED, 0.8 * a), false, 1.2)
			text("ENEMIES  " + ("ON" if on else "OFF  (DEMO)"), Vector2(er.position.x + 16, er.position.y + 19), GREEN if not on else RED, a, 14)
			text("E or click to switch", Vector2(er.position.x + 16, er.position.y + 33), GREY, 0.7 * a, 10)
	else:
		text("LOCKED  -  WIN MISSION %d TO OPEN IT" % i, Vector2(x, br.position.y + 26), GREY, 0.6 * a, 13)


func _draw_controls(a: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0.01, 0.02, 0.6 * a))
	var x0 := 70.0
	_title(x0, 92, a, false)
	text("CONTROLS", Vector2(x0, 140), AMBER, a, 15)
	var col_w := (vs.x - 140) / 2.0
	var y0 := 190.0
	var ys := [y0, y0]
	for gi in CONTROLS.size():
		var g: Array = CONTROLS[gi]
		var c := 0 if gi % 2 == 0 else 1
		var x := x0 + c * col_w
		var y: float = ys[c]
		text(g[0], Vector2(x, y), CYAN, a, 13)
		y += 26
		for row in g[1]:
			keycap(row[0], Vector2(x, y), a, 12)
			text(row[1], Vector2(x + 150, y), WHITE, 0.85 * a, 13)
			y += 27
		ys[c] = y + 18
	var by: float = maxf(ys[0], ys[1]) + 10
	_list(x0, minf(by, vs.y - 60), a, 18)
	_footer(a, "ESC  back")


func _draw_settings(a: float) -> void:
	if back_to == "main":
		left_shade(560, a)
	else:
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0.01, 0.02, 0.6 * a))
	var x := 70.0
	_title(x, 92, a, false)
	text("SETTINGS", Vector2(x, 140), AMBER, a, 15)
	var y := 210.0
	for i in items.size():
		var it: Array = items[i]
		var on := i == sel
		var r := Rect2(x - 14, y - 26, 470, 38)
		_rects.append(r)
		if on:
			draw_rect(r, Color(0.43, 0.88, 1.0, 0.08 * a))
			draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), _c(AMBER, a))
		var label: String = it[1]
		if it[0] == "reset" and _confirm_reset:
			label = "RESET CAMPAIGN  -  PRESS AGAIN TO CONFIRM"
		text(label, Vector2(x, y), RED if (it[0] == "reset" and _confirm_reset) else (WHITE if on else GREY), a * (1.0 if on else 0.8), 17)
		var v := _value(it[0])
		if v != "":
			var vx := x + 300
			var l := Rect2(vx - 6, y - 20, 22, 26)
			var rr := Rect2(vx + 126, y - 20, 22, 26)
			_arrows.append([l, rr])
			text("<", Vector2(vx, y), AMBER if on else GREY, a, 17)
			text(v, Vector2(vx + 72, y), WHITE if on else CYAN, a, 16, HORIZONTAL_ALIGNMENT_CENTER, 120)
			text(">", Vector2(vx + 132, y), AMBER if on else GREY, a, 17)
		else:
			_arrows.append([])
		y += 44
	var hint := ""
	match items[sel][0]:
		"quality":
			hint = "FAST for older computers, CINEMATIC for the best picture. Q changes it in the game."
		"hud":
			hint = "How big the cockpit display is. + and - change it in the game."
		"volume":
			hint = "K turns the sound off and on in the game."
		"fullscreen":
			hint = "Fullscreen, or a maximised window."
		"shake":
			hint = "The camera shakes when the ship is hit or fires its main gun."
		"reset":
			hint = "Locks every mission but the first and clears the best times."
	text(hint, Vector2(x, y + 16), CYAN, 0.75 * a, 13)
	_footer(a, "UP / DOWN  move      LEFT / RIGHT  change      ESC  back")


## the fighter picker (FLY A FIGHTER and FREE FLIGHT): the two types, and what the picked one is like
const FIGHTERS := {
	"fk": ["KESTREL", "Light space-superiority fighter", "The fast one. Turns hard, hits hard with its cannon, and carries four Viper missiles for the Shards.",
		[["TOP SPEED", "2.7 KM/S", 0.95], ["TURN", "FAST", 0.9], ["ARMOUR", "LIGHT", 0.35], ["SHIELD", "NONE", 0.0]],
		"Twin cannon, 4 Viper missiles"],
	"fa": ["ANVIL", "Heavy strike fighter", "Slower and tougher, with its own shield. Built to kill warships: torpedoes, Shrike missiles and bombs.",
		[["TOP SPEED", "1.9 KM/S", 0.65], ["TURN", "STEADY", 0.55], ["ARMOUR", "HEAVY", 0.8], ["SHIELD", "YES", 0.8]],
		"Twin guns, 2 torpedoes, 6 Shrikes, 4 bombs"],
}
var fighter_for := "pilot"


func _draw_fighter(a: float) -> void:
	left_shade(620, a)
	var x := 70.0
	_title(x, 92, a, false)
	text("FREE FLIGHT" if fighter_for == "flight" else "FLY A FIGHTER", Vector2(x, 140), AMBER, a, 15)
	text("Choose your fighter", Vector2(x, 162), GREY, 0.75 * a, 12)
	var y := _list(x, 220, a)
	var id: String = items[sel][0] if sel < items.size() else "fk"
	if not FIGHTERS.has(id):
		id = "fk"
	var f: Array = FIGHTERS[id]
	var cx := maxf(470.0, vs.x * 0.4)
	var cw := minf(520.0, vs.x - cx - 60.0)
	draw_rect(Rect2(cx, 200, cw, 300), Color(0.02, 0.06, 0.1, 0.72 * a))
	draw_rect(Rect2(cx, 200, cw, 300), _c(CYAN, 0.45 * a), false, 1.0)
	text(f[0], Vector2(cx + 24, 240), WHITE, a, 24)
	text(f[1].to_upper(), Vector2(cx + 24, 264), AMBER, 0.9 * a, 12)
	var yy := 296.0
	for line in _wrap_text(f[2], cw - 48, 13):
		text(line, Vector2(cx + 24, yy), GREY, 0.85 * a, 13)
		yy += 18
	yy += 10
	for st in f[3]:
		text(st[0], Vector2(cx + 24, yy), GREY, 0.8 * a, 11)
		text(st[1], Vector2(cx + cw - 24, yy), CYAN, a, 11, HORIZONTAL_ALIGNMENT_RIGHT, 160)
		draw_rect(Rect2(cx + 130, yy - 9, cw - 290, 6), _c(CYAN, 0.18 * a))
		draw_rect(Rect2(cx + 130, yy - 9, (cw - 290) * st[2], 6), _c(CYAN, 0.8 * a))
		yy += 22
	text(f[4].to_upper(), Vector2(cx + 24, yy + 10), AMBER, 0.85 * a, 11)
	_footer(a, "UP / DOWN  choose      ENTER  launch      ESC  back      C  cockpit / third person in flight")


func _wrap_text(s: String, w: float, size: int) -> Array:
	var out: Array = []
	var line := ""
	for word in s.split(" "):
		var t := word if line == "" else line + " " + word
		if font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and line != "":
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out


func _draw_skirmish(a: float) -> void:
	left_shade(620, a)
	var x := 70.0
	_title(x, 92, a, false)
	text("SKIRMISH", Vector2(x, 140), AMBER, a, 15)
	var y := 210.0
	for i in items.size():
		var it: Array = items[i]
		var on := i == sel
		var r := Rect2(x - 14, y - 26, 560, 38)
		_rects.append(r)
		if on:
			draw_rect(r, Color(0.43, 0.88, 1.0, 0.08 * a))
			draw_rect(Rect2(r.position.x, r.position.y, 3, r.size.y), _c(AMBER, a))
		text(it[1], Vector2(x, y), (AMBER if it[0] == "sk_start" else WHITE) if on else GREY, a * (1.0 if on else 0.8), 17)
		var v := _value(it[0])
		if v != "":
			var vx := x + 250
			_arrows.append([Rect2(vx - 6, y - 20, 22, 26), Rect2(vx + 266, y - 20, 22, 26)])
			text("<", Vector2(vx, y), AMBER if on else GREY, a, 17)
			text(v, Vector2(vx + 142, y), WHITE if on else CYAN, a, 15, HORIZONTAL_ALIGNMENT_CENTER, 240)
			text(">", Vector2(vx + 272, y), AMBER if on else GREY, a, 17)
		else:
			_arrows.append([])
		y += 44 if it[0] != "sk_diff" else 64
	var sk: Dictionary = G.mission.sk
	var e: Array = G.mission.SK_ENEMY[sk["enemy"]]
	var line := "%d destroyers, %d battleships%s%s." % [e[1].count(0), e[1].count(1), ", the carrier" if e[2] else "",
		", and a second group on the flank" if e[3] else ""]
	text(line, Vector2(x, y + 16), CYAN, 0.75 * a, 13)
	_footer(a, "UP / DOWN  move      LEFT / RIGHT  change      ENTER  start      ESC  back")


func _draw_pause(a: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0.01, 0.02, 0.55 * a))
	left_shade(500, a)
	var x := 70.0
	_title(x, 120, a, false)
	text("PAUSED", Vector2(x, 176), AMBER, a, 18)
	var m = G.mission
	if G.main.mode == "mission" and m.level >= 0:
		text(m.title(), Vector2(x, 200), GREY, 0.8 * a, 12)
		var y := 236.0
		for o in m.objectives:
			_objective_line(o, Vector2(x, y), a)
			y += 20
		_list(x, y + 40, a, 18, 38)
	else:
		text("FREE PLAY", Vector2(x, 200), GREY, 0.8 * a, 12)
		_list(x, 260, a, 18, 38)
	_footer(a, "ESC  resume")


func _objective_line(o: Dictionary, pos: Vector2, a: float) -> void:
	var st: int = o["state"]
	var p := GREEN if st == 1 else (RED if st == 2 else (AMBER if o["bonus"] else CYAN))
	var r := Rect2(pos.x, pos.y - 9, 9, 9)
	if st != 0:
		draw_rect(r, _c(p, 0.9 * a))
	else:
		draw_rect(r, _c(p, 0.9 * a), false, 1.0)
	if st == 2:
		draw_line(r.position, r.end, Color(0, 0, 0, a), 1.5)
		draw_line(Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), Color(0, 0, 0, a), 1.5)
	text(("BONUS  " if o["bonus"] else "") + o["text"], Vector2(pos.x + 18, pos.y), p if st != 0 else WHITE, 0.9 * a, 13)


func _draw_result(a: float) -> void:
	var m = G.mission
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0.01, 0.02, 0.5 * a))
	left_shade(620, a)
	var x := 70.0
	var won: bool = m.result == "win"
	var last: bool = won and m.level == m.LEVELS.size() - 1
	text(m.title(), Vector2(x, 110), GREY, 0.85 * a, 14)
	spaced("CAMPAIGN COMPLETE" if last else ("MISSION COMPLETE" if won else "MISSION FAILED"), Vector2(x, 160),
		GREEN if won else RED, a, 40, 5.0)
	text(m.reason, Vector2(x, 192), WHITE, 0.9 * a, 15)
	var y := 236.0
	for o in m.objectives:
		_objective_line(o, Vector2(x, y), a)
		y += 22
	y += 14
	var rows := [["TIME", m.time_text(m.t)], ["ALIEN SHIPS DESTROYED", str(G.fleet.kills)], ["OUR SHIPS LOST", str(m.ship_lost_count())]]
	if won and m.is_campaign() and G.profile.best[m.level] > 0:
		rows.append(["BEST TIME", m.time_text(G.profile.best[m.level])])
	for row in rows:
		text(row[0], Vector2(x, y), GREY, 0.8 * a, 12)
		text(row[1], Vector2(x + 240, y), WHITE, a, 14)
		y += 22
	if last:
		y += 10
		y = para("The invasion is broken. The planet below will never know how close it came. Thank you for playing High Orbit.",
			Vector2(x, y + 4), 480, CYAN, 0.85 * a, 14, 21)
	_list(x, y + 44, a, 18, 38)
	_footer(a, "ENTER  choose      ESC  main menu")
