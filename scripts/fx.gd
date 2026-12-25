extends Node2D
## Explosions, sparks, confetti, shockwaves, comic-book words, decals and screen abuse.

const MAXP := 7000
const WOODS: Array[Color] = [Color(0.36, 0.25, 0.14), Color(0.2, 0.14, 0.09), Color(0.42, 0.33, 0.22), Color(0.12, 0.11, 0.1), Color(0.3, 0.29, 0.27)]

var now := 0.0
var trauma := 0.0
var freeze := 0.0
var flash_col := Color(1, 1, 1, 0)
var rings: Array = []
var floats: Array = []
var glows: Array = []
var waves: Array = []
var _mm: Array[MultiMesh] = []
var _mat: Array[ShaderMaterial] = []
var _head := [0, 0]
var _top: Node2D
var _vp: SubViewport
var _dec: Node2D
var decal_tex: Texture2D


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(G.WORLD)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_dec = preload("res://scripts/decals.gd").new()
	_vp.add_child(_dec)
	decal_tex = _vp.get_texture()
	for i in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = QuadMesh.new()
		mm.instance_count = MAXP
		mm.custom_aabb = AABB(Vector3(-4000, -4000, -1), Vector3(12000, 10000, 2))
		for j in MAXP:
			mm.set_instance_custom_data(j, Color(0, 0, 1, 0))
		var mi := MultiMeshInstance2D.new()
		mi.multimesh = mm
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/particles_mix.gdshader" if i == 0 else "res://shaders/particles_add.gdshader")
		mi.material = m
		add_child(mi)
		_mm.append(mm)
		_mat.append(m)
	_top = Node2D.new()
	_top.draw.connect(_draw_top)
	add_child(_top)


func clear_stage() -> void:
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_dec.queue.clear()
	_dec.queue_redraw()


func stamp(type: int, p: Vector2, r: float, col := Color.WHITE) -> void:
	if _dec.queue.size() < 60:
		_dec.queue.append([type, p, r, col])


func update(dt: float, raw: float) -> void:
	now += dt
	for m in _mat:
		m.set_shader_parameter("now", now)
	if not _dec.queue.is_empty():
		_dec.queue_redraw()
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	trauma = maxf(0.0, trauma - raw * 2.4)
	flash_col.a = maxf(0.0, flash_col.a - raw * 3.5)
	for arr in [rings, floats, glows, waves]:
		for i in range(arr.size() - 1, -1, -1):
			arr[i][0] += dt
			if arr[i][0] >= arr[i][1]:
				arr.remove_at(i)
	_top.queue_redraw()


# layer 0 = normal blend, 1 = additive. kinds: 0 spark 1 fire 2 confetti 3 smoke 4 chunk
func emit(layer: int, kind: float, p: Vector2, v: Vector2, col: Color, size: float, life: float, drag := 2.0, grav := 0.0) -> void:
	var i: int = _head[layer]
	_head[layer] = (i + 1) % MAXP
	var mm := _mm[layer]
	mm.set_instance_transform_2d(i, Transform2D(v, Vector2(grav, kind), p))
	mm.set_instance_color(i, col)
	mm.set_instance_custom_data(i, Color(now, life, drag, size))


func sparks(p: Vector2, n: int, col: Color, speed := 500.0, size := 5.0, life := 0.5, dir := Vector2.ZERO, spread := PI) -> void:
	var a0 := dir.angle()
	for i in n:
		var a := randf() * TAU if dir == Vector2.ZERO else a0 + randf_range(-spread, spread)
		emit(1, 0.0, p, Vector2.from_angle(a) * speed * randf_range(0.25, 1.0), G.hot(col, 1.5), size * randf_range(0.6, 1.3), life * randf_range(0.5, 1.2), 3.0)


## Torn-up call sheets, thrown by hand.
func confetti(p: Vector2, n: int, speed := 500.0, life := 2.2) -> void:
	for i in int(n * 0.55):
		emit(0, 2.0, p, Vector2.from_angle(randf() * TAU) * speed * randf(), (G.PAPER if randf() < 0.6 else G.party(randi())).darkened(randf() * 0.4), randf_range(4, 8), life * randf_range(0.6, 1.2), 2.6, 90.0)


func gibs(p: Vector2, n: int, col: Color, dir := Vector2.ZERO, speed := 380.0) -> void:
	for i in n:
		emit(0, 4.0, p, Vector2.from_angle(randf() * TAU) * speed * randf() + dir * speed * 0.7, col.darkened(randf() * 0.45), randf_range(2, 7), randf_range(0.4, 0.9), 3.2, 420.0)


func smoke(p: Vector2, n: int, size := 40.0, col := Color(0.17, 0.155, 0.14, 0.42)) -> void:
	for i in n:
		emit(0, 3.0, p + Vector2.from_angle(randf() * TAU) * size * 0.4, Vector2.from_angle(randf() * TAU) * randf_range(10, 90), col, size * randf_range(0.6, 1.3), randf_range(0.7, 1.6), 1.5, -50.0)


func ring(p: Vector2, r1: float, col: Color, dur := 0.35, w := 14.0) -> void:
	# just disturbed dust, whatever colour was asked for
	rings.append([0.0, dur, p, r1, Color(0.7, 0.66, 0.58, 0.22 * minf(1.0, col.a)), minf(w, 9.0)])


func glow(p: Vector2, r: float, col: Color, dur := 0.18) -> void:
	emit(1, 0.0, p, Vector2(0.02, 0), Color(1.0, 0.72, 0.4, 0.35), r * 0.7, dur, 1.0)


func say(p: Vector2, s: String, size := 30, col := G.GOLD, dur := 0.8) -> void:
	if floats.size() > 70:
		floats.pop_front()
	floats.append([0.0, dur, p, s, size, col.lerp(G.PAPER, 0.5).darkened(0.08), randf_range(-0.14, 0.14)])


func shake(a: float) -> void:
	trauma = minf(0.85, trauma + a * 0.4)


func flash(col: Color, a := 0.5) -> void:
	if G.settings.flash:
		flash_col = Color(col.lerp(Color(0.8, 0.74, 0.62), 0.6), maxf(flash_col.a, a * 0.35))


func wave(p: Vector2, strength := 26.0, speed := 1400.0, dur := 0.5) -> void:
	if waves.size() < 8:
		waves.append([0.0, dur, p, minf(5.0, strength * 0.16), speed])


## Pyrotechnics by the lowest bidder. Colour is accepted for old times' sake and ignored.
func boom(p: Vector2, r: float, _col := G.ORANGE, quiet := false) -> void:
	var s := r / 100.0
	if G.stage:
		G.stage.flash(p, 5.0 + 7.0 * s, 2.6 + 2.6 * s, Color(1.0, 0.6, 0.27), 0.16 + 0.1 * s)
	smoke(p, int(5 + 6 * s), r * 0.62)
	for i in int(8 + 9 * s):
		var d := Vector2.from_angle(randf() * TAU)
		emit(0, 1.0, p + d * r * 0.3 * randf(), d * r * randf_range(0.6, 4.2) + Vector2(0, -r * 0.8), Color(1, 1, 1, 1), r * randf_range(0.34, 0.75), randf_range(0.25, 0.65), 5.0, -160.0)
		if i % 6 == 0:
			emit(1, 1.0, p + d * r * 0.2 * randf(), d * r * randf(), Color(1.0, 0.85, 0.7, 0.55), r * randf_range(0.4, 0.7), randf_range(0.12, 0.22), 5.0)
	for i in int(7 + 13 * s):  # bits of set
		emit(0, 4.0, p, Vector2.from_angle(randf() * TAU) * randf_range(120, 460 + 420 * s), WOODS.pick_random(), randf_range(3, 8 + 4 * s), randf_range(0.5, 1.3), 2.4, 520.0)
	sparks(p, int(8 + 12 * s), Color(1.0, 0.7, 0.35), 520.0 + 420.0 * s, 2.5 + s, 0.6)
	stamp(0, p, r * 0.8)
	shake(0.1 + 0.16 * s)
	if s > 1.8:
		wave(p, 10.0 + 8.0 * s, 1200.0, 0.35)
	if not quiet:
		Sfx.play("boom1" if s < 1.0 else ("boom2" if s < 2.2 else "boom3"), -5.0 if s < 1.0 else -2.0, 1.0, 0.18)


func _draw_top() -> void:
	for r in rings:
		var k: float = r[0] / r[1]
		var e := 1.0 - pow(1.0 - k, 3.0)
		var c: Color = r[4]
		c.a *= 1.0 - k
		var rad: float = maxf(2.0, r[3] * e)
		_top.draw_arc(r[2], rad, 0, TAU, clampi(int(rad * 0.4), 16, 90), c, r[5] * (1.0 - k) + 1.0)
	for f in floats:
		var k: float = f[0] / f[1]
		var pop := 1.0 + 0.35 * pow(maxf(0.0, 1.0 - k * 5.0), 2.0)
		var c: Color = f[5]
		c.a = clampf((1.0 - k) * 3.0, 0.0, 1.0)
		_top.draw_set_transform(f[2] + Vector2(0, -46.0 * k), f[6], Vector2.ONE * pop / G.zoom)
		G.text(_top, Vector2(2, 2), f[3], int(f[4] * 0.82), Color(0, 0, 0, c.a * 0.8), 1, 0)
		G.text(_top, Vector2.ZERO, f[3], int(f[4] * 0.82), c, 1, 5)
	_top.draw_set_transform(Vector2.ZERO)
