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
	match scene:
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
			for lv in 5:
				if only >= 0 and lv != only:
					continue
				m.start_mission(lv)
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
						print("  L", lv + 1, " t ", n, " phase ", mi.phase, " war ", G.war.ship_name, " hull ", roundi(G.war.hull),
							" hostiles ", f.hostiles_left(), " kills ", f.kills, " timer '", mi.timer_text, "'")
				steps(mi.RESULT_DELAY + 5)
				var objs := []
				for o in mi.objectives:
					objs.append(("B:" if o["bonus"] else "") + str(o["state"]))
				print("TEST L", lv + 1, " ", mi.LEVELS[lv]["name"], ": ", mi.result, " after ", n, " frames (",
					mi.time_text(n), ") reason '", mi.reason, "' objectives ", objs, " kills ", f.kills, " lost ",
					mi.ship_lost_count(), " menu ", G.menu.visible, " screen ", G.menu.screen)
			print("TEST profile unlocked ", G.profile.unlocked, " done ", G.profile.done, " bonus ", G.profile.bonus)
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
