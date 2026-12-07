extends RefCounted
## test_scenes.gd - sets up a moment of the battle for a test picture (only used when the game is started with
## "-- shot=..."; see main.gd). Each scene runs the game for a while and presses keys, like a player would.

var m


func steps(n: int) -> void:
	for i in n:
		m.step()


func run(main, scene: String) -> void:
	m = main
	var c = G.combat
	var f = G.fleet
	if m._test.has("skyhide"):                   # skyhide=atmo,clouds,earth,bodies (finding what draws what)
		var sp = G.space
		var hs: String = m._test["skyhide"]
		var kids: Array = sp.planet_root.get_children()
		if "earth" in hs:
			sp.planet.visible = false
		if "clouds" in hs:
			sp.clouds.visible = false
		if "atmo" in hs:
			kids[2].visible = false
		if "bodies" in hs:
			for b in sp.sky_bodies:
				b[0].visible = false
	match scene:
		"zone":                                   # a look at one of the map's places: z= index, d= distance, az= el= degrees
			m.start_free()
			steps(30)
			var zi := int(m._test.get("z", "0"))
			var zp: Vector3 = G.theatre.ZONES[zi]["pos"]
			var dd := float(m._test.get("d", "3000"))
			var az := deg_to_rad(float(m._test.get("az", "30")))
			var el := deg_to_rad(float(m._test.get("el", "15")))
			var eye := zp + Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * dd
			G.cam.override_pose = [eye, zp + Vector3(0, float(m._test.get("fy", "0")), 0)]
			G.hud.show_hud = false
			steps(2)
		"map":                                    # the tactical map open (dest=, jump=1 jumps there first)
			m.start_free()
			G.support.call_in(true)
			steps(int(m._test.get("pre", "500")))
			G.theatre.dest = int(m._test.get("dest", "1"))
			if m._test.has("jump"):
				G.theatre.start_jump(G.theatre.dest)
				steps(G.theatre.JUMP_SPOOL + int(m._test.get("after", "60")))
				print("TEST map: war at ", G.war.position, " area ", G.theatre.area_name(G.war.position), " allies near ",
					G.support.allies.filter(func(a): return a.position.distance_to(G.war.position) < 20000.0).size())
			if not m._test.has("closed"):
				G.mapview.open = true
			G.cam.snap()
		"free":
			steps(400)
		"title":
			steps(120)
		"jump":
			m.start_jump()
			steps(150)
			G.cam.shot = 3
			G.cam.snap()
		"arrival":
			m.start_jump()
			steps(612)
			G.cam.shot = 3
			G.cam.snap()
		"fleet":
			m.start_jump()
			steps(1000)
			G.cam.shot = 10
			G.cam.snap()
		"viewer":                                 # a model on its own, for design previews
			_viewer()
		"alienship":                              # a close look at one alien ship: which = 0 destroyer, 1 battleship, 2 carrier
			m.start_jump()
			steps(1000)
			var which := int(m._test.get("which", "1"))
			var c3: Vector3
			var yw: float
			var ln: float
			if which == 2:
				c3 = f.enemy_pos()
				yw = f.enemy_yaw
				ln = 3000.0
			else:
				for e in f.escorts:
					if e.kind == which and e.alive:
						c3 = e.pos
						yw = e.yaw
						ln = e.len
						break
			var az := float(m._test.get("az", "0.7"))
			var dist := ln * float(m._test.get("d", "0.9"))
			var dir := Vector3(sin(yw + az), 0.35, cos(yw + az)).normalized()
			G.cam.override_pose = [c3 + dir * dist, c3]
			G.cam.step()
		"carrier":
			m.start_jump()
			steps(900)
			G.cam.shot = 8
			G.cam.snap()
		"wide":
			m.start_jump()
			steps(1000)
			G.cam.shot = 1
			G.cam.snap()
		"pods":
			steps(360)
			c.launch_pods()
			steps(16)
		"salvo":
			m.start_jump()
			steps(800)
			c.fire_salvo()
			steps(20)
			G.cam.shot = 6
			G.cam.snap()
		"rails":
			m.start_jump()
			steps(800)
			c.fire_rails()
			steps(7)
		"broad":
			m.start_jump()
			steps(800)
			c.broadside_range = 20000.0
			c.broadside_hot = true
			steps(50)
		"nuke":
			m.start_jump()
			steps(800)
			c.fire_warhead()
			steps(60)
		"nukehit":
			m.start_jump()
			steps(800)
			f.tgt_sel = -1
			c.fire_warhead()
			for i in 700:
				m.step()
				if c.nuke_flash_t >= 0:
					break
			steps(4)
			G.cam.shot = 4
			G.cam.snap()
		"shield":
			m.start_jump()
			steps(700)
			for i in 6:
				f.launch_bolt()
				steps(3)
			for i in 500:
				m.step()
				if G.war.shield_flash > 0.9:
					break
			steps(2)
		"refit":                                  # the flagship's guns working on their own (no keys held)
			m.start_jump()
			steps(700)
			m.call_support()
			steps(G.support.HANDOVER + 40)
			var shots := 0
			for i in int(m._test.get("n", "1800")):
				var before: int = c.rails.size()
				m.step()
				shots += maxi(0, c.rails.size() - before)
				if i == 900:
					c.fire_rails()                    # V: every laser on the target
				if i % 150 == 0:
					var ep: Vector3 = f.target_pos(f.current_target()) if f.current_target() != -2 else Vector3.ZERO
					print("t ", i, " guns on ", c.broadside_locked, " ships ", c.broadside_targets, " lasers ", c.lasers_on,
						" focus ", c.laser_focus_t, " shots ", shots, " bolts ", c.bolts.size(), " beams ", c.beams.size(),
						" dist km ", snappedf(G.war.position.distance_to(ep) * 0.005, 0.1), " carrier ", f.enemy_alive,
						" escorts ", f.escorts.filter(func(e): return e.alive).size(), " war ", G.war.ship_class, " hull ", snappedf(G.war.hull, 0.1))
			if m._test.get("quit", "") == "1":
				m.get_tree().quit()
		"wingtest":                               # the fighters: launch, fight the Shards, strike, come home
			m.start_jump()
			steps(700)
			m.call_support()
			steps(G.support.HANDOVER + 40)
			var w = G.wing
			print("launched ", w.launch())
			for i in int(m._test.get("n", "3000")):
				m.step()
				if i == int(m._test.get("recall", "2400")):
					print("recalled ", w.recall())
				if i % 200 == 0:
					var st := {}
					for cr in w.crafts:
						var key: String = ["K", "A", "S"][cr.type] + ":" + cr.state
						st[key] = st.get(key, 0) + 1
					var aux: Array = []
					for cr in w.crafts:
						if cr.state == "home" and aux.size() < 6:
							aux.append(int(cr.aux))
					print("t ", i, " ", st, " home ", aux, " rounds ", w.rounds.size(), " carrier ", f.enemy_alive, " shield ", snappedf(f.enemy_shield, 1),
						" escorts ", f.escorts.filter(func(e): return e.alive).size(), " waves ", w.waves)
			if m._test.get("quit", "") == "1":
				m.get_tree().quit()
		"pilottest":                              # FLY A FIGHTER: the hangar, the catapult, then flying at a Shard
			m.start_pilot()
			var pl = G.pilot
			steps(int(m._test.get("pre", "450")))
			print("stage ", pl.stage, " craft ", pl.craft.state, " flag present ", G.flag.present)
			if m._test.has("view"):
				pl.view = int(m._test["view"])
				G.cam.pilot_view = pl.view
			if m._test.get("others", "") == "1":
				G.wing.launch()
			if m._test.get("nolaunch", "") != "1":
				pl.handle(_key(KEY_SPACE))
			else:
				m.step()
			for i in int(m._test.get("n", "900")):
				m.step()
				if pl.tgt != null and pl.stage == "fly":
					pl.aim = (pl.tgt.p - pl.craft.p).normalized()
					pl._guns = pl.tgt.p.distance_to(pl.craft.p) < 700.0
				if i % 150 == 0:
					print("t ", i, " stage ", pl.stage, " state ", pl.craft.state, " speed m/s ", roundi(pl.craft.speed * 300),
						" from ship km ", snappedf(pl.craft.p.distance_to(G.flag.position) * 0.005, 0.1), " target ",
						(snappedf(pl.tgt.p.distance_to(pl.craft.p) * 0.005, 0.1) if pl.tgt != null else -1.0), " lock ", pl.lock_t,
						" hull ", snappedf(pl.craft.hull, 0.01), " shards ", G.wing.count(1, true))
			if m._test.get("quit", "") == "1":
				m.get_tree().quit()
		"probe":                                  # prints the state of the battle now and then (to find problems)
			m.start_jump()
			for i in int(m._test.get("n", "3000")):
				m.step()
				if i % 150 == 0:
					print("t ", G.tick, " enemy_t ", f.enemy_t, " beam_t ", f.beam_t, " cool ", f.beam_cool,
						" tgt ", f.beam_tgt != null, " M shield ", snappedf(G.meridian.shield, 0.1), " hull ",
						snappedf(G.meridian.hull, 0.1), " bolts ", c.bolts.size(), " humans ", f.humans().size(),
						" alive ", G.meridian.alive, " wrecked ", G.meridian.wrecked)
		"again":                                  # lose the Meridian, call the support fleet, reset, and play again
			for round in 2:
				m.start_jump()
				for i in 3000:
					m.step()
					if G.meridian.wrecked and G.meridian.wreck_t > 100:
						break
				m.call_support()
				steps(G.support.HANDOVER + 200)
				print("TEST again round ", round, ": war ", G.war.ship_name, " flag present ", G.flag.present,
					" allies ", G.support.allies.size(), " wreck pieces ", G.meridian.pieces.size())
				m.reset_all()
				steps(30)
				print("TEST again after reset: war ", G.war.ship_name, " meridian alive ", G.meridian.alive,
					" visible ", G.meridian.visible, " labels on ship ", G.meridian.labels.filter(func(l): return l.get_parent() == G.meridian).size(),
					" flag present ", G.flag.present, " allies ", G.support.allies.size())
		"follow":                                 # the Meridian survives and follows the flagship
			m.call_support()
			steps(G.support.HANDOVER + 10)
			var ms = G.meridian
			for i in int(m._test.get("n", "2400")):
				G.flag.speed = 12.0
				G.flag.yaw += 0.0012
				m.step()
				if i % 400 == 0:
					var fl = G.flag
					var goal: Vector3 = fl.position + Basis(Vector3.UP, fl.yaw) * Vector3(3600, -400, -500)
					print("TEST follow ", i, ": distance to station ", snappedf(ms.position.distance_to(goal), 1.0),
						" speed ", snappedf(ms.speed, 0.1), " heading diff ", snappedf(angle_difference(ms.yaw, fl.yaw), 0.01))
			G.cam.shot = int(m._test.get("cs", "0"))
			G.cam.snap()
		"meshcheck":                              # how many vertices of the flagship lie ahead of its bow face
			var mesh: ArrayMesh = G.flag.hull_mi.mesh
			for si in mesh.get_surface_count():
				var arr := mesh.surface_get_arrays(si)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var n := 0
				var ex := ""
				for i in v.size():
					if v[i].z > 505.0:
						n += 1
						if n < 4:
							ex += str(v[i]) + " n" + str(nrm[i]) + "  "
				print("TEST surface ", si, " ", mesh.surface_get_material(si).resource_path if mesh.surface_get_material(si) else "", " ahead of bow: ", n, "  ", ex)
		"escort":                                 # a close look at one ship of the support fleet
			m.call_support()
			steps(G.support.HANDOVER + int(m._test.get("after", "60")))
			var al = G.support.allies[int(m._test.get("i", "0"))]
			var e: PackedStringArray = m._test.get("ecam", "-260,90,380,0,0,40").split(",")
			G.cam.override_pose = [al.lw(Vector3(float(e[0]), float(e[1]), float(e[2]))), al.lw(Vector3(float(e[3]), float(e[4]), float(e[5])))]
			steps(2)
		"beam":                                   # the carrier's beam on the Meridian
			m.start_jump()
			for i in 3000:
				m.step()
				if f.beam_t >= f.BEAM_CHARGE + int(m._test.get("bf", "60")):
					break
			G.cam.shot = int(m._test.get("cs", "11"))
			G.cam.snap()
		"dying":                                  # the Meridian burning, a moment before the reactor goes
			m.start_jump()
			for i in 5000:
				m.step()
				if G.meridian.dying_t >= int(m._test.get("dt", "200")):
					break
			print("TEST dying at tick ", G.tick, " burns ", G.meridian.burns.size(), " fires ", G.meridian.fires.size())
			G.cam.shot = 11
			G.cam.snap()
		"wreck":                                  # the two halves drifting apart
			m.start_jump()
			for i in 6000:
				m.step()
				if G.meridian.wrecked and G.meridian.wreck_t >= int(m._test.get("wt", "90")):
					break
			print("TEST wreck at tick ", G.tick)
			G.cam.shot = 11
			G.cam.snap()
		"arrive":                                 # the support fleet dropping out of slipspace
			m.start_jump()
			steps(900)
			m.call_support()
			steps(int(m._test.get("at", "200")))
			G.cam.shot = 10
			G.cam.snap()
		"flag":                                   # the flagship under our command (free camera)
			m.call_support()
			steps(G.support.HANDOVER + int(m._test.get("after", "60")))
			G.cam.shot = int(m._test.get("cs", "0"))
			G.cam.snap()
		"flagfight":                              # the flagship fighting the alien fleet
			m.start_jump()
			steps(700)
			m.call_support()
			steps(G.support.HANDOVER + 40)
			c.broadside_range = 20000.0
			c.broadside_hot = true
			f.tgt_sel = -1
			G.war.start_cannon()
			c.fire_rails()
			c.fire_salvo()
			steps(int(m._test.get("after", "150")))
			G.cam.shot = int(m._test.get("cs", "2"))
			G.cam.snap()
		"show":
			m.start_show()
			var t_dead := -1
			var t_call := -1
			var t_cmd := -1
			for i in 9000:
				m.step()
				if t_dead < 0 and not G.meridian.alive:
					t_dead = G.tick
				if t_call < 0 and G.support.active():
					t_call = G.tick
				if t_cmd < 0 and G.war == G.flag:
					t_cmd = G.tick
				if f.boom_t >= 0:
					break
			print("TEST show: Meridian dying at ", t_dead, ", support called ", t_call, ", flagship command ", t_cmd,
				", carrier destroyed at ", G.tick, " (alive ", f.enemy_alive, "), flagship hull ", G.flag.hull,
				" shield ", G.flag.shield, ", allies alive ", G.support.allies.filter(func(a): return a.alive).size())
			steps(int(m._test.get("after", "20")))
		"play":                                   # a long fight with everything, to look for errors
			m.start_jump()
			for i in 3000:
				if i % 300 == 0:
					c.fire_salvo()
				if i % 400 == 50:
					c.launch_pods()
				if i % 200 == 10:
					c.fire_rails()
				if i % 650 == 100:
					c.fire_warhead()
				if i % 500 == 0:
					G.war.start_cannon()
				if i % 90 == 0:
					f.next_target()
				c.broadside_hot = (i % 400) < 200
				c.guns_hot = (i % 300) < 100
				m.step()
			print("TEST play: tick ", G.tick, " carrier alive ", f.enemy_alive, " escorts alive ",
				f.escorts.filter(func(e): return e.alive).size(), " Meridian alive ", G.meridian.alive,
				" hull ", G.meridian.hull, " debris ", G.fx.debris.size(), " missiles ", c.missiles.size())
		"kill":                                   # destroy the whole fleet with the flagship's guns
			m.start_jump()
			steps(700)
			m.call_support()
			steps(G.support.HANDOVER + 10)
			c.broadside_range = 20000.0
			var n := 0
			while (f.enemy_alive or f.escorts.any(func(e): return e.alive and not e.leaving)) and n < 6000:
				if n % 60 == 0:
					c.fire_rails()
					c.fire_salvo()
				if n % 300 == 0:
					c.launch_pods()
					c.fire_warhead()
				if n % 200 == 0:
					G.war.start_cannon()
				c.broadside_hot = true
				m.step()
				n += 1
			print("TEST kill: after ", n, " ticks carrier alive ", f.enemy_alive, " escorts alive ",
				f.escorts.filter(func(e): return e.alive).size(), " flagship hull ", G.flag.hull, " Meridian alive ",
				G.meridian.alive, " allies alive ", G.support.allies.filter(func(a): return a.alive).size())
			steps(30)
		"campaign":                               # play every mission with a simple bot player (headless check)
			var only := int(m._test.get("level", "-1"))
			for lv in G.mission.LEVELS.size():
				if only >= 0 and lv != only:
					continue
				m.start_mission(lv, int(m._test.get("cp", "0")))
				var mi = G.mission
				var n := 0
				var shown := -1
				while mi.result == "" and n < int(m._test.get("limit", "12000")):
					_bot(n, lv)
					m.step()
					n += 1
					if lv == 0 and mi.tut_step != shown:
						shown = mi.tut_step
						print("  training step ", shown, " at ", n)
					if n % 1200 == 0:
						printerr("  L", lv + 1, " ms ", Time.get_ticks_msec(), " t ", n, " phase ", mi.phase, " war ", G.war.ship_name, " hull ", roundi(G.war.hull),
							" hostiles ", f.hostiles_left(), " kills ", f.kills, " timer '", mi.timer_text, "'",
							(" pilot %s kills %d downs %d '%s'" % [G.pilot.stage, G.wing.player_kills, G.pilot.downs, mi.pilot_text()]) if G.pilot.active else "")
				steps(mi.RESULT_DELAY + 5)
				var objs := []
				for o in mi.objectives:
					objs.append(("B:" if o["bonus"] else "") + str(o["state"]))
				printerr("TEST L", lv + 1, " ", mi.LEVELS[lv]["name"], ": ", mi.result, " after ", n, " frames (",
					mi.time_text(n), ") reason '", mi.reason, "' objectives ", objs, " kills ", f.kills, " lost ",
					mi.ship_lost_count(), " menu ", G.menu.visible, " screen ", G.menu.screen)
			print("TEST profile unlocked ", G.profile.unlocked, " done ", G.profile.done, " bonus ", G.profile.bonus)
		"flight":                                 # free flight: launched, cruising towards a place on the map
			m.start_flight(int(m._test.get("type", "0")))
			var n := 0
			while n < int(m._test.get("n", "900")):
				if G.pilot.stage == "hangar" and G.pilot.stage_t > 60:
					G.pilot.stage = "catapult"
					G.pilot.stage_t = 0
				if G.pilot.stage == "fly":
					G.pilot.aim = (G.theatre.zone_pos(int(m._test.get("to", "3"))) - G.pilot.craft.p).normalized()
					G.pilot._boost = true
				m.step()
				n += 1
			printerr("TEST flight: stage ", G.pilot.stage, " cruising ", G.pilot.craft.cruising, " speed ", G.pilot.craft.speed,
				" at ", G.theatre.area_name(G.pilot.craft.p), " objective '", G.pilot.hud.objective, "'")
		"skirmish":                               # a skirmish played by the bot: ship= enemy= fighters= where= diff=
			m.start_skirmish({"ship": int(m._test.get("ship", "1")), "enemy": int(m._test.get("enemy", "2")),
				"fighters": m._test.get("fighters", "1") == "1", "where": int(m._test.get("where", "-1")), "diff": int(m._test.get("diff", "1"))})
			var mi = G.mission
			var n := 0
			while mi.result == "" and n < int(m._test.get("limit", "16000")):
				_bot(n, -1)
				m.step()
				n += 1
			printerr("TEST skirmish ", mi.SK_ENEMY[mi.sk["enemy"]][0], " at ", G.theatre.area_name(G.war.position), ": ", mi.result,
				" after ", n, " reason '", mi.reason, "' kills ", f.kills, " lost ", mi.ship_lost_count(), " title '", mi.title(), "'")
		"menu":                                   # the title screen after a few seconds
			m.mode = "menu"
			m.to_menu()
			steps(int(m._test.get("n", "400")))
			if m._test.has("screen"):
				G.menu.open(m._test["screen"])
		"tut":                                    # the training mission at a given step
			m.start_mission(0)
			var want := int(m._test.get("step", "6"))
			var n := 0
			while (G.mission.tut_step < want or G.mission.tut_t < 60) and n < 4000:
				_bot(n, 0)
				if G.mission.tut_step >= want:
					G.combat.broadside_hot = false
				m.step()
				n += 1
			G.combat.broadside_hot = false
			G.combat.guns_hot = false
			G.cam.shot = 0
			G.cam.mouse_used = false
			G.cam.snap()
		"mission":                                # a mission after n frames of the bot playing it
			m.start_mission(int(m._test.get("level", "2")))
			for n in int(m._test.get("n", "900")):
				_bot(n, G.mission.level)
				m.step()
			G.combat.broadside_hot = false
			G.cam.shot = int(m._test.get("cs", "0"))
			G.cam.snap()
		"lose":                                   # mission 2, and the Meridian is lost
			m.start_mission(1)
			steps(400)
			G.meridian.hull = 0.0
			G.meridian.start_dying()
			var n := 0
			while G.mission.result == "" and n < 3000:
				m.step()
				n += 1
			steps(G.mission.RESULT_DELAY + 5)
			print("TEST lose: ", G.mission.result, " '", G.mission.reason, "' after ", n, " menu ", G.menu.screen, " ", G.menu.visible)
		_:
			steps(60)


## a simple player for the headless campaign check: turns to the target and uses every weapon now and then
func _bot(n: int, lv: int) -> void:
	var c = G.combat
	var f = G.fleet
	var mi = G.mission
	var war = G.war
	if G.pilot.active:
		_pilot_bot(n)
		return
	var mid: String = mi.info().get("id", "")
	if mid == "night" and (mi.phase == 1 or mi.phase == 3):     # jump to wherever the aliens are
		var site: int = 1 if mi.phase == 1 else 0
		if war.position.distance_to(G.theatre.zone_pos(site)) > 60000.0 and G.theatre.jump_block() == "":
			G.theatre.start_jump(site)
	if lv == 0:                                  # the training steps: do what each one asks
		match mi.tut_step:
			0:
				if mi.tut_t == 50:
					mi.on_action("enter")
			1:
				war.speed = 9.0
			2:
				war.yaw += 0.01
			3:
				war.climb = 3.0
			4:
				G.cam.mouse_used = true
				mi.on_action("zoom")
			5:
				if n % 30 == 0:
					f.next_target()
					mi.on_action("target")
			9:
				mi.on_action("broadside")
				mi.on_action("guns")
	if mi.allow_support and n % 200 == 0:
		m.call_support()
	if not (war.present and war.alive):
		return
	var gt: int = f.current_target()
	if gt != -2:
		var dy := angle_difference(war.yaw, war.yaw_to(f.target_pos(gt)))
		war.yaw += clampf(dy, -war.turn_rate, war.turn_rate)      # no faster than a player can turn her
		war.speed = lerpf(war.speed, 5.0, 0.02)
		if n % 70 == 0:
			c.fire_salvo()
		if n % 150 == 20:
			c.fire_rails()
		if n % 430 == 40:
			c.launch_pods()
		if n % 260 == 60 and absf(angle_difference(war.yaw, war.yaw_to(f.target_pos(gt)))) < 0.15:
			war.start_cannon()
		if n % 720 == 300:
			c.fire_warhead()
		c.broadside_hot = true
		c.guns_hot = (n % 240) < 120
	else:
		c.broadside_hot = false
		c.guns_hot = false


## the fighter missions: fly at the nearest target, guns when lined up, missiles when locked, home when told
func _pilot_bot(n: int) -> void:
	var pl = G.pilot
	var w = G.wing
	var f = G.fleet
	if pl.stage == "hangar" and pl.stage_t > 90:
		pl.stage = "catapult"
		pl.stage_t = 0
		return
	if pl.stage != "fly" or pl.craft == null or pl.craft.state != "fly":
		return
	var cr = pl.craft
	if G.mission.info().get("id", "") == "hammer" and G.mission.phase == 2:
		cr.state = "home"
		cr.t = 0
		cr.run = 0
		return
	var to := Vector3.ZERO
	var d := 1e9
	if pl.ctype == w.ANVIL:
		if f.target_ok(pl.ship_tgt):
			var tp: Vector3 = f.target_pos(pl.ship_tgt)
			to = tp + (cr.p - tp).normalized() * f.target_len(pl.ship_tgt) * 0.2
			d = tp.distance_to(cr.p) - f.target_len(pl.ship_tgt) * 0.36
			if d < 900.0:
				to = cr.p + (cr.p - tp).normalized() * 3000.0 + cr.b.z * 2000.0       # pull out after the pass
			if pl.lock_t >= 45:
				pl._missile()
			if d < w.BOMB_RANGE * 1.4:
				pl._bomb()
	else:
		var s = w._nearest(w.crafts.filter(func(o): return o.side == 1 and o.alive()), cr.p, 1e9)
		if s != null:
			to = s.p + s.v * (s.p.distance_to(cr.p) / 36.0)
			d = s.p.distance_to(cr.p)
			pl.tgt = s
			if pl.lock_t >= 45 and n % 40 == 0:
				pl._missile()
		else:
			to = G.flag.position + Vector3(0, 2000, 0)
			d = to.distance_to(cr.p)
	if to != Vector3.ZERO:
		var want: Vector3 = (to - cr.p).normalized()
		var ang: float = cr.b.z.angle_to(want)
		pl.aim = cr.b.z.slerp(want, minf(1.0, 0.9 / maxf(ang, 0.001))).normalized() if ang > 0.9 else want
		pl._guns = d < w.GUN_RANGE * 1.2 and ang < 0.15
		pl._boost = d > 3000.0


## design previews: model = dawnbreaker | meridian | alien_destroyer | alien_battleship | alien_carrier | shard |
## kestrel | anvil | cockpit | hangar. The model sits at the origin pointing along yaw; the camera looks at focus (the
## model's own space) from az (round from the bow, radians), el (up), d (distance in units).
func _viewer() -> void:
	var t: Dictionary = m._test
	var model: String = t.get("model", "dawnbreaker")
	var yw := float(t.get("yaw", "-0.64"))
	G.meridian.present = false
	G.meridian.visible = false
	var subject: Node3D = null
	var size := 1000.0
	match model:
		"dawnbreaker":
			var f = G.flag
			f.present = true
			f.visible = true
			f.alive = true
			f.yaw = yw
			f.position = Vector3.ZERO
			f.rotation = Vector3(0, yw, 0)
			f.thrust_vis = 0.5
			G.war = f
			G.space.set_ship_scale(3.0)
			subject = f
			size = 1000.0
			if t.has("aimdemo"):                      # every gun tracking a target of its own (ship space)
				var tg := [Vector3(-1700, 380, 1100), Vector3(-1500, -520, -900), Vector3(1600, 650, 500), Vector3(1800, -260, -1300)]
				for b in f.batteries:
					if b.kind == 0:
						continue
					var k := (0 if b.pos.x < 0.0 else 2) + (0 if b.pos.z > -60.0 else 1)
					for i in 90:
						b.update(tg[k], 1e9)
		"destroyer":                                  # the Lance class destroyer (the model the support fleet copies)
			var dd = G.dd_proto
			dd.present = true
			dd.visible = true
			dd.alive = true
			dd.yaw = yw
			dd.position = Vector3.ZERO
			dd.rotation = Vector3(0, yw, 0)
			dd.thrust_vis = float(t.get("thrust", "0.9"))
			subject = dd
			size = 600.0
			if t.has("aimdemo"):
				for b in dd.batteries:
					if b.kind == 1:
						for i in 90:
							b.update(Vector3(900, 260 if b.pos.z > 60.0 else 120, 700 if b.pos.z > 60.0 else -400), 1e9)
			dd.sync_visuals()
		"meridian":
			var ms = G.meridian
			ms.present = true
			ms.visible = true
			ms.yaw = yw
			ms.rotation = Vector3(0, yw, 0)
			subject = ms
			size = 1000.0
		"alien_destroyer", "alien_battleship", "alien_carrier":
			var fl = G.fleet
			if model == "alien_carrier":
				subject = fl.carrier
				fl.enemy_alive = true
				fl.enemy_t = 900
				fl.enemy_start = Vector3.ZERO
				fl.enemy_rest = Vector3.ZERO
				fl.enemy_yaw = yw
				subject.visible = true
				subject.scale = Vector3.ONE * fl.CARRIER_SCALE
				size = 3000.0
			else:
				var mi := MeshInstance3D.new()
				mi.mesh = fl.destroyer_mesh if model == "alien_destroyer" else fl.battleship_mesh
				subject = Node3D.new()
				subject.add_child(mi)
				fl.add_child(subject)
				size = 600.0 if model == "alien_destroyer" else 1200.0
			subject.position = Vector3.ZERO
			subject.rotation = Vector3(0, yw, 0)
			fl.mat_alien.set_shader_parameter("t", 1.0)
		"planet":                                     # the home world (now always at its real size), the Dawnbreaker over it
			var sp = G.space
			var hide: String = t.get("hide", "")
			if "clouds" in hide:
				sp.clouds.visible = false
			if "ship" in hide:
				G.flag.visible = false
			var f = G.flag
			f.present = true
			f.visible = true
			f.yaw = yw
			f.position = Vector3.ZERO
			f.rotation = Vector3(0, yw, 0)
			G.war = f
			G.space.set_ship_scale(3.0)
			subject = f
			size = 1000.0
		"cockpit":                                    # the Kestrel's cockpit, off the Dawnbreaker's bow
			var f = G.flag
			f.present = true
			f.visible = true
			f.yaw = -0.64
			f.position = Vector3.ZERO
			f.rotation = Vector3(0, f.yaw, 0)
			f.thrust_vis = 0.5
			G.war = f
			G.space.set_ship_scale(3.0)
			var pv = preload("res://scripts/preview_models.gd").new()
			subject = Node3D.new()
			for mesh in [pv.kestrel_mesh(), pv.cockpit_mesh()]:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				subject.add_child(mi)
			m.add_child(subject)
			var cp: PackedStringArray = str(t.get("pos", "-1500,500,2200")).split(",")
			var lk: PackedStringArray = str(t.get("look", "0,0,0")).split(",")
			subject.position = f.lw(Vector3(float(cp[0]), float(cp[1]), float(cp[2])) / 3.0)
			var tgt: Vector3 = f.lw(Vector3(float(lk[0]), float(lk[1]), float(lk[2])))
			subject.basis = f.basis_toward(tgt - subject.position, Vector3.UP)
			subject.rotate_object_local(Vector3(0, 0, 1), float(t.get("roll", "0.0")))
			var eye_l := Vector3(0, 1.08, 2.1) * 0.2
			G.cam.near = 0.01
			G.cam.fov = float(t.get("fov", "70"))
			var e3: Vector3 = subject.global_transform * eye_l
			var fwd: Vector3 = subject.global_transform.basis.z.normalized()
			var up: Vector3 = subject.global_transform.basis.y.normalized()
			var aim: Vector3 = e3 + fwd * 50.0 - up * 1.0
			G.cam.override_pose = [e3, aim]
			for i in 3:
				m.render_sync()
			G.cam.step()
			G.cam.look_at_from_position(e3, aim, up)
			var layer := CanvasLayer.new()
			layer.layer = 5
			m.add_child(layer)
			var ph = preload("res://scripts/pilot_hud.gd").new()
			ph.demo = true
			layer.add_child(ph)
			var ctr: Vector3 = f.lw(Vector3(0, 0, -60))
			if not G.cam.is_position_behind(ctr):
				var sp2: Vector2 = G.cam.unproject_position(ctr)
				var vp: Vector2 = m.get_viewport().get_visible_rect().size
				var dist_km: float = e3.distance_to(f.global_position) * 5.0 / 1000.0
				ph.targets = [[sp2, 46.0 * vp.y / 900.0, "ESV DAWNBREAKER", "%.1f KM  -  CARRIER" % dist_km, 3]]
			var lamp := OmniLight3D.new()                 # the cockpit's own soft lighting
			lamp.light_color = Color(0.55, 0.7, 1.0)
			lamp.light_energy = 1.4
			lamp.omni_range = 0.5
			lamp.shadow_enabled = false
			subject.add_child(lamp)
			lamp.position = Vector3(0, 1.25, 2.0) * 0.2
			return
		_:
			var pv = preload("res://scripts/preview_models.gd").new()
			subject = pv.make(model)
			m.add_child(subject)
			subject.rotation = Vector3(float(t.get("rotx", "0")), yw, 0)
			if t.has("pos"):
				var pp: PackedStringArray = str(t["pos"]).split(",")
				subject.position = Vector3(float(pp[0]), float(pp[1]), float(pp[2]))
			size = pv.size
	G.cam.director = false
	if size < 100.0:
		G.cam.near = size * 0.004
	var az := float(t.get("az", "0.6"))
	var el := float(t.get("el", "0.3"))
	var d := float(t.get("d", str(size * 1.2)))
	var fo: PackedStringArray = str(t.get("focus", "0,0,0")).split(",")
	var focus: Vector3 = subject.global_transform * Vector3(float(fo[0]), float(fo[1]), float(fo[2]))
	var a := yw + az
	var eye := focus + Vector3(sin(a) * cos(el), sin(el), cos(a) * cos(el)) * d
	if t.has("eye"):
		var ev: PackedStringArray = str(t["eye"]).split(",")
		eye = subject.global_transform * Vector3(float(ev[0]), float(ev[1]), float(ev[2]))
	if t.has("weye"):                             # or both in world space
		var we: PackedStringArray = str(t["weye"]).split(",")
		var wf: PackedStringArray = str(t.get("wfocus", "0,0,0")).split(",")
		eye = Vector3(float(we[0]), float(we[1]), float(we[2]))
		focus = Vector3(float(wf[0]), float(wf[1]), float(wf[2]))
	if t.has("fov"):
		G.cam.fov = float(t["fov"])
	G.cam.override_pose = [eye, focus]
	for i in 3:
		m.render_sync()
	G.cam.step()


func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	return e
