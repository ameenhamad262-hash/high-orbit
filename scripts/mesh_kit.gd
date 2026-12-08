extends RefCounted
## MeshKit - builds meshes out of boxes, tubes and flat faces, the way the Processing version drew them.
##
## Points are given in the OLD sketch's space: x sideways, +y DOWN, +z forward. MeshKit turns every point into
## Godot space (+y UP) as it stores it: (x, y, z) -> (x, -y, z). So the shape tables and the drawing code could be
## copied from the Processing version almost line by line, including its push/pop matrix stack:
##     kit.push(); kit.translate(0, -52, 300); kit.rotate_x(PI / 2); kit.cyl(5, 4, 120, 12, 30); kit.pop()
##
## Every surface also gets: a tint (vertex colour), UV in units (the hull shader draws its detail in units), and
## UV2 = (seed, kind): a random number per part and what kind of surface it is (see shaders/hull.gdshader).
## Faces are turned round automatically when needed (Godot draws clockwise triangles as the front side).

const FC_F := 1
const FC_B := 2
const FC_XP := 4
const FC_XN := 8
const FC_TOP := 16
const FC_BOT := 32
const FC_ALL := 63

var m := Transform3D.IDENTITY
var _stack: Array[Transform3D] = []
var _nm := Basis.IDENTITY                 # normal matrix (inverse transpose of m.basis)
var _nm_ok := true
var surfaces := {}                        # material name -> SurfaceTool
var counts := {}                          # material name -> vertices stored
var st: SurfaceTool = null
var key := ""
var tint := Color(1, 1, 1)
var seed := 0.0                           # UV2.x
var kind := 0.0                           # UV2.y
var counter := 0                          # every part gets its own pattern (like texCounter)
var auto_seed := true                     # primitives pick their own seed from the counter
var uv_scale := 1.0
var depth_on := false                     # UV2.x = how far each corner lies along depth_a from depth_o (mesh space),
var depth_o := Vector3.ZERO               # instead of the seed: the hangar rooms light and haze by depth (bay_build.gd)
var depth_a := Vector3.ZERO


func use(k: String) -> void:
	key = k
	if not surfaces.has(k):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[k] = s
		counts[k] = 0
	st = surfaces[k]


func paint(r: float, g: float, b: float) -> void:      # 0..255 like Processing's tint()
	tint = Color(r / 255.0, g / 255.0, b / 255.0)


# ---------------------------------------------------------------- matrix stack (Processing style)
func push() -> void:
	_stack.push_back(m)


func pop() -> void:
	m = _stack.pop_back()
	_nm_ok = false


func translate(x: float, y: float, z: float) -> void:
	m = m * Transform3D(Basis.IDENTITY, Vector3(x, y, z))


func rotate_x(a: float) -> void:
	m = m * Transform3D(Basis(Vector3(1, 0, 0), a), Vector3.ZERO)
	_nm_ok = false


func rotate_y(a: float) -> void:
	m = m * Transform3D(Basis(Vector3(0, 1, 0), a), Vector3.ZERO)
	_nm_ok = false


func rotate_z(a: float) -> void:
	m = m * Transform3D(Basis(Vector3(0, 0, 1), a), Vector3.ZERO)
	_nm_ok = false


func scale3(x: float, y: float, z: float) -> void:
	m = m * Transform3D(Basis.from_scale(Vector3(x, y, z)), Vector3.ZERO)
	_nm_ok = false


# ---------------------------------------------------------------- storing triangles
func _gp(p: Vector3) -> Vector3:
	var q := m * p
	return Vector3(q.x, -q.y, q.z)


func _gn(n: Vector3) -> Vector3:
	if not _nm_ok:
		_nm = m.basis.inverse().transposed()
		_nm_ok = true
	var q := (_nm * n).normalized()
	return Vector3(q.x, -q.y, q.z)


func _add(p: Vector3, n: Vector3, uv: Vector2) -> void:
	st.set_normal(n)
	st.set_uv(uv * uv_scale)
	st.set_uv2(Vector2((p - depth_o).dot(depth_a) if depth_on else seed, kind))
	st.set_color(tint)
	st.add_vertex(p)


## one triangle with a normal at every corner (given in sketch space)
func tri(p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3,
		u0: Vector2, u1: Vector2, u2: Vector2) -> void:
	var a := _gp(p0)
	var b := _gp(p1)
	var c := _gp(p2)
	var na := _gn(n0)
	var nb := _gn(n1)
	var nc := _gn(n2)
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:   # would be drawn as a back face: turn it round
		_add(a, na, u0)
		_add(c, nc, u2)
		_add(b, nb, u1)
	else:
		_add(a, na, u0)
		_add(b, nb, u1)
		_add(c, nc, u2)
	counts[key] += 3


## a flat four-cornered face, corners in order round the edge
func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3,
		u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	tri(p0, p1, p2, n, n, n, u0, u1, u2)
	tri(p0, p2, p3, n, n, n, u0, u2, u3)


## a four-cornered face with its own normal at each corner (curved surfaces)
func quad4(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, n3: Vector3,
		u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	tri(p0, p1, p2, n0, n1, n2, u0, u1, u2)
	tri(p0, p2, p3, n0, n2, n3, u0, u2, u3)


func _next() -> Vector2:                    # a new part: its own seed and its own place in the pattern
	var o := Vector2(G.hf(counter * 1.7) * 300.0, G.hf(counter * 3.3) * 300.0)
	if auto_seed:
		seed = G.hf(counter * 0.77 + 0.3)
	counter += 1
	return o


func _k(tile: float) -> float:              # small parts get smaller detail
	return clampf(40.0 / tile, 0.6, 2.5)


# ---------------------------------------------------------------- shapes (all in sketch space)

## box centred on the origin, w (x) by h (y) by d (z); faces = which sides to build
func box(w: float, h: float, d: float, tile: float = 24.0, faces: int = FC_ALL) -> void:
	var o := _next()
	var k := _k(tile)
	var x := w * 0.5
	var y := h * 0.5
	var z := d * 0.5
	if faces & FC_F:
		_face(Vector3(-x, -y, z), Vector3(x, -y, z), Vector3(x, y, z), Vector3(-x, y, z), Vector3(0, 0, 1), w, h, o, k)
	if faces & FC_B:
		_face(Vector3(x, -y, -z), Vector3(-x, -y, -z), Vector3(-x, y, -z), Vector3(x, y, -z), Vector3(0, 0, -1), w, h, o, k)
	if faces & FC_XP:
		_face(Vector3(x, -y, z), Vector3(x, -y, -z), Vector3(x, y, -z), Vector3(x, y, z), Vector3(1, 0, 0), d, h, o, k)
	if faces & FC_XN:
		_face(Vector3(-x, -y, -z), Vector3(-x, -y, z), Vector3(-x, y, z), Vector3(-x, y, -z), Vector3(-1, 0, 0), d, h, o, k)
	if faces & FC_TOP:
		_face(Vector3(-x, -y, -z), Vector3(x, -y, -z), Vector3(x, -y, z), Vector3(-x, -y, z), Vector3(0, -1, 0), w, d, o, k)
	if faces & FC_BOT:
		_face(Vector3(-x, y, z), Vector3(x, y, z), Vector3(x, y, -z), Vector3(-x, y, -z), Vector3(0, 1, 0), w, d, o, k)


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, du: float, dv: float, o: Vector2, k: float) -> void:
	quad(a, b, c, d, n, o, o + Vector2(du * k, 0), o + Vector2(du * k, dv * k), o + Vector2(0, dv * k))


## a box that narrows as it goes forward: w0 x h0 at z = 0, w1 x h1 at z = len
func taper(w0: float, h0: float, w1: float, h1: float, length: float, tile: float = 24.0) -> void:
	var o := _next()
	var k := _k(tile)
	var x0 := w0 * 0.5
	var y0 := h0 * 0.5
	var x1 := w1 * 0.5
	var y1 := h1 * 0.5
	var b0 := [Vector3(-x0, -y0, 0), Vector3(x0, -y0, 0), Vector3(x0, y0, 0), Vector3(-x0, y0, 0)]
	var b1 := [Vector3(-x1, -y1, length), Vector3(x1, -y1, length), Vector3(x1, y1, length), Vector3(-x1, y1, length)]
	var c := Vector3(0, 0, length * 0.5)
	_flat(b0[0], b0[1], b0[2], b0[3], c, o, k)
	_flat(b1[0], b1[1], b1[2], b1[3], c, o, k)
	for i in 4:
		var j := (i + 1) % 4
		_flat(b0[i], b0[j], b1[j], b1[i], c, o, k)


## flat face whose normal is worked out from its corners and turned away from the point `inside`
func _flat(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, o: Vector2, k: float) -> void:
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-10:
		n = (c - b).cross(a - b)
		if n.length_squared() < 1e-10:
			return
	n = n.normalized()
	if n.dot((a + c) * 0.5 - inside) < 0.0:
		n = -n
	var du := a.distance_to(b) * k
	var dv := a.distance_to(d) * k
	quad(a, b, c, d, n, o, o + Vector2(du, 0), o + Vector2(du, dv), o + Vector2(0, dv))


## flat face with its own pattern (like quadOut in the sketch)
func face_out(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, tile: float = 24.0) -> void:
	var o := _next()
	_flat(a, b, c, d, inside, o, _k(tile))


## A block with a rectangular foot (x -bx..bx, z bz0..bz1, at height by) and a smaller top (x -tw..tw, z tz0..tz1,
## at height ty): every side slopes in, like the superstructure of a modern warship.
func frustum(bx: float, bz0: float, bz1: float, by: float, tw: float, tz0: float, tz1: float, ty: float, tile: float = 48.0) -> void:
	var b0 := Vector3(-bx, by, bz0)
	var b1 := Vector3(bx, by, bz0)
	var b2 := Vector3(bx, by, bz1)
	var b3 := Vector3(-bx, by, bz1)
	var t0 := Vector3(-tw, ty, tz0)
	var t1 := Vector3(tw, ty, tz0)
	var t2 := Vector3(tw, ty, tz1)
	var t3 := Vector3(-tw, ty, tz1)
	var inside := Vector3(0, (by + ty) * 0.5, (bz0 + bz1 + tz0 + tz1) * 0.25)
	face_out(t0, t1, t2, t3, inside, tile)
	face_out(b3, b2, t2, t3, inside, tile)
	face_out(b1, b0, t0, t1, inside, tile)
	face_out(b2, b1, t1, t2, inside, tile)
	face_out(b0, b3, t3, t0, inside, tile)


## cylinder (or cone) along +z: radius r0 at z = 0, r1 at z = len
func cyl(r0: float, r1: float, length: float, seg: int, tile: float = 24.0, caps: bool = true) -> void:
	var o := _next()
	var k := _k(tile)
	var nz := (r0 - r1) / length
	var circ := TAU * maxf(r0, r1) * k
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var u0 := o.x + circ * i / seg
		var u1 := o.x + circ * (i + 1) / seg
		var n0 := Vector3(cos(a0), sin(a0), nz)
		var n1 := Vector3(cos(a1), sin(a1), nz)
		quad4(Vector3(cos(a0) * r0, sin(a0) * r0, 0), Vector3(cos(a1) * r0, sin(a1) * r0, 0),
			Vector3(cos(a1) * r1, sin(a1) * r1, length), Vector3(cos(a0) * r1, sin(a0) * r1, length),
			n0, n1, n1, n0, Vector2(u0, o.y), Vector2(u1, o.y), Vector2(u1, o.y + length * k), Vector2(u0, o.y + length * k))
	if caps:
		disc_at(r0, 0.0, seg, -1, o, k)
		disc_at(r1, length, seg, 1, o, k)


## the same tube with its faces looking inwards (the inside of an engine bell)
func cyl_in(r0: float, r1: float, length: float, seg: int, tile: float = 24.0) -> void:
	var o := _next()
	var k := _k(tile)
	var nz := (r0 - r1) / length
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var n0 := -Vector3(cos(a0), sin(a0), nz)
		var n1 := -Vector3(cos(a1), sin(a1), nz)
		# UV.y runs 0 (z = 0) .. 1 (z = len): the engine shader uses it for the glow
		quad4(Vector3(cos(a0) * r0, sin(a0) * r0, 0), Vector3(cos(a1) * r0, sin(a1) * r0, 0),
			Vector3(cos(a1) * r1, sin(a1) * r1, length), Vector3(cos(a0) * r1, sin(a0) * r1, length),
			n0, n1, n1, n0, Vector2(float(i) / seg, 0), Vector2(float(i + 1) / seg, 0),
			Vector2(float(i + 1) / seg, 1), Vector2(float(i) / seg, 1))


## flat disc at z, facing +z (dir 1) or -z (dir -1)
func disc(r: float, z: float, seg: int, dir: int, tile: float = 24.0) -> void:
	var o := _next()
	disc_at(r, z, seg, dir, o, _k(tile))


func disc_at(r: float, z: float, seg: int, dir: int, o: Vector2, k: float) -> void:
	var n := Vector3(0, 0, dir)
	var c := Vector3(0, 0, z)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		tri(c, Vector3(cos(a0) * r, sin(a0) * r, z), Vector3(cos(a1) * r, sin(a1) * r, z), n, n, n,
			o, o + Vector2(cos(a0), sin(a0)) * r * k, o + Vector2(cos(a1), sin(a1)) * r * k)


## flat ring between radius ri and ro at z
func ring(ri: float, ro: float, z: float, seg: int, dir: int) -> void:
	var o := _next()
	var n := Vector3(0, 0, dir)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var c0 := Vector3(cos(a0), sin(a0), 0)
		var c1 := Vector3(cos(a1), sin(a1), 0)
		quad(c0 * ro + Vector3(0, 0, z), c1 * ro + Vector3(0, 0, z), c1 * ri + Vector3(0, 0, z), c0 * ri + Vector3(0, 0, z), n,
			o + Vector2(c0.x, c0.y) * ro, o + Vector2(c1.x, c1.y) * ro, o + Vector2(c1.x, c1.y) * ri, o + Vector2(c0.x, c0.y) * ri)


## A hollow tube along +z (the guns): outer wall, both end rings and the bore. The bore is darker (inner_tint).
func tube(ro: float, ri: float, length: float, seg: int, tile: float = 40.0, bore_dark: float = 0.35) -> void:
	var o := _next()
	var k := _k(tile)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var c0 := Vector3(cos(a0), sin(a0), 0)
		var c1 := Vector3(cos(a1), sin(a1), 0)
		var u0 := o.x + TAU * ro * k * i / seg
		var u1 := o.x + TAU * ro * k * (i + 1) / seg
		quad4(c0 * ro, c1 * ro, c1 * ro + Vector3(0, 0, length), c0 * ro + Vector3(0, 0, length), c0, c1, c1, c0,
			Vector2(u0, o.y), Vector2(u1, o.y), Vector2(u1, o.y + length * k), Vector2(u0, o.y + length * k))
	ring(ri, ro, length, seg, 1)
	ring(ri, ro, 0.0, seg, -1)
	var keep := tint
	tint = Color(keep.r * bore_dark, keep.g * bore_dark, keep.b * bore_dark)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var c0 := Vector3(cos(a0), sin(a0), 0)
		var c1 := Vector3(cos(a1), sin(a1), 0)
		quad4(c0 * ri, c1 * ri, c1 * ri + Vector3(0, 0, length), c0 * ri + Vector3(0, 0, length), -c0, -c1, -c1, -c0,
			Vector2(float(i) / seg, 0), Vector2(float(i + 1) / seg, 0), Vector2(float(i + 1) / seg, length / 40.0), Vector2(float(i) / seg, length / 40.0))
	tint = keep


## Turns a profile round the z axis. profile = points (radius, z). out = true: the faces look outwards.
func lathe(profile: PackedVector2Array, seg: int, out: bool = true) -> void:
	var o := _next()
	for j in profile.size() - 1:
		var p0 := profile[j]
		var p1 := profile[j + 1]
		var dr := p1.x - p0.x
		var dz := p1.y - p0.y
		var l := sqrt(dr * dr + dz * dz)
		if l < 1e-5:
			continue
		var nr := dz / l
		var nzz := -dr / l
		if not out:
			nr = -nr
			nzz = -nzz
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var c0 := Vector3(cos(a0), sin(a0), 0)
			var c1 := Vector3(cos(a1), sin(a1), 0)
			var n0 := Vector3(c0.x * nr, c0.y * nr, nzz)
			var n1 := Vector3(c1.x * nr, c1.y * nr, nzz)
			var t0 := float(j) / (profile.size() - 1)
			var t1 := float(j + 1) / (profile.size() - 1)
			quad4(c0 * p0.x + Vector3(0, 0, p0.y), c1 * p0.x + Vector3(0, 0, p0.y), c1 * p1.x + Vector3(0, 0, p1.y),
				c0 * p1.x + Vector3(0, 0, p1.y), n0, n1, n1, n0,
				Vector2(o.x + float(i) / seg, t0), Vector2(o.x + float(i + 1) / seg, t0),
				Vector2(o.x + float(i + 1) / seg, t1), Vector2(o.x + float(i) / seg, t1))


## half a sphere standing on y = 0 and bulging up (towards -y in sketch space)
func dome(r: float, seg: int) -> void:
	var o := _next()
	var rings := maxi(3, seg / 3)
	for i in rings:
		var t0 := PI * 0.5 * i / rings
		var t1 := PI * 0.5 * (i + 1) / rings
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var d00 := Vector3(cos(t0) * cos(a0), -sin(t0), cos(t0) * sin(a0))
			var d01 := Vector3(cos(t0) * cos(a1), -sin(t0), cos(t0) * sin(a1))
			var d11 := Vector3(cos(t1) * cos(a1), -sin(t1), cos(t1) * sin(a1))
			var d10 := Vector3(cos(t1) * cos(a0), -sin(t1), cos(t1) * sin(a0))
			quad4(d00 * r, d01 * r, d11 * r, d10 * r, d00, d01, d11, d10,
				o + Vector2(a0, t0) * r, o + Vector2(a1, t0) * r, o + Vector2(a1, t1) * r, o + Vector2(a0, t1) * r)


## A stretched sphere (the alien ships are made of these): half sizes ax, ay, az. UV = (around, along) in units.
func ellipsoid(ax: float, ay: float, az: float, seg: int, rings: int) -> void:
	var o := _next()
	push()
	scale3(ax, ay, az)
	var rmax := maxf(ax, maxf(ay, az))
	for i in rings:
		var t0 := PI * i / rings - PI * 0.5
		var t1 := PI * (i + 1) / rings - PI * 0.5
		for k in seg:
			var a0 := TAU * k / seg
			var a1 := TAU * (k + 1) / seg
			var d00 := Vector3(cos(t0) * cos(a0), cos(t0) * sin(a0), sin(t0))
			var d01 := Vector3(cos(t0) * cos(a1), cos(t0) * sin(a1), sin(t0))
			var d11 := Vector3(cos(t1) * cos(a1), cos(t1) * sin(a1), sin(t1))
			var d10 := Vector3(cos(t1) * cos(a0), cos(t1) * sin(a0), sin(t1))
			var u0 := o.x + a0 * rmax
			var u1 := o.x + a1 * rmax
			quad4(d00, d01, d11, d10, d00, d01, d11, d10,
				Vector2(u0, o.y + t0 * az), Vector2(u1, o.y + t0 * az), Vector2(u1, o.y + t1 * az), Vector2(u0, o.y + t1 * az))
	pop()


# ---------------------------------------------------------------- finishing
## Turns everything stored so far into one ArrayMesh, one surface per material name.
func commit(materials: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for k in surfaces.keys():
		if counts[k] < 3:
			continue
		var s: SurfaceTool = surfaces[k]
		s.commit(mesh)
		if materials.has(k):
			mesh.surface_set_material(mesh.get_surface_count() - 1, materials[k])
	return mesh


func vertex_count() -> int:
	var n := 0
	for k in counts.keys():
		n += counts[k]
	return n


## A flat panel covered in plates (for the hull shader): a dark backing layer, and over it rows of plates with thin
## gaps, each plate a little longer or shorter than `cell`, its own shade and its own detail seed - the way the hulls
## are plated. a = one corner, eu / ev = the two edges from it, n = the outside; tone = the paint (vertex colour).
## Uses the current material (call use("hull") first).
func plated(a: Vector3, eu: Vector3, ev: Vector3, n: Vector3, cell: Vector2, gap: float = 0.5, tone: Color = Color(1, 1, 1),
		variation: float = 0.12) -> void:
	var lu := eu.length()
	var lv := ev.length()
	if lu < 0.01 or lv < 0.01:
		return
	var du := eu / lu
	var dv := ev / lv
	var keep_auto := auto_seed
	var keep_kind := kind
	auto_seed = false
	kind = 1.0
	tint = Color(1, 1, 1)
	quad(a - n * 0.3, a + eu - n * 0.3, a + eu + ev - n * 0.3, a + ev - n * 0.3, n, Vector2.ZERO, Vector2(lu, 0),
		Vector2(lu, lv), Vector2(0, lv))
	kind = 0.0
	var rows := maxi(1, roundi(lv / cell.y))
	var h := lv / rows
	var base := G.hf(a.x * 0.013 + a.y * 0.029 + a.z * 0.017 + counter * 0.31)
	counter += 1
	for r in rows:
		var sd := base * 97.0 + r * 7.31
		var u := -G.hf(sd) * cell.x * 0.7
		var k := 0
		while u < lu:
			var l := cell.x * (0.6 + 0.8 * G.hf(sd + k * 3.7))
			var ua := maxf(u, 0.0) + gap
			var ub := minf(u + l, lu) - gap
			if ub - ua > gap * 2.0:
				var t := 1.0 - variation * 0.5 + variation * G.hf(sd * 1.3 + k * 0.71)
				tint = Color(tone.r * t, tone.g * t, tone.b * t)
				seed = G.hf(sd * 0.61 + k * 0.173)
				var va := r * h + gap
				var vb := (r + 1) * h - gap
				var o := Vector2(G.hf(sd * 5.7 + k) * 400.0, G.hf(sd * 8.1 + k) * 300.0)
				quad(a + du * ua + dv * va, a + du * ub + dv * va, a + du * ub + dv * vb, a + du * ua + dv * vb, n,
					o + Vector2(ua, va), o + Vector2(ub, va), o + Vector2(ub, vb), o + Vector2(ua, vb))
			u += l
			k += 1
	auto_seed = keep_auto
	kind = keep_kind
	tint = tone


## A solid box (centre c, size w x h x d, sketch space, in the current transform) with every face plated.
func plated_box(c: Vector3, w: float, h: float, d: float, cell: Vector2, tone: Color, faces: int = FC_ALL, gap: float = 0.5) -> void:
	var x := w * 0.5
	var y := h * 0.5
	var z := d * 0.5
	if faces & FC_F:
		plated(c + Vector3(-x, -y, z), Vector3(w, 0, 0), Vector3(0, h, 0), Vector3(0, 0, 1), cell, gap, tone)
	if faces & FC_B:
		plated(c + Vector3(x, -y, -z), Vector3(-w, 0, 0), Vector3(0, h, 0), Vector3(0, 0, -1), cell, gap, tone)
	if faces & FC_XP:
		plated(c + Vector3(x, -y, z), Vector3(0, 0, -d), Vector3(0, h, 0), Vector3(1, 0, 0), cell, gap, tone)
	if faces & FC_XN:
		plated(c + Vector3(-x, -y, -z), Vector3(0, 0, d), Vector3(0, h, 0), Vector3(-1, 0, 0), cell, gap, tone)
	if faces & FC_TOP:
		plated(c + Vector3(-x, -y, -z), Vector3(w, 0, 0), Vector3(0, 0, d), Vector3(0, -1, 0), cell, gap, tone * 1.05)
	if faces & FC_BOT:
		plated(c + Vector3(-x, y, z), Vector3(w, 0, 0), Vector3(0, 0, -d), Vector3(0, 1, 0), cell, gap, tone * 0.8)
