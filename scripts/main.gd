extends Node
## The running order: title, rounds, wheel, adverts, game over. Owns the scene tree.

const Rooms = preload("res://scripts/rooms.gd")
enum S { LOAD, TITLE, INTRO, PLAY, CLEAR, WHEEL, ADS, CONTINUE, OVER, EXIT }

var state := S.LOAD
var st := 0.0
var paused := false
var panel := ""
var panel_i := 0
var menu_i := 0
var round_i := 0
var credits := 3
var won := false
var new_hi := false
var room_bonus := 0
var room_note := ""
var next_twist := "none"
var map := {}             # this act's floor plan, see Rooms.make_map
var heading := Vector2.RIGHT  # which way they were going when they left the last room
const DITHER := 30.0       # how long you get to pick a door
var wheel_a := 0.0
var wheel_v := 0.0
var wheel_state := 0
var wheel_t := 0.0
var wheel_pick := 0
var ad_i := randi() % 100   # hud.gd has the list
var ad_t := 0.0
var ads_left := 0
var slow := 1.0          # cinematic time scale, eases back to 1
var bot = null
var god := false
var _nav := {}
var _mouse := Vector2(960, 540)
var _stick := Vector2.ZERO
var _root: Node2D
var _warp: ShaderMaterial
var _tape: ShaderMaterial
var _dark_a := 0.0
var _parade := 0.0
var _lead := Vector2.ZERO


func _ready() -> void:
	G.main = self
	if G.args.has("mute"):
		AudioServer.set_bus_mute(0, true)
	randomize()
	G.show = load("res://scripts/show.gd").new()
	add_child(G.show)
	_root = Node2D.new()
	add_child(_root)
	G.fx = load("res://scripts/fx.gd").new()
	G.world = load("res://scripts/world.gd").new()
	_root.add_child(G.world)
	_root.add_child(G.fx)
	add_child(load("res://scripts/studio.gd").new())
	var l1 := CanvasLayer.new()
	l1.layer = 1
	add_child(l1)
	_warp = _screen_rect(l1, "res://shaders/warp.gdshader")
	var l2 := CanvasLayer.new()
	l2.layer = 5
	add_child(l2)
	G.hud = load("res://scripts/hud.gd").new()
	l2.add_child(G.hud)
	var l3 := CanvasLayer.new()
	l3.layer = 10
	add_child(l3)
	_tape = _screen_rect(l3, "res://shaders/tape.gdshader")
	_apply_fullscreen()
	if G.args.has("bot"):
		var d = load("res://scripts/bot.gd").new()
		add_child(d)
	set_state(S.LOAD)


func _screen_rect(parent: Node, sh: String) -> ShaderMaterial:
	var r := ColorRect.new()
	r.size = G.SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load(sh)
	r.material = m
	parent.add_child(r)
	return m


func _apply_fullscreen() -> void:
	if G.args.has("bot"):
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if G.settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func mouse() -> Vector2:
	return _mouse


# ---------------------------------------------------------------- input for menus

func _input(e: InputEvent) -> void:
	if e is InputEventMouse:
		_mouse = e.position
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_W, KEY_UP: _nav.up = true
			KEY_S, KEY_DOWN: _nav.down = true
			KEY_A, KEY_LEFT: _nav.left = true
			KEY_D, KEY_RIGHT: _nav.right = true
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _nav.ok = true
			KEY_ESCAPE, KEY_P: _nav.back = true
			KEY_F11:
				G.settings.fullscreen = not G.settings.fullscreen
				_apply_fullscreen()
				G.save_cfg()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_nav.ok = true
		_nav.click = true
	elif e is InputEventMouseMotion:
		_hover(mouse())
	elif e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_DPAD_UP: _nav.up = true
			JOY_BUTTON_DPAD_DOWN: _nav.down = true
			JOY_BUTTON_DPAD_LEFT: _nav.left = true
			JOY_BUTTON_DPAD_RIGHT: _nav.right = true
			JOY_BUTTON_A: _nav.ok = true
			JOY_BUTTON_START: _nav.back = true
			JOY_BUTTON_B: _nav.b = true
			JOY_BUTTON_X:
				if state in [S.WHEEL, S.ADS]:
					_nav.ok = true
	elif e is InputEventJoypadMotion:
		if e.axis == JOY_AXIS_TRIGGER_RIGHT:
			pass
		elif e.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var o := _stick
			if e.axis == JOY_AXIS_LEFT_X:
				_stick.x = e.axis_value
			else:
				_stick.y = e.axis_value
			if o.y > -0.6 and _stick.y <= -0.6: _nav.up = true
			if o.y < 0.6 and _stick.y >= 0.6: _nav.down = true
			if o.x > -0.6 and _stick.x <= -0.6: _nav.left = true
			if o.x < 0.6 and _stick.x >= 0.6: _nav.right = true
		elif e.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y] and absf(e.axis_value) > 0.8 and state in [S.WHEEL, S.ADS]:
			_nav.ok = true


func _hover(m: Vector2) -> void:
	if panel == "settings":
		var i := int((m.y - (540 - 351 + 92 + 48 - 31)) / 62.0)
		if i >= 0 and i < 9 and absf(m.x - 960) < 480:
			panel_i = i
	elif paused and panel == "":
		var i := int((m.y - (540 - 195 + 92 + 56 - 32)) / 64.0)
		if i >= 0 and i < 4 and absf(m.x - 960) < 480:
			panel_i = i
	elif state == S.TITLE and panel == "":
		var i := int((m.y - 607.0) / 66.0)
		if m.y > 607 and i < 5 and absf(m.x - 960) < 300:
			if i != menu_i:
				Sfx.play("uimove", -8)
			menu_i = i


func _hit(k: String) -> bool:
	return _nav.get(k, false)


func press_ok() -> void:
	_nav.ok = true


# ---------------------------------------------------------------- flow

func set_state(s: int) -> void:
	state = s
	st = 0.0


func start_game(n: int, from_round := 0) -> void:
	G.show.reset()
	G.world.reset(n)
	round_i = from_round
	credits = 3
	won = false
	next_twist = "none"
	map = {}
	_enter_round()


func _enter_round() -> void:
	if map.get("group", -1) != floori(round_i / 5.0):
		_new_map()
		if G.args.has("set"):  # tests: start in a given setting
			here().set = G.args.set
	var r: Dictionary = Rooms.get_room(round_i).duplicate(true)
	var isb: bool = r.has("boss")
	var place: Dictionary = Rooms.SETTINGS[here().set]
	if not isb:
		r.pool.append_array(place.pool)
	G.stage.set_look(Rooms.ACTS[r.act].merged({"paint": place.paint, "light": place.light}, true), r.get("theme", place.theme))
	G.world.build_room(r, "none" if isb else next_twist, round_i, {} if isb else place, heading, _ways())
	G.stage.rebuild()
	G.stage.dress(here().set)
	next_twist = "none"
	Sfx.music("boss" if isb else "stage")
	Sfx.pitch([1.0, 1.0595, 0.944][r.act] if not isb else 1.0)
	Sfx.play("fanfare", -2)
	if r.has("call"):
		G.show.raw_say(r.call, 3)
	else:
		G.show.say("syndication", 3)
	if not isb and round_i % 5 > 0:
		G.show.raw_say(place.call, 2)
	for p in G.world.players:
		if p.state == 2 and G.world.players.size() > 1:  # partners come back for the next round
			p.state = 0
			p.lives = 1
			p.strikes = 0
			p.invuln = 3.0
	set_state(S.INTRO)


func _new_map() -> void:
	var g := floori(round_i / 5.0)
	map = Rooms.make_map(g)
	heading = Vector2.RIGHT
	for c in range(1, round_i % 5 + 1):  # joined part way through
		_step(c, 1)


func _step(c: int, row: int) -> void:
	map.at = Vector2i(c, row)
	map.path.append(map.at)


func here() -> Dictionary:
	return map.cols[map.at.x][map.at.y]


## Doors out of this room: [direction, row in the next column]. The boss is always straight across.
func _ways() -> Array:
	var c: int = map.at.x + 1
	if c >= map.cols.size():
		return []
	if map.cols[c][1].boss:
		return [[Vector2.RIGHT, 1]]
	var out: Array = []
	for d in [-1, 0, 1]:
		var r: int = map.at.y + d
		if r >= 0 and r < 3:
			out.append([[Vector2.UP, Vector2.RIGHT, Vector2.DOWN][d + 1], r])
	return out


func _open_doors() -> void:
	var last: bool = true
	for e in G.world.exits:
		if e.row >= 0:
			e.unlocked = true
			last = last and map.cols[map.at.x + 1][e.row].boss
	G.world.stock = G.world.Shop.stock(G.world, round_i)
	G.show.say("lastdoor" if last else ("shop" if not G.show.shopped or randf() < 0.45 else "exit"), 3)
	G.show.shopped = true
	Sfx.play("ding", -2)
	Sfx.play("roll", -6)
	G.world.guns_on = false
	set_state(S.EXIT)


func _choosing() -> void:
	var w = G.world
	w.Shop.update(w, get_process_delta_time())
	if st > 0.6:
		for p in w.players:
			if not p.alive():
				continue
			for e in w.exits:
				if e.unlocked and p.pos.distance_to(e.pos) < 112.0:
					_leave_by(e)
					return
	if st > DITHER - 5.0 and int(st) != int(st - get_process_delta_time()):
		Sfx.play("tick", 2, 0.7)
	if st > DITHER:
		var open: Array = w.exits.filter(func(e): return e.unlocked)
		G.show.say("exitslow", 3)
		_leave_by(open.pick_random())


func _leave_by(e: Dictionary) -> void:
	heading = e.dir
	round_i += 1
	_step(map.at.x + 1, e.row)
	G.show.unsay("exit")
	G.show.unsay("lastdoor")
	G.show.unsay("shop")
	Sfx.play("dash", 0, 0.7)
	if here().mystery:
		wheel_state = 0
		wheel_v = randf_range(8.0, 10.0)
		wheel_t = 0.0
		wheel_a = randf() * TAU
		G.show.say("wheel", 3)
		set_state(S.WHEEL)
	else:
		_enter_round()


func _room_cleared() -> void:
	var w = G.world
	w.finish_room()
	var fast := maxi(0, int(90.0 - w.room_t))
	room_bonus = (5000 + round_i * 1500 + fast * 100) * (3 if w.room.has("boss") else (2 if here().mystery else 1))
	G.show.clout += room_bonus
	room_note = ["Cleared in %d seconds" % int(w.room_t), "The janitor has asked for a transfer", "Several extras are now ex-extras", "Broadcast standards has fainted",
		"The carpet has been declared a crime scene", "Health and safety: neither", "That was a rental. All of it was a rental", "Somebody find the caterer. All of the caterer",
		"The mop has handed in its notice", "%d witnesses. No statements" % (G.show.kills / 3 + 2), "Lost property: eleven left shoes"].pick_random()
	G.show.challenge = {}
	if w.room.get("boss", "") == "dazz":  # he is saving himself for the speech
		G.show.unsay("overkill")
	elif w.room.has("boss"):
		G.show.unsay("overkill")
		G.show.say("bossdead", 3)
	elif round_i == 0:  # his catchphrase
		G.show.raw_say(G.show.LINES.clear[0], 3)
	else:
		G.show.unsay("overkill")
		G.show.say("bit" if randf() < 0.4 else "clear", 2)
	G.show.excitement = 1.0
	Sfx.play("fanfare")
	Sfx.play("cheer", -2)
	for i in 12:
		G.fx.confetti(w.edge_point(i * TAU / 12.0), 22, 900, 3.0)
	set_state(S.CLEAR)


func _after_clear() -> void:
	var was: Dictionary = G.world.room
	if was.get("boss", "") == "dazz" and round_i == Rooms.LIST.size() - 1:
		_finish(true)
		return
	if (round_i + 1) % 5 == 0:
		round_i += 1
		ads_left = 2
		ad_t = 0.0
		G.show.say("ad", 3)
		Sfx.music("lobby")
		Sfx.pitch(1.0)
		G.world.wipe()
		set_state(S.ADS)
	else:
		_open_doors()


func _finish(victory: bool) -> void:
	won = victory
	var earned: int = G.show.clout + G.show.spent  # shopping never costs you the record
	new_hi = earned > G.hi
	if new_hi:
		G.hi = earned
		G.save_cfg()
	G.show.say("win" if victory else "over", 3)
	Sfx.play("fanfare" if victory else "sad", 0)
	Sfx.play("cheer" if victory else "boo", -2)
	Sfx.music("lobby")
	Sfx.pitch(1.0)
	set_state(S.OVER)


func to_title() -> void:
	if paused:
		G.show.hush()
	paused = false
	panel = ""
	G.world.reset(0)
	G.world.room = {}
	G.world.half = Vector2(800, 372)
	G.world.corner = 180.0
	G.world.twist = "none"
	G.show.reset()
	G.fx.clear_stage()
	map = {}
	G.stage.set_look(Rooms.ACTS[0])
	G.stage.rebuild()
	Sfx.music("lobby")
	Sfx.pitch(1.0)
	Sfx.loop("beam", false)
	set_state(S.TITLE)


# ---------------------------------------------------------------- frame

func _process(raw: float) -> void:
	raw = minf(raw, 1.0 / 20.0)
	if panel != "" or paused:
		_menus()
		G.hud.update(raw)
		_nav.clear()
		return
	st += raw
	slow = move_toward(slow, 1.0, raw * 0.45)
	var dt := raw * slow
	if G.fx.freeze > 0.0:
		G.fx.freeze -= raw
		dt *= 0.04
	match state:
		S.LOAD:
			if Sfx.ready_flag:
				to_title()
				G.show.say("title", 3)
		S.TITLE: _title(raw)
		S.INTRO:
			G.world.guns_on = false
			G.world.update(dt)
			if st > 2.9:
				G.world.guns_on = true
				G.world.begin()
				if round_i == 0 or G.world.room.has("boss"):
					G.show.say("start" if round_i == 0 else ("dazz" if G.world.room.boss == "dazz" else "boss"), 2)
				set_state(S.PLAY)
		S.PLAY:
			G.world.guns_on = true
			G.world.update(dt)
			G.show.play_update(dt)
			if G.world.done():
				_room_cleared()
			elif G.world.out_of_contestants():
				G.world.over = true
				Sfx.loop("beam", false)
				if credits > 0:
					set_state(S.CONTINUE)
				else:
					_finish(false)
		S.CLEAR:
			G.world.update(dt)
			if st > 3.2:
				_after_clear()
		S.EXIT:
			G.world.update(dt)
			_choosing()
		S.WHEEL:
			G.world.update(dt)
			_wheel(raw)
		S.ADS:
			ad_t += raw
			if ad_t > 4.2 or (_hit("ok") and ad_t > 0.4):
				ad_t = 0.0
				ad_i += 1
				ads_left -= 1
				Sfx.play("ding", -6)
				if ads_left <= 0:
					_enter_round()
		S.CONTINUE:
			G.world.update(dt * 0.25)
			if st < raw * 1.5:
				G.show.say("continue", 3)
			if st > 1.0 and int(st) != int(st - raw):
				Sfx.play("tick", 2, 0.5)
			if st > 0.9 and _hit("ok"):
				credits -= 1
				G.show.clout /= 2
				G.world.over = false
				for p in G.world.players:
					p.lives = 4
					p.strikes = 0
					p.showstoppers = 2
					p.state = 1
					p.respawn = 0.4
				Sfx.play("uiok")
				set_state(S.PLAY)
			elif st > 11.0:
				_finish(false)
		S.OVER:
			G.world.update(dt * 0.3)
			if won and randf() < raw * 6.0:
				G.fx.boom(G.to_world(Vector2(randf_range(200, 1720), randf_range(200, 900))), randf_range(80, 200), G.party(randi()), randf() < 0.6)
			if st > (6.0 if won else 2.0) and _hit("ok"):
				if won:
					won = false
					round_i += 1
					_enter_round()
				else:
					to_title()
			elif st > 1.0 and _hit("back"):
				to_title()
	if _hit("back") and state in [S.INTRO, S.PLAY, S.CLEAR, S.EXIT, S.WHEEL, S.CONTINUE] and st > 0.0:
		paused = true
		panel_i = 0
		Sfx.loop("beam", false)
		Sfx.play("uiok", -4)
	_camera(raw)
	var u := Time.get_ticks_usec()
	G.fx.update(dt, raw)
	u = G.lap("fx", u)
	G.stage.update(raw)
	u = G.lap("stage", u)
	G.show.update(raw)
	G.hud.update(raw)
	G.world.queue_redraw()
	_screen(raw)
	_nav.clear()


## Follows the contestants: a wide shot of the whole set first, then close enough to see their faces.
func _camera(raw: float) -> void:
	var w = G.world
	var c := G.CENTER - Vector2(0, 48)
	var z := 1.0
	var box := Rect2()
	var any := false
	for p in w.players:
		if p.state != 2:
			box = box.expand(p.pos) if any else Rect2(p.pos, Vector2.ZERO)
			any = true
	if state in [S.LOAD, S.TITLE, S.ADS]:
		G.cam = c
		G.zoom = z
		_lead = Vector2.ZERO
		return
	if not any:
		return
	c = box.get_center()
	z = clampf(minf(1920.0 / (box.size.x + 620.0), 830.0 / (box.size.y + 520.0)), 0.5, 0.8)
	if state == S.INTRO and st < 1.5:
		z = 0.5
	if state == S.EXIT:  # step back far enough to see the doors
		z = 0.54
	var want := Vector2.ZERO
	if w.players.size() == 1:
		want = w.players[0].aim * Vector2(130, 90)
	_lead = _lead.lerp(want, G.damp(2.2, raw))
	if state == S.INTRO and st <= raw * 1.5:
		G.zoom = z
	G.zoom = lerpf(G.zoom, z, G.damp(3.0, raw))
	# keep the set in frame and clear of the scoreboard
	c += _lead
	var lo: Vector2 = G.CENTER - w.half + Vector2(840, 300) / G.zoom
	var hi: Vector2 = G.CENTER + w.half - Vector2(840, 410) / G.zoom
	c.x = clampf(c.x, lo.x, hi.x) if lo.x < hi.x else (lo.x + hi.x) * 0.5
	c.y = clampf(c.y, lo.y, hi.y) if lo.y < hi.y else (lo.y + hi.y) * 0.5
	G.cam = c if state == S.INTRO and st <= raw * 1.5 else G.cam.lerp(c, G.damp(7.0, raw))


func _screen(raw: float) -> void:
	var tr: float = G.fx.trauma
	# a nudge, not an earthquake: at most a few pixels, and smooth
	var amt: float = tr * tr * 5.0 * G.settings.shake
	var q: float = G.hud.t * 31.0
	var nudge := Vector2(sin(q) + 0.5 * sin(q * 1.7 + 1.0), sin(q * 1.23 + 2.0) + 0.5 * sin(q * 1.9)) * amt * 0.66
	# on the viewport, not the nodes: particles keep their type and speed in their transforms
	get_viewport().canvas_transform = Transform2D(0.0, Vector2.ONE * G.zoom, 0.0, G.MID - G.cam * G.zoom + nudge)
	G.stage.shake(nudge)
	var arr := PackedVector4Array()
	for i in 8:
		if i < G.fx.waves.size():
			var w: Array = G.fx.waves[i]
			var sp: Vector2 = G.to_screen(w[2])
			arr.append(Vector4(sp.x, sp.y, w[4] * w[0] * G.zoom, w[3] * (1.0 - w[0] / w[1])))
		else:
			arr.append(Vector4.ZERO)
	_warp.set_shader_parameter("waves", arr)
	var f: Color = G.fx.flash_col
	_warp.set_shader_parameter("flash", Vector4(f.r, f.g, f.b, f.a))
	_tape.set_shader_parameter("t", fmod(G.hud.t, 100.0))
	_tape.set_shader_parameter("wear", 1.0 if G.settings.crt else 0.0)
	var dark: bool = G.world.twist == "dark" and state in [S.INTRO, S.PLAY, S.CLEAR, S.EXIT]
	_dark_a = move_toward(_dark_a, 1.0 if dark else 0.0, raw * 1.5)


## How far the electric bill is overdue.
func dark_level() -> float:
	return _dark_a


func _wheel(raw: float) -> void:
	var n := Rooms.TWISTS.size()
	var before := int(floorf(wheel_a / TAU * n))
	wheel_a += wheel_v * raw
	if int(floorf(wheel_a / TAU * n)) != before:
		Sfx.play("tick", -3, 0.9 + wheel_v * 0.05)
	match wheel_state:
		0:
			if (st > 0.5 and _hit("ok")) or st > 7.0:
				wheel_state = 1
				Sfx.play("boom1")
				Sfx.play("roll", -3)
				G.hud.stamps.clear()
				G.fx.shake(0.3)
		1:
			wheel_v = maxf(0.0, wheel_v * exp(-1.5 * raw) - raw * 1.1)
			if wheel_v <= 0.02:
				wheel_v = 0.0
				wheel_state = 2
				wheel_t = 0.0
				wheel_pick = int(fposmod(-PI * 0.5 - wheel_a, TAU) / (TAU / n)) % n
				next_twist = Rooms.TWISTS[wheel_pick].id
				Sfx.play("ding", 0)
				Sfx.play("applause" if next_twist in ["jackpot", "happy", "none", "boom"] else "gasp", -3)
				G.show.unsay("wheel")
				G.show.raw_say(Rooms.TWISTS[wheel_pick].call, 3)
		2:
			wheel_t += raw
			if wheel_t > 2.3 or (wheel_t > 0.6 and _hit("ok")):
				_enter_round()


func _title(raw: float) -> void:
	if _hit("up"):
		menu_i = posmod(menu_i - 1, 5)
		Sfx.play("uimove", -6)
	if _hit("down"):
		menu_i = posmod(menu_i + 1, 5)
		Sfx.play("uimove", -6)
	# the warm-up act: a parade of tonight's victims, periodically detonated
	var w = G.world
	_parade -= raw
	if _parade <= 0.0:
		_parade = 0.55
		var e = w.E.new()
		e.setup([0, 0, 1, 2, 3, 5, 6, 7, 9, 10, 11, 12, 13, 14, 15, 16].pick_random(), G.to_world(Vector2(-60, randf_range(300, 960))))
		e.a = Vector2(randf_range(120, 200), 0)
		w.enemies.append(e)
	for e in w.enemies:
		e.t += raw
		e.dir = Vector2.RIGHT
		e.pos += e.a * raw
		if G.to_screen(e.pos).x > 1980:
			e.dead = true
		elif randf() < raw * 0.035:
			e.dead = true
			G.fx.boom(e.pos, randf_range(90, 190), G.party(randi()))
			G.fx.confetti(e.pos, 20, 500)
			G.fx.stamp(1, e.pos, 40, e.col)
	w.enemies = w.enemies.filter(func(e): return not e.dead)
	if _hit("ok") and st > 0.3:
		Sfx.play("uiok")
		match menu_i:
			0: start_game(1)
			1: start_game(2)
			2:
				panel = "settings"
				panel_i = 0
			3: panel = "how"
			4: get_tree().quit()


func _menus() -> void:
	var rows := 9 if panel == "settings" else (4 if panel == "" else 1)
	if _hit("up") or _hit("down"):
		panel_i = posmod(panel_i + (1 if _hit("down") else -1), rows)
		Sfx.play("uimove", -6)
	var go := _hit("ok")
	var out := _hit("back") or _hit("b")
	if panel == "how":
		if go or out:
			panel = ""
			Sfx.play("uiok", -4)
		return
	if panel == "settings":
		var d := float(_hit("right")) - float(_hit("left"))
		if go and panel_i in [0, 1, 2, 3]:
			d = -1.0 if _hit("click") and mouse().x < 1310 else 1.0
		var s: Dictionary = G.settings
		if d != 0.0 or go:
			match panel_i:
				0: s.music = clampf(snappedf(s.music + d * 0.1, 0.1), 0, 1)
				1: s.sfx = clampf(snappedf(s.sfx + d * 0.1, 0.1), 0, 1)
				2: s.host = clampf(snappedf(s.host + d * 0.1, 0.1), 0, 1)
				3: s.shake = clampf(snappedf(s.shake + d * 0.25, 0.25), 0, 1.5)
				4: s.flash = not s.flash
				5: s.crt = not s.crt
				6:
					s.fullscreen = not s.fullscreen
					_apply_fullscreen()
				7: s.signs = not s.signs
				8: out = out or go
			Sfx.apply_volume()
			Sfx.play("uimove", -4)
		if out:
			panel = ""
			panel_i = 0
			G.save_cfg()
			Sfx.play("uiok", -4)
		return
	if out:
		paused = false
	elif go:
		Sfx.play("uiok", -4)
		match panel_i:
			0: paused = false
			1:
				panel = "settings"
				panel_i = 0
			2: panel = "how"
			3: to_title()
