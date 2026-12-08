extends Control
## hud.gd - the cockpit display: plain 2D lines, circles and text drawn over the finished 3D picture.
## Also the white flashes (jump arrival, explosions, the warhead) and the lens flare when the sun is in view.
##
## Size: everything is laid out for a screen about 640 pixels high and then drawn bigger to fit the real window
## (ui = 1.7 on a 1080p screen, 2.25 on 1440p), so it is easy to read on any screen. + and - make it bigger or smaller.
## The text uses a multi-channel distance-field font, so it stays sharp when it is scaled up.
## In a mission it also shows the objectives (top left), the training steps (bottom centre) and big banners.
## On the title screen it shows nothing (menu.gd draws the menus).

const PAL := [Color8(110, 225, 255), Color8(255, 196, 90), Color8(255, 96, 84), Color8(130, 255, 175), Color8(200, 215, 235)]
const CYAN := 0
const AMBER := 1
const RED := 2
const GREEN := 3
const GREY := 4

var font: Font
var letter := 0.0                                 # height of the cinematic bars (they grow in the automatic show)
var tgt_on := false
var tgt_xy := Vector2.ZERO
var flare: Control
var show_hud := true
var vs := Vector2(1600, 900)                      # the size of the window, in display units (pixels / ui)
var ui := 1.0                                     # display units -> pixels
var hud_mul := 1.0                                # the player's own size setting (+ and -)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "SF Mono", "Menlo", "DejaVu Sans Mono", "Liberation Mono", "Courier New", "Monospace"])
	sf.multichannel_signed_distance_field = true  # sharp at any size
	sf.msdf_pixel_range = 8
	font = sf
	flare = Control.new()                         # the lens flare is added on top of the picture (additive)
	flare.set_anchors_preset(Control.PRESET_FULL_RECT)
	flare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flare.material = cm
	flare.draw.connect(_draw_flare)
	add_child(flare)
	flare.show_behind_parent = true


func _process(_d: float) -> void:
	queue_redraw()
	flare.queue_redraw()


# ---------------------------------------------------------------- small helpers
func _c(p: int, a: float) -> Color:
	var c: Color = PAL[p]
	return Color(c.r, c.g, c.b, clampf(a / 255.0, 0.0, 1.0))


func hline(a: Vector2, b: Vector2, p: int, al: float) -> void:
	draw_line(a, b, _c(p, al * 0.18), 4.0, true)       # soft halo
	draw_line(a, b, _c(p, al), 1.3, true)              # sharp core


func htext(s: String, pos: Vector2, p: int, al: float, size: int = 13, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var w := 1400.0
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	draw_string(font, Vector2(x + 1, pos.y + 1), s, align, w, size, Color(0, 0, 0, clampf(al / 255.0 * 0.7, 0, 1)))
	draw_string(font, Vector2(x, pos.y), s, align, w, size, _c(p, al))


func hbar(x: float, y: float, w: float, h: float, amount: float, p: int) -> void:
	amount = clampf(amount, 0.0, 1.0)
	draw_rect(Rect2(x, y, w, h), _c(p, 130), false, 1.0)
	draw_rect(Rect2(x + 1, y + 1, w - 2, h - 2), _c(p, 40), true)
	draw_rect(Rect2(x + 1, y + 1, (w - 2) * amount, h - 2), _c(p, 220), true)


## where a world point lands on the screen; z <= 0 means it is behind the camera
func to_screen(w: Vector3) -> Vector3:
	var cam: Camera3D = G.cam
	if cam.is_position_behind(w):
		return Vector3(-9999, -9999, -1)
	var s := cam.unproject_position(w) / ui
	return Vector3(s.x, s.y, cam.global_position.distance_to(w))


## + and -: the display bigger or smaller
func resize(step: int) -> void:
	hud_mul = clampf(hud_mul * (1.12 if step > 0 else 1.0 / 1.12), 0.6, 2.2)
	G.profile.hud_mul = hud_mul
	G.profile.save_file()
	G.main.say("Display size %d%%" % roundi(hud_mul * 100.0))


# ================================================================= the whole display
func _draw() -> void:
	var px := get_viewport_rect().size
	ui = clampf(px.y / 640.0, 1.0, 4.0) * hud_mul
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ui, ui))
	vs = px / ui
	var sz := vs
	var fa := _flash_amount()
	if fa > 0.0:
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, fa))
	if G.main.mode == "menu":
		letter = 0.0
		return
	letter = lerpf(letter, 44.0 if G.cam.director else 0.0, 0.08)
	if letter > 1.0:                              # cinematic bars while the automatic show plays
		draw_rect(Rect2(0, 0, sz.x, letter), Color.BLACK)
		draw_rect(Rect2(0, sz.y - letter, sz.x, letter), Color.BLACK)
	if not show_hud:
		if G.pilot != null and G.pilot.active:       # flying: pilot_hud.gd draws the display; messages still show
			_messages(sz.y - 60.0)
		return
	var top := letter + 12.0
	var bot := sz.y - letter - 12.0
	if G.mapview != null and G.mapview.open:          # the tactical map covers the display: only the messages show
		_messages(bot)
		return
	_crafts()
	_allies()
	_target()
	_reticle()
	_compass(sz.x * 0.5, top + 6)
	_radar(Vector2(sz.x - 96, top + 92), 68.0)
	_ship_block(22, top)
	_speed_block(22, bot)
	_weapon_block(sz.x - 22, bot)
	_warnings(top)
	_messages(bot)
	if G.main.mode == "free":
		_lost()
		_title()
	elif G.main.mode == "mission":
		_mission_block(22, top + 100)
		_tutorial_box(bot)
		_banner()
		_prom_bar(sz.x * 0.5, top + 34)


## PROMETHEUS UNBOUND: how far she is built, across the top of the display
func _prom_bar(cx: float, y: float) -> void:
	var m = G.mission
	if m.prom_bar < 0.0:
		return
	var w := 360.0
	var k: float = clampf((m.prom_bar - m.bar_from) / (100.0 - m.bar_from), 0.0, 1.0)
	htext(m.bar_label, Vector2(cx, y), AMBER, 230, 12, HORIZONTAL_ALIGNMENT_CENTER)
	var cells := 30
	for i in cells:
		var full := (i + 0.5) / cells <= k
		draw_rect(Rect2(cx - w * 0.5 + i * w / cells, y + 6, w / cells - 2, 8), _c(AMBER if full else GREY, 230 if full else 50))
	htext("%d%%" % floori(m.prom_bar), Vector2(cx + w * 0.5 + 10, y + 15), AMBER, 230, 12)
	if m.line_broken:
		htext(m.bar_stopped, Vector2(cx, y + 30), RED, 230 if G.tick % 40 < 26 else 120, 11, HORIZONTAL_ALIGNMENT_CENTER)


func _flash_amount() -> float:
	var f = G.fleet
	var fa := 0.0
	if f.enemy_t >= 0 and f.enemy_t < 12:
		fa = 0.5 * (1.0 - f.enemy_t / 12.0)
	if f.boom_t >= 0 and f.boom_t < 16:
		fa = maxf(fa, 0.55 * (1.0 - f.boom_t / 16.0))
	var n: int = G.combat.nuke_flash_t
	if n >= 0 and n < 26:
		fa = maxf(fa, 0.85 * (1.0 - n / 26.0))
	return maxf(fa, G.main.flash)


# ---------------------------------------------------------------- top left: which ship, quality, frame rate, GPU
## small marks on the fighters in view: blue ours, green the aliens' Shards (they are too small to see from afar)
func _crafts() -> void:
	var cam: Camera3D = G.cam
	var n := 0
	for c in G.wing.crafts:
		if not c.alive() or c.state == "hangar":
			continue
		var d: float = c.p.distance_to(cam.global_position)
		if d < 300.0 or d > 40000.0 or cam.is_position_behind(c.p):
			continue
		var s: Vector2 = cam.unproject_position(c.p) / ui
		var col := CYAN if c.side == 0 else RED
		var r := 3.0
		draw_line(s + Vector2(-r, 0), s + Vector2(0, -r), _c(col, 170), 1.0)
		draw_line(s + Vector2(0, -r), s + Vector2(r, 0), _c(col, 170), 1.0)
		draw_line(s + Vector2(r, 0), s + Vector2(0, r), _c(col, 170), 1.0)
		draw_line(s + Vector2(0, r), s + Vector2(-r, 0), _c(col, 170), 1.0)
		n += 1
		if n > 150:
			break


func _ship_block(x: float, y: float) -> void:
	var war = G.war
	htext(war.ship_name, Vector2(x, y + 14), CYAN, 255, 18)
	htext("%s  /  %d KM" % [war.ship_class, war.length_km], Vector2(x, y + 30), GREY, 170, 11)
	var blink := 150 + 100 * sin(G.tick * 0.6)
	if war.wrecked:
		htext("SHIP LOST", Vector2(x, y + 47), RED, 230, 11)
	elif not war.alive:
		htext("!! REACTOR BREACH - ABANDON SHIP !!", Vector2(x, y + 47), RED, blink, 11)
	elif war.hull < 35.0:
		htext("!! HULL INTEGRITY CRITICAL !!", Vector2(x, y + 47), RED, blink, 11)
	elif G.main.hit_shake > 2.0:
		htext("!! HULL IMPACT !!", Vector2(x, y + 47), RED, blink, 11)
	elif war.shield <= 0.0:
		htext("SHIELD DOWN", Vector2(x, y + 47), AMBER, 220, 11)
	else:
		htext("SYSTEMS NOMINAL", Vector2(x, y + 47), GREEN, 190, 11)
	if G.main._test.has("clean"):                 # screenshots for the release page
		return
	var qn := ["FAST", "HIGH", "CINEMATIC"]
	htext("GRAPHICS %s  (Q)   %d FPS" % [qn[G.main.quality], Engine.get_frames_per_second()], Vector2(x, y + 63), GREY, 130, 11)
	htext("GPU  " + RenderingServer.get_video_adapter_name().to_upper().left(40), Vector2(x, y + 78), GREY, 110, 11)


# ---------------------------------------------------------------- top centre: compass strip
func _compass(cx: float, y: float) -> void:
	var hdg := fposmod(-rad_to_deg(G.war.yaw), 360.0)
	var span := 70.0
	var w := minf(280.0, vs.x * 0.19)
	hline(Vector2(cx - w, y + 14), Vector2(cx + w, y + 14), CYAN, 45)
	var first := int(floor((hdg - span) / 5.0)) * 5
	var a := first
	while a <= hdg + span:
		var x := cx + (a - hdg) / span * w
		var al := 230.0 * (1.0 - pow(absf(a - hdg) / span, 3.0))
		var m := posmod(a, 360)
		var tl := 9.0 if m % 15 == 0 else 4.0
		draw_line(Vector2(x, y + 14), Vector2(x, y + 14 - tl), _c(CYAN, al), 1.0, true)
		if m % 30 == 0:
			var s := "N" if m == 0 else ("E" if m == 90 else ("S" if m == 180 else ("W" if m == 270 else "%03d" % m)))
			htext(s, Vector2(x, y + 32), AMBER if m % 90 == 0 else CYAN, al, 11, HORIZONTAL_ALIGNMENT_CENTER)
		a += 5
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 5, y - 2), Vector2(cx + 5, y - 2), Vector2(cx, y + 8)]), _c(AMBER, 255))
	htext("%03d" % (roundi(hdg) % 360), Vector2(cx, y - 6), AMBER, 255, 12, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- centre: where the ship is pointing
func _reticle() -> void:
	var a := to_screen(G.war.lw(Vector3(0, 40, 4000)))
	if a.z <= 1.0:
		return
	var sz := vs
	var x := clampf(a.x, 70, sz.x - 70)
	var y := clampf(a.y, 80 + letter, sz.y - 80 - letter)
	var on_target := tgt_on and Vector2(x, y).distance_to(tgt_xy) < 46.0
	var p := RED if on_target else CYAN
	var c := Vector2(x, y)
	var r := 20.0
	draw_arc(c, r, -PI * 0.42, PI * 0.42, 24, _c(p, 220), 1.3, true)
	draw_arc(c, r, PI * 0.58, PI * 1.42, 24, _c(p, 220), 1.3, true)
	hline(Vector2(x, y - r - 8), Vector2(x, y - r + 2), p, 200)
	hline(Vector2(x, y + r - 2), Vector2(x, y + r + 8), p, 200)
	draw_circle(c, 1.6, _c(p, 255))
	var war = G.war
	if war.cannon_state == 1:                     # main gun charging: a ring fills up
		draw_arc(c, 32, -PI / 2, -PI / 2 + TAU * war.cannon_charge, 48, _c(AMBER, 230), 3.0, true)
	elif war.cannon_state == 0:
		draw_arc(c, 32, 0, TAU, 48, _c(AMBER, 60 + 40 * sin(G.tick * 0.1)), 1.0, true)


# ---------------------------------------------------------------- targets: brackets on the picked ship, marks on the others
func _target() -> void:
	tgt_on = false
	var f = G.fleet
	var war = G.war
	var cur: int = f.current_target()
	var sz := vs
	for i in f.target_ids():
		if i == cur or not f.target_ok(i):
			continue
		var s := to_screen(f.target_pos(i))
		if s.z <= 1.0 or s.x < 30 or s.x > sz.x - 30 or s.y < 30 + letter or s.y > sz.y - 30 - letter:
			continue
		var r := 9.0 if i == -1 else (8.0 if i <= f.PART0 else (7.0 if f.escorts[i].kind == 1 else 5.0))
		var pts := [Vector2(s.x - r, s.y), Vector2(s.x, s.y - r), Vector2(s.x + r, s.y), Vector2(s.x, s.y + r)]
		for k in 4:
			hline(pts[k], pts[(k + 1) % 4], RED, 150)
		htext("%.0f KM" % (war.position.distance_to(f.target_pos(i)) * 0.005), Vector2(s.x, s.y + r + 12), RED, 140, 10, HORIZONTAL_ALIGNMENT_CENTER)
	if cur == -2:
		return
	var ep: Vector3 = f.target_pos(cur)
	var s := to_screen(ep)
	var dkm: float = war.position.distance_to(ep) * 0.005
	var in_range: bool = war.position.distance_to(ep) - f.target_len(cur) * 0.4 < G.combat.GUN_RANGE
	var sh: float
	var hu: float
	if cur <= f.PART0:                             # a part of TARTARUS: its shield is whatever still guards it
		var tp = G.tartarus.parts[f.PART0 - cur]
		sh = 0.0 if G.tartarus.vulnerable(tp) else 1.0
		hu = tp.hp / tp.max_hp
	else:
		sh = f.enemy_shield / 100.0 if cur == -1 else f.escorts[cur].shield / f.escorts[cur].max_shield
		hu = f.enemy_hull / 100.0 if cur == -1 else f.escorts[cur].hull / f.escorts[cur].max_hull
	var on := s.z > 1.0 and s.x > 40 and s.x < sz.x - 40 and s.y > 40 + letter and s.y < sz.y - 40 - letter
	if on:
		tgt_on = true
		tgt_xy = Vector2(s.x, s.y)
		var fpx := sz.y * 0.5 / tan(deg_to_rad(G.cam.fov) * 0.5)
		var half := clampf(f.target_len(cur) * 0.32 / s.z * fpx, 24, 170)
		var k := maxf(10.0, half * 0.38)
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				var c := Vector2(s.x + sx * half, s.y + sy * half)
				hline(c, c + Vector2(-sx * k, 0), RED, 230)
				hline(c, c + Vector2(0, -sy * k), RED, 230)
		htext("TARGET  /  %s   (T)" % f.target_name(cur), Vector2(s.x, s.y - half - 22), RED, 240, 13, HORIZONTAL_ALIGNMENT_CENTER)
		htext("%.1f KM%s" % [dkm, "   IN GUN RANGE" if in_range else ""], Vector2(s.x, s.y + half + 18), AMBER if in_range else RED, 230, 12, HORIZONTAL_ALIGNMENT_CENTER)
		hbar(s.x - 50, s.y - half - 16, 100, 5, sh, CYAN)
		hbar(s.x - 50, s.y - half - 9, 100, 5, hu, AMBER)
		var names: Array = f.part_names(cur)
		var hp: Array = f.part_hp(cur)
		var py := s.y + half + 34
		for pk in names.size():                   # its parts (Y picks one)
			var dead: bool = hp[pk] <= 0.0
			var pick: bool = pk == f.sub_sel
			var col := GREY if dead else (AMBER if pick else RED)
			htext(("> " if pick else "") + names[pk] + ("   OUT" if dead else ""), Vector2(s.x - 60, py), col, 230 if pick else 170, 10)
			if not dead:
				hbar(s.x + 70, py - 7, 44, 5, hp[pk] / 100.0, col)
			py += 13
		if not names.is_empty():
			htext("Y  PICK A PART", Vector2(s.x - 60, py + 2), GREY, 140, 9)
		if f.sub_sel >= 0 and f.sub_sel < hp.size() and hp[f.sub_sel] > 0.0:      # a small ring on the part we aim at
			var ps := to_screen(f.part_point(cur, f.sub_sel))
			if ps.z > 1.0:
				draw_arc(Vector2(ps.x, ps.y), 10.0, 0, TAU, 20, _c(AMBER, 230), 1.4, true)
	else:                                         # off screen: an arrow at the edge points the way
		var cam: Camera3D = G.cam
		var e := cam.global_transform.affine_inverse() * ep
		var v := Vector2(e.x, -e.y)
		if v.length() < 0.001:
			v = Vector2(0, -1)
		v = v.normalized()
		var kx := (sz.x * 0.5 - 80) / maxf(absf(v.x), 0.001)
		var ky := (sz.y * 0.5 - 90 - letter) / maxf(absf(v.y), 0.001)
		var k := minf(kx, ky)
		var p := sz * 0.5 + v * k
		var pulse := 0.65 + 0.35 * sin(G.tick * 0.15)
		draw_colored_polygon(PackedVector2Array([p + v * 16, p + Vector2(-v.y, v.x) * 10 - v * 6, p - Vector2(-v.y, v.x) * 10 - v * 6]), _c(RED, 230 * pulse))
		htext("%s %.1f KM" % [f.target_name(cur), dkm], p - v * 40 + Vector2(0, 4), RED, 230, 12, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- top right: radar (85 km)
func _radar(c: Vector2, r: float) -> void:
	var rng := 17000.0
	draw_circle(c, r, Color(0, 0.05, 0.08, 0.45))
	for k in [1.0, 0.66, 0.33]:
		draw_arc(c, r * k, 0, TAU, 64, _c(CYAN, 70), 1.0, true)
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), _c(CYAN, 40), 1.0)
	draw_line(c - Vector2(0, r), c + Vector2(0, r), _c(CYAN, 40), 1.0)
	draw_arc(c, r + 3, -PI * 0.85, -PI * 0.15, 32, _c(CYAN, 230), 2.0, true)
	var sw := G.tick * 0.05
	for i in 12:
		var aa := sw - i * 0.045
		draw_line(c, c + Vector2(cos(aa), sin(aa)) * r, _c(CYAN, 120 * (1.0 - i / 12.0)), 1.5, true)
	var f = G.fleet
	var cur: int = f.current_target()
	for i in f.target_ids():
		if not f.target_ok(i):
			continue
		var s := 4.0 if i == -1 else (3.5 if i <= f.PART0 else (3.0 if f.escorts[i].kind == 1 else 2.0))
		_blip(f.target_pos(i), c, r, rng, RED, s, i == cur)
	for m in G.combat.missiles:
		if m.alive:
			_blip(m.p, c, r, rng, GREEN, 1.5, false)
	for sh in G.ships:                            # our own ships (a wreck is grey)
		if sh != G.war and sh.present:
			_blip(sh.position, c, r, rng, CYAN if sh.alive else GREY, 3.5 if sh.variant == 1 else 2.5, false)
	for a in G.support.allies:
		if a.present and a.alive:
			_blip(a.position, c, r, rng, CYAN, 2.5 if a.kind == 0 else 1.8, false)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(-4, 4), c + Vector2(4, 4)]), _c(AMBER, 255))
	htext("RADAR  85 KM", c + Vector2(0, r + 16), GREY, 150, 10, HORIZONTAL_ALIGNMENT_CENTER)


func _blip(w: Vector3, c: Vector2, r: float, rng: float, p: int, s: float, big: bool) -> void:
	var l: Vector3 = G.war.wl(w)                   # ship space: +z ahead, +x to the left (as seen from above)
	var v := Vector2(-l.x, -l.z)                   # on the radar: right is right, up is ahead
	var d := v.length()
	var inside := d <= rng
	if d > 0.001:
		v *= (d / rng if inside else 1.0) * r * 0.97 / d
	var h := clampf(-l.y / rng, -1, 1) * r * 0.35
	draw_line(c + v, c + v + Vector2(0, h), _c(p, 110), 1.0)
	if inside:
		draw_circle(c + v, s, _c(p, 255))
		if big:
			draw_arc(c + v, s * 2.2, 0, TAU, 16, _c(p, 120 + 100 * sin(G.tick * 0.2)), 1.0, true)
	else:
		draw_arc(c + v, s, 0, TAU, 12, _c(p, 220), 1.5, true)


# ---------------------------------------------------------------- bottom left: shield, throttle, speed, height, heading
func _speed_block(x: float, yb: float) -> void:
	var war = G.war
	var kms: float = absf(war.speed) * 0.3                # 1 unit per frame = 300 m/s at 60 frames per second
	var alt: float = (war.position.distance_to(G.space.PLANET_POS) - G.space.PLANET_R) * 0.005
	var hdg := fposmod(-rad_to_deg(war.yaw), 360.0)
	var y := yb - 66
	htext("HULL", Vector2(x, y - 27), GREY, 190, 11)
	hbar(x + 78, y - 36, 130, 10, war.hull / 100.0, AMBER if war.hull > 35 else RED)
	htext("SHIELD", Vector2(x, y - 9), GREY, 190, 11)
	hbar(x + 78, y - 18, 130, 10, war.shield / 100.0, CYAN if war.shield > 30 else RED)
	htext("THROTTLE", Vector2(x, y + 9), GREY, 190, 11)
	hbar(x + 78, y, 130, 10, (war.speed + 4.0) / 20.0, CYAN)
	htext("%.2f KM/S%s" % [kms, "  REV" if war.speed < -0.05 else ""], Vector2(x, y + 34), CYAN, 255, 17)
	htext("ALTITUDE  %.1f KM   %s" % [alt, G.theatre.area_name(war.position)], Vector2(x, y + 50), GREY, 200, 11)
	var sp: float = G.theatre.spool()
	if sp >= 0.0:
		htext("JUMP DRIVE  %d%%  >  %s" % [roundi(sp * 100.0), G.theatre.ZONES[G.theatre.jump_i]["name"]], Vector2(x, y - 48), AMBER, 255, 13)
	else:                                         # a station close by: its shields, and what it is doing for us
		var st = G.stations
		var nsi: int = st.site_at(war.position)
		if nsi >= 0:
			var stn = st.sites[nsi]
			var tag := ""
			if st.in_yard and stn.yard:
				tag = "  -  REPAIRING AND REARMING"
			elif stn.mended:
				tag = "  -  REPAIRS UNDER WAY"
			htext("%s   %s%s" % [stn.name, st.status(nsi), tag], Vector2(x, y - 48), GREEN if stn.alive else RED, 220, 11)
	htext("HEADING   %03d DEG" % (roundi(hdg) % 360), Vector2(x, y + 64), GREY, 200, 11)


# ---------------------------------------------------------------- bottom right: weapons
func _weapon_block(xr: float, yb: float) -> void:
	var c = G.combat
	var war = G.war
	var y := yb - 144
	var R := HORIZONTAL_ALIGNMENT_RIGHT
	var wg = G.wing
	var aboard: int = wg.count(0, false) - wg.count(0, true)
	if war == G.prom:                             # the Prometheus: her reserve of small craft, and her Titans
		aboard += wg.prom_reserve
		var out := 0
		var lost := 0
		for t in G.titans.titans:
			if not t.alive:
				lost += 1
			elif t.state != "clamped":
				out += 1
		htext("TITANS  %d OUT  /  %d CLAMPED%s   (Z DROP,  SHIFT + Z RECALL)" % [out, 12 - out - lost, ("  /  %d LOST" % lost) if lost > 0 else ""],
			Vector2(xr, y - 24), AMBER, 220, 11, R)
	htext("FIGHTERS  %d OUT  /  %d ABOARD   (L LAUNCH,  SHIFT + L RECALL)" % [wg.count(0, true), aboard], Vector2(xr, y - 8), GREY, 200, 11, R)
	htext("MISSILES", Vector2(xr, y + 9), GREY, 190, 11, R)
	var ammo := int(c.missile_ammo)
	htext("%d / 168" % ammo, Vector2(xr, y + 28), CYAN if ammo > 20 else RED, 255, 17, R)
	var cells := 21
	for i in cells:
		var full := (i + 1) * 8 <= ammo + 7
		draw_rect(Rect2(xr - cells * 10 + i * 10, y + 36, 8, 7), _c(CYAN if full else GREY, 220 if full else 50))
	var gname := "PYRPHOROS" if war == G.prom else "MAIN GUN"
	var gun := (gname + "  READY  (SPACE)") if war.cannon_state == 0 else ((gname + "  CHARGING %d%%") % roundi(war.cannon_charge * 100) if war.cannon_state == 1 else gname + "  COOLING  %d S" % ceili(maxf(0.0, war.cool_frames - war.cannon_t) / 60.0))
	htext(gun, Vector2(xr, y + 62), GREEN if war.cannon_state == 0 else AMBER, 230, 11, R)
	var pd := ("POINT DEFENCE  FIRING" if c.gun_in_range else "POINT DEFENCE  FIRING (OUT OF RANGE)") if c.guns_hot else "POINT DEFENCE  ARMED  (G)"
	htext(pd, Vector2(xr, y + 76), AMBER if c.guns_hot else GREY, 220, 11, R)
	if c._ahead_count(war) == 0:                  # the flagship: laser turrets instead of bow guns
		var lz := ("LASERS  ALL ON YOUR TARGET" if c.laser_focus_t > 0 else "LASERS  AUTO  (V: ALL ON TARGET)") + ("  /  %d FIRING" % c.lasers_on if c.lasers_on > 0 else "")
		htext(lz, Vector2(xr, y + 90), AMBER if c.lasers_on > 0 else GREEN, 220, 11, R)
	else:
		var rl: String = ("%s  RECHARGING %d%%" % [war.rail_name, roundi(100.0 - 100.0 * c.rail_reload / c.RAIL_COOLDOWN)]) if c.rail_reload > 0 else war.rail_name + "  READY  (V)"
		htext(rl, Vector2(xr, y + 90), AMBER if c.rail_reload > 0 else GREEN, 220, 11, R)
	var b_on: bool = c.broadside_hot or c.broadside_t > 0
	var bs := ("BROADSIDES  ALL ON YOUR TARGET" if b_on else "BROADSIDES  AUTO") + (("  /  %d GUNS FIRING" % c.broadside_locked) if c.broadside_locked > 0 else "  /  NOTHING IN RANGE")
	htext(bs, Vector2(xr, y + 104), AMBER if c.broadside_locked > 0 else GREY, 220, 11, R)
	var pb := ("POD BARRAGE  RELOADING %d%%" % roundi(100.0 - 100.0 * c.pod_reload / c.POD_COOLDOWN)) if c.pod_reload > 0 else "POD BARRAGE  READY  (P)"
	htext(pb, Vector2(xr, y + 118), AMBER if c.pod_reload > 0 else GREEN, 220, 11, R)
	var wh := ("WARHEAD  ARMING %d%%" % roundi(100.0 - 100.0 * c.nuke_reload / c.NUKE_COOLDOWN)) if c.nuke_reload > 0 else "WARHEAD  READY  (N)"
	htext(wh, Vector2(xr, y + 132), AMBER if c.nuke_reload > 0 else RED, 230, 11, R)


# ---------------------------------------------------------------- messages, the command line, titles
func _messages(bot: float) -> void:
	var m = G.main
	var sz := vs
	if m.msg_t > 0:
		var a := 255.0 * minf(1.0, m.msg_t / 40.0) * minf(1.0, (300 - m.msg_t) / 12.0)
		var w := font.get_string_size(m.msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 36
		draw_rect(Rect2(sz.x * 0.5 - w * 0.5, bot - 196, w, 26), Color(0, 0, 0, a / 255.0 * 0.35))
		draw_rect(Rect2(sz.x * 0.5 - w * 0.5, bot - 196, 3, 26), _c(AMBER, a * 0.9))
		htext(m.msg, Vector2(sz.x * 0.5, bot - 178), AMBER, a, 14, HORIZONTAL_ALIGNMENT_CENTER)
	if m.typing:
		draw_rect(Rect2(sz.x * 0.5 - 230, bot - 40, 460, 30), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(sz.x * 0.5 - 230, bot - 40, 460, 30), _c(GREEN, 160), false, 1.0)
		htext("> " + m.cmd + ("_" if Engine.get_frames_drawn() % 40 < 20 else ""), Vector2(sz.x * 0.5 - 218, bot - 20), GREEN, 255, 14)
	var bt: int = G.fleet.boom_t
	if bt >= 0 and bt < 300 and G.main.mode == "free":
		var a := 255.0 * minf(1.0, bt / 30.0) * minf(1.0, (300 - bt) / 60.0)
		htext("CARRIER DESTROYED", Vector2(sz.x * 0.5, sz.y * 0.27), AMBER, a, 30, HORIZONTAL_ALIGNMENT_CENTER)
		htext("ORBITAL DEFENCE HOLDS  -  PRESS X TO RESET", Vector2(sz.x * 0.5, sz.y * 0.27 + 24), GREY, a * 0.8, 12, HORIZONTAL_ALIGNMENT_CENTER)


## the ship we fly is gone: say so, and how to go on
func _lost() -> void:
	var war = G.war
	if war.alive or G.support.active():
		return
	var t: int = war.wreck_t if war.wrecked else 0
	if not war.wrecked or t < 90:
		return
	var a := 255.0 * minf(1.0, (t - 90) / 60.0)
	var sz := vs
	htext(war.ship_name + " IS LOST", Vector2(sz.x * 0.5, sz.y * 0.3), RED, a, 30, HORIZONTAL_ALIGNMENT_CENTER)
	var pulse := 0.7 + 0.3 * sin(G.tick * 0.08)
	htext("PRESS  U  (OR TYPE  SUPPORT)  TO CALL THE SUPPORT FLEET", Vector2(sz.x * 0.5, sz.y * 0.3 + 28), AMBER, a * pulse, 14, HORIZONTAL_ALIGNMENT_CENTER)


## the alien beam is charging at us
func _warnings(top: float) -> void:
	var f = G.fleet
	if f.beam_t < 0 or f.beam_tgt != G.war:
		return
	var blink := 0.55 + 0.45 * sin(G.tick * 0.35)
	var s := "!! ALIEN BEAM CHARGING !!" if f.beam_t < f.BEAM_CHARGE else "!! ALIEN BEAM - HULL BURNING !!" if G.war.shield <= 0.0 else "!! ALIEN BEAM ON THE SHIELD !!"
	htext(s, Vector2(vs.x * 0.5, top + 64), RED, 255 * blink, 15, HORIZONTAL_ALIGNMENT_CENTER)


## our other ships on the screen: a small cyan mark and their names
func _allies() -> void:
	var sz := vs
	var marks: Array = []
	for sh in G.ships:
		if sh != G.war and sh.present and not sh.wrecked:
			marks.append([sh.position, sh.ship_name, sh.alive])
	for a in G.support.allies:
		if a.present and a.alive and a.t > 60:
			marks.append([a.position, a.name, true])
	for mk in marks:
		var s := to_screen(mk[0])
		if s.z <= 1.0 or s.x < 30 or s.x > sz.x - 30 or s.y < 30 + letter or s.y > sz.y - 30 - letter:
			continue
		var p := CYAN if mk[2] else GREY
		var r := 6.0
		var pts := [Vector2(s.x - r, s.y), Vector2(s.x, s.y - r), Vector2(s.x + r, s.y), Vector2(s.x, s.y + r)]
		for k in 4:
			hline(pts[k], pts[(k + 1) % 4], p, 120)
		htext(mk[1], Vector2(s.x, s.y - 12), p, 150, 10, HORIZONTAL_ALIGNMENT_CENTER)


func _title() -> void:
	var f: int = G.main.mode_t
	if f < 20 or f > 380:
		return
	var a := 255.0 * minf(1.0, (f - 20) / 40.0) * minf(1.0, (380 - f) / 50.0)
	var sz := vs
	htext("H I G H   O R B I T", Vector2(sz.x * 0.5, sz.y * 0.30), CYAN, a, 56, HORIZONTAL_ALIGNMENT_CENTER)
	htext("FREE PLAY.  W A S D to fly, click for missiles, J calls the alien fleet, U the support fleet, ESC the menu.", Vector2(sz.x * 0.5, sz.y * 0.30 + 32), GREY, a * 0.85, 14, HORIZONTAL_ALIGNMENT_CENTER)
	htext("SPACE main gun   V rail cannons   B broadsides   P pod barrage   N warhead   G guns   T target   C camera   H show",
		Vector2(sz.x * 0.5, sz.y * 0.30 + 54), GREY, a * 0.7, 13, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- missions: objectives, training steps, banners
func _mission_block(x: float, y: float) -> void:
	var m = G.mission
	if m.level < 0:
		return
	htext(m.title(), Vector2(x, y), AMBER, 230, 11)
	y += 18
	for o in m.objectives:
		var st: int = o["state"]
		var p := GREEN if st == 1 else (RED if st == 2 else (AMBER if o["bonus"] else CYAN))
		var r := Rect2(x, y - 8, 8, 8)
		if st == 0:
			draw_rect(r, _c(p, 200), false, 1.0)
		else:
			draw_rect(r, _c(p, 230), true)
		var t: String = ("BONUS  " if o["bonus"] else "") + o["text"]
		htext(t, Vector2(x + 15, y), p if st != 0 else GREY, 230 if st != 0 else 210, 11)
		y += 15
	if m.timer_text != "":
		var pulse := 200.0 + 55.0 * sin(G.tick * 0.12) if m.allow_support else 230.0
		htext(m.timer_text, Vector2(x, y + 8), AMBER if m.allow_support else CYAN, pulse, 12)


## the training step on screen: what to do, and the keys for it
func _tutorial_box(bot: float) -> void:
	var m = G.mission
	var info: Array = m.tut_info()
	if info.is_empty() or m.result != "":
		return
	var done: bool = m.tut_done_t >= 0
	var a := clampf(m.tut_t / 18.0, 0.0, 1.0) * 255.0
	if done:
		a = 255.0 * clampf(1.0 - (m.tut_done_t - 30) / 25.0, 0.0, 1.0)
	var w := clampf(vs.x - 560.0, 360.0, 560.0)
	var lines := _wrap(info[1], w - 32, 12)
	var keys: Array = info[2]
	var h := 54.0 + lines.size() * 16.0 + (30.0 if not keys.is_empty() else 4.0)
	var x := vs.x * 0.5 - w * 0.5
	var y := bot - h - 8.0
	var p := GREEN if done else CYAN
	draw_rect(Rect2(x, y, w, h), Color(0.01, 0.03, 0.05, 0.78 * a / 255.0))
	draw_rect(Rect2(x, y, w, h), _c(p, a * 0.5), false, 1.0)
	draw_rect(Rect2(x, y, 3, h), _c(AMBER if not done else GREEN, a))
	var n: int = m.TUTORIAL.size()
	htext("TRAINING   STEP %d / %d" % [m.tut_step + 1, n], Vector2(x + 16, y + 17), GREY, a * 0.8, 10)
	if done:
		htext("DONE", Vector2(x + w - 16, y + 17), GREEN, a, 12, HORIZONTAL_ALIGNMENT_RIGHT)
	elif m.tut_step > 0 and m.tut_step < n - 1 and m.tut_t > 90:
		htext("ENTER  skip", Vector2(x + w - 16, y + 17), GREY, a * 0.6, 10, HORIZONTAL_ALIGNMENT_RIGHT)
	htext(info[0], Vector2(x + 16, y + 37), AMBER, a, 15)
	var ty := y + 56
	for l in lines:
		htext(l, Vector2(x + 16, ty), GREY if not done else GREEN, a, 12)
		ty += 16
	var kx := x + 16
	for k in keys:
		var kw := font.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12
		var r := Rect2(kx, ty + 2, kw, 18)
		var lit: bool = _key_down(k[0])
		draw_rect(r, _c(AMBER if lit else CYAN, a * (0.35 if lit else 0.12)))
		draw_rect(r, _c(AMBER if lit else CYAN, a * 0.8), false, 1.0)
		htext(k[0], Vector2(kx + 6, ty + 15), AMBER if lit else CYAN, a, 11)
		kx += kw + 6
		htext(k[1], Vector2(kx, ty + 15), GREY, a * 0.9, 11)
		kx += font.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18


## is the key on a key cap held down now? (the cap lights up)
func _key_down(k: String) -> bool:
	var codes := {"W": KEY_W, "S": KEY_S, "A": KEY_A, "D": KEY_D, "R": KEY_R, "F": KEY_F, "T": KEY_T, "M": KEY_M,
		"SPACE": KEY_SPACE, "V": KEY_V, "HOLD B": KEY_B, "HOLD G": KEY_G, "P": KEY_P, "N": KEY_N, "C": KEY_C, "ENTER": KEY_ENTER}
	if codes.has(k):
		return Input.is_key_pressed(codes[k])
	if k == "CLICK":
		return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	return false


func _wrap(s: String, w: float, size: int) -> Array:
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


## a big line across the screen: the mission's title, a new wave, the end
func _banner() -> void:
	var m = G.mission
	var bt: int = m.banner_t
	if bt < 0:
		return
	var a := 255.0 * minf(1.0, bt / 20.0) * minf(1.0, (300 - bt) / 45.0)
	var y := vs.y * 0.22 + letter
	var p := AMBER
	if m.banner == "MISSION COMPLETE":
		p = GREEN
	elif m.banner == "MISSION FAILED" or m.banner.ends_with("IS LOST"):
		p = RED
	var w := font.get_string_size(m.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var cx := vs.x * 0.5
	var k := minf(1.0, bt / 30.0)
	hline(Vector2(cx - w * 0.5 - 30 - 120 * k, y - 9), Vector2(cx - w * 0.5 - 30, y - 9), p, a * 0.8)
	hline(Vector2(cx + w * 0.5 + 30, y - 9), Vector2(cx + w * 0.5 + 30 + 120 * k, y - 9), p, a * 0.8)
	htext(m.banner, Vector2(cx, y), p, a, 26, HORIZONTAL_ALIGNMENT_CENTER)
	if m.banner_sub != "":
		htext(m.banner_sub.to_upper(), Vector2(cx, y + 24), GREY, a * 0.85, 12, HORIZONTAL_ALIGNMENT_CENTER)


# ---------------------------------------------------------------- lens flare (drawn additively)
func _draw_flare() -> void:
	var cam: Camera3D = G.cam
	var sun_w: Vector3 = cam.global_position + G.space.sun_dir() * 50000.0
	if cam.is_position_behind(sun_w):
		return
	var fwd := -cam.global_basis.z
	var i := clampf((fwd.dot(G.space.sun_dir()) - 0.55) / 0.45, 0.0, 1.0)
	if i <= 0.0:
		return
	var s := cam.unproject_position(sun_w)          # the flare is drawn in real pixels
	var c := flare.get_viewport_rect().size * 0.5
	var k0 := c.y / 450.0
	for r in [90.0, 60.0, 36.0, 18.0]:              # a soft glow round the sun, then faint ghosts towards the centre
		flare.draw_circle(s, r * k0, Color(1.0, 0.9, 0.72, 0.035 * i))
	var pos := [0.5, 1.0, 1.4, 1.9]
	var sz := [22.0, 48.0, 14.0, 34.0]
	for k in pos.size():
		flare.draw_circle(s.lerp(c, pos[k]), sz[k] * k0, Color((120 + 40 * k) / 255.0, 0.75, (255 - 30 * k) / 255.0, 0.05 * i))
