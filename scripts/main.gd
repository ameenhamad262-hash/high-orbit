extends Node3D
## High Orbit - humanity's last stand (Godot version).
##
## The game opens on the title screen (menu.gd). From there: the campaign's five missions (mission.gd), or free play -
## the open battle below, where every key and typed command works. ESC pauses. Progress and settings are saved
## (profile.gd).
##
## A 5 km human warship, ESV MERIDIAN, hangs in high orbit above a planet. J calls the alien fleet: five destroyers,
## three battleships and a 15 km carrier jump in one after the other - and they are too strong for her. When she is
## lost, U calls the human support fleet: four escorts and the 15 km flagship ESV DAWNBREAKER drop out of slipspace,
## and the player takes command of the flagship. Everything - the ships, the planets, the sky, every texture, every
## sound - is built in code; the project has no image, model or sound files.
##
## Units: 1 unit = 5 m. The game runs 60 steps a second (_physics_process); Godot smooths the motion in between.
##
## W/S ........ speed           A/D ...... turn              R/F ...... up / down
## SPACE ...... main gun        click / M  missile salvo     V ........ bow rail cannons
## hold B ..... broadsides      P ........ pod barrage       N ........ warhead
## hold G ..... point-defence guns at the target              T ........ next target
## J .......... the alien fleet jumps in    U ... the support fleet jumps in (take command of the flagship)
## H .......... automatic show (the whole story)    X ... reset    C ... next camera shot
## mouse ...... look round the ship         wheel ... zoom         Q ... graphics quality    F1 ... hide the display
## K .......... sound on / off      + / - ... display bigger / smaller
## Enter ...... type a command: jump | support | fire | show | reset | rail | broadside | pods | nuke

const Space = preload("res://scripts/space.gd")
const Warship = preload("res://scripts/warship.gd")
const Combat = preload("res://scripts/combat.gd")
const Fleet = preload("res://scripts/fleet.gd")
const Support = preload("res://scripts/support.gd")
const Fx = preload("res://scripts/fx.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const Hud = preload("res://scripts/hud.gd")
const Sfx = preload("res://scripts/sfx.gd")
const Mission = preload("res://scripts/mission.gd")
const Menu = preload("res://scripts/menu.gd")
const Profile = preload("res://scripts/profile.gd")

var auto_pilot := false         # the ship we command turns to its target by itself
var scripted_kill := false      # in the show the flagship's main-gun hit on the carrier is fatal
var fire_t := -1                # frames since the scripted attack started (-1 = none)
var show_on := false            # the automatic show (H) is running
var show_phase := 0             # 0 the Meridian fights, 1 she is lost, 2 the support fleet arrives, 3 the flagship attacks
var phase_t := 0
var hit_shake := 0.0
var flash := 0.0                # a white flash over the whole picture (the reactor, the flagship arriving)
var msg := ""
var msg_t := 0
var typing := false
var cmd := ""
var quality := 2
var frozen := false             # test pictures: stop the clock
var mode := "menu"              # "menu" (the title screen), "mission" or "free" (free play)
var mode_t := 0                 # frames since the mode started
var paused := false
var last_level := 0
var _test := {}
var _test_frames := 0


func _ready() -> void:
	G.main = self
	randomize()
	var t0 := Time.get_ticks_msec()
	G.admin = bool(ProjectSettings.get_setting("high_orbit/admin", false)) or "admin" in OS.get_cmdline_user_args()
	G.profile = Profile.new()
	G.profile.load_file()
	quality = G.profile.quality
	G.space = Space.new()
	add_child(G.space)
	G.fx = Fx.new()
	add_child(G.fx)
	G.combat = Combat.new()
	add_child(G.combat)
	G.wing = preload("res://scripts/wing.gd").new()
	G.meridian = Warship.new()
	G.meridian.setup(0)
	G.meridian.name = "Meridian"
	add_child(G.meridian)
	G.flag = Warship.new()
	G.flag.setup(1)
	G.flag.name = "Dawnbreaker"
	add_child(G.flag)
	G.prom = Warship.new()
	G.prom.setup(3)
	G.prom.name = "Prometheus"
	add_child(G.prom)
	G.ships = [G.meridian, G.flag, G.prom]
	G.dd_proto = Warship.new()
	G.dd_proto.setup(2)
	G.dd_proto.name = "DestroyerModel"
	add_child(G.dd_proto)
	G.war = G.meridian
	G.fleet = Fleet.new()
	add_child(G.fleet)
	G.support = Support.new()
	add_child(G.support)
	add_child(G.wing)                              # (after the ships it carries fighters for)
	G.pilot = preload("res://scripts/pilot.gd").new()
	add_child(G.pilot)
	G.cam = CameraRig.new()
	add_child(G.cam)
	G.sfx = Sfx.new()
	add_child(G.sfx)
	G.mission = Mission.new()
	add_child(G.mission)
	G.cut = preload("res://scripts/cutscene.gd").new()
	add_child(G.cut)
	G.sfx.build()
	G.space.build()
	G.fx.build()
	G.meridian.build()
	G.flag.build()
	G.prom.build()
	G.dd_proto.build()
	G.meridian.sync_visuals()
	G.dd_proto.present = true                    # place its turrets and guns once, then hide it again
	G.dd_proto.sync_visuals()
	G.dd_proto.present = false
	G.support.build()
	G.titans = preload("res://scripts/titans.gd").new()
	add_child(G.titans)
	G.titans.build()
	G.fleet.build()
	G.tartarus = preload("res://scripts/tartarus.gd").new()
	add_child(G.tartarus)
	G.theatre = preload("res://scripts/theatre.gd").new()
	add_child(G.theatre)
	G.theatre.build()
	G.stations = preload("res://scripts/stations.gd").new()
	add_child(G.stations)
	G.stations.build()
	var layer := CanvasLayer.new()
	add_child(layer)
	G.hud = Hud.new()
	layer.add_child(G.hud)
	G.dialog = preload("res://scripts/dialog.gd").new()
	layer.add_child(G.dialog)
	G.mapview = preload("res://scripts/map_view.gd").new()
	layer.add_child(G.mapview)
	var menu_layer := CanvasLayer.new()
	menu_layer.layer = 5
	add_child(menu_layer)
	G.updater = preload("res://scripts/updater.gd").new()
	add_child(G.updater)
	G.menu = Menu.new()
	menu_layer.add_child(G.menu)
	G.menu.visible = false
	if G.admin:
		var admin_layer := CanvasLayer.new()
		admin_layer.layer = 6
		add_child(admin_layer)
		G.admin_panel = preload("res://scripts/admin.gd").new()
		admin_layer.add_child(G.admin_panel)
	G.space.set_quality(quality)
	G.profile.apply()
	G.cam.snap()
	print("High Orbit built in ", Time.get_ticks_msec() - t0, " ms")
	_parse_test_args()
	if not _test.has("shot"):
		to_menu()


func _physics_process(_delta: float) -> void:
	if not frozen and not paused:
		step()
	render_sync()


## one game step (1/60 s), in the same order as the Processing version
func step() -> void:
	G.tick += 1
	mode_t += 1
	hit_shake *= 0.9
	flash *= 0.9
	if msg_t > 0:
		msg_t -= 1
	G.space.step()
	G.fleet.step()
	_script_step()
	for sh in G.ships:
		sh.step()
	G.support.step()
	G.titans.step()
	G.tartarus.step()
	G.theatre.step()
	G.stations.step()
	G.combat.step()
	G.pilot.step()
	G.wing.step()
	G.mission.step()
	G.cut.step()
	G.fx.step()
	G.cam.step()
	G.pilot.render()
	G.space.follow()
	if G.admin_panel != null:
		G.admin_panel.step()
	G.sfx.step()


## moves the nodes to the game state and rebuilds the glows (also while the clock is stopped)
func render_sync() -> void:
	G.space.follow()
	for sh in G.ships:
		sh.sync_visuals()
	G.fleet.sync()
	G.support.sync()
	G.titans.sync()
	G.stations.sync()
	G.wing.sync()
	var fx = G.fx
	fx.begin_frame(G.cam)
	for sh in G.ships:
		sh.glow(fx)
	G.fleet.glow(fx)
	G.support.glow(fx)
	G.titans.glow(fx)
	G.tartarus.glow(fx)
	G.theatre.glow(fx)
	G.combat.draw(fx)
	G.wing.draw(fx)
	fx.draw_effects()
	fx.end_frame()


## the scripted attack (typed "fire", and the show) by the ship we command: missiles, pods, rails, the main gun.
## Only the flagship's main gun can finish the carrier (scripted_kill).
func _script_step() -> void:
	var f = G.fleet
	if show_on:
		_show_step()
	if fire_t < 0:
		return
	if fire_t < 900:
		fire_t += 1
	var c = G.combat
	var war = G.war
	if not war.alive or not war.present:
		fire_t = -1
		return
	if f.enemy_alive:
		if fire_t >= 4 and fire_t <= 52 and fire_t % 2 == 0:
			c.launch_missile()
		if fire_t == 30 and c.pod_reload == 0:
			c.launch_pods()
		if (fire_t == 64 or fire_t == 230) and c.rail_reload == 0:
			c.fire_rails()
		if fire_t == 20:
			war.start_cannon()                    # the Meridian's gun charges 100 frames, the flagship's 143
		if fire_t == 120 and c.nuke_reload == 0 and war.variant == 1:
			c.fire_warhead()
		if fire_t == 300 and scripted_kill:
			f.destroy_enemy()                     # safety net: the shell should have hit by now


## the automatic show: the alien fleet arrives, the Meridian fights and is lost, the support fleet jumps in and the
## flagship destroys the carrier
func _show_step() -> void:
	var f = G.fleet
	phase_t += 1
	match show_phase:
		0:
			if f.enemy_t == 200 and fire_t < 0 and G.meridian.alive:
				fire_t = 0
				f.tgt_sel = -1
				say("ESV MERIDIAN: all weapons, fire!")
			if G.meridian.wrecked:
				show_phase = 1
				phase_t = 0
		1:
			if phase_t == 170:
				G.support.call_in()
				show_phase = 2
				phase_t = 0
		2:
			if G.war == G.flag:
				show_phase = 3
				phase_t = 0
		3:
			if phase_t == 90 and f.enemy_alive:
				fire_t = 0
				f.tgt_sel = -1
				scripted_kill = true
				say("ESV DAWNBREAKER: main gun charging - target the carrier")
			if f.boom_t >= 0:
				show_phase = 4


func say(s: String) -> void:
	msg = s
	msg_t = 300


## the player used a weapon or a key (the training mission waits for these)
func action(a: String) -> void:
	if mode == "mission":
		G.mission.on_action(a)


# ================================================================= the title screen, missions and free play
## back to the title screen: a fresh scene, and the support fleet drops out of slipspace behind the title
func to_menu() -> void:
	G.mission.stop()
	reset_all()
	mode = "menu"
	mode_t = 0
	paused = false
	G.support.call_in(true)
	G.cam.director = false
	G.cam.shot = 12
	G.cam.snap()
	G.menu.open_main()


func start_free() -> void:
	G.mission.stop()
	reset_all()
	mode = "free"
	mode_t = 0
	paused = false
	G.wing.aliens_launch = true
	G.menu.close()
	say("Free play: J calls the alien fleet, U the support fleet, ESC for the menu")


## FLY A FIGHTER: the battle with the flagship already here, and you in her hangar
func start_pilot(type: int = 0) -> void:
	start_free()
	G.support.call_in(true)
	G.fleet.start_fleet()
	G.pilot.begin(type)


## FREE FLIGHT: no enemy anywhere; launch from the Dawnbreaker and fly the map (TAB) on the cruise drive
func start_flight(type: int = 0) -> void:
	start_free()
	mode = "flight"
	G.wing.aliens_launch = false
	G.support.call_in(true)
	G.pilot.begin(type)
	say("Free flight: TAB for the map. SHIFT far from the enemy is the cruise drive, 10 km/s")


## a mission (from checkpoint cp), or a skirmish (i = mission.SKIRMISH: the last one set up)
func start_mission(i: int, cp: int = 0) -> void:
	G.mission.stop()
	reset_all()
	mode = "mission"
	mode_t = 0
	last_level = i
	paused = false
	G.menu.close()
	if i == G.mission.SKIRMISH:
		G.mission.start_skirmish(G.mission.sk)
	else:
		G.mission.start(i, cp)


func start_skirmish(cfg: Dictionary) -> void:
	G.mission.sk = cfg.duplicate()
	start_mission(G.mission.SKIRMISH)


# ================================================================= commands
func start_jump() -> void:
	if G.fleet.fleet_active():
		say("The fleet is already here")
		return
	G.fleet.start_fleet()
	say("Hyperspace jump detected!")


func start_fire() -> void:
	var f = G.fleet
	if not G.war.alive or not G.war.present:
		say("No ship under your command - press U for the support fleet")
		return
	if not f.enemy_alive or f.enemy_t < 150:
		say("No target in range yet")
		return
	if fire_t >= 0:
		say("Already attacking")
		return
	fire_t = 0
	f.tgt_sel = -1
	auto_pilot = true
	scripted_kill = G.war.variant == 1
	say("Autopilot: missiles away, main gun charging")


func start_show() -> void:
	reset_all()
	G.fleet.start_fleet()
	show_on = true
	show_phase = 0
	phase_t = 0
	auto_pilot = true
	G.cam.director = true
	say("Showtime")


## U: the support fleet jumps in; the camera watches, then the player takes command of the flagship
func call_support() -> void:
	if G.support.active():
		say("The support fleet is already here")
		return
	if not G.stations.linked(G.war.position):
		say("No relay link: the call cannot get through. Get within 450 km of a live relay or the shipyard")
		return
	if mode == "free":                            # once she is launched (mission 9), the Prometheus comes too
		G.support.with_prom = G.profile.prom_ready()
	G.support.call_in()
	G.cam.director = true


## the player takes command of ship s (the flagship, when it has arrived)
func give_command(s) -> void:
	if G.war == s:
		return
	G.war.controlled = false
	G.war = s
	s.controlled = true
	auto_pilot = show_on
	fire_t = -1
	var c = G.combat
	c.missile_ammo = 168.0
	c.rail_reload = 0
	c.pod_reload = 0
	c.nuke_reload = 0
	c.salvo_left = 0
	c.rail_queue = 0
	G.space.set_ship_scale(s.ks)
	if not show_on:
		G.cam.director = false
		G.cam.shot = 0
		G.cam.mouse_used = false
	if not G.pilot.active:
		say(s.ship_name + ": you have command. W A S D to fly, SPACE main gun, V lasers, L fighters")


func reset_all() -> void:
	if G.pilot != null:
		G.pilot.end()
	if G.cut != null and G.cut.active:
		G.cut.active = false
		G.cam.override_pose = null
	if G.dialog != null:
		G.dialog.clear()
	G.fleet.reset()
	G.support.reset()
	G.titans.reset()
	G.tartarus.reset()
	fire_t = -1
	show_on = false
	show_phase = 0
	phase_t = 0
	auto_pilot = false
	scripted_kill = false
	hit_shake = 0.0
	flash = 0.0
	for sh in G.ships:
		sh.reset()
	G.war = G.meridian
	G.meridian.controlled = true
	G.space.set_ship_scale(1.0)
	G.combat.reset()
	G.theatre.reset()
	G.stations.reset()
	G.wing.reset()
	G.fx.reset()
	G.cam.director = false
	G.cam.shot = 0
	G.cam.snap()
	if mode == "free":
		say("Scene reset")


func launch_fighters() -> void:
	var n: int = G.wing.launch()
	say("Launching %d fighters" % n if n > 0 else "No fighters ready to launch")
	action("launch")


func recall_fighters() -> void:
	var n: int = G.wing.recall()
	say("%d fighters returning to land" % n if n > 0 else "No fighters out")


func run_command(c: String) -> void:
	c = c.strip_edges().to_lower()
	match c:
		"jump":
			start_jump()
		"support", "reinforce", "reinforcements", "fleet":
			call_support()
		"fire":
			start_fire()
		"show":
			start_show()
		"reset":
			reset_all()
		"rail":
			G.combat.fire_rails()
		"broadside":
			G.combat.broadside_t = 240
			say("Broadsides: fire at will")
		"pods":
			G.combat.launch_pods()
		"launch", "fighters":
			launch_fighters()
		"recall", "land":
			recall_fighters()
		"nuke":
			G.combat.fire_warhead()
		"":
			pass
		_:
			say("Unknown command: " + c)


func take_control() -> void:                     # any flight key switches the autopilot off
	if auto_pilot:
		auto_pilot = false
		G.cam.director = false
		say("Manual control")


func cycle_quality() -> void:
	quality = (quality + 2) % 3
	G.space.set_quality(quality)
	G.profile.quality = quality
	G.profile.save_file()
	say("Graphics: " + ["FAST", "HIGH", "CINEMATIC"][quality])


# ================================================================= keys and mouse
func _unhandled_input(event: InputEvent) -> void:
	if G.pilot.active and not paused and G.pilot.handle(event):
		return
	if G.menu.visible or mode == "menu":
		return
	if G.cut != null and G.cut.active:            # a cutscene: ESC skips it, ENTER or SPACE moves the lines on
		if event is InputEventKey and event.pressed and not event.echo:
			match (event as InputEventKey).keycode:
				KEY_ESCAPE:
					G.cut.skip()
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					G.dialog.advance()
		get_viewport().set_input_as_handled()
		return
	var free := mode == "free"
	if event is InputEventKey:
		var k := event as InputEventKey
		if typing:
			if k.pressed:
				if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
					run_command(cmd)
					cmd = ""
					typing = false
				elif k.keycode == KEY_BACKSPACE:
					cmd = cmd.left(cmd.length() - 1)
				elif k.keycode == KEY_ESCAPE:
					typing = false
					cmd = ""
				elif k.unicode >= 32 and k.unicode < 127 and cmd.length() < 20:
					cmd += char(k.unicode)
			get_viewport().set_input_as_handled()
			return
		if not k.pressed:
			if k.keycode == KEY_G:
				G.combat.guns_hot = false
			elif k.keycode == KEY_B:
				G.combat.broadside_hot = false
			return
		if k.echo:
			return
		match k.keycode:
			KEY_ESCAPE:
				G.combat.guns_hot = false
				G.combat.broadside_hot = false
				G.menu.open_pause()
			KEY_ENTER, KEY_KP_ENTER:
				if G.dialog.showing():
					G.dialog.advance()
				elif free:
					typing = true
					cmd = ""
					G.combat.guns_hot = false
					G.combat.broadside_hot = false
				else:
					action("enter")
			KEY_W, KEY_S, KEY_A, KEY_D, KEY_R, KEY_F, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT:
				take_control()
			KEY_G:
				G.combat.guns_hot = true
				action("guns")
			KEY_M:
				G.combat.fire_salvo()
			KEY_V:
				G.combat.fire_rails()
			KEY_T:
				G.fleet.next_target()
				action("target")
			KEY_B:
				G.combat.broadside_hot = true
				action("broadside")
			KEY_P:
				G.combat.launch_pods()
			KEY_L:
				if k.shift_pressed:
					recall_fighters()
				else:
					launch_fighters()
			KEY_N:
				G.combat.fire_warhead()
			KEY_SPACE:
				G.war.start_cannon()
			KEY_Z:
				if G.war == G.prom:
					if k.shift_pressed:
						var nr: int = G.titans.recall_all()
						say("%d Titans returning to their clamps" % nr if nr > 0 else "No Titans out")
					else:
						var nd: int = G.titans.drop_all()
						say("Titans away: %d dropping" % nd if nd > 0 else "No Titans in their clamps")
					action("titans")
			KEY_J:
				if free:
					start_jump()
				elif G.mission.jump_ready:
					G.mission.go_tartarus()
			KEY_U:
				if free or G.mission.allow_support:
					call_support()
				else:
					say("The support fleet cannot jump yet")
			KEY_X:
				if free:
					reset_all()
			KEY_Q:
				cycle_quality()
			KEY_H:
				if free:
					start_show()
			KEY_C:
				G.cam.next_shot()
				action("camera")
			KEY_Y:
				G.fleet.next_part()
				action("part")
			KEY_TAB:
				G.mapview.toggle()
				action("map")
			KEY_K:
				G.sfx.toggle()
			KEY_EQUAL, KEY_KP_ADD, KEY_PLUS:
				G.hud.resize(1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				G.hud.resize(-1)
			KEY_F1:
				G.hud.show_hud = not G.hud.show_hud
	elif event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if not b.pressed or typing:
			return
		if b.button_index == MOUSE_BUTTON_LEFT:
			G.combat.fire_salvo()
		elif b.button_index == MOUSE_BUTTON_WHEEL_UP:
			G.cam.zoom(-1)
			action("zoom")
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			G.cam.zoom(1)
			action("zoom")
	elif event is InputEventMouseMotion:
		G.cam.mouse_used = true


func _exit_tree() -> void:                       # break the links between objects so nothing is left over at exit
	if G.sfx != null:
		G.sfx.shut_down()
	if G.fleet != null:
		G.fleet.beam_tgt = null
		for e in G.fleet.escorts:
			e.tgt = null
		G.fleet.escorts.clear()
	if G.combat != null:
		G.combat.reset()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:          # no stuck keys when the window loses focus
		if G.combat != null:
			G.combat.guns_hot = false
			G.combat.broadside_hot = false
		if mode in ["mission", "free", "flight"] and G.menu != null and not G.menu.visible and not _test.has("shot"):
			G.menu.open_pause()                          # and the game pauses
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if G.profile != null:
			G.profile.save_file()


# ================================================================= test pictures (only when started with arguments)
## godot --path . -- shot=/tmp/a.png scene=hull cam=x,y,z,tx,ty,tz
func _parse_test_args() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		if kv.size() == 2:
			_test[kv[0]] = kv[1]
	if not _test.has("shot"):
		return
	mode = "free"
	get_tree().physics_interpolation = false
	var test := preload("res://scripts/test_scenes.gd").new()
	test.run(self, _test.get("scene", "free"))
	if _test.get("quit", "") == "1":               # headless checks: stop when the scene has run
		get_tree().quit()
		return
	if _test.has("cam") or _test.has("lcam"):      # cam = world space, lcam = the warship's own space
		var v: PackedStringArray = str(_test.get("cam", _test.get("lcam", ""))).split(",")
		var e := Vector3(float(v[0]), float(v[1]), float(v[2]))
		var t := Vector3(float(v[3]), float(v[4]), float(v[5]))
		if _test.has("lcam"):
			e = G.war.lw(e)
			t = G.war.lw(t)
		G.cam.override_pose = [e, t]
		G.cam.step()
	if _test.has("q"):
		quality = int(_test["q"])
		G.space.set_quality(quality)
	if _test.has("hud") and _test["hud"] == "0":
		G.hud.show_hud = false
	frozen = true
	render_sync()


var _slow_time := 0.0


func _process(delta: float) -> void:
	if not _test.has("shot"):
		_watch_frame_rate(delta)
		return
	_test_frames += 1
	var poses: Array = get_meta("poses", [])
	if poses.size() > 0 and _test_frames >= int(_test.get("wait", "8")):   # a camera path: one picture per pose
		var k := _test_frames - int(_test.get("wait", "8"))
		var i := k / 3
		if i >= poses.size():
			get_tree().quit()
			return
		if k % 3 == 0:
			G.cam.override_pose = poses[i]
			G.cam.step()
		elif k % 3 == 2:
			var path: String = str(_test["shot"]).replace(".png", "_%02d.png" % i)
			get_viewport().get_texture().get_image().save_png(path)
			print("TEST saved ", path)
		return
	if _test_frames == int(_test.get("wait", "8")):
		if _test["shot"] != "none":
			var img := get_viewport().get_texture().get_image()
			img.save_png(_test["shot"])
			print("TEST saved ", _test["shot"], "  fps ", Engine.get_frames_per_second())
		get_tree().quit()


## a slow computer: after 6 seconds under 30 frames per second, use a lighter graphics setting by itself
func _watch_frame_rate(delta: float) -> void:
	if G.tick < 300 or quality == 0:
		return
	if Engine.get_frames_per_second() < 30:
		_slow_time += delta
	else:
		_slow_time = maxf(0.0, _slow_time - delta * 2.0)
	if _slow_time > 6.0:
		_slow_time = 0.0
		cycle_quality()
		say("Low frame rate: graphics set to " + ["FAST", "HIGH", "CINEMATIC"][quality] + "  (Q changes it)")
