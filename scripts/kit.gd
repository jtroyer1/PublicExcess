extends RefCounted
## Prop department. Builds every actor, costume and prop from primitives, merged into one mesh each.

const SKINS := [Color(0.80, 0.60, 0.48), Color(0.62, 0.43, 0.31), Color(0.42, 0.28, 0.20), Color(0.86, 0.68, 0.58), Color(0.30, 0.20, 0.15)]
const TAN := Color(0.80, 0.52, 0.34)
const TAPE := Color(0.52, 0.53, 0.54)
const CARD := Color(0.60, 0.45, 0.29)
const FOAM := Color(0.86, 0.80, 0.62)
const STEEL := Color(0.55, 0.56, 0.58)
const BLACK := Color(0.07, 0.07, 0.075)
const DENIM := Color(0.20, 0.25, 0.36)
const WOOD := Color(0.42, 0.29, 0.17)

var V := PackedVector3Array()
var N := PackedVector3Array()
var C := PackedColorArray()
var U := PackedVector2Array()
var U2 := PackedVector2Array()
var I := PackedInt32Array()
var part := 0.0
var side := 0.0
var rough := 0.9
var metal := 0.0
var tint := 0.0
var xf := Transform3D.IDENTITY

static var _cache := {}
static var _prim := {}


func on(p: float, s := 0.0) -> void:
	part = p
	side = s


func mat(r: float, m := 0.0) -> void:
	rough = r
	metal = m


func _add(key: String, make: Callable, t: Transform3D, col: Color) -> void:
	if not _prim.has(key):
		_prim[key] = make.call().get_mesh_arrays()
	var a: Array = _prim[key]
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var base := V.size()
	t = xf * t
	var nb := t.basis.inverse().transposed()
	col.a = tint
	for i in vs.size():
		V.append(t * vs[i])
		N.append((nb * ns[i]).normalized())
		C.append(col)
		U.append(Vector2(rough, metal))
		U2.append(Vector2(part, side))
	for i in ix:
		I.append(base + i)


func box(p: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	# nothing in this building still has a sharp corner
	var h := s * 0.5
	var b := minf(minf(h.x, minf(h.y, h.z)) * 0.55, 0.03)
	var t := xf * Transform3D(Basis.from_euler(rot), p)
	var nb := t.basis.inverse().transposed()
	var inner := h - Vector3.ONE * b
	col.a = tint
	for ax in 3:
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for sg in [-1.0, 1.0]:
			var base := V.size()
			for i in 4:
				for j in 4:
					var q := Vector3.ZERO
					q[ax] = h[ax] * sg
					q[u] = [-h[u], -inner[u], inner[u], h[u]][i]
					q[v] = [-h[v], -inner[v], inner[v], h[v]][j]
					var c := q.clamp(-inner, inner)
					var n := (q - c).normalized()
					V.append(t * (c + n * b))
					N.append((nb * n).normalized())
					C.append(col)
					U.append(Vector2(rough, metal))
					U2.append(Vector2(part, side))
			for i in 3:
				for j in 3:
					var k := base + i * 4 + j
					var f := [k, k + 1, k + 4, k + 4, k + 1, k + 5] if sg > 0.0 else [k, k + 4, k + 1, k + 4, k + 5, k + 1]
					for w in f:
						I.append(w)


## A body of revolution that isn't quite round: rings of [centre, radius x, radius z], bottom to top, smoothed.
func loft(rings: Array, col: Color, seg := 20) -> void:
	var rs: Array = []
	for i in rings.size() - 1:  # Catmull-Rom between the rings
		var a: Array = rings[maxi(0, i - 1)]
		var b: Array = rings[i]
		var c: Array = rings[i + 1]
		var d: Array = rings[mini(rings.size() - 1, i + 2)]
		for k in 3:
			var w := k / 3.0
			rs.append([b[0].cubic_interpolate(c[0], a[0], d[0], w), maxf(0.002, cubic_interpolate(b[1], c[1], a[1], d[1], w)), maxf(0.002, cubic_interpolate(b[2], c[2], a[2], d[2], w))])
	rs.append(rings[-1])
	col.a = tint
	var base := V.size()
	var nb := xf.basis.inverse().transposed()
	for i in rs.size():
		var lo: Array = rs[maxi(0, i - 1)]
		var hi: Array = rs[mini(rs.size() - 1, i + 1)]
		for j in seg + 1:
			var a := j * TAU / seg
			var ca := cos(a)
			var sa := sin(a)
			var p: Vector3 = rs[i][0] + Vector3(ca * rs[i][1], 0, sa * rs[i][2])
			var up: Vector3 = (hi[0] + Vector3(ca * hi[1], 0, sa * hi[2])) - (lo[0] + Vector3(ca * lo[1], 0, sa * lo[2]))
			var ar := Vector3(-sa * rs[i][1], 0, ca * rs[i][2])
			var n := up.cross(ar).normalized()
			V.append(xf * p)
			N.append((nb * n).normalized())
			C.append(col)
			U.append(Vector2(rough, metal))
			U2.append(Vector2(part, side))
	var m := seg + 1
	for i in rs.size() - 1:
		for j in seg:
			var k := base + i * m + j
			for w in [k, k + 1, k + m, k + m, k + 1, k + m + 1]:
				I.append(w)


func ball(p: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	_add("ball", func():
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = 24
		m.rings = 12
		return m, Transform3D(Basis.from_euler(rot) * Basis.from_scale(s), p), col)


func cyl(a: Vector3, b: Vector3, r0: float, r1: float, col: Color) -> void:
	var k := "cyl%.2f" % (r1 / r0)
	var ratio := r1 / r0
	_add(k, func():
		var m := CylinderMesh.new()
		m.bottom_radius = 1.0
		m.top_radius = ratio
		m.height = 1.0
		m.radial_segments = 22
		m.rings = 1
		return m, _span(a, b, r0), col)


## A limb: tapered cylinder with rounded ends.
func limb(a: Vector3, b: Vector3, r0: float, r1: float, col: Color) -> void:
	cyl(a, b, r0, r1, col)
	ball(a, Vector3.ONE * r0, col)
	ball(b, Vector3.ONE * r1, col)


func _span(a: Vector3, b: Vector3, r: float) -> Transform3D:
	var y := b - a
	var l := y.length()
	y /= l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x * r, y * l, x.cross(y).normalized() * r), (a + b) * 0.5)


func done() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = V
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_COLOR] = C
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = U2
	arr[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	return m


static func get_mesh(n: String) -> ArrayMesh:
	if not _cache.has(n):
		var k = load("res://scripts/kit.gd").new()
		k.build(n)
		_cache[n] = k.done()
	return _cache[n]


# ---------------------------------------------------------------- casting

## A person. The extras are real; the costumes are not.
func human(o := {}) -> void:
	var skin: Color = o.get("skin", SKINS[0])
	var top: Color = o.get("top", Color(0.5, 0.5, 0.5))
	var leg: Color = o.get("leg", DENIM)
	var hair: Color = o.get("hair", Color(0.13, 0.09, 0.06))
	var w: float = o.get("bulk", 1.0)
	var belly: float = o.get("belly", 0.0)
	var sleeve: Color = o.get("sleeve", top)
	var fore: Color = o.get("fore", sleeve)
	var hand: Color = o.get("hand", skin)
	var tt: float = o.get("tint", 0.0)
	mat(0.92)
	for s in [-1.0, 1.0]:
		var x: float = 0.095 * w * s
		on(1, s)
		loft([[Vector3(x, 0.47, 0.01), 0.058, 0.062], [Vector3(x, 0.52, 0.012), 0.064, 0.07], [Vector3(x, 0.7, 0.008), 0.08 * w, 0.088 * w], [Vector3(x * 0.95, 0.88, 0), 0.096 * w, 0.108 * w], [Vector3(x * 0.8, 0.98, 0), 0.07 * w, 0.09 * w]], leg, 16)
		on(2, s)
		loft([[Vector3(x, 0.055, -0.02), 0.052, 0.06], [Vector3(x, 0.12, -0.02), 0.056, 0.064], [Vector3(x, 0.2, -0.018), 0.052, 0.058], [Vector3(x, 0.36, -0.012), 0.062, 0.072], [Vector3(x, 0.5, 0.008), 0.062, 0.066], [Vector3(x, 0.55, 0.01), 0.03, 0.03]], leg, 16)
		var shoe: Color = o.get("shoe", Color(0.12, 0.1, 0.09))
		ball(Vector3(x, 0.045, 0.085), Vector3(0.05, 0.042, 0.1), shoe)
		ball(Vector3(x, 0.05, -0.02), Vector3(0.046, 0.05, 0.065), shoe)
		box(Vector3(x, 0.012, 0.04), Vector3(0.092, 0.024, 0.27), shoe.darkened(0.4))
	on(0)
	loft([[Vector3(0, 0.84, 0), 0.03, 0.03], [Vector3(0, 0.87, 0), 0.135 * w, 0.105 * w], [Vector3(0, 0.95, 0), 0.172 * w, 0.122 * w], [Vector3(0, 1.03, 0), 0.158 * w, 0.112 * w]], leg)
	tint = tt
	# shirt: hem, waist, chest, shoulders, collar
	loft([[Vector3(0, 0.93, 0), 0.176 * w, 0.128 * w], [Vector3(0, 0.95, belly * 0.3), 0.18 * w, 0.132 * w + belly * 0.5], [Vector3(0, 1.08, belly * 0.55), 0.163 * w + belly * 0.35, 0.115 * w + belly * 0.95],
		[Vector3(0, 1.26, 0.008 + belly * 0.15), 0.188 * w, 0.125 * w + belly * 0.35], [Vector3(0, 1.37, 0), 0.2 * w, 0.112 * w], [Vector3(0, 1.45, -0.008), 0.155 * w, 0.085 * w], [Vector3(0, 1.5, -0.008), 0.072, 0.066], [Vector3(0, 1.515, -0.006), 0.062, 0.06]], top, 24)
	if not o.get("no_arms", false):
		for s in [-1.0, 1.0]:
			on(3, s)
			loft([[Vector3(0.252 * w * s, 1.09, 0), 0.044, 0.046], [Vector3(0.248 * w * s, 1.2, 0), 0.052 * w, 0.056 * w], [Vector3(0.232 * w * s, 1.34, 0), 0.062 * w, 0.068 * w], [Vector3(0.2 * w * s, 1.42, 0), 0.055 * w, 0.062 * w], [Vector3(0.16 * w * s, 1.46, 0), 0.01, 0.01]], sleeve, 14)
			on(4, s)
			tint = tt if fore == sleeve else 0.0
			loft([[Vector3(0.25 * w * s, 0.865, 0.012), 0.032, 0.03], [Vector3(0.252 * w * s, 0.95, 0.008), 0.038, 0.038], [Vector3(0.255 * w * s, 1.06, 0.002), 0.047, 0.047], [Vector3(0.254 * w * s, 1.13, 0), 0.042, 0.044], [Vector3(0.254 * w * s, 1.17, 0), 0.012, 0.012]], fore, 14)
			tint = 0.0
			ball(Vector3(0.25 * w * s, 0.825, 0.018), Vector3(0.026, 0.05, 0.042), hand)
			for i in 4:
				limb(Vector3(0.25 * w * s, 0.79, -0.012 + i * 0.02), Vector3(0.243 * w * s, 0.735 + 0.008 * absf(i - 1.5), -0.012 + i * 0.022), 0.0105, 0.009, hand)
			limb(Vector3(0.24 * w * s, 0.83, 0.05), Vector3(0.232 * w * s, 0.785, 0.074), 0.012, 0.01, hand)
			tint = tt
	tint = 0.0
	on(5)
	mat(0.62)
	cyl(Vector3(0, 1.45, -0.008), Vector3(0, 1.58, 0.0), 0.056, 0.05, skin)
	if o.get("no_head", false):
		return
	# jaw, cheeks, brow, skull
	loft([[Vector3(0, 1.532, 0.045), 0.012, 0.012], [Vector3(0, 1.545, 0.04), 0.036, 0.04], [Vector3(0, 1.585, 0.024), 0.064, 0.075], [Vector3(0, 1.64, 0.01), 0.078, 0.094], [Vector3(0, 1.69, 0.004), 0.081, 0.1], [Vector3(0, 1.745, -0.004), 0.074, 0.092], [Vector3(0, 1.785, -0.01), 0.045, 0.058], [Vector3(0, 1.797, -0.012), 0.004, 0.004]], skin, 22)
	loft([[Vector3(0, 1.622, 0.1), 0.006, 0.006], [Vector3(0, 1.632, 0.108), 0.017, 0.018], [Vector3(0, 1.66, 0.102), 0.011, 0.014], [Vector3(0, 1.69, 0.096), 0.008, 0.01]], skin.darkened(0.06), 10)
	ball(Vector3(0, 1.597, 0.09), Vector3(0.024, 0.006, 0.012), Color(0.38, 0.17, 0.15))
	for s in [-1.0, 1.0]:
		ball(Vector3(0.082 * s, 1.655, -0.002), Vector3(0.01, 0.03, 0.019), skin.darkened(0.1), Vector3(0, 0.35 * s, 0))
		ball(Vector3(0.031 * s, 1.676, 0.086), Vector3(0.0155, 0.0095, 0.013), Color(0.8, 0.77, 0.72))
		ball(Vector3(0.031 * s, 1.676, 0.0965), Vector3(0.0075, 0.0078, 0.005), Color(0.06, 0.05, 0.045))
		ball(Vector3(0.032 * s, 1.699, 0.092), Vector3(0.022, 0.0065, 0.01), hair, Vector3(0, 0, -0.12 * s))
	mat(0.95)
	if not o.get("bald", false):
		loft([[Vector3(0, 1.6, -0.055), 0.05, 0.03], [Vector3(0, 1.63, -0.045), 0.078, 0.06], [Vector3(0, 1.69, -0.028), 0.089, 0.088], [Vector3(0, 1.745, -0.012), 0.086, 0.099], [Vector3(0, 1.795, -0.012), 0.06, 0.074], [Vector3(0, 1.815, -0.014), 0.004, 0.004]], hair, 20)


## Slightly too large for his body. The camera adds the rest.
static func dazz_head() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * 1.24), Vector3(0, 1.5, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -1.522, 0))


func build(n: String) -> void:
	seed(hash(n))
	var bits := n.split(":")
	var v := int(bits[1]) if bits.size() > 1 else 0
	var skin: Color = SKINS[v % SKINS.size()]
	var hair: Color = [Color(0.12, 0.08, 0.05), Color(0.3, 0.2, 0.1), Color(0.05, 0.05, 0.05), Color(0.45, 0.42, 0.4), Color(0.4, 0.16, 0.07)][(v * 2 + 1) % 5]
	if n.begins_with("scenery_"):
		_scenery(bits[0].trim_prefix("scenery_"), v)
		return
	match bits[0]:
		"fan":
			human({"skin": skin, "top": Color(0.62, 0.62, 0.6), "tint": 1.0, "fore": skin if v % 2 else Color(0.62, 0.62, 0.6), "leg": [DENIM, Color(0.2, 0.2, 0.2), Color(0.34, 0.3, 0.22)][v % 3], "hair": hair, "belly": 0.05 * (v % 3), "bald": v % 4 == 3})
			on(0); box(Vector3(0, 1.24, 0.135 + 0.03 * (v % 3)), Vector3(0.2, 0.16, 0.012), Color(0.85, 0.83, 0.76))  # paper number, safety pins
			box(Vector3(0, 1.24, 0.145 + 0.03 * (v % 3)), Vector3(0.04, 0.11, 0.012), BLACK)
			_eighties(v, hair)
			on(4, 1); mat(1.0); tint = 1.0  # the foam finger, much repaired
			ball(Vector3(0.25, 0.7, 0.02), Vector3(0.115, 0.15, 0.075), Color(0.75, 0.7, 0.5))
			limb(Vector3(0.21, 0.62, 0.02), Vector3(0.21, 0.36, 0.02), 0.05, 0.045, Color(0.75, 0.7, 0.5))
			tint = 0.0; cyl(Vector3(0.25, 0.80, 0.02), Vector3(0.25, 0.74, 0.02), 0.09, 0.1, TAPE)
		"can":
			human({"skin": skin, "leg": Color(0.25, 0.25, 0.27), "top": Color(0.4, 0.4, 0.4), "no_head": true})
			on(0); mat(0.42, 0.85)
			cyl(Vector3(0, 0.82, 0), Vector3(0, 1.78, 0), 0.3, 0.3, STEEL)
			for i in 7:
				cyl(Vector3(0, 0.86 + i * 0.14, 0), Vector3(0, 0.885 + i * 0.14, 0), 0.314, 0.314, STEEL.darkened(0.25))
			mat(0.9); cyl(Vector3(0, 1.0, 0), Vector3(0, 1.38, 0), 0.322, 0.322, Color(0.55, 0.1, 0.08))
			box(Vector3(0, 1.2, 0.322), Vector3(0.3, 0.2, 0.02), Color(0.8, 0.72, 0.45))
			box(Vector3(0, 1.58, 0.295), Vector3(0.3, 0.075, 0.04), Color(0.02, 0.02, 0.02))
			for s in [-1.0, 1.0]:
				ball(Vector3(0.05 * s, 1.58, 0.3), Vector3(0.024, 0.017, 0.02), Color(0.85, 0.83, 0.78))
			mat(0.35, 0.9); xf = Transform3D(Basis.from_euler(Vector3(-0.9, 0, 0)), Vector3(0, 1.79, -0.3)); cyl(Vector3(0, 0, 0.3), Vector3(0, 0.02, 0.3), 0.3, 0.3, STEEL.lightened(0.15)); xf = Transform3D.IDENTITY
		"pap":
			human({"skin": skin, "top": Color(0.42, 0.34, 0.22), "leg": Color(0.16, 0.15, 0.14), "hair": hair})
			on(0); cyl(Vector3(0, 0.55, 0), Vector3(0, 1.15, 0), 0.27, 0.17, Color(0.40, 0.32, 0.21))
			box(Vector3(0, 1.0, 0.16), Vector3(0.36, 0.045, 0.06), Color(0.22, 0.16, 0.1))
			on(5); cyl(Vector3(0, 1.74, 0), Vector3(0, 1.755, 0), 0.19, 0.18, Color(0.2, 0.17, 0.14)); cyl(Vector3(0, 1.75, 0), Vector3(0, 1.86, 0), 0.115, 0.095, Color(0.2, 0.17, 0.14))
			mat(0.45); box(Vector3(0, 1.66, 0.2), Vector3(0.19, 0.12, 0.1), BLACK); cyl(Vector3(0, 1.66, 0.24), Vector3(0, 1.66, 0.36), 0.05, 0.056, BLACK)
			mat(0.2, 0.6); box(Vector3(0, 1.79, 0.2), Vector3(0.13, 0.08, 0.06), Color(0.75, 0.75, 0.72))
		"popup":
			human({"skin": skin, "top": Color(0.35, 0.33, 0.3), "leg": Color(0.28, 0.26, 0.24), "hair": hair})
			on(0); mat(1.0)
			for z in [0.2, -0.2]:
				box(Vector3(0, 1.05, z), Vector3(0.95, 0.78, 0.025), CARD.lightened(0.25))
				box(Vector3(0, 1.38, z * 1.09), Vector3(0.93, 0.1, 0.012), Color(0.16, 0.24, 0.45))
				box(Vector3(0.4, 1.38, z * 1.14), Vector3(0.085, 0.075, 0.012), Color(0.55, 0.1, 0.08))
			box(Vector3(-0.38, 0.8, 0.216), Vector3(0.2, 0.05, 0.01), TAPE, Vector3(0, 0, 0.7)); box(Vector3(0.36, 0.74, 0.216), Vector3(0.24, 0.05, 0.01), TAPE, Vector3(0, 0, -0.5))
			for s in [-1.0, 1.0]:
				box(Vector3(0.13 * s, 1.46, 0), Vector3(0.05, 0.02, 0.4), TAPE)
		"poplet":
			mat(0.95); box(Vector3(0, 0.55, 0), Vector3(0.6, 0.46, 0.03), CARD.lightened(0.2)); box(Vector3(0, 0.73, 0.02), Vector3(0.58, 0.08, 0.02), Color(0.45, 0.16, 0.35)); box(Vector3(0.24, 0.73, 0.035), Vector3(0.06, 0.06, 0.01), Color(0.55, 0.1, 0.08))
			box(Vector3(0, 0.3, 0), Vector3(0.04, 0.3, 0.04), WOOD); mat(0.6); box(Vector3(0, 0.16, 0), Vector3(0.3, 0.1, 0.42), Color(0.45, 0.1, 0.08))
			for s in [-1.0, 1.0]:
				for z in [-0.14, 0.14]:
					cyl(Vector3(0.15 * s, 0.08, z), Vector3(0.2 * s, 0.08, z), 0.08, 0.08, BLACK)
		"sofa": _sofa(1.0, Color(0.34, 0.33, 0.2), true)
		"rerun":
			human({"skin": skin, "top": Color(0.33, 0.38, 0.4), "leg": Color(0.22, 0.22, 0.24), "no_head": true, "fore": skin})
			on(5); mat(0.55); box(Vector3(0, 1.72, -0.02), Vector3(0.46, 0.38, 0.38), Color(0.3, 0.2, 0.12)); box(Vector3(0, 1.72, 0.175), Vector3(0.42, 0.34, 0.02), BLACK)
			mat(0.12); ball(Vector3(-0.04, 1.72, 0.17), Vector3(0.155, 0.13, 0.045), Color(0.46, 0.54, 0.55))
			for i in 2:
				mat(0.4, 0.5); cyl(Vector3(0.17, 1.8 - i * 0.09, 0.18), Vector3(0.17, 1.8 - i * 0.09, 0.21), 0.022, 0.02, STEEL)
			cyl(Vector3(-0.03, 1.9, 0), Vector3(-0.2, 2.2, -0.05), 0.007, 0.005, STEEL); cyl(Vector3(0.03, 1.9, 0), Vector3(0.24, 2.12, -0.05), 0.007, 0.005, STEEL)
			on(0); mat(0.6); box(Vector3(0, 1.22, 0.15), Vector3(0.3, 0.17, 0.04), BLACK); box(Vector3(0, 1.24, 0.175), Vector3(0.22, 0.08, 0.01), Color(0.78, 0.74, 0.62)); box(Vector3(0, 1.22, 0.0), Vector3(0.42, 0.05, 0.3), TAPE)
		"buzz":
			human({"skin": skin, "top": Color(0.36, 0.34, 0.3), "leg": Color(0.3, 0.27, 0.2), "hair": hair})
			on(5); mat(0.5); cyl(Vector3(0, 1.74, 0), Vector3(0, 1.8, 0), 0.19, 0.17, Color(0.6, 0.58, 0.54)); mat(0.25); ball(Vector3(0, 1.8, 0), Vector3(0.145, 0.12, 0.145), Color(0.62, 0.05, 0.04))
			on(0); mat(0.8); box(Vector3(0, 1.2, 0), Vector3(0.44, 0.09, 0.32), TAPE)
			for i in 5:
				cyl(Vector3(-0.15 + i * 0.075, 1.09, 0.17), Vector3(-0.15 + i * 0.075, 1.33, 0.17), 0.034, 0.034, Color(0.5, 0.12, 0.08))
			box(Vector3(0, 1.36, 0.17), Vector3(0.12, 0.05, 0.05), BLACK); cyl(Vector3(0.05, 1.36, 0.19), Vector3(0.2, 1.42, 0.05), 0.008, 0.008, Color(0.6, 0.5, 0.05))
		"fin":
			mat(1.0); box(Vector3(0, 0.34, 0), Vector3(0.04, 0.7, 0.5), Color(0.82, 0.78, 0.68), Vector3(-0.35, 0, 0)); box(Vector3(0.024, 0.38, -0.03), Vector3(0.01, 0.22, 0.16), Color(0.5, 0.06, 0.06), Vector3(0.78, 0, 0)); box(Vector3(0.024, 0.62, 0.05), Vector3(0.01, 0.08, 0.05), BLACK)
			for i in 6:
				var a := i * TAU / 6.0
				box(Vector3(cos(a) * 0.4, 0.05, sin(a) * 0.4), Vector3(0.3, 0.03, 0.1), WOOD, Vector3(0.3 * sin(a), -a, 0.3))
		"shark":
			mat(0.98); ball(Vector3(0, 0.6, 0), Vector3(0.27, 0.26, 0.72), Color(0.28, 0.33, 0.38)); ball(Vector3(0, 0.52, 0.08), Vector3(0.23, 0.2, 0.6), Color(0.66, 0.64, 0.58))
			box(Vector3(0, 0.95, -0.02), Vector3(0.05, 0.36, 0.26), Color(0.8, 0.76, 0.66), Vector3(-0.5, 0, 0)); box(Vector3(0, 0.72, -0.78), Vector3(0.05, 0.55, 0.2), Color(0.28, 0.33, 0.38), Vector3(-0.2, 0, 0))
			box(Vector3(0, 0.5, 0.58), Vector3(0.3, 0.1, 0.2), Color(0.25, 0.02, 0.02))
			for i in 6:
				box(Vector3(-0.12 + i * 0.048, 0.56, 0.68), Vector3(0.03, 0.07, 0.02), Color(0.85, 0.82, 0.7), Vector3(0, 0, 0.785))
			ball(Vector3(0, 0.55, 0.6), Vector3(0.09, 0.1, 0.09), skin)  # the man inside
			for s in [-1.0, 1.0]:
				ball(Vector3(0.17 * s, 0.72, 0.45), Vector3(0.045, 0.045, 0.045), Color(0.85, 0.84, 0.8)); ball(Vector3(0.195 * s, 0.73, 0.475), Vector3(0.024, 0.026, 0.024), BLACK); box(Vector3(0.32 * s, 0.5, 0.05), Vector3(0.34, 0.04, 0.18), Color(0.28, 0.33, 0.38), Vector3(0, 0.4 * s, -0.4 * s))
				on(2, s); limb(Vector3(0.1 * s, 0.4, -0.3), Vector3(0.1 * s, 0.32, -0.75), 0.06, 0.045, DENIM); on(0)
		"contestant": _contestant(1.0, false)
		"double": _contestant(1.0, true)
		"mime":
			human({"skin": Color(0.86, 0.85, 0.82), "top": Color(0.78, 0.77, 0.73), "leg": BLACK, "hair": BLACK, "hand": Color(0.85, 0.84, 0.8)})
			on(0); mat(0.92)
			for i in 5:
				cyl(Vector3(0, 1.04 + i * 0.075, 0), Vector3(0, 1.07 + i * 0.075, 0), 0.2 - absf(i - 2) * 0.01, 0.2 - absf(i - 2) * 0.01, Color(0.08, 0.08, 0.1))
			on(5); ball(Vector3(0.02, 1.79, -0.01), Vector3(0.14, 0.045, 0.14), Color(0.4, 0.06, 0.06))
			for s in [-1.0, 1.0]:
				box(Vector3(0.036 * s, 1.64, 0.11), Vector3(0.01, 0.06, 0.02), BLACK)
		"balloon":
			mat(0.45); ball(Vector3(0, 1.75, 0), Vector3(0.44, 0.52, 0.44), Color(0.68, 0.64, 0.56)); cyl(Vector3(0, 1.22, 0), Vector3(0, 1.28, 0), 0.05, 0.07, Color(0.6, 0.56, 0.48))
			for i in 4:
				var q := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5 + 0.78)
				cyl(q * 0.1 + Vector3(0, 0.75, 0), q * 0.3 + Vector3(0, 1.4, 0), 0.006, 0.006, Color(0.3, 0.27, 0.2))
			mat(0.4, 0.7); box(Vector3(0, 0.62, 0), Vector3(0.3, 0.26, 0.26), STEEL.darkened(0.2)); mat(0.8); box(Vector3(0, 0.62, 0.135), Vector3(0.18, 0.12, 0.01), Color(0.65, 0.5, 0.08)); cyl(Vector3(0.1, 0.75, 0), Vector3(0.14, 1.0, 0), 0.01, 0.01, STEEL)
			box(Vector3(0, 1.72, 0.42), Vector3(0.14, 0.16, 0.05), TAPE, Vector3(0, 0, 0.5))
		"eagle":
			human({"skin": skin, "top": Color(0.13, 0.14, 0.19), "leg": Color(0.13, 0.14, 0.19), "hair": hair, "no_arms": true})
			on(0); mat(0.9); box(Vector3(0, 1.3, 0.12), Vector3(0.11, 0.3, 0.04), Color(0.8, 0.79, 0.75)); box(Vector3(0, 1.24, 0.145), Vector3(0.045, 0.32, 0.02), Color(0.42, 0.07, 0.07))
			on(5); mat(0.9); cyl(Vector3(0, 1.64, 0.1), Vector3(0, 1.6, 0.26), 0.055, 0.01, Color(0.68, 0.48, 0.1)); ball(Vector3(0, 1.7, -0.01), Vector3(0.115, 0.115, 0.12), Color(0.78, 0.76, 0.7))
			for s in [-1.0, 1.0]:  # cardboard, feathers drawn on
				on(3, s); mat(1.0); box(Vector3(0.5 * s, 1.36, -0.05), Vector3(0.62, 0.03, 0.34), CARD, Vector3(0, 0, 0.18 * s)); box(Vector3(0.92 * s, 1.4, -0.12), Vector3(0.34, 0.025, 0.24), CARD.darkened(0.15), Vector3(0, 0.3 * s, 0.05 * s))
				for i in 4:
					box(Vector3((0.4 + i * 0.17) * s, 1.36 + i * 0.012, -0.25), Vector3(0.12, 0.02, 0.2), CARD.darkened(0.25))
				on(0); mat(0.3, 0.8); cyl(Vector3(0.12 * s, 1.45, -0.05), Vector3(0.12 * s, 6.0, -0.05), 0.006, 0.006, STEEL.darkened(0.4))  # flying wires, visible, budget
		"boomop":
			human({"skin": skin, "top": Color(0.1, 0.1, 0.11), "leg": Color(0.3, 0.27, 0.2), "bulk": 1.3, "belly": 0.1, "fore": skin, "hair": hair})
			on(5); mat(0.6)
			for s in [-1.0, 1.0]:
				cyl(Vector3(0.09 * s, 1.66, 0), Vector3(0.14 * s, 1.66, 0), 0.055, 0.055, BLACK)
			box(Vector3(0, 1.81, 0), Vector3(0.24, 0.03, 0.04), BLACK)
			on(0); mat(0.9); box(Vector3(0, 1.3, -0.2), Vector3(0.3, 0.1, 0.02), Color(0.8, 0.78, 0.7)); box(Vector3(0, 0.98, 0.0), Vector3(0.5, 0.07, 0.42), Color(0.2, 0.14, 0.09)); ball(Vector3(0.28, 0.95, 0.05), Vector3(0.05, 0.07, 0.07), TAPE)
		"pole":
			mat(0.35, 0.7); cyl(Vector3(0, 0, 0.1), Vector3(0, 0, 1.5), 0.02, 0.014, STEEL); mat(1.0); limb(Vector3(0, 0, 1.45), Vector3(0, 0, 1.9), 0.12, 0.11, Color(0.33, 0.31, 0.29)); mat(0.8); cyl(Vector3(0, 0, 0.7), Vector3(0, 0, 0.8), 0.028, 0.028, Color(0.5, 0.1, 0.08))
		"pinata":
			mat(1.0)
			var cols := [Color(0.6, 0.22, 0.35), Color(0.65, 0.5, 0.14), Color(0.2, 0.42, 0.42), Color(0.4, 0.46, 0.16)]
			for i in 7:
				cyl(Vector3(0, 0.78, -0.42 + i * 0.12), Vector3(0, 0.78, -0.29 + i * 0.12), 0.23 + 0.02 * (i % 2), 0.21, cols[i % 4])
			for i in 5:
				cyl(Vector3(0, 0.9 + i * 0.09, 0.34 + i * 0.045), Vector3(0, 1.0 + i * 0.09, 0.38 + i * 0.045), 0.13, 0.12, cols[(i + 1) % 4])
			box(Vector3(0, 1.42, 0.68), Vector3(0.22, 0.22, 0.42), cols[0], Vector3(0.25, 0, 0)); box(Vector3(0, 1.35, 0.87), Vector3(0.23, 0.17, 0.1), cols[1], Vector3(0.25, 0, 0))
			for s in [-1.0, 1.0]:
				cyl(Vector3(0.07 * s, 1.5, 0.54), Vector3(0.1 * s, 1.78, 0.5), 0.045, 0.012, cols[2]); ball(Vector3(0.11 * s, 1.46, 0.72), Vector3(0.02, 0.04, 0.04), BLACK)
				for z in [-0.32, 0.28]:
					on(1, s * signf(z)); limb(Vector3(0.13 * s, 0.7, z), Vector3(0.13 * s, 0.08, z), 0.065, 0.055, cols[3 if z > 0 else 1]); on(0)
		"fanunit":  # the tornado was over budget
			mat(0.5, 0.5); cyl(Vector3(0, 1.0, -0.12), Vector3(0, 1.0, 0.12), 0.5, 0.5, Color(0.28, 0.33, 0.3)); mat(0.7, 0.3); cyl(Vector3(0, 1.0, 0.1), Vector3(0, 1.0, 0.13), 0.46, 0.46, Color(0.05, 0.05, 0.05))
			for i in 5:
				on(6); mat(0.35, 0.8); var a := i * TAU / 5.0; box(Vector3(cos(a) * 0.23, 1.0 + sin(a) * 0.23, 0.15), Vector3(0.4, 0.13, 0.015), STEEL, Vector3(0, 0, a))
			on(0)
			for i in 6:
				box(Vector3(0, 1.0, 0.185), Vector3(0.96, 0.01, 0.01), STEEL.darkened(0.3), Vector3(0, 0, i * PI / 6.0))
			mat(0.8); box(Vector3(0, 0.36, 0), Vector3(0.12, 0.3, 0.12), Color(0.28, 0.33, 0.3)); box(Vector3(0, 0.18, 0), Vector3(0.7, 0.08, 0.5), Color(0.45, 0.36, 0.08))
			for s in [-1.0, 1.0]:
				for z in [-0.2, 0.2]:
					cyl(Vector3(0.3 * s, 0.07, z), Vector3(0.36 * s, 0.07, z), 0.07, 0.07, BLACK)
		"intern":
			human({"skin": skin, "top": Color(0.62, 0.67, 0.72), "leg": Color(0.26, 0.25, 0.26), "hair": hair})
			on(0); mat(0.9); box(Vector3(0, 1.22, 0.135), Vector3(0.05, 0.32, 0.015), Color(0.3, 0.34, 0.12)); box(Vector3(0.08, 1.12, 0.15), Vector3(0.07, 0.1, 0.01), Color(0.85, 0.83, 0.76))
			box(Vector3(0, 1.1, 0.42), Vector3(0.44, 0.03, 0.3), CARD.darkened(0.2))
			for i in 6:
				cyl(Vector3(-0.14 + (i % 3) * 0.14, 1.12, 0.35 + (i / 3) * 0.14), Vector3(-0.14 + (i % 3) * 0.14, 1.28, 0.35 + (i / 3) * 0.14), 0.042, 0.055, Color(0.82, 0.8, 0.74))
		"seated":  # audience member, bored
			mat(0.92); tint = 1.0
			on(0); ball(Vector3(0, 0.78, 0), Vector3(0.21, 0.3, 0.15), Color(0.7, 0.7, 0.7)); limb(Vector3(-0.17, 0.96, 0), Vector3(0.17, 0.96, 0), 0.075, 0.075, Color(0.7, 0.7, 0.7)); tint = 0.0
			xf = Transform3D(Basis.IDENTITY, Vector3(0, -0.44, 0))
			for s in [-1.0, 1.0]:
				tint = 1.0; on(3, s); limb(Vector3(0.23 * s, 1.4, 0), Vector3(0.25 * s, 1.12, 0), 0.06, 0.05, Color(0.66, 0.66, 0.66)); on(4, s); limb(Vector3(0.25 * s, 1.12, 0), Vector3(0.14 * s, 0.88, 0.02), 0.046, 0.04, Color(0.66, 0.66, 0.66)); tint = 0.0; ball(Vector3(0.12 * s, 0.84, 0.03), Vector3(0.045, 0.06, 0.05), skin)
			on(5); ball(Vector3(0, 1.655, 0.012), Vector3(0.094, 0.128, 0.108), skin); ball(Vector3(0, 1.692, -0.022), Vector3(0.104, 0.112, 0.112), hair)
			xf = Transform3D.IDENTITY; on(0)
			for s in [-1.0, 1.0]:
				limb(Vector3(0.1 * s, 0.52, 0.02), Vector3(0.12 * s, 0.5, 0.42), 0.08, 0.065, [DENIM, Color(0.2, 0.19, 0.18)][v % 2]); limb(Vector3(0.12 * s, 0.5, 0.42), Vector3(0.12 * s, 0.1, 0.44), 0.06, 0.05, [DENIM, Color(0.2, 0.19, 0.18)][v % 2]); box(Vector3(0.12 * s, 0.05, 0.5), Vector3(0.1, 0.09, 0.26), BLACK)
			_chair()
		"chair": _chair()
		"tv":
			mat(0.6); box(Vector3(0, 0.42, 0), Vector3(0.72, 0.56, 0.5), Color(0.27, 0.17, 0.1)); box(Vector3(0, 0.42, 0.255), Vector3(0.66, 0.5, 0.02), Color(0.09, 0.085, 0.08)); mat(0.08); ball(Vector3(-0.08, 0.43, 0.25), Vector3(0.23, 0.19, 0.05), Color(0.3, 0.34, 0.33))
			mat(0.4, 0.5); cyl(Vector3(0.25, 0.55, 0.26), Vector3(0.25, 0.55, 0.3), 0.035, 0.03, STEEL); cyl(Vector3(0.25, 0.43, 0.26), Vector3(0.25, 0.43, 0.3), 0.035, 0.03, STEEL)
			cyl(Vector3(0, 0.7, 0), Vector3(-0.25, 1.1, -0.05), 0.009, 0.006, STEEL); cyl(Vector3(0, 0.7, 0), Vector3(0.28, 1.02, -0.05), 0.009, 0.006, STEEL)
			for s in [-1.0, 1.0]:
				cyl(Vector3(0.28 * s, 0.14, 0.15), Vector3(0.33 * s, 0, 0.2), 0.025, 0.015, WOOD); cyl(Vector3(0.28 * s, 0.14, -0.15), Vector3(0.33 * s, 0, -0.2), 0.025, 0.015, WOOD)
			mat(0.9)
			for i in 4:
				cyl(Vector3(-0.15 + i * 0.075, 0.73, -0.12), Vector3(-0.15 + i * 0.075, 0.73, 0.14), 0.034, 0.034, Color(0.5, 0.12, 0.08))
			box(Vector3(-0.04, 0.74, 0.02), Vector3(0.34, 0.08, 0.05), TAPE)
		_: _props(bits[0], v, skin)


## Hair and hosiery, circa 1987.
func _eighties(v: int, hair: Color) -> void:
	var loud: Color = [Color(0.78, 0.24, 0.48), Color(0.2, 0.6, 0.6), Color(0.82, 0.68, 0.2), Color(0.48, 0.3, 0.62)][v % 4]
	on(5); mat(1.0)
	match v % 4:
		0:  # business at the front
			ball(Vector3(0, 1.56, -0.1), Vector3(0.095, 0.16, 0.055), hair)
			ball(Vector3(0, 1.82, 0.03), Vector3(0.08, 0.04, 0.075), hair)
		1:  # a perm
			for i in 14:
				var a := i * 2.4
				ball(Vector3(cos(a) * 0.105, 1.63 + i * 0.0145, sin(a) * 0.085 - 0.045), Vector3(0.062, 0.058, 0.062), hair.lightened(0.05 * (i % 3)))
		2:  # hairspray
			for i in 7:
				limb(Vector3((i - 3) * 0.022, 1.76, 0.0), Vector3((i - 3) * 0.05, 1.93 - absf(i - 3.0) * 0.02, -0.04), 0.036, 0.008, hair)
	cyl(Vector3(0, 1.725, -0.008), Vector3(0, 1.755, -0.008), 0.103, 0.1, loud)  # sweatband
	for s in [-1.0, 1.0]:  # leg warmers
		on(2, s); cyl(Vector3(0.095 * s, 0.11, -0.018), Vector3(0.095 * s, 0.31, -0.014), 0.083, 0.076, loud)
		for i in 3:
			cyl(Vector3(0.095 * s, 0.13 + i * 0.07, -0.018), Vector3(0.095 * s, 0.15 + i * 0.07, -0.018), 0.088, 0.088, loud.darkened(0.3))
	mat(0.9)


func _chair() -> void:
	mat(0.5, 0.6)
	for s in [-1.0, 1.0]:
		cyl(Vector3(0.21 * s, 0, 0.2), Vector3(0.21 * s, 0.92, -0.18), 0.014, 0.014, STEEL.darkened(0.3)); cyl(Vector3(0.21 * s, 0, -0.22), Vector3(0.21 * s, 0.45, 0.16), 0.014, 0.014, STEEL.darkened(0.3))
	mat(0.7); box(Vector3(0, 0.44, 0), Vector3(0.4, 0.03, 0.38), Color(0.27, 0.23, 0.18)); box(Vector3(0, 0.8, -0.16), Vector3(0.42, 0.18, 0.02), Color(0.27, 0.23, 0.18), Vector3(-0.35, 0, 0))


func _contestant(_s: float, fake: bool) -> void:
	human({"skin": SKINS[3], "top": Color(0.8, 0.8, 0.78), "leg": Color(0.62, 0.6, 0.56) if not fake else Color(0.4, 0.38, 0.35), "tint": 1.0, "no_head": true, "hand": BLACK, "shoe": Color(0.75, 0.73, 0.7)})
	on(0); mat(0.95); box(Vector3(0, 1.26, 0.135), Vector3(0.26, 0.24, 0.015), Color(0.85, 0.83, 0.76)); box(Vector3(0, 1.26, -0.135), Vector3(0.26, 0.24, 0.015), Color(0.85, 0.83, 0.76))
	if fake:
		box(Vector3(-0.02, 1.3, 0.146), Vector3(0.12, 0.03, 0.01), BLACK, Vector3(0, 0, 0.3)); box(Vector3(0.0, 1.22, 0.146), Vector3(0.03, 0.05, 0.01), BLACK)
	else:
		box(Vector3(0, 1.26, 0.146), Vector3(0.05, 0.17, 0.01), BLACK)
	mat(0.8); box(Vector3(0, 0.99, 0), Vector3(0.37, 0.06, 0.28), Color(0.15, 0.12, 0.09))
	for s in [-1.0, 1.0]:
		on(2, s); mat(0.6); ball(Vector3(0.1 * s, 0.5, 0.05), Vector3(0.075, 0.09, 0.05), Color(0.14, 0.14, 0.15))
	on(5); mat(0.3); ball(Vector3(0, 1.68, 0), Vector3(0.148, 0.16, 0.165), Color(0.95, 0.94, 0.9)); tint = 1.0; box(Vector3(0, 1.8, -0.02), Vector3(0.09, 0.1, 0.27), Color(0.9, 0.9, 0.88)); tint = 0.0
	mat(0.12); ball(Vector3(0, 1.675, 0.045), Vector3(0.125, 0.075, 0.135), Color(0.05, 0.05, 0.06)); mat(0.9)
	box(Vector3(0, 1.835, 0.0), Vector3(0.05, 0.02, 0.22), TAPE); box(Vector3(0.06, 1.85, 0.05), Vector3(0.07, 0.06, 0.12), BLACK); mat(0.2); cyl(Vector3(0.06, 1.85, 0.1), Vector3(0.06, 1.85, 0.14), 0.024, 0.024, Color(0.2, 0.25, 0.3))


func _sofa(k: float, c: Color, man: bool) -> void:
	mat(1.0)
	box(Vector3(0, 0.3, 0), Vector3(1.25, 0.3, 0.7) * k, c.darkened(0.25)); box(Vector3(0, 0.78, -0.32) * k, Vector3(1.25, 0.7, 0.24) * k, c, Vector3(-0.14, 0, 0))
	for s in [-1.0, 1.0]:
		box(Vector3(0.31 * s, 0.5, 0.04) * k, Vector3(0.58, 0.17, 0.62) * k, c.lightened(0.05), Vector3(0.03, 0, 0.04 * s)); box(Vector3(0.68 * s, 0.5, 0.0) * k, Vector3(0.2, 0.62, 0.78) * k, c.darkened(0.1)); cyl(Vector3(0.68 * s, 0.8, -0.39) * k, Vector3(0.68 * s, 0.8, 0.39) * k, 0.12 * k, 0.12 * k, c)
		for z in [-0.28, 0.28]:
			cyl(Vector3(0.55 * s, 0.07, z) * k - Vector3(0.03, 0, 0), Vector3(0.55 * s, 0.07, z) * k + Vector3(0.03, 0, 0), 0.07 * k, 0.07 * k, BLACK)
	box(Vector3(0.36, 0.6, 0.3) * k, Vector3(0.24, 0.02, 0.09) * k, TAPE, Vector3(0, 0.5, 0)); mat(0.3, 0.8)
	for i in 5:
		cyl(Vector3(-0.42 + 0.02 * (i % 2), 0.6 + i * 0.035, 0.18) * k, Vector3(-0.38 - 0.02 * (i % 2), 0.625 + i * 0.035, 0.2) * k, 0.012, 0.012, STEEL)
	if not man:
		return
	mat(1.0); var burlap := Color(0.46, 0.35, 0.2)  # a man in a sack, method acting
	ball(Vector3(0, 0.98, 0.02), Vector3(0.36, 0.5, 0.28), burlap)
	for i in 6:
		ball(Vector3(randf_range(-0.26, 0.26), randf_range(0.7, 1.25), 0.24), Vector3(0.035, 0.025, 0.03), burlap.darkened(0.5))
	mat(0.6); ball(Vector3(0, 1.16, 0.23), Vector3(0.095, 0.12, 0.08), SKINS[0])
	for s in [-1.0, 1.0]:
		ball(Vector3(0.036 * s, 1.185, 0.3), Vector3(0.02, 0.014, 0.014), Color(0.85, 0.83, 0.78)); ball(Vector3(0.036 * s, 1.185, 0.312), Vector3(0.01, 0.01, 0.008), BLACK)
		mat(0.9); limb(Vector3(0.32 * s, 1.05, 0.05), Vector3(0.5 * s, 0.84, 0.28), 0.06, 0.045, SKINS[0]); limb(Vector3(0.14 * s, 0.62, 0.2), Vector3(0.18 * s, 0.6, 0.5), 0.085, 0.07, Color(0.35, 0.34, 0.33)); limb(Vector3(0.18 * s, 0.6, 0.5), Vector3(0.18 * s, 0.14, 0.52), 0.06, 0.045, SKINS[0]); box(Vector3(0.18 * s, 0.06, 0.58), Vector3(0.12, 0.08, 0.28), Color(0.5, 0.35, 0.36))
		mat(0.6)


# ---------------------------------------------------------------- props, prizes, guns, bosses

func _props(n: String, v: int, skin: Color) -> void:
	match n:
		"piano":
			mat(0.3); box(Vector3(0, 0.85, -0.15), Vector3(1.6, 0.28, 1.1), Color(0.05, 0.045, 0.045)); box(Vector3(0, 0.78, 0.5), Vector3(1.6, 0.14, 0.3), Color(0.06, 0.05, 0.05)); box(Vector3(-0.1, 1.3, -0.35), Vector3(1.4, 0.03, 0.9), Color(0.07, 0.06, 0.06), Vector3(0, 0, 0.75))
			for i in 20:
				box(Vector3(-0.71 + i * 0.075, 0.87, 0.52), Vector3(0.068, 0.03, 0.22), Color(0.78, 0.75, 0.64))
				if i % 7 not in [2, 6]:
					box(Vector3(-0.672 + i * 0.075, 0.895, 0.47), Vector3(0.036, 0.03, 0.13), BLACK)
			for q in [Vector3(-0.68, 0, 0.4), Vector3(0.68, 0, 0.4), Vector3(0, 0, -0.55)]:
				cyl(q, q + Vector3(0, 0.75, 0), 0.05, 0.09, Color(0.05, 0.045, 0.045))
		"polisher":
			mat(0.55); box(Vector3(0, 0.75, 0), Vector3(1.0, 0.7, 1.7), Color(0.2, 0.36, 0.38)); box(Vector3(0, 1.2, -0.55), Vector3(0.94, 0.4, 0.6), Color(0.68, 0.66, 0.6)); box(Vector3(0, 0.98, 0.72), Vector3(1.02, 0.12, 0.35), Color(0.55, 0.42, 0.08)); mat(0.95)
			for x in [-0.45, 0.0, 0.45]:
				cyl(Vector3(x, 0.02, 0.95), Vector3(x, 0.16, 0.95), 0.32, 0.24, Color(0.16, 0.14, 0.12))
			for s in [-1.0, 1.0]:
				for z in [-0.6, 0.35]:
					cyl(Vector3(0.45 * s, 0.24, z), Vector3(0.58 * s, 0.24, z), 0.24, 0.24, BLACK)
				mat(0.2); cyl(Vector3(0.34 * s, 0.84, 0.86), Vector3(0.34 * s, 0.84, 0.9), 0.09, 0.09, Color(0.8, 0.76, 0.6)); mat(0.95)
			xf = Transform3D(Basis.IDENTITY, Vector3(0, 0.55, -0.1)); human({"skin": skin, "top": Color(0.24, 0.3, 0.22), "leg": Color(0.24, 0.3, 0.22)}); xf = Transform3D.IDENTITY
		"crate":
			mat(1.0); box(Vector3(0, 0.2, 0), Vector3(0.6, 0.4, 0.45), CARD); box(Vector3(0, 0.403, 0), Vector3(0.1, 0.01, 0.46), TAPE.lightened(0.15)); box(Vector3(0, 0.2, 0.228), Vector3(0.1, 0.2, 0.01), TAPE.lightened(0.15))
			for s in [-1.0, 1.0]:
				box(Vector3(0.36 * s, 0.4, 0), Vector3(0.2, 0.015, 0.44), CARD.lightened(0.08), Vector3(0, 0, -0.6 * s))
		"star":  # clout: a raffle token
			mat(0.35, 0.7); cyl(Vector3(0, -0.012, 0), Vector3(0, 0.012, 0), 0.15, 0.15, Color(0.68, 0.5, 0.16)); cyl(Vector3(0, -0.02, 0), Vector3(0, 0.02, 0), 0.1, 0.1, Color(0.55, 0.38, 0.1))
		"cola":
			mat(0.35, 0.5); cyl(Vector3(0, 0, 0), Vector3(0, 0.36, 0), 0.11, 0.11, Color(0.3, 0.42, 0.14)); cyl(Vector3(0, 0.36, 0), Vector3(0, 0.38, 0), 0.1, 0.09, STEEL); mat(0.8); cyl(Vector3(0, 0.1, 0), Vector3(0, 0.24, 0), 0.113, 0.113, Color(0.78, 0.72, 0.5))
		"power":
			mat(0.8); tint = 1.0; box(Vector3(0, 0.17, 0), Vector3(0.4, 0.3, 0.24), Color(0.8, 0.8, 0.8)); tint = 0.0; box(Vector3(0, 0.17, 0.123), Vector3(0.13, 0.13, 0.01), Color(0.85, 0.83, 0.76)); mat(0.4, 0.6); box(Vector3(0, 0.36, 0), Vector3(0.14, 0.03, 0.03), STEEL)
		"prize":
			match v:
				0:
					mat(0.4); ball(Vector3(0, 0.2, 0), Vector3(0.2, 0.15, 0.5), Color(0.6, 0.62, 0.62)); box(Vector3(0, 0.3, -0.05), Vector3(0.3, 0.06, 0.6), Color(0.2, 0.36, 0.42)); box(Vector3(0, 0.4, 0.1), Vector3(0.26, 0.14, 0.03), Color(0.4, 0.5, 0.55), Vector3(-0.4, 0, 0)); box(Vector3(0, 0.33, -0.42), Vector3(0.12, 0.24, 0.1), BLACK)
				1:
					mat(0.35); box(Vector3(0, 0.2, 0), Vector3(0.4, 0.15, 0.9), Color(0.48, 0.07, 0.06)); box(Vector3(0, 0.32, -0.06), Vector3(0.34, 0.13, 0.42), Color(0.12, 0.14, 0.16))
					for s in [-1.0, 1.0]:
						for z in [-0.28, 0.28]:
							cyl(Vector3(0.17 * s, 0.11, z), Vector3(0.22 * s, 0.11, z), 0.11, 0.11, BLACK)
				2:
					mat(0.4); ball(Vector3(0, 0.2, 0), Vector3(0.2, 0.18, 0.27), Color(0.7, 0.54, 0.1)); ball(Vector3(0, 0.45, 0.14), Vector3(0.13, 0.13, 0.13), Color(0.7, 0.54, 0.1)); box(Vector3(0, 0.43, 0.29), Vector3(0.1, 0.03, 0.09), Color(0.62, 0.26, 0.06))
				3:
					mat(0.35, 0.8); cyl(Vector3(0, 0.22, 0), Vector3(0, 0.52, 0), 0.05, 0.17, Color(0.62, 0.48, 0.16)); cyl(Vector3(0, 0.08, 0), Vector3(0, 0.24, 0), 0.05, 0.03, Color(0.62, 0.48, 0.16)); mat(0.7); box(Vector3(0, 0.05, 0), Vector3(0.24, 0.1, 0.24), WOOD)
				4:
					mat(0.05); ball(Vector3(0, 0.24, 0), Vector3(0.18, 0.2, 0.18), Color(0.4, 0.28, 0.5)); mat(0.95); box(Vector3(0, 0.05, 0), Vector3(0.34, 0.1, 0.34), Color(0.2, 0.05, 0.08))
				5:
					mat(0.3, 0.5); ball(Vector3(0, 0.28, 0.08), Vector3(0.2, 0.12, 0.25), Color(0.62, 0.48, 0.16)); cyl(Vector3(0, 0, 0.04), Vector3(0, 0.24, 0.06), 0.13, 0.1, Color(0.62, 0.48, 0.16)); box(Vector3(0, 0.46, -0.2), Vector3(0.38, 0.32, 0.17), Color(0.62, 0.48, 0.16)); mat(0.6); cyl(Vector3(0, 0.38, 0.08), Vector3(0, 0.4, 0.08), 0.13, 0.13, Color(0.06, 0.05, 0.04))
				6:
					mat(1.0); ball(Vector3(0, 0.55, 0), Vector3(0.18, 0.18, 0.34), Color(0.62, 0.55, 0.44)); limb(Vector3(0, 0.62, 0.26), Vector3(0, 1.0, 0.36), 0.09, 0.07, Color(0.62, 0.55, 0.44)); ball(Vector3(0, 1.05, 0.42), Vector3(0.08, 0.08, 0.14), Color(0.56, 0.5, 0.4))
					for s in [-1.0, 1.0]:
						cyl(Vector3(0.04 * s, 1.1, 0.34), Vector3(0.06 * s, 1.24, 0.32), 0.025, 0.01, Color(0.5, 0.44, 0.35))
						for z in [-0.2, 0.2]:
							limb(Vector3(0.1 * s, 0.45, z), Vector3(0.1 * s, 0.05, z), 0.05, 0.04, Color(0.56, 0.5, 0.4))
				_:
					mat(1.0); box(Vector3(0, 0.22, 0), Vector3(0.46, 0.42, 0.46), Color(0.42, 0.16, 0.26)); box(Vector3(0, 0.44, 0), Vector3(0.5, 0.07, 0.5), Color(0.42, 0.16, 0.26)); box(Vector3(0, 0.24, 0), Vector3(0.08, 0.47, 0.48), Color(0.62, 0.5, 0.2)); box(Vector3(0, 0.24, 0), Vector3(0.48, 0.47, 0.08), Color(0.62, 0.5, 0.2))
		"pie":
			mat(0.8); cyl(Vector3(0, -0.05, 0), Vector3(0, 0.03, 0), 0.13, 0.18, Color(0.55, 0.36, 0.16)); ball(Vector3(0, 0.04, 0), Vector3(0.16, 0.09, 0.16), Color(0.88, 0.85, 0.76))
		"hen":
			mat(0.35); ball(Vector3.ZERO, Vector3(0.1, 0.11, 0.2), Color(0.76, 0.62, 0.14)); limb(Vector3(0, 0.05, 0.15), Vector3(0, 0.14, 0.27), 0.055, 0.05, Color(0.76, 0.62, 0.14)); box(Vector3(0, 0.13, 0.35), Vector3(0.05, 0.03, 0.08), Color(0.65, 0.28, 0.06)); box(Vector3(0, 0.21, 0.27), Vector3(0.02, 0.06, 0.08), Color(0.55, 0.06, 0.05)); mat(0.9); cyl(Vector3(0.07, -0.02, -0.1), Vector3(0.07, -0.02, 0.1), 0.034, 0.034, Color(0.5, 0.12, 0.08)); box(Vector3.ZERO, Vector3(0.24, 0.05, 0.06), TAPE)
		"vinyl": mat(0.18); cyl(Vector3(0, -0.008, 0), Vector3(0, 0.008, 0), 0.2, 0.2, BLACK); mat(0.8); cyl(Vector3(0, -0.012, 0), Vector3(0, 0.012, 0), 0.07, 0.07, Color(0.55, 0.12, 0.1))
		"disco":
			mat(0.12, 0.9); ball(Vector3.ZERO, Vector3(0.27, 0.27, 0.27), Color(0.6, 0.62, 0.64))
			for i in 60:
				var y := 1.0 - (i + 0.5) / 30.0; var a := i * 2.399; var r := sqrt(1.0 - y * y); var d := Vector3(cos(a) * r, y, sin(a) * r)
				box(d * 0.268, Vector3(0.05, 0.05, 0.05), Color(0.72, 0.74, 0.76) if i % 4 else Color(0.2, 0.2, 0.2), Vector3(a, y * 2.0, 0))
		"bowl": mat(0.12); ball(Vector3.ZERO, Vector3(0.34, 0.34, 0.34), Color(0.1, 0.14, 0.3)); ball(Vector3(0.05, 0.3, 0.12), Vector3(0.04, 0.04, 0.04), Color.BLACK); ball(Vector3(-0.07, 0.3, 0.1), Vector3(0.04, 0.04, 0.04), Color.BLACK); ball(Vector3(0, 0.31, 0.0), Vector3(0.045, 0.045, 0.045), Color.BLACK)
		"shirt": mat(1.0); tint = 1.0; ball(Vector3.ZERO, Vector3(0.1, 0.07, 0.15), Color(0.8, 0.8, 0.8)); box(Vector3(0, 0, 0), Vector3(0.21, 0.05, 0.05), Color(0.55, 0.55, 0.55))
		"potato": mat(0.95); ball(Vector3.ZERO, Vector3(0.14, 0.12, 0.19), Color(0.42, 0.29, 0.15))
		"paper": mat(1.0); box(Vector3.ZERO, Vector3(0.24, 0.012, 0.32), Color(0.85, 0.83, 0.76)); box(Vector3(0.05, 0.01, 0.1), Vector3(0.07, 0.005, 0.07), Color(0.5, 0.06, 0.05))
		"card": mat(0.8); box(Vector3.ZERO, Vector3(0.18, 0.01, 0.26), Color(0.85, 0.83, 0.76)); box(Vector3(0, 0.008, 0), Vector3(0.07, 0.004, 0.07), Color(0.55, 0.05, 0.05), Vector3(0, 0.785, 0))
		"spring":
			mat(0.3, 0.8)
			for i in 7:
				cyl(Vector3(0.07 * (1 if i % 2 else -1), 0, -0.22 + i * 0.06), Vector3(0.07 * (-1 if i % 2 else 1), 0.0, -0.17 + i * 0.06), 0.014, 0.014, STEEL)
			mat(0.8); cyl(Vector3(0, 0, 0.2), Vector3(0, 0, 0.4), 0.07, 0.005, Color(0.5, 0.1, 0.07))
		"hail": mat(0.1); ball(Vector3.ZERO, Vector3(0.12, 0.11, 0.12), Color(0.7, 0.76, 0.8))
		"plexi": mat(0.05); box(Vector3(0, 0.85, 0.48), Vector3(0.95, 1.5, 0.03), Color(0.6, 0.7, 0.72)); mat(0.9); box(Vector3(0, 0.09, 0.48), Vector3(1.0, 0.07, 0.07), WOOD); box(Vector3(0, 1.61, 0.48), Vector3(1.0, 0.05, 0.05), WOOD)
		"camera":  # a studio camera and the last man willing to operate it
			mat(0.5); box(Vector3(0, 1.35, 0.3), Vector3(0.3, 0.34, 0.75), Color(0.2, 0.21, 0.22)); cyl(Vector3(0, 1.35, 0.65), Vector3(0, 1.35, 0.9), 0.11, 0.13, BLACK); cyl(Vector3(0, 0.15, 0.3), Vector3(0, 1.2, 0.3), 0.08, 0.06, STEEL.darkened(0.3))
			for i in 3:
				var d := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 3.0); cyl(Vector3(0, 0.2, 0.3), Vector3(0, 0.05, 0.3) + d * 0.45, 0.03, 0.03, STEEL.darkened(0.3))
			xf = Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.4)); human({"skin": skin, "top": Color(0.12, 0.12, 0.13), "leg": DENIM, "belly": 0.08}); xf = Transform3D.IDENTITY
		"lampstand":
			mat(0.4, 0.5)
			for i in 3:
				var d := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 3.0); cyl(Vector3(0, 0.9, 0), d * 0.55, 0.018, 0.018, STEEL.darkened(0.4))
			cyl(Vector3(0, 0.4, 0), Vector3(0, 2.3, 0), 0.022, 0.018, STEEL.darkened(0.3)); mat(0.6); box(Vector3(0, 2.4, 0), Vector3(0.36, 0.3, 0.32), BLACK, Vector3(0.5, 0, 0)); mat(0.95); ball(Vector3(0.3, 0.1, 0.3), Vector3(0.24, 0.1, 0.14), Color(0.35, 0.3, 0.2))
		"sandbag": mat(1.0); ball(Vector3(0, 0.1, 0), Vector3(0.32, 0.12, 0.17), Color(0.36, 0.31, 0.21)); ball(Vector3(0.1, 0.26, 0.02), Vector3(0.3, 0.11, 0.16), Color(0.32, 0.28, 0.19), Vector3(0, 0.4, 0))
		"exit":  # wide enough for a sofa
			mat(0.9)
			for s in [-1.0, 1.0]:
				box(Vector3(1.12 * s, 0.98, 0), Vector3(0.2, 1.96, 0.3), WOOD.darkened(0.2)); box(Vector3(1.12 * s, 0.98, 0.16), Vector3(0.12, 1.9, 0.03), Color(0.72, 0.55, 0.16))
				for i in 7:
					ball(Vector3(1.12 * s, 0.25 + i * 0.27, 0.19), Vector3(0.045, 0.045, 0.045), Color(0.95, 0.9, 0.7) if (i * 3 + int(s)) % 4 else Color(0.12, 0.11, 0.1))
			box(Vector3(0, 2.05, 0), Vector3(2.5, 0.28, 0.34), WOOD.darkened(0.1)); box(Vector3(0, 2.05, 0.18), Vector3(2.3, 0.17, 0.03), Color(0.62, 0.16, 0.37))
			box(Vector3(0, 0.02, 0.2), Vector3(2.1, 0.03, 0.9), Color(0.1, 0.09, 0.08)); box(Vector3(0, 0.95, -0.3), Vector3(2.1, 1.9, 0.02), Color(0.03, 0.03, 0.03))
		"shutter":
			mat(0.5, 0.6)
			for i in 12:
				box(Vector3(0, 0.08 + i * 0.155, 0.02), Vector3(2.04, 0.145, 0.05), STEEL.darkened(0.25 + 0.06 * (i % 2)), Vector3(0.16, 0, 0))
			mat(0.9); box(Vector3(0, 0.95, 0.07), Vector3(1.3, 0.1, 0.02), Color(0.55, 0.1, 0.08), Vector3(0, 0, 0.35)); box(Vector3(0, 0.95, 0.075), Vector3(1.3, 0.1, 0.02), Color(0.55, 0.1, 0.08), Vector3(0, 0, -0.35))
		"gate":
			mat(0.95)
			for s in [-1.0, 1.0]:
				box(Vector3(0.6 * s, 0.75, 0), Vector3(0.1, 1.5, 0.14), WOOD)
			box(Vector3(0, 1.5, 0), Vector3(1.3, 0.12, 0.16), WOOD.lightened(0.05)); box(Vector3(0, 0.02, 0.1), Vector3(1.2, 0.03, 0.5), Color(0.1, 0.09, 0.08))
		"curtain":
			mat(1.0)
			for i in 9:
				cyl(Vector3(-0.5 + i * 0.125, 0.04, 0.03 * (i % 2)), Vector3(-0.5 + i * 0.125, 1.45, 0.03 * (i % 2)), 0.075, 0.07, Color(0.3, 0.045, 0.05).darkened(0.12 * (i % 3)))
		_: _more(n, v, skin)


## Three odds and ends per setting.
func _scenery(place: String, v: int) -> void:
	mat(0.9)
	match place + str(v):
		"arcade0", "arcade1", "arcade2":
			var c: Color = [Color(0.12, 0.42, 0.45), Color(0.58, 0.17, 0.36), Color(0.36, 0.23, 0.48)][v]
			box(Vector3(0, 0.55, 0), Vector3(0.72, 1.1, 0.7), c); box(Vector3(0, 1.4, -0.12), Vector3(0.72, 0.75, 0.46), c); box(Vector3(0, 1.88, 0), Vector3(0.72, 0.24, 0.6), Color(0.8, 0.62, 0.2))
			box(Vector3(0, 1.4, 0.12), Vector3(0.56, 0.5, 0.03), Color(0.03, 0.05, 0.05), Vector3(-0.2, 0, 0)); box(Vector3(0, 1.06, 0.3), Vector3(0.66, 0.06, 0.34), BLACK, Vector3(0.2, 0, 0))
			cyl(Vector3(-0.16, 1.07, 0.3), Vector3(-0.16, 1.2, 0.3), 0.012, 0.012, STEEL); ball(Vector3(-0.16, 1.22, 0.3), Vector3(0.04, 0.04, 0.04), Color(0.75, 0.1, 0.08))
		"kitchen0": mat(0.45, 0.1); box(Vector3(0, 0.95, 0), Vector3(0.85, 1.9, 0.72), Color(0.72, 0.62, 0.34)); box(Vector3(0, 1.3, 0.365), Vector3(0.82, 0.02, 0.01), BLACK); box(Vector3(-0.3, 1.5, 0.39), Vector3(0.04, 0.26, 0.05), STEEL); box(Vector3(-0.3, 0.95, 0.39), Vector3(0.04, 0.4, 0.05), STEEL)
		"kitchen1": mat(0.5, 0.2); box(Vector3(0, 0.46, 0), Vector3(0.9, 0.92, 0.7), Color(0.75, 0.73, 0.68)); box(Vector3(0, 0.42, 0.36), Vector3(0.66, 0.4, 0.02), BLACK); cyl(Vector3(-0.2, 0.93, 0), Vector3(-0.2, 1.2, 0), 0.2, 0.2, STEEL); cyl(Vector3(0.22, 0.93, 0.1), Vector3(0.22, 0.99, 0.1), 0.15, 0.19, BLACK)
		"kitchen2":
			for i in 5:
				cyl(Vector3(0.03 * sin(i * 2.0), i * 0.26, 0), Vector3(0.03 * sin(i * 2.0), 0.24 + i * 0.26, 0), 0.17, 0.17, [Color(0.55, 0.1, 0.08), Color(0.2, 0.36, 0.2), Color(0.7, 0.55, 0.2)][i % 3])
		"disco0", "disco1": box(Vector3(0, 0.85, 0), Vector3(0.95, 1.7, 0.6), Color(0.09, 0.08, 0.09)); cyl(Vector3(0, 0.55, 0.28), Vector3(0, 0.55, 0.33), 0.36, 0.33, Color(0.2, 0.19, 0.2)); ball(Vector3(0, 0.55, 0.3), Vector3(0.14, 0.14, 0.08), Color(0.6, 0.2, 0.42)); cyl(Vector3(0, 1.3, 0.28), Vector3(0, 1.3, 0.33), 0.2, 0.18, Color(0.2, 0.19, 0.2)); ball(Vector3(0, 1.3, 0.3), Vector3(0.08, 0.08, 0.06), Color(0.2, 0.55, 0.55))
		"disco2":
			cyl(Vector3(0, 0, 0), Vector3(0, 1.4, 0), 0.04, 0.04, STEEL); mat(0.15, 0.9); ball(Vector3(0, 1.75, 0), Vector3(0.42, 0.42, 0.42), Color(0.75, 0.75, 0.8))
			for i in 26:
				var d := Vector3(cos(i * 2.4) * sqrt(1.0 - pow(i / 13.0 - 1.0, 2.0)), i / 13.0 - 1.0, sin(i * 2.4) * sqrt(maxf(0.0, 1.0 - pow(i / 13.0 - 1.0, 2.0))))
				ball(Vector3(0, 1.75, 0) + d * 0.41, Vector3(0.05, 0.05, 0.05), [Color(0.9, 0.5, 0.75), Color(0.4, 0.85, 0.85), Color(0.95, 0.85, 0.5)][i % 3])
		"beach0", "beach2":
			for i in 7:
				limb(Vector3(0.012 * i * i, i * 0.32, 0), Vector3(0.012 * (i + 1) * (i + 1), 0.32 + i * 0.32, 0), 0.11 - i * 0.006, 0.09 - i * 0.006, Color(0.42, 0.29, 0.17).darkened(0.12 * (i % 2)))
			for i in 7:
				var d := Vector3(cos(i * 0.9), 0, sin(i * 0.9)); limb(Vector3(0.6, 2.28, 0), Vector3(0.6, 2.38, 0) + d * 0.5, 0.06, 0.1, Color(0.16, 0.38, 0.16)); limb(Vector3(0.6, 2.38, 0) + d * 0.5, Vector3(0.6, 1.95, 0) + d * 0.98, 0.1, 0.02, Color(0.13, 0.31, 0.14))
		"beach1": cyl(Vector3(0, 0, 0), Vector3(0, 1.7, 0), 0.03, 0.03, Color(0.8, 0.78, 0.7)); cyl(Vector3(0, 1.5, 0), Vector3(0, 1.85, 0), 0.95, 0.04, Color(0.72, 0.24, 0.45)); cyl(Vector3(0, 1.62, 0), Vector3(0, 1.72, 0), 0.66, 0.4, Color(0.82, 0.78, 0.66)); box(Vector3(0.4, 0.2, 0.4), Vector3(0.5, 0.05, 1.2), Color(0.16, 0.46, 0.5), Vector3(-0.2, 0, 0))
		"carpark0":  # Dazz's van
			box(Vector3(0, 0.95, -0.3), Vector3(1.2, 1.2, 2.0), Color(0.45, 0.4, 0.3)); box(Vector3(0, 0.6, 0.95), Vector3(1.2, 0.55, 0.6), Color(0.45, 0.4, 0.3)); mat(0.15); box(Vector3(0, 1.2, 0.71), Vector3(1.05, 0.5, 0.04), Color(0.05, 0.07, 0.08)); mat(0.9)
			for s in [-1.0, 1.0]:
				cyl(Vector3(0.52 * s, 0.26, 0.8), Vector3(0.66 * s, 0.26, 0.8), 0.26, 0.26, BLACK); cyl(Vector3(0.52 * s, 0.26, -0.9), Vector3(0.66 * s, 0.26, -0.9), 0.26, 0.26, BLACK); ball(Vector3(0.42 * s, 0.62, 1.25), Vector3(0.1, 0.1, 0.04), Color(0.9, 0.86, 0.7))
			box(Vector3(0.61, 1.1, -0.3), Vector3(0.02, 0.5, 1.3), Color(0.66, 0.23, 0.41))
		"carpark1", "carpark2":
			for x in [-0.4, 0.0, 0.4]:
				cyl(Vector3(x, 0.03, 0), Vector3(x, 0.7, 0), 0.16, 0.03, Color(0.8, 0.3, 0.08)); cyl(Vector3(x, 0.3, 0), Vector3(x, 0.42, 0), 0.115, 0.09, Color(0.85, 0.83, 0.78)); box(Vector3(x, 0.02, 0), Vector3(0.36, 0.04, 0.36), BLACK)
		"storm0", "storm2":
			cyl(Vector3(0, 0, 0), Vector3(0, 1.0, 0), 0.05, 0.05, BLACK); mat(0.4, 0.7); cyl(Vector3(0, 1.4, -0.08), Vector3(0, 1.4, 0.08), 0.62, 0.62, STEEL.darkened(0.3))
			for i in 5:
				box(Vector3(cos(i * 1.256) * 0.3, 1.4 + sin(i * 1.256) * 0.3, 0.1), Vector3(0.5, 0.18, 0.02), Color(0.7, 0.7, 0.66), Vector3(0.3, 0, i * 1.256))
		"storm1":
			cyl(Vector3(0, 0, 0), Vector3(0, 1.2, 0), 0.03, 0.03, BLACK)
			for i in 5:
				ball(Vector3(-0.4 + i * 0.2, 1.55 + 0.12 * sin(i * 1.9), 0), Vector3(0.24, 0.2, 0.14), Color(0.62, 0.64, 0.66))
			box(Vector3(0.05, 1.12, 0.05), Vector3(0.12, 0.42, 0.03), Color(0.85, 0.68, 0.16), Vector3(0, 0, -0.4)); box(Vector3(0.02, 0.82, 0.05), Vector3(0.1, 0.4, 0.03), Color(0.85, 0.68, 0.16), Vector3(0, 0, -0.4))
		"ice0", "ice2":
			ball(Vector3(0, 0.42, 0), Vector3(0.45, 0.42, 0.45), Color(0.85, 0.88, 0.92)); ball(Vector3(0, 1.02, 0), Vector3(0.33, 0.3, 0.33), Color(0.85, 0.88, 0.92)); ball(Vector3(0, 1.45, 0), Vector3(0.23, 0.22, 0.23), Color(0.88, 0.9, 0.94))
			cyl(Vector3(0, 1.45, 0.2), Vector3(0, 1.43, 0.5), 0.04, 0.008, Color(0.8, 0.36, 0.08)); cyl(Vector3(0, 1.62, 0), Vector3(0, 1.64, 0), 0.3, 0.3, BLACK); cyl(Vector3(0, 1.62, 0), Vector3(0, 1.94, 0), 0.19, 0.2, BLACK)
			for s in [-1.0, 1.0]:
				ball(Vector3(0.08 * s, 1.5, 0.2), Vector3(0.03, 0.03, 0.02), BLACK); limb(Vector3(0.3 * s, 1.05, 0), Vector3(0.75 * s, 1.35, 0.05), 0.025, 0.015, WOOD)
		"ice1": mat(0.2); cyl(Vector3(0, 0, 0), Vector3(0, 1.7, 0), 0.3, 0.02, Color(0.6, 0.76, 0.86)); cyl(Vector3(0.32, 0, 0.1), Vector3(0.4, 1.0, 0.1), 0.2, 0.02, Color(0.55, 0.72, 0.84)); cyl(Vector3(-0.32, 0, 0.05), Vector3(-0.42, 1.2, 0.05), 0.22, 0.02, Color(0.62, 0.78, 0.88))
		"moon0":
			mat(0.4, 0.3); cyl(Vector3(0, 0.45, 0), Vector3(0, 1.75, 0), 0.34, 0.3, Color(0.78, 0.77, 0.73)); cyl(Vector3(0, 1.75, 0), Vector3(0, 2.4, 0), 0.3, 0.02, Color(0.68, 0.2, 0.36)); cyl(Vector3(0, 0.25, 0), Vector3(0, 0.45, 0), 0.24, 0.16, BLACK); ball(Vector3(0, 1.4, 0.29), Vector3(0.13, 0.13, 0.05), Color(0.1, 0.3, 0.35))
			for i in 3:
				xf = Transform3D(Basis(Vector3.UP, i * TAU / 3.0), Vector3.ZERO); box(Vector3(0, 0.4, 0.44), Vector3(0.05, 0.8, 0.4), Color(0.68, 0.2, 0.36), Vector3(-0.35, 0, 0)); xf = Transform3D.IDENTITY
		"moon1": cyl(Vector3(0, 0, 0), Vector3(0, 1.9, 0), 0.025, 0.025, STEEL); box(Vector3(0.42, 1.62, 0), Vector3(0.8, 0.5, 0.02), Color(0.66, 0.23, 0.41)); box(Vector3(0.42, 1.62, 0.012), Vector3(0.8, 0.14, 0.02), Color(0.8, 0.78, 0.7))
		"moon2": ball(Vector3(0, 0.2, 0), Vector3(0.6, 0.34, 0.45), Color(0.4, 0.4, 0.42)); ball(Vector3(0.45, 0.12, 0.2), Vector3(0.3, 0.2, 0.28), Color(0.34, 0.34, 0.36))
		"graveyard0", "graveyard1":
			box(Vector3(0, 0.45, 0), Vector3(0.62, 0.9, 0.16), Color(0.36, 0.37, 0.36), Vector3(0.05, 0, 0.09 - 0.16 * v)); cyl(Vector3(0, 0.88, -0.08), Vector3(0, 0.88, 0.08), 0.31, 0.31, Color(0.36, 0.37, 0.36)); box(Vector3(0, 0.82, 0.1), Vector3(0.34, 0.05, 0.02), BLACK); box(Vector3(0, 0.66, 0.1), Vector3(0.4, 0.04, 0.02), BLACK); ball(Vector3(0, 0.04, 0.5), Vector3(0.4, 0.12, 0.6), Color(0.14, 0.1, 0.07))
		"graveyard2":
			limb(Vector3(0, 0, 0), Vector3(0.05, 1.2, 0), 0.13, 0.08, Color(0.13, 0.1, 0.08))
			for q in [[1.2, 0.6, 2.0], [1.0, -0.65, 1.75], [1.2, -0.25, 2.2], [0.75, 0.55, 1.2]]:
				limb(Vector3(0.05, q[0], 0), Vector3(q[1], q[2], 0.1), 0.06, 0.012, Color(0.13, 0.1, 0.08))
		"penthouse0", "penthouse2":
			mat(0.4); cyl(Vector3(0, 0, 0), Vector3(0, 0.5, 0), 0.2, 0.28, Color(0.6, 0.45, 0.16)); mat(1.0)
			for i in 8:
				limb(Vector3(0, 0.5, 0), Vector3(cos(i * 0.8) * 0.45, 1.25 + 0.2 * sin(i * 3.0), sin(i * 0.8) * 0.45), 0.03, 0.07, Color(0.14, 0.3, 0.16))
		"penthouse1": mat(0.6); cyl(Vector3(0, 0, 0), Vector3(0, 1.0, 0), 0.28, 0.24, Color(0.75, 0.73, 0.68)); cyl(Vector3(0, 1.0, 0), Vector3(0, 1.08, 0), 0.32, 0.32, Color(0.75, 0.73, 0.68)); cyl(Vector3(0, 1.08, 0), Vector3(0, 1.35, 0), 0.16, 0.1, Color(0.66, 0.23, 0.41)); ball(Vector3(0, 1.55, 0), Vector3(0.17, 0.22, 0.18), Color(0.66, 0.23, 0.41))


func _more(n: String, v: int, skin: Color) -> void:
	match n:
		"gun":
			var d := Color(0.13, 0.13, 0.14)
			mat(0.45, 0.6)
			match v:
				0: box(Vector3(0, 0, 0.12), Vector3(0.07, 0.09, 0.4), d); box(Vector3(0, -0.1, 0.0), Vector3(0.05, 0.14, 0.06), WOOD); cyl(Vector3(0.022, 0.015, 0.3), Vector3(0.022, 0.015, 0.55), 0.018, 0.018, STEEL.darkened(0.4)); cyl(Vector3(-0.022, 0.015, 0.3), Vector3(-0.022, 0.015, 0.55), 0.018, 0.018, STEEL.darkened(0.4)); mat(0.9); box(Vector3(0, 0, 0.2), Vector3(0.08, 0.1, 0.06), TAPE)
				1: cyl(Vector3(0, 0, 0), Vector3(0, 0, 0.5), 0.06, 0.16, Color(0.4, 0.28, 0.12)); cyl(Vector3(0, 0, 0.46), Vector3(0, 0, 0.5), 0.165, 0.17, d); cyl(Vector3(0, -0.12, -0.1), Vector3(0, -0.12, 0.25), 0.07, 0.07, Color(0.5, 0.1, 0.07))
				2: cyl(Vector3(0, 0, -0.1), Vector3(0, 0, 0.5), 0.13, 0.14, Color(0.26, 0.28, 0.22)); box(Vector3(0, 0.12, 0.05), Vector3(0.2, 0.05, 0.2), WOOD)
				3: box(Vector3(0, 0, 0.15), Vector3(0.2, 0.2, 0.55), WOOD); mat(0.9); box(Vector3(0, 0.0, 0.43), Vector3(0.16, 0.15, 0.02), BLACK); ball(Vector3(0, 0.13, 0.0), Vector3(0.07, 0.06, 0.1), Color(0.76, 0.62, 0.14))
				4: cyl(Vector3(0, 0, 0), Vector3(0, 0, 0.4), 0.03, 0.04, d); mat(0.3, 0.8); ball(Vector3(0, 0, 0.46), Vector3(0.08, 0.08, 0.09), STEEL); mat(0.7); box(Vector3(0, -0.12, -0.1), Vector3(0.2, 0.2, 0.25), Color(0.18, 0.17, 0.16))
				5: box(Vector3(0, 0, 0.05), Vector3(0.1, 0.1, 0.3), WOOD); mat(0.18); cyl(Vector3(0, 0.07, 0.25), Vector3(0, 0.09, 0.25), 0.2, 0.2, BLACK); mat(0.4, 0.6); cyl(Vector3(0, 0, 0.25), Vector3(0, 0.12, 0.25), 0.03, 0.03, STEEL)
				6: cyl(Vector3(0, 0, 0), Vector3(0, 0, 0.35), 0.05, 0.05, d); mat(0.15, 0.9); ball(Vector3(0, 0, 0.42), Vector3(0.13, 0.13, 0.13), Color(0.6, 0.62, 0.64))
				7: box(Vector3(0, 0, 0.1), Vector3(0.18, 0.18, 0.45), Color(0.3, 0.3, 0.28)); mat(0.9); box(Vector3(0, 0.1, 0.1), Vector3(0.14, 0.02, 0.2), Color(0.6, 0.45, 0.08)); mat(0.3); cyl(Vector3(0, 0, 0.3), Vector3(0, 0, 0.4), 0.1, 0.12, BLACK)
				8: mat(0.8); box(Vector3(0, 0, 0.12), Vector3(0.34, 0.34, 0.3), Color(0.12, 0.11, 0.11)); cyl(Vector3(0, 0, 0.26), Vector3(0, 0, 0.29), 0.14, 0.14, Color(0.3, 0.27, 0.22)); ball(Vector3(0, 0, 0.28), Vector3(0.05, 0.05, 0.03), BLACK)
				9: cyl(Vector3(0, 0, -0.1), Vector3(0, 0, 0.5), 0.17, 0.18, Color(0.36, 0.37, 0.38)); cyl(Vector3(0, 0, 0.44), Vector3(0, 0, 0.5), 0.195, 0.195, d)
				_:
					box(Vector3(0, 0, 0), Vector3(0.16, 0.2, 0.3), Color(0.3, 0.3, 0.28))
					for i in 6:
						var a := i * TAU / 6.0; cyl(Vector3(cos(a) * 0.055, sin(a) * 0.055, 0.12), Vector3(cos(a) * 0.055, sin(a) * 0.055, 0.6), 0.02, 0.02, STEEL.darkened(0.35))
		"potentate":
			_sofa(1.85, Color(0.36, 0.13, 0.14), false)
			mat(1.0); var bl := Color(0.46, 0.35, 0.2); ball(Vector3(0, 1.75, 0.05), Vector3(0.8, 1.05, 0.62), bl)
			for i in 16:
				ball(Vector3(randf_range(-0.6, 0.6), randf_range(1.1, 2.4), 0.5), Vector3(0.06, 0.05, 0.08), bl.darkened(0.5))
			mat(0.6); ball(Vector3(0, 2.15, 0.5), Vector3(0.24, 0.3, 0.2), SKINS[0]); ball(Vector3(0, 2.1, 0.72), Vector3(0.05, 0.06, 0.06), SKINS[0].darkened(0.1)); ball(Vector3(0, 1.98, 0.68), Vector3(0.11, 0.05, 0.05), Color(0.2, 0.03, 0.03))
			for s in [-1.0, 1.0]:
				ball(Vector3(0.095 * s, 2.2, 0.66), Vector3(0.05, 0.04, 0.04), Color(0.85, 0.82, 0.72)); ball(Vector3(0.095 * s, 2.2, 0.695), Vector3(0.024, 0.026, 0.02), Color(0.3, 0.05, 0.04)); box(Vector3(0.1 * s, 2.28, 0.68), Vector3(0.13, 0.035, 0.05), Color(0.2, 0.14, 0.08), Vector3(0, 0, 0.35 * s)); limb(Vector3(0.72 * s, 1.9, 0.1), Vector3(1.0 * s, 1.5, 0.55), 0.17, 0.13, SKINS[0]); ball(Vector3(1.0 * s, 1.48, 0.62), Vector3(0.14, 0.12, 0.16), SKINS[0])
				mat(0.95); limb(Vector3(0.3 * s, 1.1, 0.4), Vector3(0.36 * s, 1.0, 1.0), 0.22, 0.17, Color(0.42, 0.4, 0.37)); limb(Vector3(0.36 * s, 1.0, 1.0), Vector3(0.36 * s, 0.2, 1.05), 0.14, 0.1, SKINS[0]); box(Vector3(0.36 * s, 0.1, 1.18), Vector3(0.28, 0.18, 0.55), Color(0.5, 0.33, 0.35)); mat(0.6)
			mat(1.0)  # crown: a cereal box and optimism
			for i in 9:
				var a := i * TAU / 9.0; box(Vector3(cos(a) * 0.27, 2.62, 0.38 + sin(a) * 0.24), Vector3(0.2, 0.32 if i % 2 else 0.2, 0.02), Color(0.62, 0.48, 0.16), Vector3(0, -a + PI * 0.5, 0))
			mat(0.6); box(Vector3(1.02, 1.66, 0.8), Vector3(0.12, 0.08, 0.4), BLACK)
		"nailer":
			mat(1.0); box(Vector3(0, 0.75, 0), Vector3(0.42, 1.1, 1.3), Color(0.33, 0.12, 0.13)); cyl(Vector3(0, 1.3, -0.65), Vector3(0, 1.3, 0.65), 0.25, 0.25, Color(0.38, 0.14, 0.15)); mat(0.45, 0.6); cyl(Vector3(0, 1.3, 0.5), Vector3(0, 1.3, 1.0), 0.09, 0.07, STEEL.darkened(0.3)); box(Vector3(0, 1.45, 0.4), Vector3(0.2, 0.2, 0.4), Color(0.55, 0.42, 0.08)); mat(0.9); box(Vector3(0, 1.38, 0.3), Vector3(0.55, 0.08, 0.1), TAPE)
		"doppler":  # a parade float that did not survive the parade
			mat(0.9); box(Vector3(0, 0.42, 0), Vector3(1.9, 0.16, 1.2), WOOD)
			for s in [-1.0, 1.0]:
				for z in [-0.4, 0.4]:
					cyl(Vector3(0.7 * s, 0.17, z), Vector3(0.84 * s, 0.17, z), 0.17, 0.17, BLACK)
			mat(1.0); ball(Vector3(0, 1.75, 0), Vector3(0.85, 0.85, 0.7), Color(0.66, 0.46, 0.1))
			for i in 12:
				var a := i * TAU / 12.0; cyl(Vector3(cos(a) * 0.8, 1.75 + sin(a) * 0.8, -0.05), Vector3(cos(a) * 1.25, 1.75 + sin(a) * 1.25, -0.05), 0.17, 0.01, CARD.lerp(Color(0.62, 0.4, 0.08), 0.6))
			for i in 11:
				ball(Vector3(-0.95 + i * 0.19, 0.95 + 0.12 * sin(i * 2.1), 0.42 + 0.12 * cos(i * 1.7)), Vector3(0.27, 0.24, 0.24), Color(0.62, 0.62, 0.6))
			for s in [-1.0, 1.0]:
				mat(0.5); ball(Vector3(0.3 * s, 1.95, 0.6), Vector3(0.2, 0.2, 0.1), Color(0.82, 0.79, 0.7)); ball(Vector3(0.28 * s, 1.92, 0.69), Vector3(0.08, 0.09, 0.05), BLACK); mat(1.0); box(Vector3(0.3 * s, 2.2, 0.62), Vector3(0.42, 0.08, 0.1), Color(0.2, 0.13, 0.05), Vector3(0, 0, 0.35 * s)); mat(0.35, 0.7); cyl(Vector3(0.95 * s, 0.5, -0.3), Vector3(0.95 * s, 2.5, -0.3), 0.03, 0.03, STEEL.darkened(0.3)); cyl(Vector3(-0.95, 1.4 + 0.5 * s, -0.3), Vector3(0.95, 1.4 + 0.5 * s, -0.3), 0.025, 0.025, STEEL.darkened(0.3))
			mat(1.0); ball(Vector3(0, 1.5, 0.62), Vector3(0.34, 0.16, 0.12), Color(0.14, 0.02, 0.02))
			for i in 6:
				box(Vector3(-0.22 + i * 0.09, 1.6, 0.72), Vector3(0.07, 0.09, 0.03), Color(0.8, 0.74, 0.55))
			box(Vector3(0, 2.62, 0), Vector3(1.0, 0.07, 0.7), Color(0.13, 0.16, 0.26)); box(Vector3(0, 2.84, -0.05), Vector3(0.66, 0.4, 0.5), Color(0.13, 0.16, 0.26)); box(Vector3(0.6, 1.4, 0.55), Vector3(0.5, 0.09, 0.02), TAPE, Vector3(0, 0, 0.6))
		"table":
			mat(0.35); box(Vector3(0, 0.75, 0), Vector3(9.6, 0.1, 1.0), Color(0.17, 0.075, 0.04)); mat(0.7); box(Vector3(0, 0.38, 0.35), Vector3(9.4, 0.7, 0.05), Color(0.13, 0.055, 0.03)); mat(1.0)
			for i in 26:
				box(Vector3(randf_range(-4.6, 4.6), 0.81, randf_range(-0.35, 0.35)), Vector3(0.22, 0.01, 0.3), Color(0.8, 0.78, 0.7), Vector3(0, randf() * 3.0, 0))
			for i in 9:
				mat(0.5); cyl(Vector3(randf_range(-4.5, 4.5), 0.8, 0.2), Vector3(randf_range(-4.5, 4.5) * 0.0 + randf_range(-4.5, 4.5), 0.8, 0.2) + Vector3(0, 0.001, 0), 0.01, 0.01, BLACK)
		"suit":  # a papier-mache executive, the size of a wardrobe
			var sk: Color = [Color(0.55, 0.6, 0.46), Color(0.66, 0.4, 0.33), Color(0.5, 0.46, 0.58)][v]
			var hr: Color = [Color(0.12, 0.12, 0.13), Color(0.55, 0.54, 0.52), Color(0.25, 0.13, 0.07)][v]
			mat(1.0); ball(Vector3(0, 0.95, 0), Vector3(0.5, 0.62, 0.52), sk); ball(Vector3(0, 0.62, 0.12), Vector3(0.44, 0.34, 0.42), sk); ball(Vector3(0, 0.92, 0.52), Vector3(0.1, 0.15, 0.13), sk.darkened(0.15)); ball(Vector3(0, 1.25, -0.08), Vector3(0.53, 0.42, 0.52), hr); box(Vector3(0, 0.6, 0.47), Vector3(0.5, 0.15, 0.12), Color(0.13, 0.02, 0.02))
			for i in 7:
				box(Vector3(-0.21 + i * 0.07, 0.65, 0.53), Vector3(0.058, 0.07, 0.03), Color(0.8, 0.74, 0.55)); box(Vector3(-0.21 + i * 0.07, 0.55, 0.53), Vector3(0.058, 0.06, 0.03), Color(0.74, 0.68, 0.5))
			for s in [-1.0, 1.0]:
				mat(0.4); ball(Vector3(0.19 * s, 1.03, 0.42), Vector3(0.12, 0.1, 0.09), Color(0.82, 0.79, 0.7)); ball(Vector3(0.18 * s, 1.02, 0.5), Vector3(0.045, 0.055, 0.03), Color(0.25, 0.04, 0.03)); mat(1.0); box(Vector3(0.2 * s, 1.17, 0.47), Vector3(0.24, 0.05, 0.08), hr, Vector3(0, 0, 0.4 * s)); ball(Vector3(0.5 * s, 0.93, 0), Vector3(0.07, 0.15, 0.11), sk.darkened(0.1))
			box(Vector3(0.28, 1.3, 0.35), Vector3(0.36, 0.07, 0.02), TAPE, Vector3(-0.5, 0.4, 0.5))
			if v == 1:
				cyl(Vector3(0.12, 0.58, 0.55), Vector3(0.3, 0.55, 0.85), 0.045, 0.05, Color(0.2, 0.11, 0.05))
		"duct": mat(0.4, 0.7); tint = 1.0; ball(Vector3.ZERO, Vector3(0.2, 0.11, 0.2), Color(0.7, 0.7, 0.7))
		"dazz":  # a man who has been on television since he was nineteen, and tans accordingly
			var pink := Color(0.70, 0.25, 0.44)
			human({"skin": TAN, "top": pink, "fore": pink, "leg": Color(0.72, 0.69, 0.62), "bulk": 1.12, "belly": 0.025, "no_head": true, "hand": TAN, "shoe": Color(0.85, 0.83, 0.78)})
			on(0); mat(0.5, 0.1); cyl(Vector3(0, 0.76, -0.01), Vector3(0, 1.1, -0.01), 0.225, 0.2, pink)
			mat(0.8); loft([[Vector3(0, 1.1, 0.075), 0.03, 0.05], [Vector3(0, 1.3, 0.09), 0.062, 0.055], [Vector3(0, 1.44, 0.05), 0.072, 0.05], [Vector3(0, 1.5, 0.02), 0.06, 0.05]], Color(0.86, 0.85, 0.80), 16)
			mat(0.4); limb(Vector3(0, 1.455, 0.103), Vector3(0, 1.435, 0.11), 0.017, 0.013, Color(0.12, 0.44, 0.47)); limb(Vector3(0, 1.43, 0.108), Vector3(0, 1.14, 0.142), 0.011, 0.019, Color(0.14, 0.5, 0.52))
			for s in [-1.0, 1.0]:
				mat(0.5, 0.1); ball(Vector3(0.2 * s, 1.418, -0.005), Vector3(0.105, 0.052, 0.082), pink)  # shoulder pads
				mat(0.28, 0.15); box(Vector3(0.078 * s, 1.31, 0.128), Vector3(0.046, 0.29, 0.012), pink.darkened(0.25), Vector3(-0.1, 0.3 * s, 0.2 * s))  # satin lapels
				mat(0.8); box(Vector3(0.04 * s, 1.478, 0.082), Vector3(0.055, 0.03, 0.016), Color(0.88, 0.87, 0.82), Vector3(-0.3, 0.3 * s, -0.5 * s))
			box(Vector3(0.12, 1.34, 0.135), Vector3(0.05, 0.03, 0.02), Color(0.14, 0.5, 0.52), Vector3(0, 0.3, 0.1))  # pocket square
			on(4, 1.0); mat(0.25, 0.8); cyl(Vector3(0.28, 0.885, 0.012), Vector3(0.28, 0.915, 0.012), 0.043, 0.043, Color(0.78, 0.6, 0.2))
			on(5)
			xf = dazz_head()
			mat(0.5)
			loft([[Vector3(0, 1.525, 0.05), 0.02, 0.016], [Vector3(0, 1.54, 0.044), 0.05, 0.046], [Vector3(0, 1.58, 0.024), 0.071, 0.077], [Vector3(0, 1.64, 0.01), 0.08, 0.094], [Vector3(0, 1.69, 0.004), 0.081, 0.1], [Vector3(0, 1.745, -0.004), 0.076, 0.094], [Vector3(0, 1.785, -0.01), 0.05, 0.062], [Vector3(0, 1.797, -0.012), 0.004, 0.004]], TAN, 26)
			for s in [-1.0, 1.0]:
				ball(Vector3(0.084 * s, 1.655, -0.004), Vector3(0.01, 0.027, 0.018), TAN.darkened(0.1), Vector3(0, 0.35 * s, 0))
			# the hair: swept straight back, and it has not moved in years
			var h := Color(0.12, 0.07, 0.045)
			mat(0.34)
			loft([[Vector3(0, 1.57, -0.07), 0.05, 0.03], [Vector3(0, 1.62, -0.058), 0.077, 0.056], [Vector3(0, 1.69, -0.036), 0.0885, 0.086], [Vector3(0, 1.74, -0.026), 0.0885, 0.094], [Vector3(0, 1.785, -0.026), 0.076, 0.088], [Vector3(0, 1.812, -0.032), 0.05, 0.064], [Vector3(0, 1.824, -0.036), 0.004, 0.004]], h, 28)
			ball(Vector3(0, 1.777, 0.034), Vector3(0.066, 0.034, 0.05), h, Vector3(-0.35, 0, 0))  # the front, lifted
			ball(Vector3(0.012, 1.795, -0.004), Vector3(0.062, 0.036, 0.07), h, Vector3(-0.12, 0, 0))
			for q in 9:  # comb marks
				var x := (q - 4) * 0.0135
				var y := sqrt(1.0 - pow((q - 4) / 5.2, 2.0))
				limb(Vector3(x * 1.02, 1.783 + 0.026 * y, 0.036), Vector3(x * 1.1, 1.78 + 0.038 * y, -0.03), 0.006, 0.005, h.lightened(0.05))
			for s in [-1.0, 1.0]:
				ball(Vector3(0.0785 * s, 1.672, 0.022), Vector3(0.007, 0.036, 0.013), h)
			xf = Transform3D.IDENTITY
		"extra":  # hired by the hour. In the same order as CAST in voice/make.py
			var hc: Color = [Color(0.46, 0.36, 0.28), Color(0.2, 0.13, 0.08), Color(0.72, 0.71, 0.68), Color(0.62, 0.42, 0.16)][v]
			human({"skin": [SKINS[0], SKINS[1], SKINS[3], SKINS[2]][v], "top": [Color(0.66, 0.5, 0.2), Color(0.36, 0.24, 0.17), Color(0.36, 0.41, 0.38), Color(0.16, 0.5, 0.52)][v], "hair": hc, "belly": [0.03, 0.07, 0.05, 0.0][v], "bulk": [0.98, 1.1, 1.0, 0.92][v], "bald": v == 1})
			on(5); mat(1.0)
			match v:
				0:  # a perm
					for i in 18:
						var a := i * 2.4
						ball(Vector3(cos(a) * 0.105, 1.6 + i * 0.013, sin(a) * 0.08 - 0.05), Vector3(0.052, 0.05, 0.052), hc.lightened(0.04 * (i % 3)))
				1:  # what is left, and spectacles
					for s in [-1.0, 1.0]:
						ball(Vector3(0.082 * s, 1.68, -0.03), Vector3(0.016, 0.04, 0.05), hc)
						mat(0.3); cyl(Vector3(0.033 * s, 1.676, 0.103), Vector3(0.033 * s, 1.676, 0.108), 0.027, 0.027, Color(0.06, 0.05, 0.05)); cyl(Vector3(0.033 * s, 1.676, 0.107), Vector3(0.033 * s, 1.676, 0.111), 0.021, 0.021, Color(0.62, 0.68, 0.66)); mat(1.0)
					ball(Vector3(0, 1.618, 0.098), Vector3(0.036, 0.009, 0.014), hc)
				2:  # a flat cap
					cyl(Vector3(0, 1.745, -0.005), Vector3(0, 1.79, -0.01), 0.108, 0.09, Color(0.33, 0.3, 0.24)); ball(Vector3(0, 1.752, 0.09), Vector3(0.075, 0.012, 0.055), Color(0.28, 0.25, 0.2))
				3:  # hairspray
					ball(Vector3(0, 1.8, -0.03), Vector3(0.125, 0.075, 0.1), hc)
					for s in [-1.0, 1.0]:
						ball(Vector3(0.1 * s, 1.66, -0.04), Vector3(0.05, 0.13, 0.06), hc); ball(Vector3(0.108 * s, 1.6, 0.0), Vector3(0.016, 0.022, 0.016), Color(0.8, 0.25, 0.5))
		"nose":
			on(0); mat(0.5)
			loft([[Vector3(0, 1.622, 0.1), 0.006, 0.006], [Vector3(0, 1.632, 0.108), 0.0165, 0.017], [Vector3(0, 1.66, 0.103), 0.0105, 0.014], [Vector3(0, 1.69, 0.096), 0.008, 0.01]], TAN.darkened(0.03), 12)
		"foamhand":
			mat(1.0); var f := Color(0.82, 0.79, 0.7); ball(Vector3(0, 0, 0), Vector3(0.4, 0.42, 0.2), f)
			for i in 4:
				limb(Vector3(-0.27 + i * 0.18, 0.25, 0), Vector3((-0.27 + i * 0.18) * 1.35, 0.78 - absf(i - 1.4) * 0.07, 0.03), 0.105, 0.09, f)
			limb(Vector3(0.32, -0.05, 0), Vector3(0.62, 0.28, 0.04), 0.115, 0.095, f); cyl(Vector3(0, -0.5, 0), Vector3(0, -0.33, 0), 0.32, 0.3, Color(0.66, 0.23, 0.41)); box(Vector3(-0.1, 0.05, 0.19), Vector3(0.4, 0.08, 0.03), TAPE, Vector3(0, 0, 0.4)); mat(0.3, 0.7); cyl(Vector3(0, 0, -0.05), Vector3(0, 6, -0.05), 0.012, 0.012, BLACK)
		"foamfist":
			mat(1.0); var f := Color(0.82, 0.79, 0.7); ball(Vector3(0, 0, 0), Vector3(0.44, 0.38, 0.4), f)
			for i in 4:
				limb(Vector3(-0.3 + i * 0.2, 0.05, 0.34), Vector3(-0.3 + i * 0.2, -0.24, 0.36), 0.11, 0.1, f)
			limb(Vector3(0.4, 0.05, 0.1), Vector3(0.2, 0.0, 0.46), 0.11, 0.1, f); cyl(Vector3(0, 0.26, -0.1), Vector3(0, 0.5, -0.15), 0.32, 0.34, Color(0.66, 0.23, 0.41))
