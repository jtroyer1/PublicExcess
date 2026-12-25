extends RefCounted
## One baddie. Behaviour is a match on kind; the costumes live in kit.gd, the posing in studio.gd.

enum { FAN, CAN, PAP, POPUP, POPLET, SOFA, RERUN, BUZZ, SHARK, DOUBLE, MIME, BALLOON, EAGLE, BOOMOP, PINATA, GUST, INTERN, BOSS }

const INFO := {
	FAN: {"hp": 1.0, "r": 21.0, "spd": 185.0, "pts": 50, "col": Color(1.0, 0.45, 0.3)},
	CAN: {"hp": 2.0, "r": 21.0, "spd": 430.0, "pts": 90, "col": Color(0.75, 0.82, 0.9)},
	PAP: {"hp": 3.0, "r": 23.0, "spd": 150.0, "pts": 150, "col": Color(0.45, 0.42, 0.6)},
	POPUP: {"hp": 6.0, "r": 36.0, "spd": 90.0, "pts": 180, "col": Color(0.3, 0.65, 1.0)},
	POPLET: {"hp": 1.0, "r": 18.0, "spd": 270.0, "pts": 40, "col": Color(1.0, 0.5, 0.9)},
	SOFA: {"hp": 26.0, "r": 50.0, "spd": 62.0, "pts": 600, "col": Color(0.45, 0.68, 0.3)},
	RERUN: {"hp": 3.0, "r": 22.0, "spd": 200.0, "pts": 160, "col": Color(0.55, 0.9, 0.85)},
	BUZZ: {"hp": 1.0, "r": 21.0, "spd": 300.0, "pts": 100, "col": Color(1.0, 0.15, 0.2)},
	SHARK: {"hp": 7.0, "r": 32.0, "spd": 250.0, "pts": 320, "col": Color(0.35, 0.55, 0.85)},
	DOUBLE: {"hp": 10.0, "r": 23.0, "spd": 400.0, "pts": 450, "col": Color(0.8, 0.25, 0.5)},
	MIME: {"hp": 5.0, "r": 22.0, "spd": 120.0, "pts": 260, "col": Color(0.95, 0.95, 0.98)},
	BALLOON: {"hp": 4.0, "r": 27.0, "spd": 95.0, "pts": 220, "col": Color(1.0, 0.95, 0.85)},
	EAGLE: {"hp": 5.0, "r": 27.0, "spd": 330.0, "pts": 280, "col": Color(0.55, 0.36, 0.22)},
	BOOMOP: {"hp": 16.0, "r": 29.0, "spd": 85.0, "pts": 420, "col": Color(0.3, 0.3, 0.38)},
	PINATA: {"hp": 34.0, "r": 38.0, "spd": 260.0, "pts": 2000, "col": Color(1.0, 0.4, 0.75)},
	GUST: {"hp": 8.0, "r": 30.0, "spd": 170.0, "pts": 300, "col": Color(0.7, 0.85, 0.95)},
	INTERN: {"hp": 2.0, "r": 20.0, "spd": 255.0, "pts": 120, "col": Color(0.95, 0.85, 0.6)},
	BOSS: {"hp": 100.0, "r": 60.0, "spd": 80.0, "pts": 10000, "col": Color(1, 1, 1)},
}

var kind := 0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var kb := Vector2.ZERO
var hp := 1.0
var maxhp := 1.0
var r := 20.0
var spd := 100.0
var pts := 50
var col := Color.WHITE
var t := 0.0
var st := 0.0        # state timer
var state := 0
var cd := 1.0
var flash := 0.0
var stun := 0.0
var slow := 1.0
var bowled := 0.0    # knocked flying: becomes a projectile
var dir := Vector2.DOWN
var target = null
var entered := true
var drop_z := 0.0    # falling in from the lighting rig
var rise := 0.0      # popping out of a trapdoor
var dead := false
var lives := 0
var ghost := 0.0     # invulnerable (rewinding)
var a := Vector2.ZERO
var b := Vector2.ZERO
var trail: Array = []
var sd := 0.0
var scale := 1.0
var id := 0
static var _ids := 0


func setup(k: int, p: Vector2) -> void:
	_ids += 1
	id = _ids
	kind = k
	pos = p
	var i: Dictionary = INFO[k]
	hp = i.hp
	r = i.r
	spd = i.spd * randf_range(0.88, 1.14)
	pts = i.pts
	col = i.col
	sd = randf()
	cd = randf_range(0.8, 2.4)
	maxhp = hp
	if k == RERUN:
		lives = 1


## Can bullets connect right now?
func hittable() -> bool:
	return not dead and ghost <= 0.0 and drop_z <= 60.0 and not (kind == SHARK and state != 2)


func harmful() -> bool:
	return entered and drop_z <= 0.0 and rise <= 0.0 and ghost <= 0.0 and stun <= 0.0 and not (kind == SHARK and state != 2) and kind != PINATA


func update(dt: float) -> void:
	var w = G.world
	t += dt
	st += dt
	cd -= dt
	flash = maxf(0.0, flash - dt * 9.0)
	if drop_z > 0.0:
		drop_z -= dt * 1500.0
		if drop_z <= 0.0:
			drop_z = 0.0
			G.fx.smoke(pos, 5, 30)
			if r > 40.0:
				G.fx.ring(pos, 130, G.PAPER, 0.35)
				G.fx.shake(0.3)
				Sfx.play("boom1", -4)
		return
	if rise > 0.0:
		rise -= dt
		return
	if ghost > 0.0:  # rerun: scrub back along the tape
		ghost -= dt
		if trail.size() > 1:
			pos = trail.pop_back()
		return
	pos += kb * dt
	kb *= exp(-5.0 * dt)
	if bowled > 0.0:
		bowled -= dt
		for o in w.near(pos, r + 14.0):
			if o != self and o.bowled <= 0.0 and o.hittable():
				w.hit_enemy(o, 4.0, kb.normalized() * 300.0)
	if stun > 0.0:
		stun -= dt
		bounds(dt)
		return
	target = w.nearest_player(pos)
	var tp: Vector2 = target.pos if target else G.CENTER
	var to := tp - pos
	var dist := maxf(to.length(), 0.01)
	dir = to / dist
	if dist > 1080.0:  # nobody gets shot from out of frame
		cd = maxf(cd, 0.3)
	var want := Vector2.ZERO
	var steer := 6.0
	match kind:
		FAN, POPLET:
			want = dir.rotated(sin(t * 3.0 + sd * 9.0) * 0.55) * spd * (1.25 if dist < 260.0 else 1.0)
		CAN:  # hop ... hop ... HOP
			if st > 0.55 + sd * 0.35:
				st = 0.0
				a = dir.rotated(randf_range(-0.5, 0.5))
			want = a * spd * (1.0 if st < 0.34 else 0.0)
			steer = 18.0
		PAP:
			if state == 0:
				want = dir * spd * signf(dist - 360.0) + dir.orthogonal() * spd * 0.7 * (1.0 if sd > 0.5 else -1.0)
				if cd <= 0.0 and entered:
					state = 1
					st = 0.0
					a = dir
			else:
				a = a.slerp(dir, G.damp(1.5, dt)) if st < 0.6 else a
				if st > 0.85:
					w.camera_flash(self, a)
					state = 0
					cd = randf_range(2.4, 3.6)
		POPUP:
			want = dir.rotated(1.1 * sin(t + sd * 6.0)) * spd
			if cd <= 0.0 and entered:
				state += 1
				cd = 1.5
				if state % 2 == 0:  # teleport, naturally right where you wanted to be
					G.fx.sparks(pos, 14, col, 300)
					pos = w.near_action(240.0, 620.0, 60.0)
					G.fx.sparks(pos, 14, col, 300)
					G.fx.ring(pos, 60, col)
					Sfx.play("beep", -12, 1.6)
				else:
					w.enemy_shot(0, pos, dir * 330.0, G.CYAN)
		SOFA:
			want = dir * spd
			if cd <= 0.0 and entered:
				cd = 2.3
				st = 0.0
				w.lob(1, pos, tp + target.vel * 0.45 if target else tp, 0.95)
				Sfx.play("toss", -8, 0.7)
		RERUN:
			want = dir.rotated(sin(t * 5.0 + sd * 9.0) * 0.9) * spd
			trail.append(pos)
			if trail.size() > 60:
				trail.pop_front()
		BUZZ:
			if state == 0:
				want = dir * spd
				if dist < 105.0:
					state = 1
					st = 0.0
			else:
				want = dir * 60.0
				if int(st * 14.0) != int((st - dt) * 14.0):
					Sfx.play("beep", -8, 1.0 + st)
				if st > 0.5:
					w.kill(self, Vector2.ZERO)
		SHARK:
			if state == 0:  # prowling under the boards
				want = (dir + dir.orthogonal() * sin(t * 2.0 + sd * 8.0) * 0.8) * spd
				if dist < 250.0 and cd <= 0.0 and entered:
					state = 1
					st = 0.0
			elif state == 1:
				if st > 0.45:
					state = 2
					st = 0.0
					a = dir * 620.0
					G.fx.gibs(pos, 14, Color(0.4, 0.3, 0.5))
					Sfx.play("toss", -4, 0.6)
					for i in 5:
						w.enemy_shot(4, pos, dir.rotated((i - 2) * 0.3) * 340.0, G.PAPER)
			else:
				want = a
				steer = 30.0
				if st > 0.95:
					state = 0
					cd = randf_range(1.6, 2.8)
					G.fx.ring(pos, 60, G.CYAN)
		DOUBLE:  # does everything you do, backwards and in heels
			var mirror: Vector2 = tp + (G.CENTER * 2.0 - tp * 2.0).limit_length(680.0)
			want = ((mirror - pos) * 5.0).limit_length(spd)
			steer = 10.0
			if cd <= 0.0 and entered:
				cd = 1.15
				for i in 3:
					w.enemy_shot(0, pos + dir * 26.0, dir.rotated((i - 1) * 0.16) * 390.0, G.PINK)
				Sfx.play("zap", -10, 0.7)
		MIME:
			state = 1 if fmod(t + sd * 4.0, 4.2) < 2.9 else 0  # wall up / wall down
			want = dir * spd * (1.0 if state == 1 else -0.5)
			if state == 0 and cd <= 0.0 and entered:
				cd = 3.4
				for i in 4:
					w.enemy_shot(0, pos, dir.rotated((i - 1.5) * 0.2) * 300.0, Color(0.9, 0.9, 1.0))
		BALLOON:
			want = dir.rotated(sin(t * 0.8 + sd * 7.0) * 1.2) * spd * (1.0 if dist > 240.0 else -0.6)
			steer = 2.0
			if cd <= 0.0 and entered:
				cd = randf_range(2.4, 3.4)
				w.lightning(tp + (target.vel * 0.35 if target else Vector2.ZERO), 0.85)
		EAGLE:  # swoop, serve papers, repeat
			if st > 1.7 or a == Vector2.ZERO:
				st = 0.0
				a = (tp - pos).normalized().rotated(randf_range(-0.5, 0.5))
				if entered and dist < 1080.0:
					w.enemy_shot(1, pos, dir * 210.0, G.PAPER)
			want = a.rotated(sin(st * 3.7) * 0.8) * spd
			steer = 3.5
		BOOMOP:
			want = dir * spd
			state = 0
			for p in w.players:
				if p.alive():
					var tip := pole_tip()
					if p.pos.distance_to(tip) < 26.0 + p.r or G.seg_dist(p.pos, pos, tip) < p.r:
						p.hurt("a boom operator")
		PINATA:
			want = (-dir if dist < 420.0 else dir.orthogonal()) * spd
			want += (G.CENTER - pos).normalized() * spd * smoothstep(700.0, 1200.0, pos.distance_to(G.CENTER)) * 1.3
			steer = 4.0
			if t > 15.0:
				dead = true
				G.fx.confetti(pos, 30)
				G.fx.say(pos, "ESCAPED!", 40, G.PINK)
				G.show.pinata_gone()
		GUST:
			if st > 1.6:
				st = 0.0
				a = dir.rotated(randf_range(-1.4, 1.4))
			want = a * spd
			steer = 2.0
			for p in w.players:
				if p.alive():
					var d: Vector2 = pos - p.pos
					if d.length() < 260.0:
						p.push += (d.normalized() + d.normalized().orthogonal() * 0.8) * 190.0 * (1.0 - d.length() / 260.0)
			if randf() < dt * 14.0:
				G.fx.emit(0, 3.0, pos + Vector2(randf_range(-26, 26), randf_range(-40, 10)), Vector2(randf_range(-160, 160), -40), Color(0.8, 0.9, 1.0, 0.35), 14, 0.5)
		INTERN:
			if st > 0.9:
				st = 0.0
				a = dir.rotated(randf_range(-1.1, 1.1))
			want = a * spd
			steer = 4.0
			if cd <= 0.0 and entered:
				cd = 0.42
				w.puddle(pos, 30.0, 5.0, 1)
	if kind not in [DOUBLE, PINATA, GUST] and state != 2:  # late for their cue
		want *= 1.0 + 0.7 * smoothstep(650.0, 1300.0, dist)
	vel = vel.lerp(want * slow, G.damp(steer, dt))
	slow = move_toward(slow, 1.0, dt * 1.5)
	pos += vel * dt
	bounds(dt)
	if target and harmful() and dist < (r + target.r) * 0.86 and kind != BUZZ:
		target.hurt(self)


func pole_tip() -> Vector2:
	return pos + Vector2.from_angle(t * 2.1 * (1.0 if sd > 0.5 else -1.0)) * 168.0


func bounds(dt: float) -> void:
	var w = G.world
	if not entered:
		if w.sdf(pos) < -r:
			entered = true
		else:
			pos += (G.CENTER - pos).normalized() * 290.0 * dt  # nudge in from the wings
		return
	var p2: Vector2 = w.keep_in(pos, r)
	if p2 != pos:
		pos = p2
		if kind in [EAGLE, INTERN, GUST]:
			a = (G.CENTER - pos).normalized().rotated(randf_range(-0.7, 0.7))
	if kind not in [EAGLE, BALLOON, GUST, SHARK, POPUP]:
		pos = w.push_out(pos, r)


## Return false to refuse to die.
func on_death() -> bool:
	if kind == RERUN and lives > 0:
		lives -= 1
		hp = maxhp
		ghost = 1.0
		G.fx.say(pos, "◄◄ RERUN!", 30, G.CYAN)
		Sfx.play("rewind", -6)
		return false
	return true
