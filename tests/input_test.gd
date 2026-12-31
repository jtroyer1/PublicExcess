extends Node
## Drives the real keyboard, mouse and gamepad paths with synthetic events and checks that the game responds.
## Run: tests/run.sh input --input --secs=90

var bad := 0


func ok(what: String, pass_: bool) -> void:
	print("INPUT %s %s" % ["ok  " if pass_ else "FAIL", what])
	bad += 0 if pass_ else 1


func key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func tap(k: Key) -> void:
	key(k, true)
	await wait(0.06)
	key(k, false)
	await wait(0.12)


func mouse(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = get_viewport().get_final_transform() * p
	e.global_position = e.position
	Input.parse_input_event(e)


func button(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.position = get_viewport().get_final_transform() * G.main.mouse()
	e.pressed = down
	Input.parse_input_event(e)


func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func pad_button(b: JoyButton, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
	im.save_jpg("%s/in_%s.jpg" % [G.args.shots, n], 0.88)
	RenderingServer.render_loop_enabled = not G.args.has("quick")


func _ready() -> void:
	var m = G.main
	while m.state != m.S.TITLE:
		await wait(0.1)
	await wait(0.6)
	RenderingServer.render_loop_enabled = not G.args.has("quick")  # see bot.gd
	await snap("title")
	await tap(KEY_DOWN)
	await tap(KEY_DOWN)
	ok("menu moves", m.menu_i == 2)
	await tap(KEY_ENTER)
	ok("settings opens", m.panel == "settings")
	var v: float = G.settings.music
	await tap(KEY_LEFT)
	ok("music volume changes", G.settings.music < v)
	await tap(KEY_RIGHT)
	await snap("settings")
	await tap(KEY_ESCAPE)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	ok("how-to opens", m.panel == "how")
	await snap("how")
	await tap(KEY_ESCAPE)
	mouse(Vector2(960, 640))
	await wait(0.1)
	ok("mouse hovers the menu", m.menu_i == 0)
	button(MOUSE_BUTTON_LEFT, true)
	await wait(0.1)
	button(MOUSE_BUTTON_LEFT, false)
	ok("click starts a game", m.state == m.S.INTRO)
	while m.state != m.S.PLAY:
		await wait(0.1)
	m.god = true
	var p = G.world.players[0]
	p.use_kb = true
	var a: Vector2 = p.pos
	key(KEY_D, true)
	await wait(0.4)
	key(KEY_D, false)
	ok("D moves right", p.pos.x > a.x + 60.0)
	a = p.pos
	key(KEY_W, true)
	await wait(0.4)
	key(KEY_W, false)
	ok("W moves up", p.pos.y < a.y - 60.0)
	mouse(G.to_screen(p.pos) + Vector2(-400, 0))
	await wait(0.1)
	ok("mouse aims", p.aim.x < -0.9)
	button(MOUSE_BUTTON_LEFT, true)
	await wait(0.3)
	ok("left button fires", G.world.shots.size() > 0)
	button(MOUSE_BUTTON_LEFT, false)
	await wait(1.5)
	key(KEY_DOWN, true)
	await wait(0.3)
	ok("arrow keys aim and fire", p.aim.y > 0.9)
	key(KEY_DOWN, false)
	key(KEY_A, true)
	key(KEY_SPACE, true)
	await wait(0.05)
	ok("space dashes", p.dash_t > 0.0)
	key(KEY_SPACE, false)
	key(KEY_A, false)
	var s: int = p.showstoppers
	await tap(KEY_E)
	ok("E uses a showstopper", p.showstoppers == s - 1)
	await wait(1.0)
	await tap(KEY_ESCAPE)
	ok("escape pauses", m.paused)
	await snap("pause")
	await tap(KEY_ESCAPE)
	ok("escape resumes", not m.paused)
	p.pads.assign([0])
	a = p.pos
	axis(JOY_AXIS_LEFT_X, 1.0 if p.pos.x < 960.0 else -1.0)
	axis(JOY_AXIS_RIGHT_Y, -1.0)
	await wait(0.4)
	ok("left stick moves", absf(p.pos.x - a.x) > 60.0)
	ok("right stick aims", p.aim.y < -0.9)
	axis(JOY_AXIS_LEFT_X, 0.0)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	await wait(0.2)
	ok("nothing held, not firing", not p.firing)
	pad_button(JOY_BUTTON_X, true)
	await wait(0.2)
	ok("X fires standing still", p.firing and p.aim.y < -0.9)
	axis(JOY_AXIS_LEFT_X, -1.0)
	await wait(0.2)
	ok("X fires the way you run", p.firing and p.aim.x < -0.9)
	axis(JOY_AXIS_RIGHT_Y, 1.0)
	await wait(0.2)
	ok("right stick overrides", p.firing and p.aim.y > 0.9)
	axis(JOY_AXIS_RIGHT_Y, 0.0)
	axis(JOY_AXIS_LEFT_X, 0.0)
	pad_button(JOY_BUTTON_X, false)
	await wait(0.2)
	ok("letting go of X stops", not p.firing)
	# lose everything, on purpose
	m.god = false
	m.credits = 1
	p.lives = 1
	p.strikes = 2
	p.invuln = 0.0
	p.insurance = 0
	p.hurt(Vector2.RIGHT)
	while m.state != m.S.CONTINUE:
		await wait(0.1)
	await wait(1.6)
	await snap("continue")
	await tap(KEY_ENTER)
	ok("continue accepted", m.state == m.S.PLAY and m.credits == 0)
	await wait(1.2)
	p.lives = 1
	p.strikes = 2
	p.invuln = 0.0
	p.insurance = 0
	p.hurt(Vector2.RIGHT)
	while m.state != m.S.OVER:
		await wait(0.1)
	await wait(2.6)
	ok("game over after last credit", true)
	await snap("over")
	await tap(KEY_ENTER)
	await wait(0.2)
	ok("back to title", m.state == m.S.TITLE)
	# the last screen, with a full haul
	G.show.prizes = [0, 0, 1, 2, 2, 2, 3, 4, 5, 6, 7]
	G.show.clout = 1234567
	m._finish(true)
	await wait(3.0)
	await snap("win")
	m.ads_left = 2
	m.ad_t = 0.0
	m.set_state(m.S.ADS)
	await wait(2.0)
	await snap("ad")
	print("INPUT done, failures=", bad)
	get_tree().quit(bad)
