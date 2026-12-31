extends Node3D
## The physical studio. Mirrors the 2D simulation with 3D actors under a tracking orthographic camera.
## The camera is tilted, so ground depth is stretched by 1/SQ: a simulation pixel is always a screen pixel.

const Rooms = preload("res://scripts/rooms.gd")
const Kit = preload("res://scripts/kit.gd")
const E = preload("res://scripts/enemy.gd")
const SQ := 0.788   # cos(38 deg): ground depth on screen
const SN := 0.616   # sin(38 deg): height on screen
const WARM := [8.5, 5.5, 4.0, 5.0]
var gain := 1.0        # the simpler renderer comes out far darker for the same lamps...
var gain_warm := 1.0   # ...and yellower
const FEET := 36.0  # actors stand this far below their simulation centre
const ADS := ["YOU WON!", "CLICK ME", "HOT DEALS", "FREE??", "1 WEIRD\nTRICK", "UPDATE\nNOW"]

class Rec:
	var node: MeshInstance3D
	var key := ""
	var mark := 0
	var ph := 0.0
	var last := Vector2.INF
	var yaw := 0.0
	var kids := {}
	var seed_ := randf()

class Body:
	var rec: Rec
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var h := 0.0
	var vh := 0.0
	var t := 0.0
	var yaw := 0.0
	var sc := 1.0
	var spin := 0.0
	var landed := false
	var dir := -1.0

var pal := {}
var party := 0.0
var t := 0.0
var cam: Camera3D
var env: Environment
var mat: ShaderMaterial
var clear_mat: StandardMaterial3D
var makeup: ShaderMaterial
var ply: ShaderMaterial
var floor_mat: ShaderMaterial
var marks_vp: SubViewport
var marks: Node2D
var host_vp: SubViewport
var _host: MeshInstance3D
var _host_face: MeshInstance3D
var _key: DirectionalLight3D
var _warm: Array[SpotLight3D] = []
var _beacon: SpotLight3D
var _follow: SpotLight3D
var _torch: Array[SpotLight3D] = []
var _flashes: Array = []
var _live := {}
var _mark := 0
var _bodies: Array = []
var _set: Node3D
var _gates: Array = []
var _doors: Array = []
var _aud: Array[ShaderMaterial] = []
var _applause: Array[Label3D] = []
var crowd_vp: SubViewport
var _extras: Array = []   # [body, mouth]
var _sign: Label3D
var _boards: Array = []   # placards: [node, tilt]
var _mood := 0.0
var _murmur := 0.0
var _talk := 0.0       # how open his mouth is
var _speaking := 0.0
var _loudest := -30.0
var _gest: Vector4 = GESTURES[0]
var _gest_to: Vector4 = GESTURES[0]
var _gest_t := 0.0
var _turn := 0.0
var _turn_to := 0.0
var _lean := 0.0
var _blink := 2.0
var _paint := {}
var _flick := 1.0
var _flick_t := 3.0
var hand_font: Font


func _ready() -> void:
	G.stage = self
	hand_font = G.font_hand
	if G.lite:
		gain = 3.5
		gain_warm = 2.2
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/puppet.gdshader")
	ply = ShaderMaterial.new()
	ply.shader = load("res://shaders/ply.gdshader")
	clear_mat = StandardMaterial3D.new()
	clear_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear_mat.albedo_color = Color(0.75, 0.85, 0.88, 0.2)
	clear_mat.roughness = 0.08
	clear_mat.metallic_specular = 0.9
	makeup = mat.duplicate()  # he has it done; nobody else does
	makeup.set_shader_parameter("clean", 0.85)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 10.8
	cam.near = 1.0
	cam.far = 70.0
	cam.position = Vector3(0, SQ, SN) * 32.0
	cam.rotation_degrees = Vector3(-52.0, 0, 0)
	add_child(cam)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.012, 0.014)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.72, 0.72)
	env.ambient_light_energy = 0.32 * gain
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 0.7
	env.ssao_intensity = 2.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.86
	env.adjustment_contrast = 1.07
	cam.environment = env

	# one bank of tired fluorescents, two tungsten lamps somebody forgot to return
	_key = DirectionalLight3D.new()
	_key.rotation_degrees = Vector3(-58, -34, 0)
	_key.light_color = Color(0.84, 0.95, 0.88)
	_key.light_energy = 1.0
	_key.shadow_enabled = true
	_key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key.directional_shadow_max_distance = 60.0
	_key.shadow_blur = 1.6
	add_child(_key)
	for i in 4:
		var s := SpotLight3D.new()
		s.position = Vector3([-17.2, 17.4, -5.0, 7.0][i], 6.6, [-9.6, -7.4, 10.5, -11.0][i])
		s.light_color = Color(1.0, 0.68, 0.36)
		s.light_energy = WARM[i]
		s.spot_range = 22.0
		s.spot_angle = 42.0
		s.spot_attenuation = 0.8
		s.shadow_enabled = true
		add_child(s)
		s.look_at(Vector3([-7.0, 8.0, -4.0, 3.0][i], 0, [0.5, 1.5, 1.0, -2.0][i]))
		_warm.append(s)
	_beacon = _spot(Color(1.0, 0.08, 0.04), 24.0, 38.0)
	_beacon.position = Vector3(0, 7.5, 0)
	_follow = _spot(Color(1.0, 0.93, 0.78), 75.0, rad_to_deg(atan(G.show.SPOT_R * 1.06 / 1100.0)))
	for i in 2:
		_torch.append(_spot(Color(1.0, 0.95, 0.82), 14.0, 36.0))
	for i in 7:
		var o := OmniLight3D.new()
		o.visible = false
		o.shadow_enabled = i < 2
		add_child(o)
		_flashes.append([o, 0.0, 1.0, 0.0])

	marks_vp = SubViewport.new()
	marks_vp.size = Vector2i(1920, 1080)
	marks_vp.transparent_bg = true
	marks_vp.disable_3d = true
	marks_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(marks_vp)
	marks = Node2D.new()
	marks_vp.add_child(marks)
	marks.draw.connect(func(): G.world.draw_marks(marks))
	marks_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR

	floor_mat = ShaderMaterial.new()
	floor_mat.shader = load("res://shaders/set_floor.gdshader")
	floor_mat.set_shader_parameter("decals", G.fx.decal_tex)
	floor_mat.set_shader_parameter("marks", marks_vp.get_texture())
	floor_mat.set_shader_parameter("squash", SQ)
	floor_mat.set_shader_parameter("world", G.WORLD)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(56, 44)
	fl.mesh = pm
	fl.material_override = floor_mat
	add_child(fl)
	_set = Node3D.new()
	add_child(_set)
	_build_host()
	_build_rows()
	set_look(Rooms.ACTS[0])


func _exit_tree() -> void:
	clear_actors()
	Kit._cache.clear()
	Kit._prim.clear()


func _spot(c: Color, energy: float, angle: float) -> SpotLight3D:
	var s := SpotLight3D.new()
	s.light_color = c
	s.light_energy = energy * gain
	s.spot_range = 16.0
	s.spot_angle = angle
	s.shadow_enabled = true
	s.visible = false
	add_child(s)
	return s


## Dazz gets his own tiny studio for the picture-in-picture monitor.
func _build_host() -> void:
	host_vp = SubViewport.new()
	host_vp.size = Vector2i(720, 576)
	host_vp.own_world_3d = true
	host_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(host_vp)
	var c := Camera3D.new()
	c.position = Vector3(0.0, 1.69, 1.75)
	c.fov = 23.5
	var e := env.duplicate()
	e.background_color = Color(0.05, 0.06, 0.06)
	e.ssao_enabled = false
	c.environment = e
	host_vp.add_child(c)
	var l := SpotLight3D.new()
	l.position = Vector3(-1.3, 2.7, 1.9)
	l.light_color = Color(1.0, 0.8, 0.55)
	l.light_energy = 7.0 * gain_warm
	host_vp.add_child(l)
	l.look_at_from_position(l.position, Vector3(0, 1.5, 0))
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(5, 4, 0.1)
	wall.mesh = bm
	wall.position = Vector3(0, 1.5, -1.1)
	var teal := StandardMaterial3D.new()
	teal.albedo_color = Color(0.09, 0.27, 0.30)
	teal.roughness = 0.95
	wall.material_override = teal
	host_vp.add_child(wall)
	# the backdrop: somebody had seen a picture of Milan
	for q in [[-0.62, 2.12, 0, 0.3, 0.75, 0.24, 0.45], [0.66, 1.98, 1, 0.22, 0.86, 0.80, 0.68], [-0.74, 1.42, 2, 0.5, 0.80, 0.62, 0.18], [0.6, 1.36, 0, 0.26, 0.42, 0.28, 0.58], [0.2, 2.2, 2, -0.6, 0.80, 0.62, 0.18], [0.82, 1.66, 2, 0.9, 0.75, 0.24, 0.45], [-0.36, 1.74, 1, 0.11, 0.86, 0.80, 0.68]]:
		var sh := MeshInstance3D.new()
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(q[4], q[5], q[6])
		sm.roughness = 0.9
		sh.material_override = sm
		sh.position = Vector3(q[0], q[1], -1.03)
		if q[2] == 2:
			var bx := BoxMesh.new()
			bx.size = Vector3(0.42, 0.055, 0.02)
			sh.mesh = bx
			sh.rotation.z = q[3]
		else:
			var cy := CylinderMesh.new()
			cy.top_radius = q[3] * 0.6
			cy.bottom_radius = q[3] * 0.6
			cy.height = 0.02
			cy.radial_segments = 3 if q[2] == 0 else 32
			sh.mesh = cy
			sh.rotation.x = PI * 0.5
		host_vp.add_child(sh)
	_host = _inst("dazz", host_vp)
	_host.material_override = makeup
	_host_face = _inst("nose", _host)
	_host_face.material_override = makeup


## The camera nobody told them about.
func _build_rows() -> void:
	crowd_vp = SubViewport.new()
	crowd_vp.size = Vector2i(720, 576)
	crowd_vp.own_world_3d = true
	crowd_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(crowd_vp)
	var c := Camera3D.new()
	c.position = Vector3(0.0, 1.62, 2.5)
	c.fov = 31
	var e := env.duplicate()
	e.background_color = Color(0.03, 0.03, 0.035)
	e.ssao_enabled = false
	c.environment = e
	crowd_vp.add_child(c)
	var l := SpotLight3D.new()
	l.light_color = Color(0.93, 0.97, 0.88)
	l.light_energy = 7.0 * gain_warm
	l.spot_range = 9.0
	l.spot_angle = 50.0
	crowd_vp.add_child(l)
	l.look_at_from_position(Vector3(0.8, 3.1, 2.6), Vector3(0, 1.4, 0))
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(6, 4, 0.1)
	wall.mesh = bm
	wall.position = Vector3(0, 1.5, -1.5)
	wall.material_override = _flat(Color(0.23, 0.17, 0.27))
	crowd_vp.add_child(wall)
	for i in 4:  # the row behind did not want to be on television
		var b := _inst("extra:%d" % ((i + 2) % 4), crowd_vp)
		b.position = Vector3(-0.98 + i * 0.6, 0.12, -0.85)
		b.set_instance_shader_parameter("arms", Vector4(-0.3, -0.3, -0.9, -0.9))
		b.set_instance_shader_parameter("anim", Vector4(0, 0, 0.22, 0.5 * (1 if i % 2 else -1)))
	for i in 4:
		var b := _inst("extra:%d" % i, crowd_vp)
		b.material_override = makeup
		b.position = Vector3(-0.72 + i * 0.48, [-0.04, 0.05, -0.02, 0.0][i], 0.05 * (i % 2))
		var m := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.5
		sp.height = 1.0
		m.mesh = sp
		m.material_override = _flat(Color(0.12, 0.03, 0.03))
		b.add_child(m)
		_extras.append([b, m])
	var box := MeshInstance3D.new()
	var xm := BoxMesh.new()
	xm.size = Vector3(1.0, 0.24, 0.06)
	box.mesh = xm
	box.position = Vector3(0, 2.17, -0.2)
	box.material_override = _flat(Color(0.07, 0.06, 0.06))
	crowd_vp.add_child(box)
	_sign = Label3D.new()
	_sign.font = G.font
	_sign.font_size = 72
	_sign.pixel_size = 0.0026
	_sign.outline_size = 0
	_sign.position = Vector3(0, 0, 0.04)
	box.add_child(_sign)


## Four people doing as little as the contract allows.
func _animate_rows(dt: float) -> void:
	var live: bool = G.hud.crowd_cam()
	crowd_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	if not live:
		return
	var show = G.show
	_sign.text = {"cheer": "GO WILD", "laugh": "LAUGH", "gasp": "GASP", "boo": "BOO"}.get(show.cue, "APPLAUSE")
	_sign.modulate = Color(1.0, 0.36, 0.2) if show.cue_t > 0.0 and fmod(t, 0.5) < 0.36 else Color(0.25, 0.11, 0.09)
	var who: int = show.heckle.get("who", -1)
	var loud := clampf((AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Crowd"), 0) + 32.0) / 24.0, 0.0, 1.0)
	_murmur = lerpf(_murmur, loud, 1.0 - exp(-dt * 24.0))
	var wild: bool = show.cue == "cheer"
	for i in 4:
		var b: MeshInstance3D = _extras[i][0]
		var me: bool = who == i or who == 9
		var clap := 0.0
		if show.cue_t > 0.0 and show.cue_t < 1.95 and show.cue != "gasp":
			clap = sin(t * (17.0 if wild else [3.1, 4.4, 2.3, 3.6][i]) + i * 2.0) * (0.22 if wild else 0.13)
		var arm := -1.15 if clap != 0.0 else -0.35
		var turn: float = [0.18, -0.12, 0.05, -0.22][i] * (0.2 if me else 1.0) + 0.05 * sin(t * 0.7 + i * 1.7)
		var lean: float = 0.03 + 0.015 * sin(t * 1.1 + i) + (0.05 + 0.05 * _murmur if me else 0.0)
		b.set_instance_shader_parameter("anim", Vector4(0, 0, lean, turn))
		b.set_instance_shader_parameter("arms", Vector4(arm + clap, arm - clap, -1.35, -1.35) if clap != 0.0 else Vector4(-0.35, -0.35, -0.9, -0.9))
		var hip := Vector3(0, 0.92, 0)
		var open := _murmur if me else 0.0
		_extras[i][1].transform = Transform3D(Basis(Vector3.RIGHT, lean), hip) * Transform3D(Basis(Vector3.UP, turn), -hip) * Transform3D(Basis.from_scale(Vector3(0.042 - 0.008 * open, 0.005 + 0.024 * open, 0.02)), Vector3(0, 1.594 - 0.007 * open, 0.0915))


func _inst(key: String, parent: Node) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Kit.get_mesh(key)
	m.material_override = mat
	parent.add_child(m)
	m.set_instance_shader_parameter("misc", Vector4(randf(), 0, 0, 0))
	return m


# ---------------------------------------------------------------- coordinates

## Ground point under a simulation position.
func p3(p: Vector2, h := 0.0) -> Vector3:
	return Vector3((p.x - G.CENTER.x) * 0.01, h, (p.y - G.CENTER.y) * 0.01 / SQ)


## A point at height h that still lands on this exact screen position.
func at(p: Vector2, h: float) -> Vector3:
	return p3(p + Vector2(0, h * SN * 100.0), h)


func yaw_of(d: Vector2) -> float:
	return atan2(d.x, d.y / SQ)


func shake(offset: Vector2) -> void:
	cam.h_offset = -offset.x * 0.01 / G.zoom
	cam.v_offset = offset.y * 0.01 / G.zoom


func flash(p: Vector2, energy: float, rng: float, col := Color(1.0, 0.62, 0.28), dur := 0.22) -> void:
	var best: Array = _flashes[0]
	for f in _flashes:
		if f[1] < best[1]:
			best = f
	var o: OmniLight3D = best[0]
	o.position = p3(p, 1.1)
	o.omni_range = rng
	o.light_color = col
	best[1] = dur
	best[2] = dur
	best[3] = energy
	o.visible = true


# ---------------------------------------------------------------- the set

func set_look(act: Dictionary, theme := -1) -> void:
	pal = act
	floor_mat.set_shader_parameter("theme", act.theme if theme < 0 else theme)
	ply.set_shader_parameter("paint", act.paint)
	_key.light_color = act.get("light", Color(0.84, 0.95, 0.88))


## Scenery for the setting, stood round the outside wherever there is a gap.
func dress(place: String) -> void:
	var w = G.world
	for i in 26:
		var a := i * TAU / 26.0 + 0.11
		var e: Vector2 = w.edge_point(a)
		var p: Vector2 = e + w.normal_at(e) * (92.0 + 16.0 * (i % 2))
		if (w.gates + w.exits).any(func(g): return g.pos.distance_to(e) < 125.0):
			continue
		var m := _inst("scenery_%s:%d" % [place, i % 3], _set)
		m.position = p3(p)
		m.rotation.y = yaw_of((G.CENTER - p).normalized()) + 0.4 * sin(i * 2.3)
		m.scale = Vector3.ONE * 1.12


func rebuild() -> void:
	var w = G.world
	floor_mat.set_shader_parameter("center", G.CENTER)
	floor_mat.set_shader_parameter("half_size", w.half)
	floor_mat.set_shader_parameter("corner", w.corner)
	for c in _set.get_children():
		c.queue_free()
	_gates.clear()
	_doors.clear()
	_aud.clear()
	for b in _bodies:
		b.rec.node.queue_free()
	_bodies.clear()
	seed(int(w.corner * 13.0 + w.half.x))
	# the rim, cut into boards
	var pts: PackedVector2Array = []
	for i in 720:
		var p: Vector2 = w.edge_point(i * TAU / 720.0)
		if pts.is_empty() or p.distance_to(pts[-1]) > 62.0:
			pts.append(p)
	var boards: Array = []
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var m := (a + b) * 0.5
		m += w.normal_at(m) * 10.0
		var skip := false
		for g in w.gates:
			skip = skip or g.pos.distance_to(m) < 74.0
		for g in w.exits:
			skip = skip or g.pos.distance_to(m) < 118.0
		if not skip:
			var d := p3(b) - p3(a)
			boards.append(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x) + randf_range(-0.02, 0.02)) * Basis.from_scale(Vector3(d.length() * 1.04, randf_range(0.3, 0.36), 0.05)), p3(m, 0.16)))
	_multi(BoxMesh.new(), boards, ply)
	# ways in
	for g in w.gates:
		var n: Vector2 = w.normal_at(g.pos)
		var gm := _inst("gate", _set)
		gm.position = p3(g.pos + n * 30.0)
		gm.rotation.y = yaw_of(-n)
		var cu := _inst("curtain", gm)
		_gates.append([g, cu])
	for e in w.exits:
		var dm := _inst("exit", _set)
		dm.position = p3(e.pos + e.dir * 34.0)
		dm.rotation.y = yaw_of(-e.dir)
		var sh := _inst("shutter", dm)
		var li := OmniLight3D.new()
		li.light_color = Color(0.45, 1.0, 0.5)
		li.omni_range = 5.0
		li.position = Vector3(0, 1.5, 0.7)
		li.visible = false
		dm.add_child(li)
		_doors.append([e, sh, li])
	# paying customers, some of them awake
	var seats: Array = [[], [], [], [], []]
	for row in 3:
		var prev := Vector2.INF
		for i in 720:
			var e: Vector2 = w.edge_point(i * TAU / 720.0)
			var p: Vector2 = e + w.normal_at(e) * (128.0 + row * 88.0)
			if prev != Vector2.INF and p.distance_to(prev) < 66.0:
				continue
			prev = p
			var blocked := false
			for g in w.gates:
				blocked = blocked or g.pos.distance_to(p) < 118.0 + row * 60.0
			for g in w.exits:
				blocked = blocked or g.pos.distance_to(p) < 170.0 + row * 70.0
			if blocked or randf() < 0.1:
				continue
			p += Vector2(randf_range(-7, 7), randf_range(-6, 6))
			var tf := Transform3D(Basis(Vector3.UP, yaw_of((G.CENTER - p).normalized()) + randf_range(-0.3, 0.3)) * Basis.from_scale(Vector3.ONE * 0.86), p3(p))
			var empty := randf() < 0.34 + row * 0.14
			seats[4 if empty else randi() % 4].append([tf, Color.from_hsv(randf(), randf_range(0.1, 0.5), randf_range(0.25, 0.6), randf())])
	for i in 5:
		var am := ShaderMaterial.new()
		am.shader = load("res://shaders/audience.gdshader")
		var mi := _multi(Kit.get_mesh("chair" if i == 4 else "seated:%d" % i), seats[i].map(func(x): return x[0]), am, seats[i].map(func(x): return x[1]))
		if mi and i < 4:
			_aud.append(am)
	# crew and clutter
	for q in [[0.32, "camera:1", 92.0], [2.86, "camera:2", 92.0], [3.42, "lampstand", 120.0], [5.98, "lampstand", 120.0], [4.3, "camera:1", 96.0], [5.3, "lampstand", 110.0], [1.35, "camera:2", 92.0], [1.8, "sandbag", 74.0], [3.95, "sandbag", 70.0], [4.9, "sandbag", 72.0], [0.62, "camera:1", 92.0], [2.5, "camera:2", 92.0], [3.75, "lampstand", 120.0], [5.62, "lampstand", 120.0], [1.05, "sandbag", 74.0], [2.02, "sandbag", 78.0], [4.45, "sandbag", 66.0], [5.1, "sandbag", 70.0], [0.1, "sandbag", 80.0]]:
		var e: Vector2 = w.edge_point(q[0])
		var p: Vector2 = e + w.normal_at(e) * q[2]
		var m := _inst(q[1], _set)
		m.position = p3(p)
		m.rotation.y = yaw_of((G.CENTER - p).normalized())
		m.scale = Vector3.ONE * 0.88
	_applause.clear()
	for a in [3.72, 4.62, 5.66]:
		var e: Vector2 = w.edge_point(a)
		var sign_box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.75, 0.46, 0.1)
		sign_box.mesh = bm
		sign_box.material_override = ply
		sign_box.position = p3(e + w.normal_at(e) * 84.0, 0.9)
		sign_box.rotation.x = -0.5
		_set.add_child(sign_box)
		var l := Label3D.new()
		l.text = "APPLAUSE"
		l.font = G.font
		l.font_size = 72
		l.pixel_size = 0.0052
		l.outline_size = 0
		l.position = Vector3(0, 0, 0.06)
		sign_box.add_child(l)
		_applause.append(l)
	_boards.clear()
	var words := ["HI MUM", "WILL CLAP FOR FOOD", "PAID ACTOR", "$11 AN HOUR", "I AM HAVING FUN", "THIS SIDE UP", "HE OWES ME MONEY", "SEND SANDWICHES", "BIG FAN (RENTED)", "ASK ME ABOUT MY PLAY"]
	words.shuffle()
	for i in 10:
		var a: float = [0.32, 0.8, 2.3, 2.85, 3.5, 4.05, 4.4, 5.05, 5.4, 5.95][i]
		var e: Vector2 = w.edge_point(a)
		if (w.gates + w.exits).any(func(g): return g.pos.distance_to(e) < 130.0):
			continue
		var stick := Node3D.new()
		stick.position = p3(e + w.normal_at(e) * 78.0, 0.8)
		stick.rotation.x = -0.75
		_set.add_child(stick)
		var card := MeshInstance3D.new()
		var cm := BoxMesh.new()
		var tx: String = words[i]
		cm.size = Vector3(1.25, 0.62, 0.03)
		card.mesh = cm
		card.material_override = _flat(Color(0.74, 0.70, 0.58).darkened(0.1 * (i % 3)))
		card.position.y = 0.55
		stick.add_child(card)
		var rod := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.05, 0.7, 0.03)
		rod.mesh = rm
		rod.material_override = _flat(Color(0.3, 0.2, 0.12))
		stick.add_child(rod)
		var wl := Label3D.new()
		wl.text = tx
		wl.font = hand_font
		wl.font_size = 64
		wl.pixel_size = 0.0042 if tx.length() < 9 else 0.0033
		wl.outline_size = 0
		wl.modulate = Color(0.1, 0.08, 0.1)
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD
		wl.width = 340.0
		wl.line_spacing = -26.0
		wl.position = Vector3(0, 0.55, 0.022)
		stick.add_child(wl)
		_boards.append([stick, randf_range(-0.12, 0.12)])
	randomize()


func _multi(mesh: Mesh, xs: Array, m: Material, custom: Array = []) -> MultiMeshInstance3D:
	if xs.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom.size() > 0
	mm.mesh = mesh
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
		if custom.size() > 0:
			mm.set_instance_custom_data(i, custom[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	_set.add_child(mi)
	return mi


# ---------------------------------------------------------------- per frame

func update(dt: float) -> void:
	t += dt
	var show = G.show
	var w = G.world
	cam.size = 10.8 / G.zoom
	cam.position = p3(G.cam) + Vector3(0, SQ, SN) * 32.0
	marks_vp.canvas_transform = Transform2D(0.0, Vector2.ONE * G.zoom, 0.0, G.MID - G.cam * G.zoom)
	floor_mat.set_shader_parameter("cam", Vector3(G.cam.x, G.cam.y, G.zoom))
	party = move_toward(party, 1.0 if show.overkill > 0.0 else 0.0, dt * 3.0)
	# lighting
	_flick_t -= dt
	if _flick_t < 0.0:  # that one tube
		_flick = randf_range(0.55, 1.0)
		_flick_t = randf_range(0.03, 0.09) if randf() < 0.8 else randf_range(2.5, 9.0)
		if _flick_t > 1.0:
			_flick = 1.0
	var dark: float = G.main.dark_level()
	var spot: bool = show.challenge.get("id", "") == "spot" and G.main.state == G.main.S.PLAY
	var lvl: float = (1.0 - dark * 0.97) * (1.0 - party * 0.62) * (0.45 if spot else 1.0) * w.setting.get("level", 1.0)
	_key.light_energy = lerpf(_key.light_energy, 0.78 * _flick * lvl * gain, G.damp(18, dt))
	env.ambient_light_energy = 0.23 * maxf(0.1, lvl) * gain
	for i in _warm.size():
		_warm[i].light_energy = WARM[i] * lvl * gain_warm
	_beacon.visible = party > 0.02
	_beacon.light_energy = 40.0 * party * gain
	_beacon.position = p3(G.cam, 7.5)
	_beacon.rotation = Vector3(-0.72, t * 5.2, 0)
	_follow.visible = spot
	if spot:
		_follow.position = p3(show.challenge.pos, 11.0)
		_follow.rotation = Vector3(-PI * 0.5, 0, 0)
	_follow.spot_angle_attenuation = 0.25  # a hard edge: in or out
	for i in 2:
		var on: bool = dark > 0.05 and i < w.players.size() and w.players[i].alive()
		_torch[i].visible = on
		if on:
			var pl = w.players[i]
			var from := p3(pl.pos + Vector2(0, FEET) - pl.aim * 90.0, 2.7)  # held up behind them by someone from the union
			_torch[i].look_at_from_position(from, p3(pl.pos + pl.aim * 330.0, 0.2))
			_torch[i].light_energy = 16.0 * dark * gain
	for f in _flashes:
		if f[1] > 0.0:
			f[1] -= dt
			f[0].light_energy = f[3] * maxf(0.0, f[1] / f[2])
			f[0].visible = f[1] > 0.0
	_mood = move_toward(_mood, 0.42 if show.cue_t > 0.0 and show.cue_t < 1.9 else 0.0, dt * 1.6)  # the keen ones
	var ex: float = clampf(maxf(show.excitement, _mood) + party * 0.6, 0.0, 1.0)
	for b in _boards:
		b[0].rotation.z = b[1] + sin(t * (2.0 + 5.0 * ex) + b[1] * 40.0) * (0.03 + 0.1 * ex)
	for a in _aud:
		a.set_shader_parameter("t", t)
		a.set_shader_parameter("ex", ex)
	for l in _applause:
		l.text = {"cheer": "GO WILD", "laugh": "LAUGH", "gasp": "GASP", "boo": "BOO"}.get(show.cue, "APPLAUSE")
		l.modulate = Color(1.0, 0.32, 0.16) if (ex > 0.45 or show.cue_t > 0.0) and fmod(t, 0.5) < 0.36 else Color(0.2, 0.09, 0.07)
	for g in _gates:
		var o: float = clampf(g[0].open * 2.0, 0.0, 1.0)
		g[1].scale = Vector3(1.0 - o * 0.78, 1, 1)
		g[1].position.x = -0.42 * o
	for d in _doors:
		var o: float = d[0].open
		d[1].position.y = 1.75 * o * o
		d[1].scale.y = 1.0 - 0.86 * o * o
		d[2].visible = o > 0.02
		d[2].light_energy = 3.2 * o * (0.75 + 0.25 * sin(t * 6.0))
	# the host
	_animate_host(dt)
	_animate_rows(dt)
	marks.queue_redraw()
	_sync(dt)
	_update_bodies(dt)


const GESTURES := [Vector4(-0.5, -0.4, -1.3, -1.2), Vector4(-1.35, -0.45, -1.0, -1.3), Vector4(-0.5, -1.35, -1.4, -0.9), Vector4(-1.15, -1.15, -1.1, -1.1), Vector4(-0.8, -0.8, -1.7, -1.7), Vector4(-1.6, -0.7, -0.6, -1.5)]


## The mouth follows the recording, relative to how loud he has been lately. Hands and head move on their own, slower clock.
func _animate_host(dt: float) -> void:
	var db := AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Host"), 0)
	_loudest = maxf(maxf(db, -30.0), _loudest - 9.0 * dt)
	var open: float = clampf((db - _loudest + 7.5) / 6.5, 0.0, 1.0) if db > -38.0 else 0.0
	_talk = lerpf(_talk, open, 1.0 - exp(-dt * (32.0 if open > _talk else 16.0)))
	_speaking = move_toward(_speaking, 1.0 if db > -38.0 else 0.0, dt * (6.0 if db > -38.0 else 1.6))
	_gest_t -= dt
	if _gest_t <= 0.0:
		_gest_t = randf_range(0.55, 1.15)
		_gest_to = GESTURES[randi_range(1, GESTURES.size() - 1)] if _speaking > 0.4 else GESTURES[0]
		_turn_to = randf_range(-0.34, 0.34) * (1.0 if _speaking > 0.4 else 0.5)
	_gest = _gest.lerp(_gest_to, 1.0 - exp(-dt * 7.5))
	_turn = lerpf(_turn, _turn_to, 1.0 - exp(-dt * 5.0))
	_lean = lerpf(_lean, 0.03 + 0.07 * _talk * _speaking + 0.02 * sin(t * 1.7), 1.0 - exp(-dt * 9.0))
	_blink = _blink - dt if _blink > 0.0 else randf_range(1.4, 4.0)
	_host.set_instance_shader_parameter("anim", Vector4(0.0, 0.0, _lean, _turn))
	_host.set_instance_shader_parameter("arms", _gest)
	_host.position.y = 0.012 * _talk
	_host_face.transform = _head(_lean, _turn)
	_emote(_host_face)


## Where the front of his head is, by the same sums the puppet shader does.
func _head(lean: float, turn: float) -> Transform3D:
	var hip := Vector3(0, 0.92, 0)
	return Transform3D(Basis(Vector3.RIGHT, lean), hip) * Transform3D(Basis(Vector3.UP, turn), -hip) * Kit.dazz_head()


## Everything on his face that moves. Same measurements as the head in kit.gd.
func _emote(face: MeshInstance3D) -> void:
	if face.get_child_count() == 0:
		if _paint.is_empty():
			var hair := Color(0.11, 0.065, 0.04)
			_paint = {"white": _flat(Color(0.88, 0.87, 0.83)), "iris": _flat(Color(0.07, 0.05, 0.04)), "skin": _flat(Kit.TAN.darkened(0.06)), "hair": _flat(hair), "mouth": _flat(Color(0.22, 0.03, 0.035)), "teeth": _flat(Color(0.97, 0.96, 0.92))}
			_paint.iris.roughness = 0.15
			_paint.teeth.roughness = 0.2
			_paint.teeth.emission_enabled = true
			_paint.teeth.emission = Color(0.25, 0.25, 0.24)
		for n in ["white", "white", "iris", "iris", "skin", "skin", "hair", "hair", "hair", "hair", "mouth", "teeth", "mouth", "mouth"]:
			var m := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.5
			sp.height = 1.0
			m.mesh = sp
			m.material_override = _paint[n]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			face.add_child(m)
	var up := 0.007 * _talk
	var lid := 0.0 if _blink < 0.11 else 0.0135  # never entirely open: it is called charm
	for i in 2:
		var sd := -1.0 if i == 0 else 1.0
		_bit(face, i, Vector3(0.031 * sd, 1.677, 0.085), Vector3(0.034, 0.022, 0.026))
		_bit(face, 2 + i, Vector3(0.031 * sd, 1.677, 0.0955), Vector3(0.0155, 0.0165, 0.008))
		_bit(face, 4 + i, Vector3(0.031 * sd, 1.6775 + lid, 0.0865), Vector3(0.038, 0.024, 0.029))
		_bit(face, 6 + i, Vector3(0.033 * sd, 1.7025 + up + (0.0055 if i else 0.0), 0.091), Vector3(0.044, 0.0095, 0.016), (0.17 - 0.12 * _talk) * sd)
		_bit(face, 8 + i, Vector3(0.0145 * sd, 1.6135 + up * 0.2, 0.1055), Vector3(0.033, 0.0085, 0.013), -0.2 * sd)
	var h := 0.014 + 0.022 * _talk
	var w := 0.066 - 0.012 * _talk
	for i in 2:  # the grin
		var sd := -1.0 if i == 0 else 1.0
		_bit(face, 12 + i, Vector3((w * 0.5 + 0.001) * sd, 1.6 + 0.002, 0.0905 - 0.002), Vector3(0.017, 0.0048, 0.012), 0.6 * sd)
	_bit(face, 10, Vector3(0, 1.6035 - h * 0.5, 0.0945), Vector3(w, h, 0.022))
	_bit(face, 11, Vector3(0, 1.5975, 0.1005), Vector3(w * 0.88, 0.0112, 0.0175))


func _bit(lens: Node3D, i: int, pos: Vector3, size: Vector3, roll := 0.0) -> void:
	lens.get_child(i).transform = Transform3D(Basis(Vector3.BACK, roll) * Basis.from_scale(size), pos)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m


func _rec(o, key: String, sub_mat: Material = null) -> Rec:
	var r: Rec = _live.get(o)
	if r == null:
		r = Rec.new()
		r.node = _inst(key, self)
		r.key = key
		_live[o] = r
	elif r.key != key:
		r.node.mesh = Kit.get_mesh(key)
		r.key = key
	if sub_mat:
		r.node.material_override = sub_mat
	r.mark = _mark
	return r


func _kid(r: Rec, slot: String, key: String, pos: Vector3) -> MeshInstance3D:
	var k = r.kids.get(slot)
	if k == null:
		k = [_inst(key, r.node), key]
		r.kids[slot] = k
	elif k[1] != key:
		k[0].mesh = Kit.get_mesh(key)
		k[1] = key
	k[0].position = pos
	k[0].visible = true
	return k[0]


func _pose(r: Rec, stride: float, lean: float, arms: Vector4, gore: float, fl: float, turn := 0.0) -> void:
	r.node.set_instance_shader_parameter("anim", Vector4(r.ph, stride, lean, turn))
	r.node.set_instance_shader_parameter("arms", arms)
	r.node.set_instance_shader_parameter("misc", Vector4(r.seed_, gore, fl, 0.0))


func _sync(dt: float) -> void:
	_mark += 1
	var w = G.world
	for e in w.enemies:
		if e.kind == E.BOSS:
			_boss(e, dt)
		else:
			_enemy(e, dt)
	for p in w.players:
		if p.alive():
			_player(p, dt)
	for tv in w.tvs:
		var r := _rec(tv.pos, "tv")
		r.node.position = p3(tv.pos + Vector2(randf_range(-3, 3) * tv.flash, 14))
		r.node.rotation.y = (tv.sd - 0.5) * 0.9
		r.node.scale = Vector3.ONE * 0.95
		r.node.set_instance_shader_parameter("misc", Vector4(tv.sd, 0, tv.flash * 0.5, 0))
	for k in w.picks:
		_pick(k)
	for k in w.stock:
		if not k.sold:
			_pick(k)
	for s in w.shots:
		_shot(s, false)
	for s in w.eshots:
		_shot(s, true)
	for h in w.haz:
		if h.k == "piano":
			var r := _rec(h, "piano")
			var k: float = h.t / h.life
			r.node.position = p3(h.pos + Vector2(0, 20), 13.0 * (1.0 - k * k))
			r.node.rotation = Vector3(0.1 * sin(h.t * 5.0), 0.5 + h.t * 0.4, 0.12)
			r.node.scale = Vector3.ONE * 1.05
		elif h.k == "zam":
			var r := _rec(h, "polisher")
			r.node.position = p3(h.pos + Vector2(0, 30), 0.02 * absf(sin(h.t * 40.0)))
			r.node.rotation.y = yaw_of(h.vel.normalized()) + 0.03 * sin(h.t * 17.0)
			r.node.scale = Vector3.ONE * 1.05
			r.node.set_instance_shader_parameter("arms", Vector4(-1.2, -1.2, -0.3, -0.3))
			r.node.set_instance_shader_parameter("misc", Vector4(0.3, minf(1.0, h.hits.size() * 0.07), 0, 0))
	for o in _live.keys():
		var r: Rec = _live[o]
		if r.mark != _mark:
			r.node.queue_free()
			_live.erase(o)


func _enemy(e, dt: float) -> void:
	var key := ""
	var v: int = int(e.sd * 10.0) % 5
	var arms := Vector4(0, 0, -0.35, -0.35)
	var lift := 0.0
	var lean := 0.06
	match e.kind:
		E.FAN:
			key = "fan:%d" % (int(e.sd * 12.0) % 12)
			arms = Vector4(-0.3, -2.75 + 0.35 * sin(e.t * 8.0 + e.sd * 9.0), -0.5, -0.1)
		E.CAN:
			key = "can:%d" % v
			lift = sin(clampf(e.st / 0.34, 0.0, 1.0) * PI) * 0.35
		E.PAP:
			key = "pap:%d" % v
			arms = Vector4(-1.75, -1.75, -1.0, -1.0)
		E.POPUP:
			key = "popup:%d" % v
			arms = Vector4(-0.2, -0.2, -0.3, -0.3)
		E.POPLET: key = "poplet"
		E.SOFA:
			key = "sofa"
			lean = -maxf(0.0, 0.25 - e.st) * 0.5
		E.RERUN:
			key = "rerun:%d" % v
			arms = Vector4(-1.35 + 0.1 * sin(e.t * 5.0), -1.15, -0.3, -0.45)
		E.BUZZ:
			key = "buzz:%d" % v
			arms = Vector4(-2.8, -2.7, -0.2, -0.3) if e.state == 1 else Vector4(-0.5, -0.5, -1.4, -1.4)
			lean = 0.22
		E.SHARK:
			key = "shark" if e.state == 2 else "fin"
			if e.state == 2:
				lift = sin(clampf(e.st / 0.95, 0.0, 1.0) * PI) * 0.9
		E.DOUBLE:
			key = "double"
			arms = Vector4(-1.42, -1.42, -0.22, -0.22)
		E.MIME:
			key = "mime"
			arms = Vector4(-1.55, -1.55, -0.25, -0.25) if e.state == 1 else Vector4(-0.6, -0.6, -0.9, -0.9)
		E.BALLOON:
			key = "balloon"
			lift = 0.5 + 0.12 * sin(e.t * 2.0)
			lean = 0.07 * sin(e.t * 1.7)
		E.EAGLE:
			key = "eagle:%d" % v
			lift = 0.75 + 0.15 * sin(e.t * 3.0)
			lean = 0.35
			arms = Vector4(0.3 * sin(e.t * 9.0), 0.3 * sin(e.t * 9.0 + 0.5), 0, 0)
		E.BOOMOP:
			key = "boomop:%d" % v
			arms = Vector4(-1.3, -1.3, -0.5, -0.5)
		E.PINATA: key = "pinata"
		E.GUST: key = "fanunit"
		E.INTERN:
			key = "intern:%d" % v
			arms = Vector4(-0.95, -0.95, -0.65, -0.65)
			lean = 0.1
	var r := _rec(e, key)
	var n := r.node
	if r.last == Vector2.INF:
		r.last = e.pos
		r.yaw = yaw_of(e.dir)
		if e.kind == E.FAN or e.kind == E.DOUBLE:
			n.set_instance_shader_parameter("tint", [Color(0.68, 0.2, 0.40), Color(0.16, 0.44, 0.48), Color(0.36, 0.24, 0.52), Color(0.68, 0.52, 0.16), Color(0.52, 0.5, 0.47), Color(0.66, 0.32, 0.14)][int(e.sd * 6.0) % 6] if e.kind == E.FAN else Color(0.45, 0.24, 0.17))
		if e.kind == E.POPUP:
			var l := Label3D.new()
			l.text = ADS[int(e.sd * 6.0) % 6]
			l.font = hand_font
			l.font_size = 80
			l.pixel_size = 0.0034
			l.modulate = Color(0.12, 0.08, 0.08)
			l.outline_size = 0
			l.position = Vector3(0, 1.02, 0.225)
			n.add_child(l)
	var moved: float = e.pos.distance_to(r.last)
	r.last = e.pos
	r.ph += (moved * 0.062 / maxf(0.5, e.scale)) if e.kind != E.GUST else dt * 26.0
	var stride := clampf(moved / maxf(dt, 0.001) / 170.0, 0.0, 1.25) if e.kind not in [E.EAGLE, E.CAN] else (0.25 if e.kind == E.EAGLE else lift * 3.0)
	var want: float = yaw_of(e.a) if e.kind == E.SHARK and e.state == 2 else yaw_of(e.dir)
	r.yaw = lerp_angle(r.yaw, want, G.damp(10.0, dt))
	var sc: float = 0.9 * e.scale
	var y: float = lift + e.drop_z / 100.0 / SN
	if e.rise > 0.0:  # up through the trapdoor
		y -= clampf(e.rise / 0.45, 0.0, 1.0) * 2.0
	n.position = p3(e.pos + Vector2(0, FEET * e.scale), y)
	n.rotation = Vector3(0, r.yaw, 0)
	if e.bowled > 0.0:
		n.rotation = Vector3(e.t * 13.0, yaw_of(e.kb), 0)
		n.position.y += 0.7
	elif e.stun > 0.0:
		n.rotation.z = 0.2 * sin(e.t * 25.0)
	if e.ghost > 0.0:
		n.visible = fmod(e.t, 0.09) < 0.055
	else:
		n.visible = true
	n.scale = Vector3.ONE * sc
	_pose(r, stride, lean, arms, clampf(1.0 - e.hp / e.maxhp, 0.0, 1.0) * 0.8 + (0.5 if e.kind == E.RERUN and e.lives == 0 else 0.0), e.flash * 0.5, 0.0)
	if e.kind == E.DOUBLE:
		_kid(r, "gun", "gun:0", Vector3(0, 1.3, 0.42))
	elif e.kind == E.MIME:
		var k := _kid(r, "wall", "plexi", Vector3.ZERO)
		k.material_override = clear_mat
		k.visible = e.state == 1
	elif e.kind == E.BOOMOP:
		var k := _kid(r, "pole", "pole", Vector3(0, 1.25, 0))
		var tip: Vector2 = (e.pole_tip() - e.pos).normalized()
		k.rotation.y = yaw_of(tip) - r.yaw
		k.scale = Vector3(1, 1, Vector2(tip.x, tip.y / SQ).length()) * (1.0 / sc)


func _player(p, dt: float) -> void:
	var r := _rec(p, "contestant")
	var n := r.node
	if r.last == Vector2.INF:
		r.last = p.pos
		n.set_instance_shader_parameter("tint", p.COLS[p.idx])
	r.ph += p.pos.distance_to(r.last) * 0.055
	r.last = p.pos
	r.yaw = lerp_angle(r.yaw, yaw_of(p.aim), G.damp(24.0, dt))
	n.position = p3(p.pos + Vector2(0, FEET))
	n.rotation = Vector3(0, r.yaw, 0)
	n.scale = Vector3.ONE * 0.95
	n.visible = not (p.invuln > 0.0 and p.dash_t <= 0.0 and fmod(p.invuln, 0.16) > 0.1)
	var rc: float = p.recoil
	_pose(r, clampf(p.vel.length() / 330.0, 0.0, 1.2), 0.1 + (0.7 if p.dash_t > 0.0 else 0.0) - rc * 0.05, Vector4(-1.42 - rc * 0.12, -1.42 - rc * 0.12, -0.24, -0.24), p.strikes * 0.42, 0.0)
	var g := _kid(r, "gun", "gun:%d" % p.weapon, Vector3(0, 1.3 + rc * 0.02, 0.44 - rc * 0.09))
	g.rotation.x = -rc * 0.12
	for i in 2:
		if p.doubles > 0.0:
			var dr := _rec("%d_dbl%d" % [p.idx, i], "double")
			if dr.last == Vector2.INF:
				dr.last = p.pos
				dr.node.set_instance_shader_parameter("tint", p.COLS[p.idx].darkened(0.35))
			dr.ph += dt * 9.0
			dr.node.position = p3(p.double_pos(i) + Vector2(0, FEET))
			dr.node.rotation.y = r.yaw
			dr.node.scale = Vector3.ONE * 0.85
			dr.node.visible = p.doubles > 2.0 or fmod(p.doubles, 0.3) > 0.15
			_pose(dr, 0.6, 0.08, Vector4(-1.42, -1.42, -0.24, -0.24), 0.2, 0.0)
			_kid(dr, "gun", "gun:0", Vector3(0, 1.3, 0.42))


func _pick(k) -> void:
	var key: String = ["star", "prize:%d" % k.id, "crate", "power", "cola"][k.kind]
	var r := _rec(k, key)
	var pos: Vector2 = k.pos
	var h := 0.0
	if k.fly > 0.0:
		var f := clampf(k.fly, 0.0, 1.6) / (1.6 if k.from.distance_to(k.pos) > 200.0 else 1.0)
		pos = k.pos.lerp(k.from, f)
		h = 4.0 * f * (1.0 - f) * 2.3
	r.node.visible = not (k.life < 3.0 and k.fly <= 0.0 and fmod(k.life, 0.24) < 0.1)
	r.node.position = p3(pos + Vector2(0, 10), h + (0.24 if k.kind == 0 else 0.0))
	r.node.scale = Vector3.ONE * [0.9, 1.25, 1.0, 1.05, 1.1][k.kind]
	r.node.rotation = Vector3(1.1, t * 2.2 + r.seed_ * 6.0, 0) if k.kind == 0 else Vector3(k.fly * 5.0, 0.5 + r.seed_ * 0.8 + (k.fly * 7.0), 0)
	if k.kind == 2:
		var g := _kid(r, "gun", "gun:%d" % k.id, Vector3(-0.2, 0.52, 0))
		g.rotation = Vector3(0, PI * 0.5, 0)
		g.scale = Vector3.ONE * 1.15
	elif k.kind == 3 and r.last == Vector2.INF:
		r.last = pos
		r.node.set_instance_shader_parameter("tint", G.world.Props.PCOL[k.id])


func _shot(s, foe: bool) -> void:
	var key: String = (["", "paper", "potato", "", "card", "spring", "star", "hail", ""] if foe else ["", "", "pie", "hen", "", "vinyl", "disco", "", "", "bowl", "shirt"])[s.kind]
	if key == "":
		return
	var r := _rec(s, key)
	var n := r.node
	var h := 0.75
	var sc := 1.0
	var rot := Vector3(0, yaw_of(s.vel.normalized()) if s.vel != Vector2.ZERO else 0.0, 0)
	if foe:
		match s.kind:
			1: rot = Vector3(0.5 + 0.4 * sin(s.t * 7.0), s.t * 2.0, 0.4 * cos(s.t * 5.0)); sc = 1.15
			2: rot = Vector3(s.t * 8.0, 0, s.t * 5.0); sc = 1.25
			4: rot = Vector3(0.7, s.t * 16.0, 0)
			5: rot.z = s.t * 12.0; sc = 1.2
			6: rot = Vector3(1.2, s.t * 12.0, 0); sc = 0.85
			7: rot = Vector3(s.t * 7.0, 0, 0); sc = 1.15
	else:
		match s.kind:
			2: rot = Vector3(-s.t * 9.0, 0, 0); sc = 1.15
			3: rot.z = 0.5 * sin(s.t * 26.0); sc = 1.2
			5: rot = Vector3(0.12, s.t * 30.0, 0); sc = 0.95
			6: rot = Vector3(0, s.t * 2.5, 0); h = 1.1
			9: rot = Vector3(s.t * 13.0, rot.y, 0); h = 0.34
			10:
				rot = Vector3(s.t * 15.0, rot.y, 0)
				if r.last == Vector2.INF:
					r.last = s.pos
					n.set_instance_shader_parameter("tint", s.col)
	n.position = at(s.pos, h)
	n.rotation = rot
	n.scale = Vector3.ONE * sc


func _boss(e, _dt: float) -> void:
	if e.regrow > 0.0 or (e.dead and e.exploded):
		return
	var r: Rec
	var up: float = (e.z + e.drop_z) / 100.0 / SN
	var hurt := clampf(1.0 - e.hp / e.maxhp, 0.0, 1.0)
	var look := yaw_of(e.dir)
	match e.bk:
		"potentate":
			r = _rec(e, "potentate")
			r.node.position = p3(e.pos + Vector2(0, 62), up)
			r.node.rotation = Vector3(-0.05 - 0.12 * e.mouth, clampf(wrapf(look, -PI, PI), -0.7, 0.7), 0.025 * sin(e.t * 5.0))
			r.node.scale = Vector3.ONE * 0.86
		"arm":
			r = _rec(e, "nailer")
			r.node.position = p3(e.pos + Vector2(0, 42), up)
			r.node.rotation.y = clampf(wrapf(look, -PI, PI), -1.3, 1.3)
			r.node.scale = Vector3.ONE * 0.72
		"doppler":
			r = _rec(e, "doppler")
			r.node.position = p3(e.pos + Vector2(0, 92), up)
			r.node.rotation = Vector3(0.03 * sin(e.t * 9.0), clampf(wrapf(look, -PI, PI), -0.6, 0.6), 0.05 * sin(e.t * 3.1))
			r.node.scale = Vector3.ONE * 0.95
		"board":
			r = _rec(e, "table")
			r.node.position = p3(e.pos + Vector2(0, 8))
			return
		"head":
			r = _rec(e, "suit:%d" % e.slot)
			r.node.position = at(e.pos + Vector2(0, 44), 0.75)
			r.node.rotation = Vector3(-0.25 * e.mouth, look * 0.6, 0.06 * sin(e.t * 4.0 + e.slot))
			r.node.scale = Vector3.ONE * 0.95
			var base: Vector2 = e.host.pos + Vector2((e.slot - 1) * 330.0, -6)
			for i in 22:
				var k := i / 22.0
				var q := base.lerp(e.pos + Vector2(0, -20), k) + Vector2(sin(k * 7.0 + e.t * 2.0 + e.slot) * 30.0 * sin(k * PI), 0)
				var d := _rec("%d_duct%d" % [e.id, i], "duct")
				d.node.position = at(q, 0.95)
				d.node.set_instance_shader_parameter("tint", [Color(0.4, 0.42, 0.2), Color(0.5, 0.12, 0.1), Color(0.34, 0.24, 0.44)][e.slot].darkened(0.25 * (i % 2)))
		"dazz":
			r = _rec(e, "dazz")
			r.node.position = p3(e.pos + Vector2(0, 88), up)
			r.node.rotation = Vector3(0, look, 0)
			r.node.scale = Vector3.ONE * 1.62
			r.ph = e.t * 6.0
			_pose(r, 0.35, 0.06, Vector4(-0.7 - 1.6 * e.mouth, -0.7 - 1.4 * e.mouth, -0.8, -0.8), hurt * 0.9, e.flash * 0.35)
			r.node.material_override = makeup
			var face := _kid(r, "face", "nose", Vector3.ZERO)
			face.material_override = makeup
			face.transform = _head(0.06, 0.0)
			_emote(face)
			return
		"hand":
			var fist: bool = e.state >= 1 and e.atk == 0
			r = _rec(e, "foamfist" if fist else "foamhand")
			r.node.position = p3(e.pos + Vector2(0, 30), up + 0.75)
			r.node.rotation = Vector3(0, look, 0) if fist else Vector3(-0.35, 0, 0.25 * sin(e.t * 7.0) * (1 if e.slot else -1))
			if e.state >= 1 and not fist:
				r.node.rotation = Vector3(PI * 0.5, look, 0)
			r.node.scale = Vector3(1 if e.slot else -1, 1, 1) * 1.15 if not fist else Vector3.ONE * 1.15
	r.node.set_instance_shader_parameter("misc", Vector4(r.seed_, hurt * 0.75, e.flash * 0.35, 0.0))


# ---------------------------------------------------------------- the floor manager will deal with it

func corpse(e, d: Vector2) -> void:
	var r: Rec = _live.get(e)
	if r == null or e.kind in [E.BUZZ, E.SOFA, E.PINATA, E.BALLOON, E.POPLET, E.BOSS] or e.rise > 0.2:
		return
	_live.erase(e)
	for k in r.kids.values():
		k[0].visible = false
	var b := Body.new()
	b.rec = r
	b.pos = e.pos
	b.vel = d * randf_range(150, 320) + e.kb * 0.45 + Vector2(randf_range(-60, 60), randf_range(-60, 60))
	b.vh = randf_range(0.8, 2.6) + minf(4.0, e.kb.length() * 0.004)
	b.h = r.node.position.y
	b.sc = r.node.scale.x
	b.dir = -1.0 if randf() < 0.75 else 1.0
	# lie across the frame, not along it, or they look like they are standing up
	var across := PI * 0.5 * (1.0 if b.vel.x * b.dir > 0.0 else -1.0)
	b.yaw = lerp_angle(yaw_of(b.vel.normalized() * b.dir), across, 0.6) + randf_range(-0.35, 0.35)
	b.spin = randf_range(-0.8, 0.8)
	r.node.visible = true
	r.node.set_instance_shader_parameter("arms", Vector4(randf_range(-2.6, 0.4), randf_range(-2.6, 0.4), randf_range(-1.2, 0), randf_range(-1.2, 0)))
	r.node.set_instance_shader_parameter("anim", Vector4(randf() * 6.0, randf_range(0.2, 0.8), 0, randf_range(-0.8, 0.8)))
	r.node.set_instance_shader_parameter("misc", Vector4(r.seed_, 0.5, 0, 0))
	_bodies.append(b)
	var over := _bodies.size() - 48  # there is only so much floor
	for i in _bodies.size():
		if over <= 0:
			break
		if _bodies[i].t < 8.0:
			_bodies[i].t = 8.0
		over -= 1


func _update_bodies(dt: float) -> void:
	for i in range(_bodies.size() - 1, -1, -1):
		var b: Body = _bodies[i]
		b.t += dt
		b.vh -= 12.0 * dt
		b.h += b.vh * dt
		if b.h <= 0.0:
			b.h = 0.0
			b.vh = 0.0
			b.vel *= exp(-7.0 * dt)
			b.spin = 0.0
			if not b.landed and b.t > 0.12:
				b.landed = true
				G.fx.stamp(3, b.pos + Vector2(0, 14), randf_range(24, 46), Color(0.22, 0.012, 0.01))
		b.pos = G.world.keep_in(b.pos + b.vel * dt, 10.0)
		b.yaw += b.spin * dt
		var k := minf(1.0, b.t * 3.6)
		var tilt := b.dir * PI * 0.5 * k * k
		var n := b.rec.node
		n.basis = (Basis(Vector3.UP, b.yaw) * Basis(Vector3.RIGHT, -tilt * -1.0)).scaled_local(Vector3.ONE * b.sc)
		# rotate about the feet, then slide so the body stays centred on its spot
		var mid := n.basis * Vector3(0, 0.85, 0)
		n.position = p3(b.pos + Vector2(0, FEET * (1.0 - k) + 10.0 * k), b.h + 0.13 * k) - Vector3(mid.x, 0, mid.z) * k
		if b.t < 1.6:
			n.set_instance_shader_parameter("misc", Vector4(b.rec.seed_, 0.5, -0.62 * minf(1.0, b.t * 2.0), 0.0))
		if b.t > 8.0:
			var q := (b.t - 8.0) / 1.0
			n.set_instance_shader_parameter("misc", Vector4(b.rec.seed_, 0.5, -0.62, clampf(q, 0.01, 1.0)))
			if q >= 1.0:
				n.queue_free()
				_bodies.remove_at(i)


func clear_actors() -> void:
	for o in _live.keys():
		_live[o].node.queue_free()
	_live.clear()
	for b in _bodies:
		b.rec.node.queue_free()
	_bodies.clear()
