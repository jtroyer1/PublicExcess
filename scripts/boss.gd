extends "res://scripts/enemy.gd"
## Sweeps week. Bosses are enemies with agents; limbs and heads are bosses with bosses.

const NAMES := {"potentate": "THE COUCH POTENTATE", "doppler": "DOPPLER, LORD OF WEATHER", "board": "THE BOARD OF DIRECTORS", "dazz": "DAZZ RAZZMATAZZ"}

var bk := ""
var host = null       # parent boss, for limbs
var parts: Array = []
var slot := 0
var exploded := false
var atk := 0
var phase := 0
var z := 0.0
var home := Vector2.ZERO
var regrow := 0.0
var last_atk := -1
var mouth := 0.0


static func create(what: String, sc: float):
	var W = G.world
	var me = load("res://scripts/boss.gd")
	var b = me.new()
	var far: Vector2 = G.CENTER + Vector2(W.half.x * 0.58, -60)  # the other side of the room from the way in
	match what:
		"potentate":
			b.init(what, far, 760.0 * sc, 88.0, Color(0.72, 0.25, 0.6))
			b.drop_z = 1500.0
			for i in 2:
				b.limb("arm", i, 170.0 * sc, 36.0)
		"doppler":
			b.init(what, far, 1150.0 * sc, 84.0, Color(0.5, 0.75, 1.0))
			b.drop_z = 1500.0
		"board":
			b.init(what, G.CENTER + Vector2(W.half.x * 0.5, -W.half.y + 10), 1.0, 30.0, Color(0.3, 0.3, 0.4))
			for i in 3:
				b.limb("head", i, 430.0 * sc, 46.0)
		"dazz":
			b.init(what, far, 1600.0 * sc, 72.0, G.GOLD)
			b.drop_z = 1500.0
			for i in 2:
				b.limb("hand", i, 210.0 * sc, 44.0)
	W.enemies.append(b)
	for q in b.parts:
		W.enemies.append(q)
	Sfx.play("siren", -4)
	return b


func init(what: String, p: Vector2, h: float, rad: float, c: Color) -> void:
	setup(BOSS, p)
	bk = what
	hp = h
	maxhp = h
	r = rad
	col = c
	home = p
	cd = 2.4
	entered = true


func limb(what: String, i: int, h: float, rad: float) -> void:
	var q = load("res://scripts/boss.gd").new()
	q.init(what, pos, h, rad, col)
	q.host = self
	q.slot = i
	q.cd = 2.0 + i * 1.1
	parts.append(q)


func total_hp() -> Vector2:
	if bk == "board":
		var s := Vector2.ZERO
		for q in parts:
			s += Vector2(maxf(q.hp, 0.0), q.maxhp)
		return s
	return Vector2(maxf(hp, 0.0), maxhp)


func hittable() -> bool:
	if dead or drop_z > 0.0 or z > 70.0 or regrow > 0.0 or bk == "board":
		return false
	if host and host.drop_z > 0.0:
		return false
	return true


func harmful() -> bool:
	return hittable() and stun <= 0.0


func update(dt: float) -> void:
	var w = G.world
	t += dt
	st += dt
	cd -= dt
	flash = maxf(0.0, flash - dt * 11.0)
	mouth = maxf(0.0, mouth - dt * 3.0)
	if drop_z > 0.0:
		drop_z -= dt * 1700.0
		if drop_z <= 0.0:
			drop_z = 0.0
			G.fx.boom(pos, 260, col)
			G.fx.wave(pos, 60)
			G.fx.shake(0.9)
			w.shove(pos, 500, 900)
			w.shock(pos, 700, col)
		return
	target = w.nearest_player(pos)
	var tp: Vector2 = target.pos if target else G.CENTER
	dir = (tp - pos).normalized()
	phase = 1 if hp < maxhp * 0.5 else 0
	match bk:
		"potentate": _potentate(dt, w, tp)
		"arm": _arm(dt, w, tp)
		"doppler": _doppler(dt, w, tp)
		"board": _board(dt, w)
		"head": _head(dt, w, tp)
		"dazz": _dazz(dt, w, tp)
		"hand": _hand(dt, w, tp)
	if phase == 1 and randf() < dt * 7.0 and host == null and bk != "board":
		var q := pos + Vector2.from_angle(randf() * TAU) * r * randf()
		G.fx.smoke(q, 2, 34)
		G.fx.sparks(q, 5, G.ORANGE, 260)
	if harmful() and z < 20.0:
		for p in w.players:
			if p.alive() and p.pos.distance_to(pos) < r * 0.85 + p.r * 0.6:
				p.hurt(self)


func _next_attack(n: int) -> void:
	atk = randi() % n
	if atk == last_atk:
		atk = (atk + 1) % n
	last_atk = atk
	st = 0.0
	state = 0


# ------------------------------------------------ act one: the recliner that would be king

func _potentate(dt: float, w, tp: Vector2) -> void:
	if state == 0 and cd > 0.0:
		pos = w.keep_in(pos + dir * (62.0 + phase * 40.0 + 260.0 * smoothstep(450.0, 1000.0, pos.distance_to(tp))) * dt, r)
		if cd - dt <= 0.0:
			_next_attack(4)
			state = 1
		return
	if state == 0:
		state = 1
	match atk:
		0:  # sprung a leak: homing springs
			mouth = 1.0
			if st > 0.35:
				for i in 7 + phase * 4:
					w.enemy_shot(5, pos + Vector2(0, -20), Vector2.from_angle(i * TAU / (7 + phase * 4) + t) * 430.0, G.RED)
				Sfx.play("squawk", -2, 0.4)
				_rest(2.6)
		1:  # the forbidden remote
			if state == 1:
				state = 2
				var a := (tp - pos).angle()
				w.beam(self, Vector2(0, -30), a - 0.5, 0.85, 1.5, 0.75 + phase * 0.3, 46.0, G.RED)
				if phase:
					w.beam(self, Vector2(0, -30), a + PI + 0.5, 0.85, 1.5, -0.95, 46.0, G.PINK)
				Sfx.play("siren", -9, 1.6)
			if st > 2.4:
				_rest(1.6)
		2:  # recline, and then very suddenly do not
			if state == 1:
				state = 2
				a = pos
				b = w.keep_in(tp, r)
				w.mark(b, 150.0, 1.0, func(): pass)
				Sfx.play("toss", 0, 0.4)
			var k := clampf(st / 1.0, 0.0, 1.0)
			pos = a.lerp(b, k)
			z = 4.0 * k * (1.0 - k) * 340.0
			if k >= 1.0:
				z = 0.0
				w.shock(pos, 640.0, G.ORANGE, 560.0)
				G.fx.boom(pos, 190, G.ORANGE)
				for tv in w.tvs.duplicate():
					if tv.pos.distance_to(pos) < 160.0:
						w.hit_tv(tv, 99)
				if phase and randf() < 0.6:
					st = 0.0
					state = 1
				else:
					_rest(1.8)
		3:  # side dish
			mouth = 1.0
			if st > 0.13 * (state - 1) + 0.2:
				state += 1
				w.lob(1, pos + Vector2(0, -40), tp + Vector2.from_angle(randf() * TAU) * randf_range(0, 230), 1.0)
				Sfx.play("toss", -6, 0.8)
				if state > 9 + phase * 5:
					_rest(2.0)


func _rest(x: float) -> void:
	state = 0
	cd = x * (0.7 if phase else 1.0)


func _arm(_dt: float, w, tp: Vector2) -> void:
	z = host.z
	pos = host.pos + Vector2(-98 if slot == 0 else 98, 14)
	if cd <= 0.0:
		cd = 1.9
		for i in 3:
			w.later(i * 0.12, func():
				if not dead:
					w.enemy_shot(0, pos + dir * 30.0, (tp - pos).normalized() * 380.0, G.ORANGE)
					Sfx.play("zap", -10, 0.6))


# ------------------------------------------------ act two: fronts, both cold and personal

func _doppler(dt: float, w, tp: Vector2) -> void:
	var goal: Vector2 = w.keep_in(G.CENTER.lerp(tp, 0.7) + Vector2(sin(t * 0.55) * 430.0, sin(t * 1.1) * 150.0 - 90.0), r)
	pos = pos.lerp(goal, G.damp(1.6, dt))
	if state == 0 and cd > 0.0:
		return
	if state == 0:
		_next_attack(5)
		state = 1
	match atk:
		0:  # lightning, wherever you were planning to stand
			if st > 0.16 * (state - 1):
				state += 1
				var q: Vector2 = tp + (target.vel * 0.5 if target else Vector2.ZERO) if state % 2 == 0 else w.near_action(0.0, 720.0, 30.0)
				w.lightning(q, 0.85)
				if state > 11 + phase * 7:
					_rest(1.8)
		1:  # hail, hail
			if st > 0.34 * (state - 1):
				state += 1
				var n := 16 + phase * 5
				for i in n:
					w.enemy_shot(7, pos, Vector2.from_angle((i + state * 0.5) * TAU / n) * 250.0, G.CYAN)
				Sfx.play("ding", -12, 1.8)
				if state > 5 + phase * 2:
					_rest(2.0)
		2:  # gale force sponsorship
			if state == 1:
				state = 2
				a = Vector2.RIGHT if randf() < 0.5 else Vector2.LEFT
				G.show.say("wind", 1)
				Sfx.play("dash", 2, 0.4)
			w.wind = a * 1500.0
			for i in 3:
				G.fx.emit(1, 0.0, G.cam + Vector2(-a.x * 1150.0, randf_range(-560, 560)), a * randf_range(1200, 1900), Color(0.5, 0.9, 1.2, 0.5), 3, 1.0, 0.3)
			if randf() < dt * 9.0:
				w.enemy_shot(7, w.keep_in(tp + Vector2(-a.x * 1150.0, randf_range(-480, 480)), 20.0), a * 420.0, G.CYAN)
			if st > 3.4:
				w.wind = Vector2.ZERO
				_rest(1.6)
		3:  # sunny spells
			if state == 1:
				state = 2
				var n := 3 + phase
				for i in n:
					w.beam(self, Vector2.ZERO, i * TAU / n + t, 1.0, 3.2, 0.55 * (1 if slot == 0 else -1), 40.0, G.GOLD)
				slot = 1 - slot
				Sfx.play("siren", -9, 1.3)
			if st > 4.2:
				_rest(1.4)
		4:
			for i in 2 + phase:
				w.spawn(GUST, pos + Vector2.from_angle(randf() * TAU) * 80.0, 3)
			_rest(2.2)


# ------------------------------------------------ act three, scene one: the shareholders are restless

func _board(dt: float, w) -> void:
	# the table is on castors
	if target:
		var reach: float = maxf(0.0, w.half.x - w.corner - 520.0)
		pos.x = lerpf(pos.x, G.CENTER.x + clampf(target.pos.x - G.CENTER.x, -reach, reach), G.damp(0.9, dt))
	var alive := 0
	for q in parts:
		alive += int(not q.dead)
	phase = 3 - alive
	if alive == 0 and not dead:
		w.kill(self, Vector2.ZERO)


func _head(dt: float, w, tp: Vector2) -> void:
	var rage: float = 1.0 + host.phase * 0.35
	var rest: Vector2 = host.pos + Vector2((slot - 1) * 330.0 + sin(t * 0.9 + slot) * 60.0, 175.0 + sin(t * 1.3 + slot * 2.0) * 40.0)
	rest = w.keep_in(rest + Vector2((tp.x - host.pos.x) * 0.5, maxf(0.0, tp.y - host.pos.y - 560.0)), 40.0)
	if state == 0:
		pos = pos.lerp(rest, G.damp(3.0, dt))
		if cd <= 0.0:
			st = 0.0
			atk = 1 - atk if randf() < 0.65 else atk
			state = 1
			b = tp
			if atk == 1:
				w.mark(w.keep_in(tp, 30), 80.0, 0.7, func(): pass)
		return
	if atk == 1:  # lunge
		if st < 0.7:
			pos += -dir * 50.0 * dt
			mouth = 1.0
		elif st < 1.0:
			pos = pos.lerp(b, G.damp(16.0, dt))
		elif state == 1:
			state = 2
			G.fx.shake(0.3)
			G.fx.ring(pos, 130, G.GOLD)
			Sfx.play("boom1")
		elif st > 1.5:
			state = 0
			cd = randf_range(2.0, 3.2) / rage
		return
	mouth = 1.0
	match slot:
		0:  # finance: spraying coins
			if st > 0.07 * state:
				state += 1
				w.enemy_shot(6, pos, Vector2.from_angle(state * 0.42 + t) * 300.0, G.GOLD)
				if state % 3 == 0:
					Sfx.play("star", -12)
				if state > 34:
					state = 0
					cd = 2.4 / rage
		1:  # the chief: a withering stare
			if state == 1:
				state = 2
				w.beam(self, Vector2(0, -8), (tp - pos).angle() - 0.45, 0.8, 1.4, 0.7 * rage, 44.0, G.RED)
				Sfx.play("siren", -9, 1.7)
			if st > 2.4:
				state = 0
				cd = 2.4 / rage
		2:  # legal
			if st > 0.3 * state:
				state += 1
				w.enemy_shot(1, pos, dir.rotated(randf_range(-0.7, 0.7)) * 260.0, G.PAPER)
				Sfx.play("toss", -8, 1.4)
				if state > 6:
					state = 0
					cd = 2.6 / rage


# ------------------------------------------------ act three, finale: your host

func _dazz(dt: float, w, tp: Vector2) -> void:
	if phase == 0:
		var goal: Vector2 = w.keep_in(G.CENTER.lerp(tp, 0.7) + Vector2(sin(t * 0.7) * 380.0, -230.0 + sin(t * 1.4) * 40.0), r)
		pos = pos.lerp(goal, G.damp(2.0, dt))
	else:
		pos = pos.lerp(G.CENTER + Vector2(0, -10), G.damp(1.6, dt))
		if slot == 0:
			slot = 1
			G.show.say("dazz2", 3)
			G.fx.flash(G.GOLD, 0.6)
			G.hud.banner("OVERTIME!", "The clock strikes YOU.", G.GOLD, 1.7, true)
			Sfx.play("bell", 0)
			_rest(1.6)
	if state == 0 and cd > 0.0:
		return
	if state == 0:
		_next_attack(3 if phase == 0 else 4)
		state = 1
	mouth = 1.0
	if phase == 0:
		match atk:
			0:  # fan mail
				if st > 0.1 * state:
					state += 1
					for s in [-1.0, 1.0]:
						w.enemy_shot(4, pos, Vector2.from_angle(PI * 0.5 + s * (state * 0.11 - 0.1)) * 340.0, G.PAPER)
					if state > 15:
						_rest(1.6)
			1:  # follow spot
				if state == 1:
					state = 2
					w.beam(self, Vector2(0, -56), (tp - pos).angle() - 0.6, 0.8, 1.7, 0.85, 54.0, G.GOLD)
				if st > 2.6:
					_rest(1.4)
			2:  # audience participation
				for i in 6:
					w.spawn([FAN, BUZZ][i % 2], w.near_action(260.0, 700.0), 1)
				_rest(2.6)
	else:
		match atk:
			0:  # hour hand, minute hand
				if state == 1:
					state = 2
					var a0 := (tp - pos).angle() + 1.2
					w.beam(self, Vector2.ZERO, a0, 1.1, 5.2, 0.5, 60.0, G.GOLD)
					w.beam(self, Vector2.ZERO, a0 + PI, 1.1, 5.2, 0.95, 34.0, G.PINK)
				if fmod(st, 0.5) < dt:
					Sfx.play("tick", 0, 0.7)
				if st > 6.4:
					_rest(1.5)
			1:  # the numerals leave the clock
				if st > 0.55 * (state - 1):
					state += 1
					for i in 12:
						var s = w.enemy_shot(8, pos, Vector2.from_angle(i * TAU / 12.0 - PI * 0.5 + state * 0.13) * (230.0 + state * 14.0), G.GOLD)
						s.bounces = 12 if i == 0 else i
					Sfx.play("bell", -8, 1.5)
					if state > 5:
						_rest(1.6)
			2:  # piano recital
				if st > 0.22 * state:
					state += 1
					w.piano(tp + target.vel * 0.4 if target and state % 3 == 0 else w.near_action(0.0, 700.0, 40.0), false)
					if state > 11:
						_rest(1.4)
			3:
				for i in 5:
					w.spawn([FAN, BUZZ, RERUN][i % 3], w.near_action(260.0, 700.0), 1)
				_rest(2.0)


func _hand(dt: float, w, tp: Vector2) -> void:
	var side := -1.0 if slot == 0 else 1.0
	if regrow > 0.0:
		regrow -= dt
		pos = host.pos
		if regrow <= 0.0:
			hp = maxhp
			G.fx.confetti(pos, 30)
		return
	if state == 0:
		pos = pos.lerp(host.pos + Vector2(side * (190 + sin(t * 2.0) * 20), 40 + cos(t * 2.6 + slot) * 40), G.damp(5.0, dt))
		z = 0.0
		if cd <= 0.0:
			atk = randi() % 2
			state = 1
			st = 0.0
			b = w.keep_in(tp + (target.vel * 0.35 if target else Vector2.ZERO), 40)
			a = pos
			if atk == 0:
				w.mark(b, 92.0, 0.85, func(): pass)
		return
	if atk == 0:  # slam
		var k := clampf(st / 0.85, 0.0, 1.0)
		if state == 1:
			pos = a.lerp(b, minf(1.0, k * 1.5))
			z = sin(k * PI) * 260.0 if k > 0.5 else 260.0 * k * 2.0
			if k >= 1.0:
				state = 2
				z = 0.0
				w.shock(pos, 300.0, G.GOLD)
				G.fx.boom(pos, 120, G.GOLD)
		elif st > 1.5:
			state = 0
			cd = randf_range(1.8, 3.2)
	else:  # finger guns
		if st > 0.12 * state + 0.3:
			state += 1
			w.enemy_shot(0, pos + dir * 40.0, dir.rotated(randf_range(-0.12, 0.12)) * 430.0, G.CYAN)
			Sfx.play("zap", -9, 0.8)
			if state > 8:
				state = 0
				cd = randf_range(1.8, 3.0)


# ------------------------------------------------ leaving the show

func on_death() -> bool:
	if bk == "hand" and not host.dead:
		regrow = 13.0
		state = 0
		cd = 3.0
		G.fx.boom(pos, 150, G.PAPER)
		G.fx.say(pos, "HANDS OFF!", 40, G.PINK)
		G.show.clout += int(2500 * G.show.mult())
		return false
	return true


func boss_dead() -> void:
	var w = G.world
	if host:
		exploded = true
		G.fx.boom(pos, 210, col)
		G.fx.freeze = 0.1
		G.show.clout += int(5000 * G.show.mult())
		for i in 4:
			w.drop(1, randi() % 8, pos, 200)
		G.show.say("part", 2)
		return
	# a send-off worthy of the budget
	for q in parts:
		if not q.dead:
			q.dead = true
			q.exploded = true
			G.fx.boom(q.pos, 160, col)
	w.wind = Vector2.ZERO
	w.over = false
	for h in w.haz:
		h.t = h.life
	w.eshots.clear()
	for p in w.players:
		p.invuln = maxf(p.invuln, 6.0)
	G.fx.freeze = 0.25
	G.main.slow = 0.35
	G.fx.flash(Color.WHITE, 0.8)
	Sfx.play("cheer", 0)
	var at := pos
	for i in 22:
		w.later(i * 0.085, func():
			var q := at + Vector2.from_angle(randf() * TAU) * randf_range(10, 150)
			G.fx.boom(q, randf_range(90, 190), G.party(i))
			G.fx.confetti(q, 14, 700))
	w.later(2.0, func():
		exploded = true
		G.fx.boom(at, 430, G.GOLD)
		G.fx.wave(at, 90, 1500, 0.9)
		G.fx.flash(Color.WHITE, 0.9)
		G.fx.confetti(at, 260, 1500, 4.0)
		G.show.clout += int(25000 * G.show.mult())
		for i in 24:
			w.drop(1 if i < 14 else 0, randi() % 8, at, 420)
		w.drop(3, 3, at, 80))
