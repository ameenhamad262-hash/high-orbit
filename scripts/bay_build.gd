extends RefCounted
## bay_build.gd - the hangar openings in a warship's hull, modelled for real (the cruisers' side hangars, and the
## Dawnbreaker's recovery bays and launch tubes):
##   * a hole in the plating: the hull shader throws away its pixels inside the opening (hull.gdshader, holes[])
##   * a raised frame round the opening, the blast doors' edges in their slots at the top and bottom, and the emitters
##     of the field that holds the air in
##   * the field itself: a still sheet of pale blue light across the opening, brightest along the emitters
##     (field.gdshader)
##   * the room behind it: deck, walls, ceiling with rows of lights, ribs, galleries with lit windows, the lift doors at
##     the back, and parked fighters, or a launch tube ringed with lights (bayroom.gdshader)
## Because the room is real geometry it moves with the ship and you look into it properly from any angle.
##
## Everything is built in the opening's own frame: x across the opening, y DOWN (like sketch space), z into the hull,
## z = 0 on the hull's surface. Sizes are in the ship's build units.

const MeshKit = preload("res://scripts/mesh_kit.gd")

const LAMP_WHITE := Color(1.0, 0.94, 0.84)
const LAMP_AMBER := Color(1.0, 0.6, 0.22)
const LAMP_COOL := Color(0.78, 0.88, 1.0)
const FIELD := Color(0.42, 0.68, 1.0)

# the room's surfaces (UV2.y, see bayroom.gdshader)
const DECK := 0.0
const WALL := 1.0
const CEIL := 2.0
const STRUCT := 3.0
const LAMP := 4.0
const HAZARD := 5.0
const WINDOWS := 6.0
const CRAFT := 7.0
const GLOW := 8.0
const PADS := 9.0

const FIELD_Z := 1.0          # how far inside the surface the field hangs
const POOL := 12.0            # the spacing of the ceiling lights down a hall (bayroom.gdshader pool_len)
const LIP := 1.2              # how far the frame stands out from the hull


## One opening and the room behind it. c: the middle of the opening on the hull's surface; across: along the opening;
## inward: into the hull (unit vectors, sketch space). w x h: the opening. spec:
##   style    "hangar" (parked fighters, white lights), "recovery" (landing pads, amber guide lights), "tube"
##   hall     Vector2: the room's width and height (the floor is level with the bottom of the opening)
##   depth    how deep the room goes
##   rim      width of the raised frame round the opening (0: a thin lip)
##   craft    a fighter's length in build units
## holes gets the hole to cut in the hull: three Vector4 in mesh space (centre + half thickness, across axis + half
## width, down axis + half height)
static func opening(kit: MeshKit, holes: Array, c: Vector3, across: Vector3, inward: Vector3, w: float, h: float,
		spec: Dictionary) -> void:
	var down := inward.cross(across).normalized()
	if down.y < 0.0:
		down = -down
	var style: String = spec.get("style", "hangar")
	var hall: Vector2 = spec.get("hall", Vector2(w, h))
	var depth: float = spec.get("depth", 60.0)
	var rim: float = spec.get("rim", 0.0)
	var keep_tint := kit.tint
	var keep_auto := kit.auto_seed
	kit.push()
	kit.m = kit.m * Transform3D(Basis(across, down, inward), c)
	kit._nm_ok = false
	var o := kit._gp(Vector3.ZERO)
	var ga := (kit._gp(Vector3(1, 0, 0)) - o).normalized()
	var gd := (kit._gp(Vector3(0, 1, 0)) - o).normalized()
	var gi := (kit._gp(Vector3(0, 0, 1)) - o).normalized()
	holes.append(Vector4(o.x + gi.x * 1.5, o.y + gi.y * 1.5, o.z + gi.z * 1.5, 4.5))
	holes.append(Vector4(ga.x, ga.y, ga.z, w * 0.5 - 0.2))
	holes.append(Vector4(gd.x, gd.y, gd.z, h * 0.5 - 0.2))
	_frame(kit, w, h, rim)
	kit.auto_seed = true
	kit.depth_on = true
	kit.depth_o = o
	kit.depth_a = gi
	kit.use("bayin")
	var lamp := LAMP_AMBER if style == "recovery" else (LAMP_COOL if style == "tube" else LAMP_WHITE)
	var r := 3.0 if style == "tube" else 6.0           # the armour the opening goes through
	_reveal(kit, w, h, r)
	if style == "tube":
		_tube(kit, w, h, r, depth, lamp)
	else:
		_hall(kit, w, h, r, hall.x, hall.y, depth, lamp, style, float(spec.get("craft", 3.0)))
	kit.depth_on = false
	kit.use("field")
	kit.tint = FIELD
	kit.kind = 0.0
	var z := FIELD_Z
	kit.quad(Vector3(-w * 0.5, h * 0.5, z), Vector3(w * 0.5, h * 0.5, z), Vector3(w * 0.5, -h * 0.5, z),
		Vector3(-w * 0.5, -h * 0.5, z), Vector3(0, 0, -1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	kit.pop()
	kit.tint = keep_tint
	kit.auto_seed = keep_auto
	kit.kind = 0.0
	kit.use("hull")


## the raised frame round the opening (hull plating)
static func _frame(kit: MeshKit, w: float, h: float, rim: float) -> void:
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(150, 156, 166)
	var b := maxf(rim, 0.8)
	var t := LIP + 0.6
	var zc := -LIP * 0.5 + 0.3
	_blk(kit, 0, -h * 0.5 - b * 0.5, zc, w + b * 2.0, b, t)          # top
	_blk(kit, 0, h * 0.5 + b * 0.5, zc, w + b * 2.0, b, t)           # bottom
	_blk(kit, -w * 0.5 - b * 0.5, 0, zc, b, h, t)                    # sides
	_blk(kit, w * 0.5 + b * 0.5, 0, zc, b, h, t)
	if rim > 1.5:                                                     # the frame's corners: heavier blocks
		kit.paint(128, 134, 144)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				_blk(kit, sx * (w * 0.5 + b * 0.5), sy * (h * 0.5 + b * 0.5), zc - 0.4, b * 1.6, b * 1.6, t + 0.8)


## the opening's sides through the armour: plain metal, the blast doors' edges (hazard stripes) in their slots at the
## top and bottom, and the field's emitters just inside the surface
static func _reveal(kit: MeshKit, w: float, h: float, r: float) -> void:
	var x := w * 0.5
	var y := h * 0.5
	var z0 := -LIP
	kit.kind = STRUCT
	kit.paint(92, 97, 106)
	_q(kit, Vector3(-x, -y, z0), Vector3(x, -y, z0), Vector3(x, -y, r), Vector3(-x, -y, r), Vector3(0, 1, 0))     # top
	_q(kit, Vector3(-x, y, z0), Vector3(-x, y, r), Vector3(x, y, r), Vector3(x, y, z0), Vector3(0, -1, 0))        # bottom
	_q(kit, Vector3(-x, -y, z0), Vector3(-x, -y, r), Vector3(-x, y, r), Vector3(-x, y, z0), Vector3(1, 0, 0))     # sides
	_q(kit, Vector3(x, -y, z0), Vector3(x, y, z0), Vector3(x, y, r), Vector3(x, -y, r), Vector3(-1, 0, 0))
	# the blast doors are in their slots: their leading edges show as hazard-striped bands
	kit.kind = HAZARD
	kit.paint(200, 150, 40)
	var a := z0 + (r - z0) * 0.55
	var b := z0 + (r - z0) * 0.85
	_q(kit, Vector3(-x, -y + 0.04, a), Vector3(x, -y + 0.04, a), Vector3(x, -y + 0.04, b), Vector3(-x, -y + 0.04, b), Vector3(0, 1, 0))
	_q(kit, Vector3(-x, y - 0.04, a), Vector3(-x, y - 0.04, b), Vector3(x, y - 0.04, b), Vector3(x, y - 0.04, a), Vector3(0, -1, 0))
	# the emitters: bright bars along the top and bottom, a little in from the surface
	kit.kind = LAMP
	kit.tint = FIELD
	var e := minf(0.5, h * 0.05)
	_blk(kit, 0, -y + e * 0.5, FIELD_Z, w, e, 0.7)
	_blk(kit, 0, y - e * 0.5, FIELD_Z, w, e, 0.7)


## a hangar hall: front wall round the opening, deck, walls, ceiling, back wall, ribs, ceiling lights, galleries with
## windows, the lift doors at the back, guide lights down the deck, and parked fighters or landing pads
static func _hall(kit: MeshKit, w: float, h: float, r: float, hw: float, hh: float, d: float, lamp: Color,
		style: String, craft: float) -> void:
	hw = maxf(hw, w)
	hh = maxf(hh, h)
	var X := hw * 0.5
	var yf := h * 0.5                              # the deck, level with the bottom of the opening
	var yc := yf - hh                              # the ceiling
	var x := w * 0.5
	var y := h * 0.5
	# the front wall, round the opening (seen from inside)
	kit.kind = WALL
	kit.paint(96, 100, 108)
	_q(kit, Vector3(-X, yc, r), Vector3(-X, yf, r), Vector3(-x, yf, r), Vector3(-x, yc, r), Vector3(0, 0, 1), true)
	_q(kit, Vector3(x, yc, r), Vector3(x, yf, r), Vector3(X, yf, r), Vector3(X, yc, r), Vector3(0, 0, 1), true)
	_q(kit, Vector3(-x, yc, r), Vector3(-x, -y, r), Vector3(x, -y, r), Vector3(x, yc, r), Vector3(0, 0, 1), true)
	# deck, ceiling, walls, back wall
	kit.kind = PADS if style == "recovery" else DECK
	kit.paint(86, 89, 95)
	_q(kit, Vector3(-X, yf, r), Vector3(X, yf, r), Vector3(X, yf, d), Vector3(-X, yf, d), Vector3(0, -1, 0))
	kit.kind = CEIL
	kit.paint(60, 63, 70)
	_q(kit, Vector3(-X, yc, r), Vector3(-X, yc, d), Vector3(X, yc, d), Vector3(X, yc, r), Vector3(0, 1, 0))
	kit.kind = WALL
	kit.paint(88, 92, 100)
	_q(kit, Vector3(-X, yc, r), Vector3(-X, yf, r), Vector3(-X, yf, d), Vector3(-X, yc, d), Vector3(1, 0, 0), true)
	_q(kit, Vector3(X, yc, r), Vector3(X, yc, d), Vector3(X, yf, d), Vector3(X, yf, r), Vector3(-1, 0, 0), true)
	# the back wall, with the lift doors in it: an opening into a short lit hall behind
	var dw := hw * 0.2
	var dh := hh * 0.42
	var ad := 7.0
	var dt := yf - dh
	kit.paint(84, 88, 96)
	_q(kit, Vector3(-X, yc, d), Vector3(-X, yf, d), Vector3(-dw, yf, d), Vector3(-dw, yc, d), Vector3(0, 0, -1), true)
	_q(kit, Vector3(dw, yc, d), Vector3(dw, yf, d), Vector3(X, yf, d), Vector3(X, yc, d), Vector3(0, 0, -1), true)
	_q(kit, Vector3(-dw, yc, d), Vector3(-dw, dt, d), Vector3(dw, dt, d), Vector3(dw, yc, d), Vector3(0, 0, -1), true)
	kit.paint(66, 70, 78)
	_q(kit, Vector3(-dw, dt, d), Vector3(-dw, yf, d), Vector3(-dw, yf, d + ad), Vector3(-dw, dt, d + ad), Vector3(1, 0, 0), true)
	_q(kit, Vector3(dw, dt, d), Vector3(dw, dt, d + ad), Vector3(dw, yf, d + ad), Vector3(dw, yf, d), Vector3(-1, 0, 0), true)
	kit.kind = CEIL
	_q(kit, Vector3(-dw, dt, d), Vector3(-dw, dt, d + ad), Vector3(dw, dt, d + ad), Vector3(dw, dt, d), Vector3(0, 1, 0))
	kit.kind = DECK
	kit.paint(80, 83, 90)
	_q(kit, Vector3(-dw, yf, d), Vector3(dw, yf, d), Vector3(dw, yf, d + ad), Vector3(-dw, yf, d + ad), Vector3(0, -1, 0))
	kit.kind = GLOW
	kit.tint = LAMP_WHITE * 0.5
	_q(kit, Vector3(-dw, dt, d + ad), Vector3(-dw, yf, d + ad), Vector3(dw, yf, d + ad), Vector3(dw, dt, d + ad), Vector3(0, 0, -1), true)
	kit.kind = LAMP
	kit.tint = LAMP_WHITE
	_q(kit, Vector3(-dw * 0.8, dt + 0.05, d + 1.0), Vector3(-dw * 0.8, dt + 0.05, d + ad - 1.0), Vector3(-dw * 0.6, dt + 0.05, d + ad - 1.0),
		Vector3(-dw * 0.6, dt + 0.05, d + 1.0), Vector3(0, 1, 0), true)
	_q(kit, Vector3(dw * 0.6, dt + 0.05, d + 1.0), Vector3(dw * 0.6, dt + 0.05, d + ad - 1.0), Vector3(dw * 0.8, dt + 0.05, d + ad - 1.0),
		Vector3(dw * 0.8, dt + 0.05, d + 1.0), Vector3(0, 1, 0), true)
	kit.kind = HAZARD
	kit.paint(200, 150, 40)
	var e := 0.9
	_q(kit, Vector3(-dw - e, dt - e, d - 0.05), Vector3(-dw - e, yf, d - 0.05), Vector3(-dw, yf, d - 0.05), Vector3(-dw, dt - e, d - 0.05), Vector3(0, 0, -1), true)
	_q(kit, Vector3(dw, dt - e, d - 0.05), Vector3(dw, yf, d - 0.05), Vector3(dw + e, yf, d - 0.05), Vector3(dw + e, dt - e, d - 0.05), Vector3(0, 0, -1), true)
	_q(kit, Vector3(-dw, dt - e, d - 0.05), Vector3(-dw, dt, d - 0.05), Vector3(dw, dt, d - 0.05), Vector3(dw, dt - e, d - 0.05), Vector3(0, 0, -1), true)
	kit.kind = WINDOWS
	kit.tint = lamp
	var wy := yf - hh * 0.66
	_q(kit, Vector3(-hw * 0.38, wy - 2.2, d - 0.05), Vector3(-hw * 0.38, wy, d - 0.05), Vector3(hw * 0.38, wy, d - 0.05),
		Vector3(hw * 0.38, wy - 2.2, d - 0.05), Vector3(0, 0, -1), true)
	# ribs: a frame every P down the hall (pillars up the walls, a beam across the ceiling), lights between them
	# (P is the shader's pool_len, so the pools of light on the deck lie under the lamps)
	var P := POOL
	var n := int((d - r) / P)
	for i in n + 1:
		var z := r + P * i
		if i > 0 and z < d - 1.0:
			kit.kind = STRUCT
			kit.paint(118, 122, 130)
			for sx in [-1.0, 1.0]:
				_blk(kit, sx * (X - 0.8), (yc + yf) * 0.5, z, 1.6, hh, 1.4)
			_blk(kit, 0, yc + 1.0, z, hw, 2.0, 1.4)
		if i < n:
			kit.kind = LAMP
			kit.tint = LAMP_WHITE
			var zc := z + P * 0.5
			for sx in [-1.0, 1.0]:
				var x0: float = sx * hw * 0.1
				var x1: float = sx * hw * 0.36
				_q(kit, Vector3(x0, yc + 0.05, zc - 1.1), Vector3(x0, yc + 0.05, zc + 1.1), Vector3(x1, yc + 0.05, zc + 1.1),
					Vector3(x1, yc + 0.05, zc - 1.1), Vector3(0, 1, 0), true)
	# galleries along both walls: a deck with a rail, lit windows behind it
	var levels: Array = [0.42, 0.72] if hh > 45.0 else [0.46]
	for lv in levels:
		var gy: float = yf - hh * float(lv)
		for sx in [-1.0, 1.0]:
			kit.kind = STRUCT
			kit.paint(112, 116, 124)
			_blk(kit, sx * (X - 1.8), gy, (r + d) * 0.5, 3.6, 0.8, d - r - 1.0)
			kit.paint(150, 154, 162)
			_blk(kit, sx * (X - 3.5), gy - 0.7, (r + d) * 0.5, 0.25, 0.7, d - r - 1.0)
			kit.kind = WINDOWS
			kit.tint = lamp
			var wx: float = sx * (X - 0.05)
			_q(kit, Vector3(wx, gy - 3.4, r + 2.0), Vector3(wx, gy - 0.9, r + 2.0), Vector3(wx, gy - 0.9, d - 2.0),
				Vector3(wx, gy - 3.4, d - 2.0), Vector3(-sx, 0, 0), true)
	# guide lights down the deck: dashes along both edges of the clear lane in the middle
	kit.kind = LAMP
	kit.tint = lamp
	var lane := hw * 0.13
	var z := r + 2.0
	while z < d - 3.0:
		for sx in [-1.0, 1.0]:
			_q(kit, Vector3(sx * lane - 0.25, yf - 0.06, z), Vector3(sx * lane + 0.25, yf - 0.06, z),
				Vector3(sx * lane + 0.25, yf - 0.06, z + 1.4), Vector3(sx * lane - 0.25, yf - 0.06, z + 1.4), Vector3(0, -1, 0), true)
		z += 3.5
	# cargo stacked along the walls under the galleries: containers, fuel tanks, carts
	var u := clampf(craft / 3.0, 0.7, 1.0)
	for sx in [-1.0, 1.0]:
		z = r + 3.0
		var k := 0
		while z < d - 6.0 * u:
			var cw := (2.0 + 2.0 * _h(k * 3.1 + sx)) * u
			var ch := (1.5 + 2.0 * _h(k * 5.7 + sx)) * u
			var cl := (3.0 + 3.0 * _h(k * 7.3 + sx)) * u
			if _h(k * 1.9 + sx * 4.0) > 0.25:
				kit.kind = STRUCT
				var tone := 0.75 + 0.5 * _h(k * 2.3 + sx)
				kit.tint = Color(0.42 * tone, 0.44 * tone, 0.47 * tone) if _h(k * 9.1 + sx) > 0.3 else Color(0.55, 0.42, 0.2) * tone
				var cx: float = sx * (X - 1.9 - cw * 0.5)
				_blk(kit, cx, yf - ch * 0.5, z + cl * 0.5, cw, ch, cl)
				if _h(k * 4.4 + sx) > 0.55:              # another on top
					_blk(kit, cx, yf - ch - ch * 0.4, z + cl * 0.5, cw * 0.9, ch * 0.8, cl * 0.85)
			z += cl + (0.6 + 2.5 * _h(k * 6.1 + sx)) * u
			k += 1
	# parked fighters on both sides of the lane, noses angled towards it and the opening
	kit.kind = CRAFT
	kit.paint(112, 118, 128)
	var gap := maxf(craft * 2.2, 3.0)
	var rows := [0.27, 0.4] if style == "hangar" else [0.36]
	for rx in rows:
		z = r + gap * 1.5
		var k := 0
		while z < d - gap:
			for sx in [-1.0, 1.0]:
				if style == "recovery" and (k + int(sx > 0.0)) % 3 == 0:
					continue                               # gaps on the recovery deck: the pads are for landing
				_craft(kit, sx * hw * float(rx), yf, z, sx * 0.75 + PI, craft * (1.5 if (k + int(rx * 10.0)) % 3 == 2 else 1.0))
			z += gap
			k += 1


## a launch tube: the opening carried straight in, rings of light, the catapult down the middle of the deck, and the
## bright launch deck at the far end
static func _tube(kit: MeshKit, w: float, h: float, r: float, d: float, lamp: Color) -> void:
	var x := w * 0.5
	var y := h * 0.5
	kit.kind = DECK
	kit.paint(54, 57, 64)
	_q(kit, Vector3(-x, y, r), Vector3(x, y, r), Vector3(x, y, d), Vector3(-x, y, d), Vector3(0, -1, 0))
	kit.kind = CEIL
	kit.paint(44, 47, 54)
	_q(kit, Vector3(-x, -y, r), Vector3(-x, -y, d), Vector3(x, -y, d), Vector3(x, -y, r), Vector3(0, 1, 0))
	kit.kind = WALL
	kit.paint(62, 66, 74)
	_q(kit, Vector3(-x, -y, r), Vector3(-x, y, r), Vector3(-x, y, d), Vector3(-x, -y, d), Vector3(1, 0, 0), true)
	_q(kit, Vector3(x, -y, r), Vector3(x, -y, d), Vector3(x, y, d), Vector3(x, y, r), Vector3(-1, 0, 0), true)
	kit.kind = GLOW
	kit.tint = lamp * 0.9
	_q(kit, Vector3(-x, -y, d), Vector3(-x, y, d), Vector3(x, y, d), Vector3(x, -y, d), Vector3(0, 0, -1), true)
	# rings of light every few units: thin lit bars round the inside
	var n := int((d - r) / 7.0)
	for i in n:
		var z := r + 4.0 + i * 7.0
		kit.kind = STRUCT
		kit.paint(110, 114, 122)
		_blk(kit, 0, -y + 0.35, z, w, 0.7, 1.2)
		_blk(kit, -x + 0.35, 0, z, 0.7, h, 1.2)
		_blk(kit, x - 0.35, 0, z, 0.7, h, 1.2)
		kit.kind = LAMP
		kit.tint = lamp
		_q(kit, Vector3(-x + 0.8, -y + 0.72, z - 0.3), Vector3(-x + 0.8, -y + 0.72, z + 0.3), Vector3(x - 0.8, -y + 0.72, z + 0.3),
			Vector3(x - 0.8, -y + 0.72, z - 0.3), Vector3(0, 1, 0), true)
		for sx in [-1.0, 1.0]:                     # and down the inside of each side
			var lx: float = sx * (x - 0.72)
			_q(kit, Vector3(lx, -y + 0.8, z - 0.3), Vector3(lx, y - 0.4, z - 0.3), Vector3(lx, y - 0.4, z + 0.3),
				Vector3(lx, -y + 0.8, z + 0.3), Vector3(-sx, 0, 0), true)
	# the catapult: a dark slot down the middle with a line of lights each side
	kit.kind = STRUCT
	kit.paint(40, 42, 48)
	_q(kit, Vector3(-0.6, y - 0.03, r), Vector3(0.6, y - 0.03, r), Vector3(0.6, y - 0.03, d), Vector3(-0.6, y - 0.03, d), Vector3(0, -1, 0))
	kit.kind = LAMP
	kit.tint = lamp
	var z := r + 1.0
	while z < d - 1.0:
		for sx in [-1.0, 1.0]:
			_q(kit, Vector3(sx * 1.2 - 0.15, y - 0.06, z), Vector3(sx * 1.2 + 0.15, y - 0.06, z),
				Vector3(sx * 1.2 + 0.15, y - 0.06, z + 0.9), Vector3(sx * 1.2 - 0.15, y - 0.06, z + 0.9), Vector3(0, -1, 0), true)
		z += 2.5


## a parked fighter (a simple shape: from outside you only see its outline), standing on the deck at y
static func _craft(kit: MeshKit, x: float, y: float, z: float, yaw: float, l: float) -> void:
	kit.push()
	kit.translate(x, y - l * 0.12, z)
	kit.rotate_y(yaw)
	kit.box(l * 0.2, l * 0.13, l, 8.0)                               # the body
	kit.push()
	kit.translate(0, l * 0.03, -l * 0.12)
	kit.box(l * 0.9, l * 0.04, l * 0.34, 8.0)                        # the wings
	kit.pop()
	kit.push()
	kit.translate(0, -l * 0.1, l * 0.18)
	kit.box(l * 0.14, l * 0.07, l * 0.26, 8.0)                       # the cockpit
	kit.pop()
	kit.pop()


## a repeatable random number 0..1
static func _h(k: float) -> float:
	return fposmod(sin(k * 12.9898 + 78.233) * 43758.5453, 1.0)


## a box centred at (x, y, z), w x h x d
static func _blk(kit: MeshKit, x: float, y: float, z: float, w: float, h: float, d: float) -> void:
	kit.push()
	kit.translate(x, y, z)
	kit.box(w, h, d, 8.0)
	kit.pop()


## a flat face, UV in units: across and up for a face along the hall, along and up for a wall (upright), across and
## along for the deck and ceiling. (Vertex colours stay within 0..1: bayroom.gdshader makes the lamps bright.)
static func _q(kit: MeshKit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, upright: bool = false) -> void:
	var uv: Array = []
	for p: Vector3 in [a, b, c, d]:
		if absf(n.z) > 0.5:
			uv.append(Vector2(p.x, -p.y))               # facing along the hall: across, up
		elif upright:
			uv.append(Vector2(p.z, -p.y))               # a wall: along the hall, up
		else:
			uv.append(Vector2(p.x, p.z))                # deck and ceiling: across, along
	kit.quad(a, b, c, d, n, uv[0], uv[1], uv[2], uv[3])
