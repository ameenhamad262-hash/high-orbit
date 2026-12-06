extends Control
## pilot_hud.gd - what the pilot sees over the canopy when flying a fighter: the gun sight and where the ship is
## really going, speed and throttle down the left, weapons and the hull down the right, a heading tape across the
## top, the current objective, and brackets round whatever is targeted (amber for the recovery bay on approach).
## Uses the same colours and lines as the main HUD. With demo = true it draws a fixed sample (for the previews).

const PAL := [Color8(110, 225, 255), Color8(255, 196, 90), Color8(255, 96, 84), Color8(130, 255, 175), Color8(200, 215, 235)]
const CYAN := 0
const AMBER := 1
const RED := 2
const GREEN := 3
const GREY := 4

var font: Font
var demo := false
# what the HUD shows (filled in by the pilot code each frame, or by the demo)
var speed := 0.0                  # m/s
var throttle := 0.0               # 0..1
var boost := 1.0                  # 0..1 of the boost left
var heading := 0.0                # degrees
var pitch := 0.0                  # degrees
var fpm := Vector2.ZERO           # where the ship is really heading, as an offset from the centre (display units)
var weapons: Array = []           # [name, count, selected]
var hull := 1.0
var shield := -1.0                # below 0: no shield fitted
var objective := ""
var targets: Array = []           # [screen pos, half size, label, range text, colour index]
var aim_pt := Vector2(-1, -1)     # where the mouse points (pixels), when flying
var ui := 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "SF Mono", "Menlo", "DejaVu Sans Mono", "Liberation Mono", "Courier New", "Monospace"])
	sf.multichannel_signed_distance_field = true
	sf.msdf_pixel_range = 8
	font = sf


func _process(_d: float) -> void:
	queue_redraw()


func _c(p: int, a: float) -> Color:
	var c: Color = PAL[p]
	return Color(c.r, c.g, c.b, clampf(a / 255.0, 0.0, 1.0))


func ln(a: Vector2, b: Vector2, p: int, al: float = 230.0) -> void:
	draw_line(a, b, _c(p, al * 0.18), 4.0 * ui, true)
	draw_line(a, b, _c(p, al), 1.4 * ui, true)


func arc(c: Vector2, r: float, a0: float, a1: float, p: int, al: float = 230.0) -> void:
	draw_arc(c, r, a0, a1, 24, _c(p, al * 0.18), 4.0 * ui, true)
	draw_arc(c, r, a0, a1, 24, _c(p, al), 1.4 * ui, true)


func tx(s: String, pos: Vector2, p: int, size: float = 13.0, align: int = HORIZONTAL_ALIGNMENT_LEFT, al: float = 235.0) -> void:
	var fs := int(round(size * ui))
	var w := 1400.0 * ui
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	draw_string(font, Vector2(x + ui, pos.y + ui), s, align, w, fs, Color(0, 0, 0, 0.6 * al / 255.0))
	draw_string(font, Vector2(x, pos.y), s, align, w, fs, _c(p, al))


func _fill_demo() -> void:
	speed = 412.0
	throttle = 0.62
	boost = 0.8
	heading = 247.0
	pitch = -4.0
	fpm = Vector2(26, 14)
	weapons = [["CANNON", 1180, true], ["VIPER", 4, false]]
	hull = 1.0
	shield = -1.0
	objective = "CHECKPOINT 1/5  -  form up on the Dawnbreaker"


func _draw() -> void:
	if demo:
		_fill_demo()
	var sz := get_viewport_rect().size
	ui = sz.y / 900.0
	var c := sz * 0.5
	# ---- the gun sight: a broken ring, a centre dot and four ticks
	for k in 4:
		var a0 := k * PI * 0.5 + 0.28
		arc(c, 22 * ui, a0, a0 + PI * 0.5 - 0.56, CYAN, 200)
		var d := Vector2.from_angle(k * PI * 0.5)
		ln(c + d * 28 * ui, c + d * 38 * ui, CYAN, 200)
	draw_circle(c, 1.8 * ui, _c(CYAN, 240))
	# ---- the mouse: where you want to go
	if aim_pt.x >= 0.0:
		arc(aim_pt, 9 * ui, 0, TAU, AMBER, 200)
		draw_circle(aim_pt, 1.6 * ui, _c(AMBER, 230))
	# ---- the flight-path marker: where the ship is actually going
	var f := c + fpm * ui
	arc(f, 7 * ui, 0, TAU, GREEN, 210)
	ln(f + Vector2(-7, 0) * ui, f + Vector2(-17, 0) * ui, GREEN, 210)
	ln(f + Vector2(7, 0) * ui, f + Vector2(17, 0) * ui, GREEN, 210)
	ln(f + Vector2(0, -7) * ui, f + Vector2(0, -13) * ui, GREEN, 210)
	# ---- the heading tape across the top
	var ty := 58 * ui
	var tw := 420 * ui
	ln(Vector2(c.x - tw * 0.5, ty), Vector2(c.x + tw * 0.5, ty), CYAN, 120)
	var h0 := floorf(heading / 5.0) * 5.0
	for i in range(-9, 10):
		var hd := h0 + i * 5.0
		var x := c.x + (hd - heading) * 4.6 * ui
		if absf(x - c.x) > tw * 0.5:
			continue
		var big := int(hd) % 15 == 0
		ln(Vector2(x, ty), Vector2(x, ty - (10.0 if big else 5.0) * ui), CYAN, 170)
		if big:
			tx("%03d" % (int(hd + 360.0) % 360), Vector2(x, ty - 15 * ui), CYAN, 11, HORIZONTAL_ALIGNMENT_CENTER, 170)
	ln(Vector2(c.x, ty + 2 * ui), Vector2(c.x - 6 * ui, ty + 10 * ui), AMBER, 230)
	ln(Vector2(c.x, ty + 2 * ui), Vector2(c.x + 6 * ui, ty + 10 * ui), AMBER, 230)
	tx("%03d" % int(heading), Vector2(c.x, ty + 26 * ui), AMBER, 13, HORIZONTAL_ALIGNMENT_CENTER)
	# ---- the objective, top left
	if objective != "":
		tx(objective, Vector2(40 * ui, 44 * ui), GREY, 13)
	# ---- speed and throttle, left of the sight
	var lx := c.x - 400 * ui
	var top := c.y - 110 * ui
	var bh := 220 * ui
	draw_rect(Rect2(lx, top, 8 * ui, bh), _c(CYAN, 30))
	draw_rect(Rect2(lx, top + bh * (1.0 - throttle), 8 * ui, bh * throttle), _c(CYAN, 150))
	draw_rect(Rect2(lx + 12 * ui, top + bh * (1.0 - boost), 3 * ui, bh * boost), _c(AMBER, 170))
	tx("%d" % int(speed), Vector2(lx - 10 * ui, c.y + 5 * ui), CYAN, 20, HORIZONTAL_ALIGNMENT_RIGHT)
	tx("M/S", Vector2(lx - 10 * ui, c.y + 22 * ui), CYAN, 10, HORIZONTAL_ALIGNMENT_RIGHT, 170)
	tx("THR %d%%" % int(throttle * 100.0), Vector2(lx - 10 * ui, top + bh), CYAN, 10, HORIZONTAL_ALIGNMENT_RIGHT, 170)
	# ---- weapons and the hull, right of the sight
	var rx := c.x + 400 * ui
	var y := c.y + 40 * ui
	for w in weapons:
		var p := AMBER if w[2] else GREY
		tx(("> " if w[2] else "  ") + str(w[0]), Vector2(rx, y), p, 13)
		tx(str(w[1]), Vector2(rx + 150 * ui, y), p, 13, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 22 * ui
	y += 12 * ui
	tx("HULL", Vector2(rx, y), GREY, 11)
	draw_rect(Rect2(rx + 46 * ui, y - 9 * ui, 104 * ui, 6 * ui), _c(GREEN, 40))
	draw_rect(Rect2(rx + 46 * ui, y - 9 * ui, 104 * ui * hull, 6 * ui), _c(GREEN if hull > 0.35 else RED, 190))
	if shield >= 0.0:
		y += 18 * ui
		tx("SHLD", Vector2(rx, y), GREY, 11)
		draw_rect(Rect2(rx + 46 * ui, y - 9 * ui, 104 * ui, 6 * ui), _c(CYAN, 40))
		draw_rect(Rect2(rx + 46 * ui, y - 9 * ui, 104 * ui * shield, 6 * ui), _c(CYAN, 190))
	# ---- brackets round the targets
	for t in targets:
		var p: Vector2 = t[0]
		var r: float = t[1]
		var col: int = t[4]
		var k := r * 0.35
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var q := p + Vector2(sx * r, sy * r)
				ln(q, q - Vector2(sx * k, 0), col, 220)
				ln(q, q - Vector2(0, sy * k), col, 220)
		tx(str(t[2]), p + Vector2(r + 8 * ui, -r + 10 * ui), col, 12)
		tx(str(t[3]), p + Vector2(r + 8 * ui, -r + 26 * ui), col, 11, HORIZONTAL_ALIGNMENT_LEFT, 180)
