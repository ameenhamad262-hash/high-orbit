extends "res://scripts/warship_build.gd"
## destroyer_build.gd - the meshes of the human destroyers (Lance class), about 520 units = 2.6 km long.
##
## A different class from the Meridian, with different proportions: long, low and narrow (five times longer than it
## is wide), with a knife-edged ram bow, a tall narrow bridge tower set far back, a fin behind it, a blade under the
## keel, two engines side by side, twin rail guns along the flanks of the ram and two gun turrets on the deck, one
## behind the other. Blue-grey plating in small panels (hull shader style 2) with red chevrons.
## It uses the shared building code (warship_build.gd) with its own tables. Numbers are in sketch space (+y DOWN).

# z, deck half-width, deck y, beam, upper knuckle y, lower knuckle y, keel half-width, keel y, (no channel)
const D_HULL := [
	[-250.0, 30.0, -34.0, 44.0, -16.0, 18.0, 22.0, 30.0, 0.0, 0.0],
	[-220.0, 36.0, -40.0, 50.0, -20.0, 20.0, 22.0, 34.0, 0.0, 0.0],
	[-120.0, 36.0, -42.0, 52.0, -22.0, 20.0, 20.0, 38.0, 0.0, 0.0],
	[40.0, 34.0, -42.0, 50.0, -22.0, 20.0, 18.0, 38.0, 0.0, 0.0],
	[140.0, 28.0, -38.0, 42.0, -20.0, 18.0, 14.0, 34.0, 0.0, 0.0],
	[210.0, 18.0, -30.0, 28.0, -16.0, 14.0, 9.0, 26.0, 0.0, 0.0],
	[270.0, 4.0, -14.0, 6.0, -8.0, 6.0, 2.0, 10.0, 0.0, 0.0],
]
# the fastest ships of the line: two big main engines and two boosters under them
const D_ENGINES := [[-23.0, -8.0, 15.0, 20.0, 46.0], [23.0, -8.0, 15.0, 20.0, 46.0], [-11.0, 17.0, 8.0, 11.0, 30.0],
	[11.0, 17.0, 8.0, 11.0, 30.0]]
const TOWER := [18.0, -175.0, -85.0]       # half-width, back and front of the tower's foot


func _init(warship) -> void:
	super(warship)
	hull_t = D_HULL
	engines_t = D_ENGINES
	hangar_z = []
	window_z = [[-235.0, -190.0], [-75.0, 25.0]]
	window_s = Vector2(0.12, 0.3)
	domes_t = []
	greeble_n = 170
	greeble_z = Vector2(-235, 190)
	greeble_side = Vector2(-230, 120)
	plate_row = 8.0
	plate_len = Vector2(30, 70)
	plate_gap = 0.4
	strip_z = Vector2(-215, 40)
	strip_y = [-17.0, 15.0]
	ext_gun = false


func build_static(kit: MeshKit) -> void:
	super.build_static(kit)
	dorsal_fin(kit)
	keel_blade(kit)


## a tall, narrow bridge tower far back on the deck: two tiers, a window band, two masts
func command_tower(kit: MeshKit) -> void:
	var bx: float = TOWER[0]
	var z0: float = TOWER[1]
	var z1: float = TOWER[2]
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(196, 200, 210)
	kit.frustum(bx, z0, z1, -39, bx - 4, z0 + 8, z1 - 12, -84, 256)
	kit.paint(186, 190, 200)
	kit.frustum(bx - 6, z0 + 12, z1 - 16, -83, bx - 9, z0 + 18, z1 - 24, -98, 256)
	kit.kind = 0.0
	kit.use("window")
	kit.tint = Color(1, 1, 1)
	_frustum_band(kit, bx - 6, z0 + 12, z1 - 16, -83, bx - 9, z0 + 18, z1 - 24, -98, 0.25, 0.8)
	_frustum_band(kit, bx, z0, z1, -39, bx - 4, z0 + 8, z1 - 12, -84, 0.55, 0.68)
	kit.use("hull")
	kit.kind = 3.0
	kit.paint(170, 176, 188)
	for m in [[-4.0, -130.0, 34.0, 1.6], [5.0, -118.0, 22.0, 1.2]]:
		kit.push()
		kit.translate(m[0], -98, m[1])
		kit.rotate_x(PI / 2)
		kit.cyl(m[3], m[3] * 0.4, m[2], 8, 12)
		kit.pop()
	kit.kind = 0.0


## a thin, swept fin behind the tower
func dorsal_fin(kit: MeshKit) -> void:
	var z0 := -240.0
	var z1 := -178.0
	var t := 1.6
	var yb0 := hp(2, z0) + 2.0
	var yb1 := hp(2, z1) + 2.0
	var top := [Vector3(0, -58, z0 + 8), Vector3(0, -80, z1 - 4)]
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(180, 184, 194)
	for s in [-1, 1]:
		_face(kit, [Vector3(s * t, yb0, z0), Vector3(s * t, yb1, z1), Vector3(s * t * 0.6, top[1].y, top[1].z),
			Vector3(s * t * 0.6, top[0].y, top[0].z)], Vector3(s, 0, 0))
	_face(kit, [Vector3(-t * 0.6, top[0].y, top[0].z), Vector3(t * 0.6, top[0].y, top[0].z), Vector3(t * 0.6, top[1].y, top[1].z),
		Vector3(-t * 0.6, top[1].y, top[1].z)], Vector3(0, -1, 0))
	_face(kit, [Vector3(-t, yb1, z1), Vector3(t, yb1, z1), Vector3(t * 0.6, top[1].y, top[1].z), Vector3(-t * 0.6, top[1].y, top[1].z)], Vector3(0, 0, 1))
	_face(kit, [Vector3(-t, yb0, z0), Vector3(-t * 0.6, top[0].y, top[0].z), Vector3(t * 0.6, top[0].y, top[0].z), Vector3(t, yb0, z0)], Vector3(0, -0.3, -1))
	kit.kind = 0.0
	kit.use("strip")                               # a light along its leading edge
	kit.auto_seed = false
	kit.kind = 1.0
	var a := Vector3(0, top[1].y - 0.3, top[1].z + 0.5)
	var b := Vector3(0, yb1 - 0.3, z1 + 0.5)
	kit.quad(a + Vector3(-0.5, 0, 0), a + Vector3(0.5, 0, 0), b + Vector3(0.5, 0, 0), b + Vector3(-0.5, 0, 0), Vector3(0, 0, 1),
		Vector2(0, 0), Vector2(0, 1), Vector2(20, 1), Vector2(20, 0))
	kit.auto_seed = true
	kit.kind = 0.0


## a blade under the keel, deepest amidships
func keel_blade(kit: MeshKit) -> void:
	var t := 1.8
	var zs := [-170.0, -90.0, 60.0, 130.0]
	var depth := [4.0, 18.0, 18.0, 4.0]
	kit.use("hull")
	kit.kind = 2.0
	kit.paint(150, 154, 164)
	for i in 3:
		var za: float = zs[i]
		var zb: float = zs[i + 1]
		var ya := hp(7, za) - 2.0
		var yb := hp(7, zb) - 2.0
		var da: float = ya + depth[i]
		var db: float = yb + depth[i + 1]
		for s in [-1, 1]:
			_face(kit, [Vector3(s * t, ya, za), Vector3(s * t, yb, zb), Vector3(s * t * 0.5, db, zb), Vector3(s * t * 0.5, da, za)], Vector3(s, 0, 0))
		_face(kit, [Vector3(-t * 0.5, da, za), Vector3(-t * 0.5, db, zb), Vector3(t * 0.5, db, zb), Vector3(t * 0.5, da, za)], Vector3(0, 1, 0))
	kit.kind = 0.0


## one flat face (3 or 4 corners) whose outside is roughly along `out`; UV in units across the face
func _face(kit: MeshKit, p: Array, out: Vector3) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	if n.dot(out) < 0.0:
		n = -n
	var ax: Vector3 = (p[1] - p[0]).normalized()
	var ay := n.cross(ax)
	var uv: Array = []
	for q: Vector3 in p:
		uv.append(Vector2((q - p[0]).dot(ax), (q - p[0]).dot(ay)))
	kit.quad(p[0], p[1], p[2], p[3], n, uv[0], uv[1], uv[2], uv[3])


## a destroyer has no main gun
func build_main_gun(_kit: MeshKit) -> void:
	pass
