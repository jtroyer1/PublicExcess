extends RefCounted
## A contestant. Move with one hand, commit atrocities with the other.

enum { BLASTER, CONFETTI, PIE, CHICKEN, KARAOKE, VINYL, DISCO, HOLE, FEEDBACK, BOWLING, SHIRTS }
const WEAPONS := [
	{"name": "HOUSE BLASTER", "ammo": -1.0, "cd": 0.105, "col": Color(1.0, 0.85, 0.3), "yell": ""},
	{"name": "CONFETTI CANNON", "ammo": 42.0, "cd": 0.34, "col": Color(1.0, 0.35, 0.7), "yell": "The Confetti Cannon! It's mostly staples!"},
	{"name": "PIE MORTAR", "ammo": 44.0, "cd": 0.3, "col": Color(1.0, 0.92, 0.75), "yell": "The Pie Mortar! Fresh! From Tuesday!"},
	{"name": "HEN-SEEKING MISSILES", "ammo": 80.0, "cd": 0.17, "col": Color(1.0, 0.95, 0.35), "yell": "Hen-Seeking Missiles! Rubber chickens! Real explosives!"},
	{"name": "KARAOKE LASER", "ammo": 13.0, "cd": 0.0, "col": Color(0.3, 1.0, 0.95), "yell": "The Karaoke Laser! It cuts steel! And it does duets!"},
	{"name": "VINYL RIPPER", "ammo": 60.0, "cd": 0.19, "col": Color(0.75, 0.4, 1.0), "yell": "The Vinyl Ripper! Hey! Those are my records!"},
	{"name": "DISCO INFERNO", "ammo": 8.0, "cd": 1.0, "col": Color(0.85, 0.95, 1.0), "yell": "Disco Inferno! We are renting that by the hour!"},
	{"name": "BLACK FRIDAY HOLE", "ammo": 7.0, "cd": 1.15, "col": Color(0.6, 0.25, 1.0), "yell": "The Black Friday Hole! Everything! Must! Go!"},
	{"name": "FEEDBACK MIC", "ammo": 55.0, "cd": 0.24, "col": Color(0.4, 0.75, 1.0), "yell": "The Feedback Mic! Is this thing on?"},
	{"name": "BOWLING BALLISTICS", "ammo": 22.0, "cd": 0.42, "col": Color(0.35, 0.5, 1.0), "yell": "Bowling Ballistics! Those shoes are due back at nine!"},
	{"name": "T-SHIRT GATLING", "ammo": 300.0, "cd": 0.034, "col": Color(0.6, 1.0, 0.3), "yell": "The T-Shirt Gatling! Nine thousand shirts! One size!"},
]
const COLS: Array[Color] = [Color(0.78, 0.34, 0.12), Color(0.2, 0.44, 0.5)]

var idx := 0
var pos := G.CENTER
var vel := Vector2.ZERO
var push := Vector2.ZERO
var aim := Vector2.RIGHT
var r := 19.0
var lives := 4
var strikes := 0
var state := 0       # 0 alive, 1 waiting to respawn, 2 out of the show
var respawn := 0.0
var invuln := 2.0
var weapon := 0
var ammo := 0.0
var cd := 0.0
var side_cd := 0.0
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.ZERO
var skates := 0.0
var insurance := 0
var doubles := 0.0
var dazzled := 0.0
var showstoppers := 1
var kills := 0
var beam: PackedVector2Array = []
var hold := 0.0
var walk := 0.0
var recoil := 0.0
var firing := false
var use_kb := true
var pads: Array[int] = []
var _mouse_last := Vector2.ZERO
var _mouse_aim := true
var _dash_was := false
var _spec_was := false


func alive() -> bool:
	return state == 0


func infinite() -> bool:
	return weapon == 0 or G.show.overkill > 0.0


func give(w: int) -> void:
	if weapon == w:
		ammo = minf(ammo + WEAPONS[w].ammo, WEAPONS[w].ammo * 2.0)
	else:
		weapon = w
		ammo = WEAPONS[w].ammo
	hold = 0.0
	cd = 0.0


func _axis(pad: int, x: int, y: int, dead: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad, x), Input.get_joy_axis(pad, y))
	return Vector2.ZERO if v.length() < dead else v.limit_length(1.0)


func update(dt: float) -> void:
	var w = G.world
	invuln = maxf(0.0, invuln - dt)
	if state == 1:
		respawn -= dt
		if respawn <= 0.0:
			_enter_stage()
		return
	if state == 2:
		return
	var mv := Vector2.ZERO
	var fire := false
	var dash := false
	var spec := false
	if G.main.bot:
		var b: Array = G.main.bot.think(self)
		mv = b[0]; aim = b[1]; fire = b[2]; dash = b[3]; spec = b[4]
	else:
		if use_kb:
			mv = Vector2(
				float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
				float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
			var arrows := Vector2(
				float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
				float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
			var m: Vector2 = G.main.mouse()
			if m.distance_to(_mouse_last) > 3.0 or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_mouse_aim = true
				_mouse_last = m
			if arrows != Vector2.ZERO:
				aim = arrows.normalized()
				fire = true
				_mouse_aim = false
			elif _mouse_aim:
				var mw: Vector2 = G.to_world(m)
				aim = (mw - pos).normalized() if mw.distance_to(pos) > 4.0 else aim
				fire = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			dash = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			spec = Input.is_physical_key_pressed(KEY_E) or Input.is_physical_key_pressed(KEY_Q) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)
		for pad in pads:
			var ls := _axis(pad, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, 0.22)
			var rs := _axis(pad, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, 0.35)
			if ls != Vector2.ZERO:
				mv = ls
			if rs != Vector2.ZERO:
				aim = rs.normalized()
				fire = true
				_mouse_aim = false
			if Input.is_joy_button_pressed(pad, JOY_BUTTON_X):  # shoots the way you are running, unless the right stick says otherwise
				fire = true
				_mouse_aim = false
				if rs == Vector2.ZERO and ls != Vector2.ZERO:
					aim = ls.normalized()
			dash = dash or Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
			spec = spec or Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	mv = mv.limit_length(1.0)
	# movement
	dazzled = maxf(0.0, dazzled - dt)
	skates = maxf(0.0, skates - dt)
	doubles = maxf(0.0, doubles - dt)
	dash_cd -= dt
	var top: float = 415.0 * (1.4 if skates > 0.0 else 1.0) * (0.6 if dazzled > 0.0 else 1.0) * w.floor_slow(pos)
	var grip: float = 2.4 if w.twist == "butter" else (minf(7.0, w.setting.get("grip", 16.0)) if skates > 0.0 else w.setting.get("grip", 16.0))
	vel = vel.lerp(mv * top, G.damp(grip, dt))
	if dash and not _dash_was and dash_cd <= 0.0:
		dash_t = 0.17
		dash_cd = 0.75
		dash_dir = mv.normalized() if mv.length() > 0.1 else aim
		invuln = maxf(invuln, 0.3)
		G.fx.confetti(pos, 14, 260, 1.0)
		Sfx.play("dash", -4)
	_dash_was = dash
	if dash_t > 0.0:
		dash_t -= dt
		pos += dash_dir * 1350.0 * dt
		G.fx.smoke(pos + Vector2(0, 26), 1, 15, Color(0.45, 0.41, 0.35, 0.35))
	pos += (vel + push) * dt
	push *= exp(-9.0 * dt)
	pos = w.push_out(w.keep_in(pos, r), r)
	walk += vel.length() * dt * 0.035
	# firing
	firing = fire and w.guns_on
	cd -= dt
	side_cd -= dt
	recoil = maxf(0.0, recoil - dt * 8.0)
	beam = []
	if firing:
		_shoot(dt)
	else:
		hold = maxf(0.0, hold - dt * 2.0)
	if idx == 0 or beam.size() > 0:
		Sfx.loop("beam", _any_beam(), -13.0, 0.8 + hold * 0.4)
	if spec and not _spec_was and showstoppers > 0 and w.guns_on:
		showstoppers -= 1
		w.showstopper(self)
	_spec_was = spec


func _any_beam() -> bool:
	for p in G.world.players:
		if p.beam.size() > 0:
			return true
	return false


func _muzzle() -> Vector2:
	return pos + aim * 34.0 + Vector2(0, -4)


func _blast(o: Vector2, d: Vector2) -> void:
	var n := d.orthogonal() * 7.0
	for s in [-1.0, 1.0]:
		var b = G.world.shot(self, 0, o + n * s, d.rotated(randf_range(-0.025, 0.025)) * 1350.0, 1.0, 9.0, 0.9)
		b.col = G.GOLD if idx == 0 else G.CYAN
	G.fx.glow(o, 26, G.GOLD, 0.05)
	G.stage.flash(o, 1.6, 2.4, Color(1.0, 0.75, 0.42), 0.05)


func _shoot(dt: float) -> void:
	var w = G.world
	var d := aim
	var m := _muzzle()
	var W: Dictionary = WEAPONS[weapon]
	# slow weapons keep the sidearm chattering, and body doubles always do
	if side_cd <= 0.0:
		side_cd = WEAPONS[0].cd
		if weapon in [BLASTER, DISCO, HOLE, BOWLING]:
			_blast(m, d)
			recoil = 0.6
			Sfx.play("shoot", -13, 1.0 if idx == 0 else 1.15)
		if doubles > 0.0:
			for s in 2:
				_blast(double_pos(s) + d * 26.0, d)
	if weapon == BLASTER:
		return
	if weapon == KARAOKE:
		hold = minf(1.0, hold + dt * 0.8)
		_karaoke(dt, m, d)
		_spend(dt)
		return
	if cd > 0.0:
		return
	cd = W.cd
	recoil = 1.0
	match weapon:
		CONFETTI:
			for i in 15:
				var b = w.shot(self, 1, m, d.rotated(randf_range(-0.42, 0.42)) * randf_range(900, 1400), 1.3, 9.0, randf_range(0.28, 0.42))
				b.col = G.party(i)
				b.pierce = 1
			G.fx.confetti(m, 12, 300, 1.2)
			G.fx.shake(0.07)
			vel -= d * 160.0
			Sfx.play("shotgun", -5)
		PIE:
			var far := 420.0
			if _mouse_aim and use_kb and not G.main.bot:
				far = clampf(G.to_world(_mouse_last).distance_to(pos), 120.0, 620.0)
			for i in 2:
				var b = w.shot(self, 2, m, Vector2.ZERO, 6.0, 16.0, 0.5)
				b.a = m
				b.b = w.keep_in(pos + d.rotated((i - 0.5) * 0.28) * far * randf_range(0.9, 1.1), 10.0)
			Sfx.play("toss", -5)
		CHICKEN:
			var b = w.shot(self, 3, m, d.rotated(randf_range(-0.6, 0.6)) * 520.0, 4.0, 14.0, 3.0)
			b.a = d
			Sfx.play("squawk", -8, 1.0, 0.25)
		VINYL:
			for s in [-0.07, 0.07]:
				var b = w.shot(self, 5, m, d.rotated(s) * 1000.0, 2.0, 17.0, 3.0)
				b.pierce = 99
				b.bounces = 5
			Sfx.play("vinyl", -7)
		DISCO:
			w.shot(self, 6, m, d * 330.0, 0.0, 26.0, 4.6)
			Sfx.play("prize", -6, 0.7)
		HOLE:
			w.shot(self, 7, m, d * 520.0, 0.0, 20.0, 2.6)
			Sfx.play("hole", -3)
		FEEDBACK:
			var b = w.shot(self, 8, m, d * 820.0, 2.4, 30.0, 0.75)
			b.pierce = 99
			G.fx.shake(0.05)
			Sfx.play("sonic", -8)
		BOWLING:
			var b = w.shot(self, 9, m, d * 900.0, 9.0, 34.0, 3.0)
			b.pierce = 99
			b.bounces = 2
			Sfx.play("bowl", -2)
		SHIRTS:
			var b = w.shot(self, 10, m, d.rotated(randf_range(-0.13, 0.13)) * 1250.0, 1.0, 12.0, 0.8)
			b.col = G.party(randi())
			b.pierce = 1
			vel -= d * 26.0
			Sfx.play("gat", -11)
	_spend(1.0)


func _spend(n: float) -> void:
	if infinite():
		return
	ammo -= n
	if ammo <= 0.0:
		G.fx.say(pos + Vector2(0, -60), "OUT!", 28, G.RED)
		Sfx.play("uimove", -4, 0.6)
		weapon = 0
		hold = 0.0


func _karaoke(dt: float, m: Vector2, d: Vector2) -> void:
	var w = G.world
	beam = PackedVector2Array([m])
	var p := m
	var width := 10.0 + 24.0 * hold
	for seg in 3:  # two bounces, because physics is also a sponsor
		var walked := 0.0
		for i in 70:
			var s: float = -w.sdf(p)
			if s < 2.0 and walked > 0.0:
				break
			s = maxf(s, 3.0)
			p += d * s
			walked += s
			if walked > 3600.0:
				break
		beam.append(p)
		var nrm: Vector2 = w.normal_at(p)
		d = d.bounce(nrm)
		G.fx.sparks(p, 1, G.CYAN, 400, 5, 0.3)
		p = p - nrm * 5.0
	for e in w.enemies.duplicate():
		if not e.hittable():
			continue
		for i in beam.size() - 1:
			if G.seg_dist(e.pos, beam[i], beam[i + 1]) < width + e.r * e.scale:
				w.hit_enemy(e, 30.0 * dt * (1.0 + hold), (beam[i + 1] - beam[i]).normalized() * 40.0, self, false)
				break
	for tv in w.tvs.duplicate():
		for i in beam.size() - 1:
			if G.seg_dist(tv.pos, beam[i], beam[i + 1]) < width + 26.0:
				w.hit_tv(tv, 12.0 * dt)
				break
	G.fx.shake(0.02)


func double_pos(i: int) -> Vector2:
	return pos + Vector2.from_angle(G.world.t * 2.6 + i * PI) * 74.0


func hurt(by) -> void:
	if state != 0 or invuln > 0.0 or G.world.over or G.main.god:
		return
	if insurance > 0:
		insurance -= 1
		invuln = 1.0
		G.fx.ring(pos, 150, G.CYAN)
		G.fx.say(pos + Vector2(0, -50), "CLAIM APPROVED", 30, G.CYAN)
		G.world.shove(pos, 230.0, 700.0)
		Sfx.play("ding", -4)
		return
	strikes += 1
	invuln = 1.5
	G.fx.freeze = 0.09
	G.fx.shake(0.5)
	G.fx.flash(G.RED, 0.35)
	G.fx.gibs(pos, 18, COLS[idx])
	G.fx.wave(pos, 30.0)
	G.world.shove(pos, 180.0, 620.0)
	Sfx.play("hurt")
	G.show.on_strike(self, by)
	if strikes >= 3:
		G.hud.gags.incident(self, by)
		_die()


func _die() -> void:
	strikes = 0
	lives -= 1
	weapon = 0
	skates = 0.0
	doubles = 0.0
	G.fx.boom(pos, 230, COLS[idx])
	G.fx.confetti(pos, 90, 800)
	G.fx.stamp(1, pos, 90, COLS[idx])
	G.fx.flash(Color.WHITE, 0.6)
	G.fx.freeze = 0.18
	Sfx.play("buzzer", -2)
	G.show.on_death(self)
	if lives > 0:
		state = 1
		respawn = 1.7
	else:
		state = 2


func _enter_stage() -> void:
	state = 0
	invuln = 2.6
	pos = G.world.spot_near(pos, 0.0, 500.0, 80.0)
	vel = Vector2.ZERO
	showstoppers = maxi(showstoppers, 1)
	G.fx.ring(pos, 320, COLS[idx], 0.5, 24)
	G.fx.wave(pos, 40.0)
	G.fx.flash(COLS[idx], 0.25)
	G.world.shove(pos, 330.0, 900.0)
	for e in G.world.near(pos, 200.0):
		if e.kind != 17:
			G.world.hit_enemy(e, 6.0, Vector2.ZERO, self)
	Sfx.play("fanfare", -6, 1.2)
