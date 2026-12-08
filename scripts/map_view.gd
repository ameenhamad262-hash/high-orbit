extends Control
## map_view.gd - the tactical map (TAB), and the markers in the view that show where the map's places are.
##
## The map is seen from above, north (+z) up. It shows the ten places (theatre.gd) - the relays with their sensor
## cover - the ship we command and her heading, our other ships and fighters, the alien warships and fighters our
## sensors can see (stations.gd), the broadside range round us, and the place picked for the jump drive.
## 1 - 9 and 0 or a click picks a place, J jumps there, TAB or ESC closes the map.
## The game goes on while the map is open.

const PAL := [Color8(110, 225, 255), Color8(255, 196, 90), Color8(255, 96, 84), Color8(130, 255, 175), Color8(200, 215, 235)]
const CYAN := 0
const AMBER := 1
const RED := 2
const GREEN := 3
const GREY := 4

var open := false
var font: Font
var ui := 1.0
var vs := Vector2(1600, 900)
var _k := 1.0                                   # display units per world unit
var _c := Vector2.ZERO                          # the map's middle (world x, z)
var _mid := Vector2.ZERO                        # ... on the display
var _zone_hit: Array = []                       # [rect, zone]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = G.hud.font


func toggle() -> void:
	open = not open
	if open:
		G.combat.guns_hot = false
		G.combat.broadside_hot = false
	G.sfx.play_at("door", G.cam.global_position, -12.0, 1.7)


func _process(_d: float) -> void:
	if open and (G.main.mode == "menu" or G.menu.visible):
		open = false
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if (k >= KEY_1 and k <= KEY_9) or k == KEY_0:
			var z: int = 9 if k == KEY_0 else k - KEY_1
			if z < G.theatre.ZONES.size():
				G.theatre.dest = z
				G.sfx.play_at("tick", G.cam.global_position, -14.0, 1.8)
		elif k == KEY_J:
			if G.theatre.start_jump(G.theatre.dest):
				open = false
		elif k == KEY_TAB or k == KEY_ESCAPE:
			open = false
		else:
			return
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var mp: Vector2 = event.position / ui
		for zh in _zone_hit:
			if zh[0].has_point(mp):
				G.theatre.dest = zh[1]
				G.sfx.play_at("tick", G.cam.global_position, -14.0, 1.8)
				get_viewport().set_input_as_handled()
				return


func _col(p: int, a: float) -> Color:
	var c: Color = PAL[p]
	return Color(c.r, c.g, c.b, clampf(a / 255.0, 0.0, 1.0))


func _text(s: String, pos: Vector2, p: int, a: float, size: int = 12, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var w := 900.0
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	draw_string(font, Vector2(x + 1, pos.y + 1), s, align, w, size, Color(0, 0, 0, clampf(a / 255.0 * 0.7, 0, 1)))
	draw_string(font, Vector2(x, pos.y), s, align, w, size, _col(p, a))


func _draw() -> void:
	var px := get_viewport_rect().size
	ui = clampf(px.y / 640.0, 1.0, 4.0) * G.hud.hud_mul
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ui, ui))
	vs = px / ui
	_zone_hit.clear()
	if G.main.mode == "menu" or G.menu.visible or G.main.show_on:
		return
	if G.space.alien_world:                       # at Tartarus: none of our places are anywhere near
		open = false
		return
	if open:
		_map()
	elif G.hud.show_hud or (G.pilot != null and G.pilot.active):
		_markers()


# ================================================================= the places, marked in the view
func _markers() -> void:
	var cam: Camera3D = G.cam
	var th = G.theatre
	var me: Vector3 = G.pilot.craft.p if G.pilot.active and G.pilot.craft != null else G.war.position
	for i in th.ZONES.size():
		var zp: Vector3 = th.ZONES[i]["pos"]
		var d := me.distance_to(zp)
		if d < th.ZONES[i]["r"] * 2.0 or cam.is_position_behind(zp):
			continue
		var s := cam.unproject_position(zp) / ui
		if s.x < 0 or s.y < 0 or s.x > vs.x or s.y > vs.y:
			continue
		var p := AMBER if i == th.dest else GREY
		var a := 200.0 if i == th.dest else 120.0
		var r := 5.0
		draw_polyline(PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0), s + Vector2(0, -r)]), _col(p, a), 1.2, true)
		_text(th.ZONES[i]["name"], s + Vector2(9, -2), p, a, 10)
		_text("%d KM" % roundi(d * 0.005), s + Vector2(9, 10), p, a * 0.8, 9)


# ================================================================= the map
func _w2m(w: Vector3) -> Vector2:
	return _mid + Vector2(w.x - _c.x, -(w.z - _c.y)) * _k


func _map() -> void:
	var th = G.theatre
	var war = G.war
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.0, 0.02, 0.05, 0.72))
	var mr := Rect2(30, 54, vs.x * 0.66 - 40, vs.y - 100)
	draw_rect(mr, _col(CYAN, 18), true)
	draw_rect(mr, _col(CYAN, 90), false, 1.0)
	_text("TACTICAL MAP", Vector2(30, 40), CYAN, 255, 16)
	_text("LOW ORBIT  /  800 KM  /  NORTH UP", Vector2(mr.end.x, 40), GREY, 170, 11, HORIZONTAL_ALIGNMENT_RIGHT)
	# fit every place and the ship
	var lo := Vector2(1e12, 1e12)
	var hi := Vector2(-1e12, -1e12)
	var pts: Array = [war.position]
	for z in th.ZONES:
		pts.append(z["pos"])
	for p: Vector3 in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var span := (hi - lo) * 1.18 + Vector2(20000, 20000)
	_k = minf(mr.size.x / span.x, mr.size.y / span.y)
	_c = (lo + hi) * 0.5
	_mid = mr.get_center()
	# a grid every 100 km
	var g := 20000.0
	var gx := floorf((_c.x - mr.size.x * 0.5 / _k) / g) * g
	while gx < _c.x + mr.size.x * 0.5 / _k:
		var x := _mid.x + (gx - _c.x) * _k
		if x > mr.position.x and x < mr.end.x:
			draw_line(Vector2(x, mr.position.y), Vector2(x, mr.end.y), _col(CYAN, 16), 1.0)
		gx += g
	var gz := floorf((_c.y - mr.size.y * 0.5 / _k) / g) * g
	while gz < _c.y + mr.size.y * 0.5 / _k:
		var y := _mid.y - (gz - _c.y) * _k
		if y > mr.position.y and y < mr.end.y:
			draw_line(Vector2(mr.position.x, y), Vector2(mr.end.x, y), _col(CYAN, 16), 1.0)
		gz += g
	draw_line(Vector2(mr.position.x + 14, mr.end.y - 14), Vector2(mr.position.x + 14 + g * _k, mr.end.y - 14), _col(GREY, 200), 1.5)
	_text("100 KM", Vector2(mr.position.x + 14, mr.end.y - 20), GREY, 200, 10)
	# sensor cover: round every live relay and the yard
	var st = G.stations
	for si in st.sites.size():
		var sv = st.sites[si]
		if sv.alive:
			var cr: float = (st.YARD_COVER if sv.yard else st.COVER) * _k
			draw_circle(_w2m(sv.position), cr, _col(CYAN, 7))
			draw_arc(_w2m(sv.position), cr, 0, TAU, 72, _col(CYAN, 34), 1.0, true)
	# the places
	for i in th.ZONES.size():
		var z: Dictionary = th.ZONES[i]
		var s := _w2m(z["pos"])
		var si: int = st.site_of_zone(i)
		var dead: bool = si >= 0 and not st.sites[si].alive
		var p := RED if i == 4 or dead else (AMBER if i == th.dest else CYAN)
		var rr := maxf(z["r"] * _k, 7.0)
		draw_arc(s, rr, 0, TAU, 40, _col(p, 70), 1.0, true)
		if si > 0:                                # a relay: a small mast with a beacon ring
			draw_line(s + Vector2(0, 4), s + Vector2(0, -7), _col(p, 230), 1.5)
			draw_arc(s + Vector2(0, -2), 4.0, 0, TAU, 12, _col(p, 230), 1.2, true)
			if dead:
				draw_line(s + Vector2(-6, -6), s + Vector2(6, 6), _col(RED, 255), 2.0)
				draw_line(s + Vector2(-6, 6), s + Vector2(6, -6), _col(RED, 255), 2.0)
		else:
			draw_circle(s, 3.0, _col(p, 230))
		if i == th.dest:
			draw_arc(s, rr + 6.0, 0, TAU, 40, _col(AMBER, 220), 1.5, true)
		_text("%d  %s" % [(i + 1) % 10, z["name"]], s + Vector2(rr + 6, -2), p, 235, 12)
		_text("%d KM" % roundi(war.position.distance_to(z["pos"]) * 0.005), s + Vector2(rr + 6, 11), GREY, 170, 10)
		_zone_hit.append([Rect2(s - Vector2(40, 30), Vector2(170, 60)), i])
	# broadside range round the ship we command
	var me := _w2m(war.position)
	draw_arc(me, G.combat.broadside_range * _k, 0, TAU, 64, _col(AMBER, 60), 1.0, true)
	_text("BROADSIDES 200 KM", me + Vector2(G.combat.broadside_range * _k * 0.71 + 4, -G.combat.broadside_range * _k * 0.71), AMBER, 110, 9)
	# the route to the picked place
	var dz: Vector3 = th.arrival(th.dest)
	draw_dashed_line(me, _w2m(dz), _col(AMBER, 150), 1.0, 6.0, true)
	# aliens: warships and fighters
	var f = G.fleet
	for i in f.target_ids():
		if f.target_ok(i) and st.seen(f.target_pos(i)):
			var s := _w2m(f.target_pos(i))
			var r := 6.0 if i == -1 else 4.0
			draw_colored_polygon(PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0)]), _col(RED, 220))
	for c in G.wing.crafts:
		if c.alive() and (c.side == 0 or st.seen(c.p)):
			draw_circle(_w2m(c.p), 1.2, _col(RED if c.side == 1 else CYAN, 180))
	# our ships
	for a in G.support.allies:
		if a.present and a.alive:
			draw_circle(_w2m(a.position), 2.5, _col(GREEN, 220))
	for sh in G.ships:
		if sh.present and sh.alive and not sh.wrecked and sh != war:
			draw_circle(_w2m(sh.position), 3.0, _col(GREEN, 230))
	var fw := Vector2(sin(war.yaw), -cos(war.yaw))
	var sd := Vector2(-fw.y, fw.x)
	draw_colored_polygon(PackedVector2Array([me + fw * 9.0, me - fw * 6.0 + sd * 5.0, me - fw * 3.0, me - fw * 6.0 - sd * 5.0]), _col(GREEN, 255))
	_text(war.ship_name, me + Vector2(10, 14), GREEN, 220, 10)
	var pl = G.pilot
	if pl != null and pl.active and pl.craft != null and pl.stage == "fly":     # you, in your fighter
		var cp := _w2m(pl.craft.p)
		var cf := Vector2(pl.craft.b.z.x, -pl.craft.b.z.z).normalized()
		var cs := Vector2(-cf.y, cf.x)
		draw_colored_polygon(PackedVector2Array([cp + cf * 8.0, cp - cf * 5.0 + cs * 4.0, cp - cf * 5.0 - cs * 4.0]), _col(CYAN, 255))
		_text("YOU", cp + Vector2(9, -6), CYAN, 230, 10)
	_side_panel(Rect2(vs.x * 0.66 + 4, 54, vs.x * 0.34 - 34, vs.y - 100))


func _side_panel(r: Rect2) -> void:
	var th = G.theatre
	var war = G.war
	draw_rect(r, _col(CYAN, 14), true)
	draw_rect(r, _col(CYAN, 90), false, 1.0)
	var x := r.position.x + 16
	var y := r.position.y + 26
	_text("HERE", Vector2(x, y), GREY, 170, 10)
	_text(th.area_name(war.position), Vector2(x, y + 16), CYAN, 240, 14)
	y += 50
	for i in th.ZONES.size():
		var z: Dictionary = th.ZONES[i]
		var sel: bool = i == th.dest
		if sel:
			draw_rect(Rect2(r.position.x + 4, y - 14, r.size.x - 8, 20), _col(AMBER, 30), true)
		var si: int = G.stations.site_of_zone(i)
		var dead: bool = si >= 0 and not G.stations.sites[si].alive
		_text("%d" % ((i + 1) % 10), Vector2(x, y), AMBER if sel else GREY, 230, 12)
		_text(z["name"] + ("  (LOST)" if dead else ""), Vector2(x + 22, y), AMBER if sel else (RED if i == 4 or dead else CYAN), 230, 12)
		_text("%d KM" % roundi(war.position.distance_to(z["pos"]) * 0.005), Vector2(r.end.x - 16, y), GREY, 200, 11, HORIZONTAL_ALIGNMENT_RIGHT)
		_zone_hit.append([Rect2(r.position.x, y - 14, r.size.x, 20), i])
		y += 22
	y += 16
	var z: Dictionary = th.ZONES[th.dest]
	_text(z["full"], Vector2(x, y), AMBER, 240, 13)
	y += 18
	for line in _wrap(z["blurb"], r.size.x - 32, 11):
		_text(line, Vector2(x, y), GREY, 200, 11)
		y += 15
	var dsi: int = G.stations.site_of_zone(th.dest)
	if dsi >= 0:
		y += 4
		var ok: bool = G.stations.sites[dsi].alive
		_text(G.stations.status(dsi), Vector2(x, y), GREEN if ok else RED, 230, 11)
		y += 15
	y += 14
	var sp: float = th.spool()
	if sp >= 0.0:
		_text("JUMP DRIVE SPOOLING  %d%%" % roundi(sp * 100.0), Vector2(x, y), AMBER, 255, 12)
		draw_rect(Rect2(x, y + 6, r.size.x - 32, 6), _col(AMBER, 60), true)
		draw_rect(Rect2(x, y + 6, (r.size.x - 32) * sp, 6), _col(AMBER, 230), true)
	else:
		var why: String = th.jump_block()
		if why == "" and not G.stations.beacon(th.dest):
			why = "NO LIVE BEACON NEAR " + z["name"]
		if why == "":
			_text("J   JUMP TO %s" % z["name"], Vector2(x, y), GREEN, 255, 12)
		else:
			_text("JUMP DRIVE: " + why, Vector2(x, y), RED, 230, 11)
	_text("1 - 0 PICK     J JUMP     TAB CLOSE", Vector2(x, r.end.y - 14), GREY, 170, 10)
	_text("SHADED: SENSOR COVER FROM THE RELAYS", Vector2(x, r.end.y - 30), GREY, 140, 9)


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
