extends Control
## dialog.gd - the text boxes: how the characters talk to you (G.dialog), and the letterbox of the cutscenes.
## A line types out; ENTER (or SPACE in a cutscene) shows all of it, pressing again goes on. In battle the box sits low
## and the fight carries on behind it, and lines move on by themselves once there has been time to read them.
## Each speaker has a portrait (a simple helmeted head in their colour), a name and the ship they speak from. Names
## are amber for our side and teal for the alien voices.

const CAST := {
	"hale": ["FLEET ADMIRAL HALE", "ESV DAWNBREAKER", Color(0.55, 0.62, 0.74)],
	"oda": ["YARDMASTER ODA", "OTHRYS CROWN", Color(0.78, 0.62, 0.36)],
	"navarro": ["CDR INES NAVARRO", "DD KRONOS  -  TITAN FLOTILLA", Color(0.86, 0.44, 0.2)],
	"wren": ["VA-27 'WREN'", "ANVIL LEADER", Color(0.5, 0.74, 0.56)],
	"ops": ["FLEET OPS", "ESV DAWNBREAKER", Color(0.45, 0.6, 0.8)],
	"prom": ["PROMETHEUS ACTUAL", "ESV PROMETHEUS", Color(0.9, 0.86, 0.76)],
	"choir": ["THE CHOIR", "TARTARUS", Color(0.48, 0.85, 0.62)],
}
const AMBER := Color(1.0, 0.72, 0.32)
const TEAL := Color(0.48, 0.9, 0.8)
const CPS := 55.0                                  # letters typed per second

var queue: Array = []                              # [who, text]
var who := ""
var text := ""
var shown := 0.0                                   # letters typed so far
var hold := 0                                      # frames the full line has been up
var letter := 0.0                                  # the cutscene bars (0..1)
var font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = G.hud.font


## a line from one of the cast (or a list of [who, text])
func say(w: String, t: String) -> void:
	queue.append([w, t])
	if who == "":
		_next()


func say_all(lines: Array) -> void:
	for l in lines:
		say(l[0], l[1])


func clear() -> void:
	queue.clear()
	who = ""
	text = ""


func showing() -> bool:
	return who != ""


## ENTER (or SPACE in a cutscene): the rest of the line at once, or the next line
func advance() -> void:
	if who == "":
		return
	if shown < text.length():
		shown = text.length()
	else:
		_next()


func _next() -> void:
	if queue.is_empty():
		who = ""
		text = ""
		return
	var l: Array = queue.pop_front()
	who = l[0]
	text = l[1]
	shown = 0.0
	hold = 0


func _process(delta: float) -> void:
	var cut: bool = G.cut != null and G.cut.active
	letter = lerpf(letter, 1.0 if cut else 0.0, 0.08)
	if who != "" and not G.main.paused and not (G.menu != null and G.menu.visible):
		if shown < text.length():
			shown = minf(text.length(), shown + CPS * delta)
		else:
			hold += 1
			var need := 150 + text.length() * 3            # long enough to read it, then it moves on by itself
			if hold > need:
				_next()
	queue_redraw()


func _draw() -> void:
	var px := get_viewport_rect().size
	var ui: float = clampf(px.y / 640.0, 1.0, 4.0) * (G.hud.hud_mul if G.hud != null else 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ui, ui))
	var sz: Vector2 = px / ui
	if letter > 0.01:                                  # the cutscene's letterbox
		var bh := 46.0 * letter
		draw_rect(Rect2(0, 0, sz.x, bh), Color.BLACK)
		draw_rect(Rect2(0, sz.y - bh, sz.x, bh), Color.BLACK)
	if who == "" or (G.menu != null and G.menu.visible) or G.main.mode == "menu":
		return
	var c: Array = CAST.get(who, [who.to_upper(), "", Color(0.6, 0.6, 0.6)])
	var alien := who == "choir"
	var w: float = minf(620.0, sz.x - 40.0)
	var h := 84.0
	var x: float = (sz.x - w) * 0.5
	var y: float = sz.y - h - (60.0 if letter > 0.5 else 96.0)
	var edge := TEAL if alien else AMBER
	draw_rect(Rect2(x, y, w, h), Color(0.04, 0.08, 0.12, 0.9), true)
	draw_rect(Rect2(x, y, w, h), Color(edge.r, edge.g, edge.b, 0.55), false, 1.0)
	# the portrait: a head and shoulders under a helmet, in the speaker's colour
	var pc: Color = c[2]
	var pr := Rect2(x + 8, y + 8, h - 16, h - 16)
	draw_rect(pr, Color(0.07, 0.13, 0.18), true)
	draw_rect(pr, Color(edge.r, edge.g, edge.b, 0.8), false, 1.0)
	var cx := pr.position.x + pr.size.x * 0.5
	var cy := pr.position.y + pr.size.y * 0.42
	if alien:                                          # the Choir: a ring of lights, no face
		for k in 7:
			var a := TAU * k / 7.0 + G.tick * 0.01
			draw_circle(Vector2(cx + cos(a) * 16.0, cy + 6.0 + sin(a) * 16.0), 3.0, TEAL)
		draw_circle(Vector2(cx, cy + 6.0), 6.0, Color(0.85, 1.0, 0.95))
	else:
		var shoulders := PackedVector2Array([Vector2(pr.position.x + 6, pr.end.y), Vector2(cx - 15, cy + 20), Vector2(cx + 15, cy + 20),
			Vector2(pr.end.x - 6, pr.end.y)])
		draw_colored_polygon(shoulders, pc.darkened(0.35))
		draw_circle(Vector2(cx, cy + 4), 13.0, pc.darkened(0.1))
		draw_rect(Rect2(cx - 10, cy, 20, 5), Color(0.1, 0.14, 0.18))      # the visor
	var tx: float = x + h + 4.0
	draw_string(font, Vector2(tx, y + 20), String(c[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, edge)
	draw_string(font, Vector2(tx, y + h - 9), String(c[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.55, 0.62, 0.7))
	var shown_text := text.left(int(shown))
	var lines := _wrap(shown_text, w - h - 16.0, 12)
	for i in mini(lines.size(), 3):
		draw_string(font, Vector2(tx, y + 39 + i * 15), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.88, 0.92, 0.95))
	var key := "SPACE  >" if letter > 0.5 else "ENTER  >"
	draw_string(font, Vector2(x + w - 70, y + h - 9), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.55, 0.62, 0.7, 0.8))


func _wrap(s: String, width: float, size: int) -> Array:
	var out: Array = []
	var line := ""
	for word in s.split(" "):
		var tryl := word if line == "" else line + " " + word
		if font.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and line != "":
			out.append(line)
			line = word
		else:
			line = tryl
	if line != "":
		out.append(line)
	return out
