extends RefCounted
## hangar_build.gd - the launch bay a pilot mission starts in. Laid out in layout units (1 = 1.8 m, so a person is
## about 1 unit tall) in the old sketch space (+y down), then drawn HS times smaller in the game.
##
## The room: 54 m wide, 23 m high, 144 m long. The launch door is at the far end (+z); your fighter sits on the
## catapult shuttle in a trench down the middle, a blast deflector raised behind it. Fighters are parked on cradles
## down both sides, with service hoses from the catwalks above. A control room looks down from the left wall, an
## overhead crane runs the length of the roof, and the deck crew are at work.
##
## Surfaces (see shaders/hangar.gdshader): kind 0 deck, 1 wall panels, 2 painted structure, 3 grating, 4 hazard
## stripes, 5 ceiling. Lights, signs and the people's glow sticks are their own materials.

const MeshKit = preload("res://scripts/mesh_kit.gd")
const FighterBuild = preload("res://scripts/fighter_build.gd")

const HS := 0.36
const W := 15.0            # half width
const H := 13.0            # height
const L := 80.0            # length
const DX := 9.5            # half width of the launch door
const DH := 9.0            # height of the launch door
const CAT_Z := 52.0        # where your fighter sits
const TR := 1.4            # half width of the catapult trench
const CW := 6.0            # height of the catwalks
const T := 40.0            # tile size that keeps UV in layout units

const STRUCT := Color8(86, 94, 108)
const WALL := Color8(104, 110, 120)
const DECK := Color8(92, 96, 102)
const YELLOW := Color8(214, 160, 30)
const SPOTS := [[9.6, 16.0, 0], [9.6, 24.0, 0], [9.6, 32.0, 0], [9.6, 40.0, 0], [-10.5, 16.0, 1], [-10.5, 31.0, 1]]   # parked fighters: x, z, 0 = Kestrel across the bay, 1 = Anvil along it


static func blk(kit: MeshKit, x: float, y: float, z: float, w: float, h: float, d: float, kd: float = 2.0) -> void:
	kit.kind = kd
	kit.push()
	kit.translate(x, y, z)
	kit.box(w, h, d, T)
	kit.pop()


## a square bar from a to b
static func bar(kit: MeshKit, a: Vector3, b: Vector3, w: float, h: float = -1.0, kd: float = 2.0) -> void:
	if h < 0.0:
		h = w
	var d := b - a
	var c := (a + b) * 0.5
	kit.kind = kd
	kit.push()
	kit.translate(c.x, c.y, c.z)
	kit.rotate_y(atan2(d.x, d.z))
	kit.rotate_x(-atan2(d.y, Vector2(d.x, d.z).length()))
	kit.box(w, h, d.length(), T)
	kit.pop()


## a round pipe from a to b
static func pipe(kit: MeshKit, a: Vector3, b: Vector3, r: float, seg: int = 10) -> void:
	var d := b - a
	kit.kind = 2.0
	kit.push()
	kit.translate(a.x, a.y, a.z)
	kit.rotate_y(atan2(d.x, d.z))
	kit.rotate_x(-atan2(d.y, Vector2(d.x, d.z).length()))
	kit.cyl(r, r, d.length(), seg, T)
	kit.pop()


static func flat(kit: MeshKit, x0: float, z0: float, x1: float, z1: float, y: float, kd: float) -> void:
	kit.kind = kd
	kit.face_out(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), Vector3((x0 + x1) * 0.5, y + 3.0, (z0 + z1) * 0.5), T)


static func build(kit: MeshKit) -> void:
	kit.use("hull")
	_shell(kit)
	_structure(kit)
	_catwalks(kit)
	_crane(kit)
	_control_room(kit)
	_door(kit)
	_catapult(kit)
	_floor_paint(kit)
	_racks(kit)
	_service(kit)
	_props(kit)
	_details(kit)
	_crew_all(kit)
	_lamps(kit)


# ---------------------------------------------------------------- the room
static func _shell(kit: MeshKit) -> void:
	kit.paint(DECK.r8, DECK.g8, DECK.b8)
	flat(kit, -W, 0.0, W, 44.0, 0.0, 0.0)                         # the deck, with the trench left open
	flat(kit, -W, 44.0, -TR, L, 0.0, 0.0)
	flat(kit, TR, 44.0, W, L, 0.0, 0.0)
	kit.paint(70, 74, 82)
	kit.kind = 5.0
	kit.face_out(Vector3(-W, -H, 0), Vector3(W, -H, 0), Vector3(W, -H, L), Vector3(-W, -H, L), Vector3(0, -H - 5, L * 0.5), T)
	kit.paint(WALL.r8, WALL.g8, WALL.b8)
	kit.kind = 1.0
	for s: float in [-1.0, 1.0]:
		kit.face_out(Vector3(s * W, 0, 0), Vector3(s * W, 0, L), Vector3(s * W, -H, L), Vector3(s * W, -H, 0), Vector3(s * (W + 5), -H * 0.5, L * 0.5), T)
	kit.face_out(Vector3(-W, 0, 0), Vector3(W, 0, 0), Vector3(W, -H, 0), Vector3(-W, -H, 0), Vector3(0, -H * 0.5, -5), T)
	var out := Vector3(0, -H * 0.5, L + 5)
	kit.face_out(Vector3(-W, -DH, L), Vector3(W, -DH, L), Vector3(W, -H, L), Vector3(-W, -H, L), out, T)
	for s: float in [-1.0, 1.0]:
		kit.face_out(Vector3(s * DX, 0, L), Vector3(s * W, 0, L), Vector3(s * W, -DH, L), Vector3(s * DX, -DH, L), out, T)
	# kick plates along the foot of the walls: hazard stripes
	for s: float in [-1.0, 1.0]:
		blk(kit, s * (W - 0.12), -0.35, L * 0.5, 0.24, 0.7, L, 4.0)
	blk(kit, 0, -0.35, 0.12, W * 2.0, 0.7, 0.24, 4.0)


# ---------------------------------------------------------------- columns, knee braces, roof trusses
static func _structure(kit: MeshKit) -> void:
	kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
	for i in 10:
		var z := 4.0 + i * 8.0
		for s: float in [-1.0, 1.0]:
			blk(kit, s * (W - 0.7), -H * 0.5, z, 1.4, H, 0.22)                  # web
			blk(kit, s * (W - 1.45), -H * 0.5, z, 0.22, H, 1.2)                 # inner flange
			blk(kit, s * (W - 0.1), -H * 0.5, z, 0.2, H, 1.4)                   # foot plate on the wall
			blk(kit, s * (W - 1.0), -0.25, z, 2.0, 0.5, 1.6)                    # base plate
			for k in 4:                                                         # bolts round the base
				blk(kit, s * (W - 1.0) + (0.6 if k % 2 == 0 else -0.6), -0.56, z + (0.55 if k < 2 else -0.55), 0.14, 0.12, 0.14)
			bar(kit, Vector3(s * (W - 1.45), -H + 4.0, z), Vector3(s * (W - 5.5), -H + 2.2, z), 0.45, 0.35)   # knee brace
		# the truss across the roof: chords top and bottom, posts and diagonals between
		var yb := -H + 2.2
		var yt := -H + 0.25
		bar(kit, Vector3(-W + 1.45, yb, z), Vector3(W - 1.45, yb, z), 0.4, 0.45)
		bar(kit, Vector3(-W + 0.2, yt, z), Vector3(W - 0.2, yt, z), 0.4, 0.4)
		var n := 12
		for k in n:
			var x0 := -W + 1.45 + (2.0 * W - 2.9) * k / n
			var x1 := -W + 1.45 + (2.0 * W - 2.9) * (k + 1) / n
			bar(kit, Vector3(x0, yb, z), Vector3(x0, yt, z), 0.22, 0.22)
			if k % 2 == 0:
				bar(kit, Vector3(x0, yb, z), Vector3(x1, yt, z), 0.18, 0.18)
			else:
				bar(kit, Vector3(x0, yt, z), Vector3(x1, yb, z), 0.18, 0.18)
	# purlins along the roof between the trusses, and cable trays
	kit.paint(72, 78, 90)
	for x: float in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		blk(kit, x, -H + 0.55, L * 0.5, 0.3, 0.5, L)
	kit.paint(60, 64, 70)
	for s: float in [-1.0, 1.0]:
		blk(kit, s * 14.5, -H + 3.3, L * 0.5, 1.4, 0.12, L - 2.0)               # cable tray
		blk(kit, s * 13.85, -H + 3.15, L * 0.5, 0.08, 0.35, L - 2.0)
		blk(kit, s * 15.15, -H + 3.15, L * 0.5, 0.08, 0.35, L - 2.0)
	# pipes along the walls: coolant (grey), fuel (yellow), fire main (red), with brackets
	var runs := [[-3.2, 0.32, Color8(120, 126, 134)], [-3.95, 0.2, Color8(200, 150, 30)], [-4.55, 0.18, Color8(170, 40, 34)], [-9.6, 0.4, Color8(110, 116, 124)]]
	for s: float in [-1.0, 1.0]:
		for r in runs:
			var c: Color = r[2]
			kit.paint(c.r8, c.g8, c.b8)
			var x: float = s * (W - 2.0 - r[1])
			pipe(kit, Vector3(x, r[0], 1.0), Vector3(x, r[0], L - 1.0), r[1])
		kit.paint(70, 74, 80)
		for k in 20:
			var z := 2.0 + k * 4.0
			blk(kit, s * (W - 1.8), -3.9, z, 0.9, 2.2, 0.12)
			blk(kit, s * (W - 1.8), -9.6, z, 0.9, 0.9, 0.12)
		# valve wheels on the fuel line
		kit.paint(200, 40, 30)
		for z: float in [14.0, 46.0]:
			kit.push()
			kit.translate(s * (W - 2.55), -3.95, z)
			kit.rotate_y(PI * 0.5)
			kit.ring(0.22, 0.32, 0.0, 12, 1)
			kit.ring(0.22, 0.32, 0.0, 12, -1)
			kit.pop()


# ---------------------------------------------------------------- catwalks on both walls, stairs at the back
static func _catwalks(kit: MeshKit) -> void:
	var xi := W - 1.45
	var xo := W - 3.3
	for s: float in [-1.0, 1.0]:
		var xm := s * (xi + xo) * 0.5
		kit.paint(110, 114, 120)
		blk(kit, xm, -CW, L * 0.5, xi - xo, 0.12, L - 1.0, 3.0)                  # the grating
		kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
		blk(kit, s * xo, -CW + 0.25, L * 0.5, 0.18, 0.5, L - 1.0)               # edge beam
		blk(kit, s * (xo + 0.05), -CW - 0.1, L * 0.5, 0.06, 0.2, L - 1.0)       # toe board
		for k in 39:                                                            # railing posts
			var z := 1.5 + k * 2.0
			blk(kit, s * (xo + 0.05), -CW - 0.6, z, 0.07, 1.1, 0.07)
		kit.paint(200, 150, 30)
		blk(kit, s * (xo + 0.05), -CW - 1.15, L * 0.5, 0.09, 0.09, L - 1.0)     # hand rail
		kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
		blk(kit, s * (xo + 0.05), -CW - 0.6, L * 0.5, 0.05, 0.05, L - 1.0)      # mid rail
		for i in 10:                                                            # brackets under, at each column
			var z := 4.0 + i * 8.0
			bar(kit, Vector3(s * xi, -CW + 2.6, z), Vector3(s * (xo + 0.2), -CW + 0.45, z), 0.25, 0.25)
		# stairs from the deck up to the catwalk, against the back wall
		var steps := 20
		for k in steps:
			var y := -CW * float(k + 1) / steps
			var z := 1.6 + 7.4 * float(k) / steps
			kit.paint(110, 114, 120)
			blk(kit, s * (W - 4.5), y + 0.06, z + 0.18, 1.6, 0.1, 0.4, 3.0)
		kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
		for e: float in [-0.85, 0.85]:
			bar(kit, Vector3(s * (W - 4.5) + e, 0.0, 1.4), Vector3(s * (W - 4.5) + e, -CW, 9.2), 0.12, 0.35)
			bar(kit, Vector3(s * (W - 4.5) + e, -1.1, 1.4), Vector3(s * (W - 4.5) + e, -CW - 1.1, 9.2), 0.07, 0.07)
		blk(kit, s * (W - 3.3 - 0.6), -CW, 9.6, 2.2, 0.12, 1.4, 3.0)          # landing


# ---------------------------------------------------------------- the overhead crane
static func _crane(kit: MeshKit) -> void:
	var yr := -H + 2.9
	kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
	for s: float in [-1.0, 1.0]:
		blk(kit, s * 9.0, yr, L * 0.5, 0.5, 0.7, L - 2.0)                         # runway beams
		blk(kit, s * 9.0, yr + 0.4, L * 0.5, 0.9, 0.1, L - 2.0)
	var zb := 30.0
	kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
	blk(kit, 0, yr + 0.75, zb, 18.8, 0.9, 1.0)                                    # the bridge
	blk(kit, 0, yr + 1.25, zb, 18.8, 0.1, 1.3)
	for s: float in [-1.0, 1.0]:
		blk(kit, s * 9.0, yr + 0.3, zb, 1.2, 0.9, 3.2)                            # end trucks
	blk(kit, -3.0, yr + 1.6, zb, 1.8, 0.8, 1.6)                                   # the trolley and hoist
	kit.paint(40, 42, 46)
	blk(kit, -3.0, yr + 2.2, zb, 1.0, 0.5, 1.0)
	var yh := yr + 3.4                                                            # the hook hangs this far down
	for e: float in [-0.25, 0.25]:
		bar(kit, Vector3(-3.0 + e, yr + 2.4, zb), Vector3(-3.0 + e, yh - 0.2, zb), 0.05, 0.05)   # cables
	kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
	blk(kit, -3.0, yh, zb, 0.8, 0.6, 0.6)                                         # hook block
	blk(kit, -3.0, yh + 0.45, zb, 4.2, 0.3, 0.4)                                  # spreader beam
	kit.paint(40, 42, 46)
	for e: float in [-1.8, 1.8]:
		bar(kit, Vector3(-3.0 + e, yh + 0.6, zb), Vector3(-3.0 + e * 0.8, yh + 2.0, zb), 0.04, 0.04)
	kit.paint(70, 92, 120)                                                        # a spare engine module in a frame
	kit.push()
	kit.translate(-3.0, yh + 2.7, zb - 1.6)
	kit.cyl(0.75, 0.6, 3.2, 14, T)
	kit.pop()
	kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
	for e: float in [-1.0, 1.0]:
		blk(kit, -3.0 + e * 0.9, yh + 2.7, zb, 0.12, 1.8, 3.6)


# ---------------------------------------------------------------- the control room on the left wall
static func _control_room(kit: MeshKit) -> void:
	var xw := -W
	var x0 := -W + 3.6          # glass at the bottom
	var x1 := -W + 4.4          # glass at the top (leans out)
	var y0 := -CW - 2.2
	var y1 := -CW - 5.4
	var z0 := 42.0
	var z1 := 58.0
	kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
	kit.kind = 2.0
	kit.face_out(Vector3(xw, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(xw, y0, z1), Vector3(xw + 1.0, y0 - 2.0, (z0 + z1) * 0.5), T)
	kit.face_out(Vector3(xw, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(xw, y1, z1), Vector3(xw + 1.0, y1 + 2.0, (z0 + z1) * 0.5), T)
	for z in [z0, z1]:
		kit.face_out(Vector3(xw, y0, z), Vector3(x0, y0, z), Vector3(x1, y1, z), Vector3(xw, y1, z), Vector3(xw + 1.0, (y0 + y1) * 0.5, (z0 + z1) * 0.5), T)
	blk(kit, (xw + x0) * 0.5 + 0.2, y0 + 0.35, (z0 + z1) * 0.5, x0 - xw + 0.6, 0.7, z1 - z0 + 0.6)   # its floor slab, seen from below
	for k in 3:                                                                   # struts down to the column
		var z: float = z0 + 1.0 + k * 7.0
		bar(kit, Vector3(xw + 1.45, y0 + 4.0, z), Vector3(x0 - 0.2, y0 + 0.5, z), 0.35, 0.35)
	blk(kit, (xw + x1) * 0.5 + 0.45, y1 - 0.25, (z0 + z1) * 0.5, x1 - xw + 0.9, 0.5, z1 - z0 + 0.9)  # roof cap
	# mullions and the glass
	for k in 9:
		var z: float = z0 + (z1 - z0) * k / 8.0
		bar(kit, Vector3(x0, y0, z), Vector3(x1, y1, z), 0.14, 0.14)
	kit.use("glass")
	kit.face_out(Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(xw, (y0 + y1) * 0.5, (z0 + z1) * 0.5), T)
	kit.use("hull")
	# inside: consoles facing the glass, a status wall behind them, two people on watch
	kit.paint(54, 58, 66)
	for k in 3:
		var z: float = z0 + 2.5 + k * 5.0
		blk(kit, x0 - 0.9, y0 - 0.45, z, 0.9, 0.9, 3.4)
		bar(kit, Vector3(x0 - 1.3, y0 - 0.9, z - 1.6), Vector3(x0 - 0.5, y0 - 1.15, z - 1.6), 0.05, 0.05)
	kit.use("screen")
	for k in 3:
		var z: float = z0 + 2.5 + k * 5.0
		kit.kind = float(k % 3)
		kit.auto_seed = false
		kit.seed = 0.0
		kit.face_out(Vector3(x0 - 1.32, y0 - 0.92, z - 1.5), Vector3(x0 - 1.32, y0 - 0.92, z + 1.5), Vector3(x0 - 1.05, y0 - 1.6, z + 1.5),
			Vector3(x0 - 1.05, y0 - 1.6, z - 1.5), Vector3(x0, y0 - 1.0, z), T)
	for k in 4:
		var z: float = z0 + 1.0 + k * 3.6
		kit.kind = float((k + 1) % 3)
		kit.face_out(Vector3(xw + 0.05, y0 - 1.6, z), Vector3(xw + 0.05, y0 - 1.6, z + 3.2), Vector3(xw + 0.05, y0 - 3.6, z + 3.2),
			Vector3(xw + 0.05, y0 - 3.6, z), Vector3(xw - 1.0, y0 - 2.6, z + 1.6), T)
	kit.auto_seed = true
	kit.use("hull")
	_person(kit, x0 - 1.9, y0, z0 + 5.0, -PI * 0.5, Color8(60, 80, 140), 1)
	_person(kit, x0 - 1.9, y0, z0 + 11.0, -PI * 0.5, Color8(60, 80, 140), 1)
	kit.use("lamp")
	kit.face_out(Vector3(xw + 0.4, y1 + 0.02, z0 + 1.0), Vector3(x0 - 0.6, y1 + 0.02, z0 + 1.0), Vector3(x0 - 0.6, y1 + 0.02, z1 - 1.0),
		Vector3(xw + 0.4, y1 + 0.02, z1 - 1.0), Vector3(xw + 1.0, y1 - 2.0, z0), T)
	kit.use("hull")


# ---------------------------------------------------------------- the launch door
static func _door(kit: MeshKit) -> void:
	var zf := L
	kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
	for s: float in [-1.0, 1.0]:
		blk(kit, s * (DX + 0.8), -DH * 0.5, zf - 0.8, 1.6, DH, 1.6)              # jambs
		blk(kit, s * (DX + 0.02), -DH * 0.5, zf - 0.8, 0.06, DH, 1.6, 4.0)       # their inner faces, striped
		blk(kit, s * (DX + 4.6), -DH * 0.5 - 0.3, zf - 0.35, 6.0, DH + 0.6, 0.7)   # the blast door halves, slid aside
		for k in 6:
			blk(kit, s * (DX + 4.6), -1.0 - k * 1.8, zf - 0.75, 5.6, 0.2, 0.15)
		# the status lights: red, amber, green (green lit)
		blk(kit, s * (DX + 2.1), -6.0, zf - 0.6, 0.7, 2.3, 0.3)
	blk(kit, 0, -DH - 0.8, zf - 0.8, DX * 2.0 + 3.2, 1.6, 1.6)                   # lintel
	blk(kit, 0, -DH - 0.02, zf - 0.8, DX * 2.0, 0.06, 1.6, 4.0)
	blk(kit, 0, -0.05, zf - 1.2, DX * 2.0, 0.1, 2.4, 4.0)                        # threshold
	for s: float in [-1.0, 1.0]:
		kit.use("red")
		blk(kit, s * (DX + 2.1), -6.75, zf - 0.78, 0.5, 0.5, 0.05)
		kit.use("amber_dim")
		blk(kit, s * (DX + 2.1), -6.0, zf - 0.78, 0.5, 0.5, 0.05)
		kit.use("green")
		blk(kit, s * (DX + 2.1), -5.25, zf - 0.78, 0.5, 0.5, 0.05)
		kit.use("amber")                                                            # beacons on the top corners
		kit.push()
		kit.translate(s * (DX + 1.0), -DH - 1.6, zf - 1.0)
		kit.dome(0.35, 12)
		kit.pop()
		kit.use("lamp")                                                             # light strips along the jambs
		blk(kit, s * (DX + 0.08), -DH * 0.5, zf - 1.62, 0.1, DH - 0.6, 0.05)
		kit.use("hull")
	kit.use("field")                                                                # the force field that holds the air in
	kit.face_out(Vector3(-DX, 0, zf - 0.4), Vector3(DX, 0, zf - 0.4), Vector3(DX, -DH, zf - 0.4), Vector3(-DX, -DH, zf - 0.4), Vector3(0, -5, zf + 3), T)
	kit.use("hull")


# ---------------------------------------------------------------- the catapult: trench, shuttle, rails, deflector
static func _catapult(kit: MeshKit) -> void:
	var z0 := 44.0
	kit.paint(52, 55, 60)
	for s: float in [-1.0, 1.0]:
		kit.kind = 2.0
		kit.face_out(Vector3(s * TR, 0, z0), Vector3(s * TR, 0, L), Vector3(s * TR, 0.9, L), Vector3(s * TR, 0.9, z0), Vector3(s * (TR + 2), 0.5, 60), T)
		blk(kit, s * (TR + 0.12), -0.03, (z0 + L) * 0.5, 0.24, 0.06, L - z0, 4.0)   # striped edges
	kit.face_out(Vector3(-TR, 0.9, z0), Vector3(TR, 0.9, z0), Vector3(TR, 0.9, L), Vector3(-TR, 0.9, L), Vector3(0, 3, 60), T)
	kit.face_out(Vector3(-TR, 0, z0), Vector3(TR, 0, z0), Vector3(TR, 0.9, z0), Vector3(-TR, 0.9, z0), Vector3(0, 0.5, z0 - 3), T)
	kit.use("rail")
	for s: float in [-1.0, 1.0]:
		blk(kit, s * 0.75, 0.55, (z0 + L) * 0.5, 0.22, 0.25, L - z0 - 0.4)
	kit.use("hull")
	kit.paint(60, 64, 72)
	for k in 18:
		blk(kit, 0, 0.82, z0 + 1.0 + k * 2.0, TR * 2.0 - 0.1, 0.12, 0.3)          # cross ties
	# the shuttle that tows the fighter, and the hold-back bar
	kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
	blk(kit, 0, 0.25, CAT_Z + 1.5, 2.2, 0.8, 3.2)
	blk(kit, 0, -0.35, CAT_Z + 2.4, 0.7, 0.5, 1.0)
	kit.paint(60, 62, 68)
	bar(kit, Vector3(0, -0.2, CAT_Z + 2.6), Vector3(0, -0.6, CAT_Z + 3.4), 0.25, 0.25)
	blk(kit, 0, 0.3, CAT_Z - 2.6, 1.6, 0.7, 1.4)
	bar(kit, Vector3(0, -0.1, CAT_Z - 2.2), Vector3(0, -0.5, CAT_Z - 1.0), 0.18, 0.18)
	# the blast deflector, raised behind the fighter: a ribbed, water-cooled plate on two rams
	var zh := 45.4
	var zt := 42.7
	var yt := -3.4
	kit.paint(96, 100, 108)
	kit.kind = 2.0
	var bl := Vector3(-4.6, -0.02, zh)
	var br := Vector3(4.6, -0.02, zh)
	var tr := Vector3(4.6, yt, zt)
	var tl := Vector3(-4.6, yt, zt)
	kit.face_out(bl, br, tr, tl, Vector3(0, -1.0, zt - 3.0), T)
	var nb := (br - bl).cross(tl - bl).normalized()
	if nb.z < 0.0:
		nb = -nb
	var back := -nb * 0.35
	kit.paint(70, 74, 82)
	kit.face_out(bl + back, br + back, tr + back, tl + back, Vector3(0, -1.0, zh + 2.0), T)
	kit.face_out(tl, tr, tr + back, tl + back, Vector3(0, 0, zh), T)
	for s: float in [-1.0, 1.0]:
		kit.face_out(Vector3(s * 4.6, -0.02, zh), Vector3(s * 4.6, yt, zt), Vector3(s * 4.6, yt, zt) + back, Vector3(s * 4.6, -0.02, zh) + back, Vector3(0, -1.5, zh - 1.0), T)
	kit.paint(120, 124, 132)
	for k in 7:                                                                   # cooling ribs across the face
		var t := (k + 0.5) / 7.0
		var a := bl.lerp(tl, t) + nb * 0.12
		var b := br.lerp(tr, t) + nb * 0.12
		bar(kit, a, b, 0.22, 0.22)
	kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
	for s: float in [-1.0, 1.0]:
		bar(kit, Vector3(s * 4.62, -0.02, zh), Vector3(s * 4.62, yt, zt), 0.1, 0.5, 4.0)   # striped edges
	kit.paint(60, 64, 70)
	for s: float in [-1.0, 1.0]:                                                         # hydraulic rams
		bar(kit, Vector3(s * 2.6, -0.1, zt - 1.6), Vector3(s * 2.6, yt * 0.55, (zh + zt) * 0.5 - 0.6), 0.3, 0.3)
		kit.use("rail")
		bar(kit, Vector3(s * 2.6, yt * 0.3, zt - 0.6), Vector3(s * 2.6, yt * 0.55, (zh + zt) * 0.5 - 0.6), 0.16, 0.16)
		kit.use("hull")
		blk(kit, s * 2.6, -0.2, zt - 1.6, 0.8, 0.4, 0.8)
	# lights down both edges of the trench
	kit.use("lamp_blue")
	for s: float in [-1.0, 1.0]:
		for k in 17:
			blk(kit, s * (TR + 0.35), -0.02, z0 + 2.0 + k * 2.0, 0.18, 0.04, 0.4)
	kit.use("hull")


# ---------------------------------------------------------------- deck markings
static func _floor_paint(kit: MeshKit) -> void:
	var y := -0.015
	kit.paint(200, 152, 34)
	# parking boxes round each fighter cradle
	for spot in SPOTS:
		var x: float = spot[0]
		var z: float = spot[1]
		var hx := 4.5 if spot[2] == 0 else 2.6
		var hz := 3.3 if spot[2] == 0 else 7.0
		flat(kit, x - hx, z - hz, x + hx, z - hz + 0.22, y, 2.0)
		flat(kit, x - hx, z + hz - 0.22, x + hx, z + hz, y, 2.0)
		flat(kit, x - hx, z - hz, x - hx + 0.22, z + hz, y, 2.0)
		flat(kit, x + hx - 0.22, z - hz, x + hx, z + hz, y, 2.0)
	# walkways: dashed white lines
	kit.paint(190, 194, 200)
	for s: float in [-1.0, 1.0]:
		for k in 38:
			var z := 1.0 + k * 2.0
			flat(kit, s * 4.9 - 0.1, z, s * 4.9 + 0.1, z + 1.2, y, 2.0)
	# the foul line round the catapult (red): nobody inside it when the deflector is up
	kit.paint(170, 36, 30)
	for s: float in [-1.0, 1.0]:
		flat(kit, s * 5.2 - 0.14, 41.0, s * 5.2 + 0.14, L - 0.5, y, 2.0)
	flat(kit, -5.2, 41.0, 5.2, 41.28, y, 2.0)
	# chevrons pointing at the door
	kit.use("amber")
	for k in 6:
		var z := 58.0 + k * 3.6
		for s: float in [-1.0, 1.0]:
			kit.face_out(Vector3(s * 2.2, y - 0.005, z), Vector3(s * 4.2, y - 0.005, z - 1.6), Vector3(s * 4.2, y - 0.005, z - 1.25),
				Vector3(s * 2.2, y - 0.005, z + 0.35), Vector3(0, 3, z), T)
	kit.use("hull")


# ---------------------------------------------------------------- cradles, hoses and ladders for the parked fighters
static func _racks(kit: MeshKit) -> void:
	for spot in SPOTS:
		var x: float = spot[0]
		var z: float = spot[1]
		var s := signf(x)
		var along: bool = spot[2] == 1             # an Anvil lies along the bay, a Kestrel across it
		kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
		for e: float in [-1.0, 1.0]:
			if along:
				blk(kit, x + e * 1.0, -0.62, z, 0.4, 0.22, 9.0)                      # saddle beams
				for f: float in [-1.0, 1.0]:
					blk(kit, x + e * 1.0, -0.3, z + f * 3.8, 0.3, 0.6, 0.3)        # legs
					blk(kit, x + e * 1.0, -0.03, z + f * 3.8, 0.7, 0.06, 0.7)
			else:
				blk(kit, x, -0.62, z + e * 1.1, 6.0, 0.22, 0.4)
				for f: float in [-1.0, 1.0]:
					blk(kit, x + f * 2.6, -0.3, z + e * 1.1, 0.3, 0.6, 0.3)
					blk(kit, x + f * 2.6, -0.03, z + e * 1.1, 0.7, 0.06, 0.7)
		# a service hose from the catwalk down to the fighter's back, and a power cable along the deck
		kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
		var top := Vector3(s * (W - 3.4), -CW + 0.2, z + 0.6)
		var mid := Vector3(s * (W - 3.9), -3.6, z + 0.4)
		var end := Vector3(x + s * 0.3, -1.9, z + 0.3)
		pipe(kit, top, mid, 0.1, 8)
		pipe(kit, mid, end, 0.1, 8)
		kit.paint(40, 42, 46)
		pipe(kit, Vector3(s * (W - 0.5), -0.06, z - 1.8), Vector3(x + s * 1.2, -0.06, z - 1.8), 0.06, 6)
		# a boarding ladder up to the cockpit
		kit.paint(170, 174, 180)
		if along:
			var lz := z + 2.6
			var lx := x - s * 2.0
			for e: float in [-0.3, 0.3]:
				bar(kit, Vector3(lx - s * 0.8, 0.0, lz + e), Vector3(lx, -2.0, lz + e), 0.07, 0.07)
			for k in 5:
				var t := (k + 0.6) / 5.6
				blk(kit, lx - s * 0.8 * (1.0 - t), -2.0 * t, lz, 0.06, 0.06, 0.6)
		else:
			var lx := x - s * 1.6
			for e: float in [-0.3, 0.3]:
				bar(kit, Vector3(lx + e, 0.0, z - 3.0), Vector3(lx + e, -2.1, z - 2.2), 0.07, 0.07)
			for k in 5:
				var t := (k + 0.6) / 5.6
				blk(kit, lx, -2.1 * t, z - 3.0 + 0.8 * t, 0.6, 0.06, 0.06)


# ---------------------------------------------------------------- tool carts, an ordnance lift with a cart of missiles
## what keeps the fighters flying: a service boom over each one with fuel and power hoses hanging to it, a
## maintenance stand beside each Kestrel and an ordnance cart loaded with missiles beside each Anvil, tool chests,
## and bundles of pipes running the length of both walls
static func _service(kit: MeshKit) -> void:
	for spot in SPOTS:
		var x: float = spot[0]
		var z: float = spot[1]
		var s := signf(x)
		var along: bool = spot[2] == 1
		var hx: float = x - s * 2.0                    # where the hoses come down to
		kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
		bar(kit, Vector3(s * (W - 0.3), -10.6, z + 2.2), Vector3(hx, -10.6, z + 2.2), 0.32)        # the boom
		blk(kit, hx, -10.15, z + 2.2, 0.8, 0.6, 0.8)                                              # its reel
		kit.paint(28, 28, 32)
		pipe(kit, Vector3(hx - 0.18, -9.9, z + 2.2), Vector3(hx - 0.3, -2.4, z + 1.4), 0.08, 6)    # fuel
		pipe(kit, Vector3(hx + 0.18, -9.9, z + 2.2), Vector3(hx + 0.2, -1.9, z + 0.6), 0.06, 6)    # power
		kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
		blk(kit, hx - 0.3, -2.4, z + 1.4, 0.22, 0.22, 0.22)
		kit.paint(200, 60, 40)
		blk(kit, hx + 0.2, -1.9, z + 0.6, 0.18, 0.18, 0.18)
		if along:                                          # an ordnance cart with three missiles, by the Anvil
			var cx: float = x - s * 3.4
			var cz: float = z + 4.0
			kit.paint(70, 74, 80)
			blk(kit, cx, -0.55, cz, 1.5, 0.3, 2.6)
			kit.paint(30, 30, 34)
			for e: float in [-1.0, 1.0]:
				for f: float in [-1.0, 1.0]:
					kit.push()
					kit.translate(cx + e * 0.8, -0.22, cz + f * 1.0)
					kit.rotate_y(PI / 2)
					kit.cyl(0.22, 0.22, 0.14, 10, T)
					kit.pop()
			for m in 3:
				kit.paint(222, 224, 228)
				kit.push()
				kit.translate(cx - 0.45 + m * 0.45, -0.92, cz - 1.15)
				kit.cyl(0.17, 0.17, 2.0, 10, T)
				kit.pop()
				kit.paint(200, 50, 36)
				kit.push()
				kit.translate(cx - 0.45 + m * 0.45, -0.92, cz + 0.85)
				kit.cyl(0.17, 0.02, 0.4, 10, T)
				kit.pop()
		else:                                              # a maintenance stand: three steps up to a railed platform
			var mx: float = x - s * 3.0
			var mz: float = z - 2.2
			kit.paint(150, 154, 162)
			for st in 3:
				blk(kit, mx, -0.3 - st * 0.45, mz + st * 0.45, 1.2, 0.12, 0.45)
			blk(kit, mx, -1.65, mz + 1.6, 1.2, 0.12, 1.2)
			kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
			for e: float in [-1.0, 1.0]:
				bar(kit, Vector3(mx + e * 0.58, -0.3, mz), Vector3(mx + e * 0.58, -2.6, mz + 2.2), 0.05)
				bar(kit, Vector3(mx + e * 0.58, -2.6, mz + 1.1), Vector3(mx + e * 0.58, -2.6, mz + 2.2), 0.05)
		kit.paint(170, 40, 34)                             # a tool chest against the wall
		blk(kit, s * (W - 1.0), -0.55, z - 3.0, 0.7, 1.1, 1.4)
		kit.paint(200, 200, 205)
		for d in 3:
			blk(kit, s * (W - 1.37), -0.25 - d * 0.3, z - 3.0, 0.03, 0.05, 0.9)
	kit.paint(84, 90, 100)                                 # pipe bundles along both walls
	for s in [-1.0, 1.0]:
		for k in 4:
			pipe(kit, Vector3(s * (W - 0.35 - k * 0.05), -7.4 - k * 0.38, 4.0), Vector3(s * (W - 0.35 - k * 0.05), -7.4 - k * 0.38, L - 14.0), 0.13 - k * 0.015, 8)


static func _props(kit: MeshKit) -> void:
	# the ordnance lift: a square pad in the deck, striped round its edge, lights at the corners
	var ex := 0.0
	var ez := 21.0
	kit.paint(76, 80, 86)
	flat(kit, ex - 2.4, ez - 2.4, ex + 2.4, ez + 2.4, -0.01, 0.0)
	for e: float in [-1.0, 1.0]:
		blk(kit, ex + e * 2.55, -0.02, ez, 0.3, 0.04, 5.4, 4.0)
		blk(kit, ex, -0.02, ez + e * 2.55, 5.4, 0.04, 0.3, 4.0)
	kit.use("amber")
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]:
			blk(kit, ex + e * 2.55, -0.05, ez + f * 2.55, 0.3, 0.06, 0.3)
	kit.use("hull")
	# a missile cart on the lift
	kit.paint(150, 40, 34)
	blk(kit, ex, -0.55, ez, 1.4, 0.2, 3.6)
	kit.paint(40, 42, 46)
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]:
			kit.push()
			kit.translate(ex + e * 0.6, -0.22, ez + f * 1.4)
			kit.rotate_y(PI * 0.5)
			kit.cyl(0.22, 0.22, 0.16, 10, T)
			kit.pop()
		blk(kit, ex + e * 0.6, -0.95, ez, 0.08, 0.6, 3.2)
	kit.paint(150, 40, 34)
	bar(kit, Vector3(ex, -0.55, ez - 1.8), Vector3(ex, -1.6, ez - 2.7), 0.08, 0.08)
	for e: float in [-0.35, 0.35]:
		for k in 2:
			FighterBuild._missile(kit, (ex + e) / 0.2 * 0.2, -1.05 - k * 0.42, ez - 1.6, 0.17, 2.7)
	kit.use("hull")
	# tool chests and a power cart by the parked fighters
	for spot in [[4.7, 20.0], [4.7, 36.0], [-10.5, 23.5]]:
		var x: float = spot[0]
		var z: float = spot[1]
		kit.paint(170, 38, 32)
		blk(kit, x, -0.62, z, 0.7, 1.0, 1.3, 1.0)
		kit.paint(40, 42, 46)
		blk(kit, x, -1.15, z, 0.74, 0.06, 1.34)
		for e: float in [-1.0, 1.0]:
			for f: float in [-1.0, 1.0]:
				blk(kit, x + e * 0.28, -0.07, z + f * 0.55, 0.12, 0.14, 0.12)
	kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
	blk(kit, -6.4, -0.55, 39.6, 1.6, 0.9, 2.4)                                    # power cart
	blk(kit, -6.4, -1.15, 40.2, 1.2, 0.3, 0.9)
	kit.paint(40, 42, 46)
	pipe(kit, Vector3(-6.4, -0.6, 38.4), Vector3(-8.2, -0.05, 37.6), 0.07, 6)
	pipe(kit, Vector3(-8.2, -0.05, 37.6), Vector3(-9.6, -0.8, 35.0), 0.07, 6)
	# crates against the back wall
	kit.paint(84, 96, 74)
	for c in [[-8.5, 1.6, 1.2], [-6.4, 1.6, 1.2], [-7.4, 1.6, 1.2]]:
		blk(kit, c[0], -0.6 if c[0] != -7.4 else -1.8, c[1] + 0.2, 2.0, 1.2, c[2] * 2.0, 2.0)


# ---------------------------------------------------------------- more of a working hangar (v1.2)
## Each parked fighter gets a painted parking box with tie-down points, a refuelling boom from the catwalk with its
## hose reel, and a spotlight over it; the Anvils get ordnance carts loaded with torpedoes; conduits and cable trays
## run along the walls and roof.
static func _details(kit: MeshKit) -> void:
	for spot in SPOTS:
		var x: float = spot[0]
		var z: float = spot[1]
		var s: float = signf(x)
		var hx: float = 3.0 if spot[2] == 0 else 2.2                    # half size of the box round it
		var hz: float = 2.2 if spot[2] == 0 else 3.6
		kit.use("hull")
		kit.paint(YELLOW.r8, YELLOW.g8, YELLOW.b8)
		for e: float in [-1.0, 1.0]:                                     # the parking box, painted on the deck
			blk(kit, x + e * hx, -0.012, z, 0.12, 0.02, hz * 2.0, 4.0)
			blk(kit, x, -0.012, z + e * hz, hx * 2.0, 0.02, 0.12, 4.0)
		kit.paint(40, 42, 46)
		for e: float in [-1.0, 1.0]:                                     # tie-down points
			for f: float in [-1.0, 1.0]:
				blk(kit, x + e * (hx - 0.5), -0.02, z + f * (hz - 0.5), 0.22, 0.04, 0.22)
		kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
		var bx: float = s * (W - 2.2)                                    # the refuelling boom off the catwalk
		bar(kit, Vector3(bx, -CW + 0.3, z - 0.4), Vector3(x + s * 0.6, -CW + 1.4, z - 0.4), 0.22, 0.22)
		bar(kit, Vector3(bx, -CW - 0.3, z - 0.4), Vector3(x + s * 0.6, -CW + 1.4, z - 0.4), 0.12, 0.12)
		kit.paint(52, 54, 60)
		kit.push()                                                       # its hose reel
		kit.translate(bx - s * 0.6, -CW - 0.6, z - 0.4)
		kit.rotate_y(PI * 0.5)
		kit.cyl(0.55, 0.55, 0.4, 14, T)
		kit.pop()
		pipe(kit, Vector3(x + s * 0.6, -CW + 1.4, z - 0.4), Vector3(x + s * 0.4, -2.4, z - 0.9), 0.07, 6)
		pipe(kit, Vector3(x + s * 0.4, -2.4, z - 0.9), Vector3(x + s * 0.9, -1.3, z - 1.6), 0.07, 6)
		kit.use("lamp")                                                  # a spotlight on the catwalk's underside
		kit.face_out(Vector3(bx - 0.5, -CW + 0.2, z - 0.5), Vector3(bx + 0.5, -CW + 0.2, z - 0.5), Vector3(bx + 0.5, -CW + 0.2, z + 0.5),
			Vector3(bx - 0.5, -CW + 0.2, z + 0.5), Vector3(x, 0.0, z), T)
		if spot[2] == 1:                                                 # an Anvil: an ordnance cart with torpedoes
			kit.use("hull")
			var cx: float = x - s * 3.6
			kit.paint(150, 40, 34)
			blk(kit, cx, -0.45, z + 1.2, 1.2, 0.16, 3.0)
			kit.paint(40, 42, 46)
			for e: float in [-1.0, 1.0]:
				for f: float in [-1.0, 1.0]:
					kit.push()
					kit.translate(cx + e * 0.5, -0.18, z + 1.2 + f * 1.1)
					kit.rotate_y(PI * 0.5)
					kit.cyl(0.18, 0.18, 0.14, 10, T)
					kit.pop()
			for e: float in [-0.3, 0.3]:
				FighterBuild._missile(kit, cx + e, -0.78, z - 0.1, 0.24, 2.7)
	kit.use("hull")
	kit.paint(70, 76, 86)
	for s: float in [-1.0, 1.0]:                                         # conduits along both walls
		for k in 3:
			var y := -2.2 - k * 0.45
			pipe(kit, Vector3(s * (W - 0.35), y, 4.0), Vector3(s * (W - 0.35), y, L - 6.0), 0.12 + k * 0.03, 8)
		for i in 9:                                                      # junction boxes on them
			blk(kit, s * (W - 0.45), -2.6, 8.0 + i * 8.0, 0.4, 1.4, 0.9)
	kit.paint(STRUCT.r8, STRUCT.g8, STRUCT.b8)
	for x: float in [-2.0, 2.0]:                                         # cable trays under the roof
		blk(kit, x, -H + 1.6, L * 0.5, 0.9, 0.12, L - 10.0)
		for i in 12:
			bar(kit, Vector3(x, -H + 1.6, 6.0 + i * 6.0), Vector3(x, -H + 0.2, 6.0 + i * 6.0), 0.06, 0.06)


# ---------------------------------------------------------------- the deck crew
static func _crew_all(kit: MeshKit) -> void:
	var vest := Color8(235, 120, 20)
	var green := Color8(60, 160, 70)
	var red := Color8(190, 40, 34)
	_person(kit, -6.0, 0.0, 61.0, PI * 0.75, Color8(230, 210, 40), 2)     # the launch officer with glow sticks
	_person(kit, 4.4, 0.0, 14.2, -PI * 0.5, green, 0)
	_person(kit, 6.0, 0.0, 27.6, PI * 0.2, vest, 3)
	_person(kit, -8.0, 0.0, 12.0, PI * 0.5, red, 0)
	_person(kit, 2.9, 0.0, 21.6, PI * 0.1, red, 3)
	_person(kit, -(W - 2.4), -CW, 28.0, PI * 0.5, vest, 0)              # one up on the catwalk
	_person(kit, -5.2, 0.0, 38.0, -PI * 0.3, green, 0)
	_person(kit, 3.6, 0.0, 34.0, -PI * 0.6, vest, 0)
	_person(kit, 7.0, 0.0, 40.0, PI * 0.5, Color8(140, 60, 170), 3)        # fuel crew at the parked Kestrels
	_person(kit, 6.6, 0.0, 23.0, PI * 0.6, Color8(140, 60, 170), 0)
	_person(kit, -6.6, 0.0, 17.5, -PI * 0.4, red, 3)                          # ordnance crew loading the Anvils
	_person(kit, -6.2, 0.0, 32.6, -PI * 0.5, red, 0)
	_person(kit, -1.4, 0.0, 44.0, PI, Color8(240, 240, 240), 0)               # the catapult safety officer


## a person about 1.8 m tall (1 unit), facing yaw. pose 0 standing, 1 seated, 2 signalling, 3 kneeling to work
static func _person(kit: MeshKit, x: float, y: float, z: float, yaw: float, vest: Color, pose: int) -> void:
	kit.push()
	kit.translate(x, y, z)
	kit.rotate_y(yaw)
	var legs := Color8(46, 50, 60)
	var helm := Color8(220, 222, 226)
	var hip := -0.47
	if pose == 1:
		hip = -0.5
	if pose == 3:
		hip = -0.32
	kit.paint(legs.r8, legs.g8, legs.b8)
	if pose == 1:
		blk(kit, 0, -0.48, 0, 0.42, 0.06, 0.42)                         # the chair seat
		for e: float in [-0.09, 0.09]:
			blk(kit, e, -0.5, 0.18, 0.13, 0.11, 0.38)
	elif pose == 3:
		for e: float in [-0.09, 0.09]:
			blk(kit, e, -0.08, -0.08, 0.13, 0.13, 0.42)
			blk(kit, e, -0.2, 0.12, 0.13, 0.3, 0.13)
	else:
		for e: float in [-0.09, 0.09]:
			blk(kit, e, -0.235, 0, 0.13, 0.47, 0.15)
	kit.paint(vest.r8, vest.g8, vest.b8)
	blk(kit, 0, hip - 0.2, 0, 0.36, 0.4, 0.22)                           # torso in a coloured vest
	kit.paint(legs.r8, legs.g8, legs.b8)
	if pose == 2:
		bar(kit, Vector3(-0.22, hip - 0.36, 0), Vector3(-0.45, hip - 0.7, 0.12), 0.08, 0.08)
		bar(kit, Vector3(0.22, hip - 0.36, 0), Vector3(0.42, hip - 0.12, 0.25), 0.08, 0.08)
	else:
		for e: float in [-0.22, 0.22]:
			bar(kit, Vector3(e, hip - 0.36, 0), Vector3(e * 1.05, hip - 0.02, 0.12 if pose == 3 else 0.02), 0.08, 0.08)
	kit.paint(helm.r8, helm.g8, helm.b8)
	kit.kind = 2.0
	kit.push()
	kit.translate(0, hip - 0.52, 0)
	kit.ellipsoid(0.1, 0.12, 0.11, 10, 6)
	kit.pop()
	if pose == 2:
		kit.use("wand")
		bar(kit, Vector3(-0.45, hip - 0.7, 0.12), Vector3(-0.5, hip - 1.0, 0.2), 0.045, 0.045)
		bar(kit, Vector3(0.42, hip - 0.12, 0.25), Vector3(0.48, hip - 0.1, 0.55), 0.045, 0.045)
		kit.use("hull")
	kit.pop()


# ---------------------------------------------------------------- light panels under the roof and the catwalks
static func _lamps(kit: MeshKit) -> void:
	kit.use("lamp")
	for i in 9:
		var z := 8.0 + i * 8.0
		for x: float in [-4.5, 4.5]:
			kit.face_out(Vector3(x - 2.2, -H + 0.85, z - 0.5), Vector3(x + 2.2, -H + 0.85, z - 0.5), Vector3(x + 2.2, -H + 0.85, z + 0.5),
				Vector3(x - 2.2, -H + 0.85, z + 0.5), Vector3(x, -H - 2.0, z), T)
	for s: float in [-1.0, 1.0]:
		for i in 10:
			var z := 8.0 + i * 8.0 - 4.0
			kit.face_out(Vector3(s * (W - 2.0), -CW + 0.08, z - 0.8), Vector3(s * (W - 3.0), -CW + 0.08, z - 0.8), Vector3(s * (W - 3.0), -CW + 0.08, z + 0.8),
				Vector3(s * (W - 2.0), -CW + 0.08, z + 0.8), Vector3(s * (W - 2.5), -CW - 2.0, z), T)
	kit.use("hull")


# ================================================================= the scene: mesh, fighters, lights, signs
static func materials(fighter: Dictionary) -> Dictionary:
	var m := {}
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/hangar.gdshader")
	m["hull"] = hm
	m["screen"] = fighter["screen"]
	m["ord"] = fighter["ord"]
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.1, 0.16, 0.22, 0.32)
	glass.metallic = 0.6
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	m["glass"] = glass
	var rail := StandardMaterial3D.new()
	rail.albedo_color = Color(0.7, 0.72, 0.75)
	rail.metallic = 1.0
	rail.roughness = 0.22
	m["rail"] = rail
	for k in [["lamp", Color(1.0, 0.95, 0.86), 3.2], ["lamp_blue", Color(0.45, 0.75, 1.0), 3.0], ["amber", Color(1.0, 0.55, 0.15), 1.8],
			["amber_dim", Color(0.5, 0.28, 0.08), 0.6], ["red", Color(0.5, 0.05, 0.04), 0.6], ["green", Color(0.2, 1.0, 0.4), 3.0],
			["wand", Color(1.0, 0.45, 0.1), 6.0]]:
		var e := StandardMaterial3D.new()
		e.albedo_color = k[1]
		e.emission_enabled = true
		e.emission = k[1]
		e.emission_energy_multiplier = k[2]
		m[k[0]] = e
	var field := StandardMaterial3D.new()
	field.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	field.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	field.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	field.albedo_color = Color(0.25, 0.5, 1.0, 0.07)
	field.cull_mode = BaseMaterial3D.CULL_DISABLED
	m["field"] = field
	return m


## the whole bay as a node: the room, the parked fighters and yours on the catapult, the lights and the signs
static func scene(fighter_mats: Dictionary, kestrel: Mesh, anvil: Mesh, with_you: bool = true) -> Node3D:
	var root := Node3D.new()
	var kit := MeshKit.new()
	build(kit)
	var room := MeshInstance3D.new()
	room.mesh = kit.commit(materials(fighter_mats))
	room.scale = Vector3.ONE * HS
	root.add_child(room)
	for spot in SPOTS:                                 # Kestrels across the bay, nose in; Anvils along it, nose to the door
		var f := MeshInstance3D.new()
		if spot[2] == 0:
			f.mesh = kestrel
			f.position = Vector3(spot[0] * HS, 0.73 * HS + 0.18, spot[1] * HS)
			f.rotation = Vector3(0, -PI * 0.5 * signf(spot[0]), 0)
		else:
			f.mesh = anvil
			f.position = Vector3(spot[0] * HS, 0.73 * HS + 0.26, spot[1] * HS)
		root.add_child(f)
	var you := MeshInstance3D.new()                    # your Kestrel on the catapult shuttle
	you.visible = with_you
	you.mesh = kestrel
	you.position = Vector3(0, 0.75 * HS + 0.17, CAT_Z * HS)
	root.add_child(you)
	# lights: floods hanging from the trusses, soft fill under the catwalks, the door's amber and the field's blue
	for i in 4:
		for x: float in [-6.0, 6.0]:
			var sp := SpotLight3D.new()
			sp.position = Vector3(x, H - 2.6, 10.0 + i * 18.0) * HS
			sp.rotation = Vector3(-PI * 0.5, 0, 0)
			sp.light_color = Color(1.0, 0.94, 0.84)
			sp.light_energy = 6.0
			sp.spot_range = 22.0 * HS
			sp.spot_angle = 52.0
			sp.spot_attenuation = 0.8
			sp.shadow_enabled = i == 2
			root.add_child(sp)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var o := OmniLight3D.new()
			o.position = Vector3(s * (W - 3.0), CW - 1.2, 14.0 + i * 24.0) * HS
			o.light_color = Color(0.8, 0.88, 1.0)
			o.light_energy = 1.2
			o.omni_range = 10.0 * HS
			root.add_child(o)
	var door := OmniLight3D.new()
	door.position = Vector3(0, DH + 1.0, L - 3.0) * HS
	door.light_color = Color(1.0, 0.62, 0.28)
	door.light_energy = 1.6
	door.omni_range = 16.0 * HS
	root.add_child(door)
	var fld := OmniLight3D.new()
	fld.position = Vector3(0, DH * 0.5, L - 2.0) * HS
	fld.light_color = Color(0.4, 0.6, 1.0)
	fld.light_energy = 1.2
	fld.omni_range = 20.0 * HS
	root.add_child(fld)
	var ctl := OmniLight3D.new()
	ctl.position = Vector3(-W + 2.0, CW + 4.0, 50.0) * HS
	ctl.light_color = Color(0.7, 0.85, 1.0)
	ctl.light_energy = 1.0
	ctl.omni_range = 6.0 * HS
	root.add_child(ctl)
	# signs: painted on the deck and stencilled on the walls
	_sign(root, "03", Vector3(-7.6, 0.03, 66.0), Vector3(-PI * 0.5, PI, 0), 5.0, Color(0.85, 0.65, 0.15, 0.8))
	_sign(root, "CAT 1", Vector3(3.2, 0.03, 48.5), Vector3(-PI * 0.5, PI, 0), 1.3, Color(0.85, 0.65, 0.15, 0.85))
	_sign(root, "ORDNANCE LIFT", Vector3(0.0, 0.03, 17.6), Vector3(-PI * 0.5, PI, 0), 0.6, Color(0.85, 0.65, 0.15, 0.85))
	_sign(root, "LAUNCH BAY 03", Vector3(W - 0.05, 9.0, 21.0), Vector3(0, -PI * 0.5, 0), 1.6, Color(0.9, 0.92, 0.95, 0.75))
	_sign(root, "FLIGHT CONTROL", Vector3(-W + 5.37, CW + 5.65, 50.0), Vector3(0, PI * 0.5, 0), 0.42, Color(0.9, 0.92, 0.95, 0.9))
	_sign(root, "KEEP CLEAR - JET BLAST", Vector3(W - 0.05, 2.0, 46.0), Vector3(0, -PI * 0.5, 0), 0.55, Color(0.95, 0.3, 0.2, 0.9))
	_sign(root, "LAUNCH", Vector3(0, DH + 2.3, L - 0.05), Vector3(0, PI, 0), 1.4, Color(1.0, 0.65, 0.25, 0.95))
	return root


static func _sign(root: Node3D, text: String, p: Vector3, rot: Vector3, height: float, col: Color) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 128
	lb.outline_size = 0
	lb.pixel_size = height * HS / 128.0 * 1.25
	lb.modulate = col
	lb.shaded = true
	lb.double_sided = false
	lb.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	lb.position = p * HS
	lb.rotation = rot
	root.add_child(lb)
