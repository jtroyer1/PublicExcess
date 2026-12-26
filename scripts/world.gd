extends Node2D
## The arena: spawning, collisions, projectiles, hazards, pickups, and the consequences.

const E = preload("res://scripts/enemy.gd")
const Props = preload("res://scripts/prop_art.gd")
const Boss = preload("res://scripts/boss.gd")
const Player = preload("res://scripts/player.gd")
const Rooms = preload("res://scripts/rooms.gd")
const Pen = preload("res://scripts/pen.gd")
const CELL := 100.0

class Shot:
	var kind := 0
	var who
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var dmg := 1.0
	var r := 8.0
	var life := 1.0
	var t := 0.0
	var col := Color.WHITE
	var pierce := 0
	var bounces := 0
	var hits := {}
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var tick := 0.0
	var hp := 0.0
	var dead := false

class Haz:
	var k := ""
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var r := 40.0
	var t := 0.0
	var life := 1.0
	var delay := 0.0
	var type := 0
	var ang := 0.0
	var spin := 0.0
	var w := 40.0
	var who = null
	var off := Vector2.ZERO
	var friendly := false
	var cb := Callable()
	var hits := {}
	var col := Color.WHITE

class Pick:
	var kind := 0       # 0 star, 1 prize, 2 weapon, 3 power, 4 sponsor can
	var id := 0
	var pos := Vector2.ZERO
	var from := Vector2.ZERO
	var fly := 0.0      # 1 -> 0 while airborne
	var t := 0.0
	var life := 14.0
	var val := 100
	var vel := Vector2.ZERO

var t := 0.0
var players: Array = []
var enemies: Array = []
var shots: Array = []
var eshots: Array = []
var haz: Array = []
var picks: Array = []
var tvs: Array = []
var gates: Array = []
const Shop = preload("res://scripts/shop.gd")
var stock: Array = []     # what the gift shop has left
var exits: Array = []     # the big doors: {pos, dir, row, open, unlocked}
var setting := {}         # Rooms.SETTINGS entry, or {} for a boss
var timers: Array = []
var bigs: Array = []
var grid := {}
var room := {}
var half := Vector2(770, 372)
var corner := 90.0
var twist := "none"
var boss = null
var left := 0
var pending := 0
var spawning := false
var guns_on := true
var over := false
var room_t := 0.0
var clearing := false
var slowmo := 0.0        # instant-replay power
var wind := Vector2.ZERO
var _sp := 1.0
var _wp := 4.0
var _pw := 14.0
var _pz := 5.0
var _pi := 2.0
var _pen
var _loop_scale := 1.0


func _ready() -> void:
	_pen = Pen.new(self)


# ---------------------------------------------------------------- geometry

func sdf(p: Vector2) -> float:
	var q := (p - G.CENTER).abs() - half + Vector2(corner, corner)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - corner


func normal_at(p: Vector2) -> Vector2:
	return Vector2(sdf(p + Vector2(1, 0)) - sdf(p - Vector2(1, 0)), sdf(p + Vector2(0, 1)) - sdf(p - Vector2(0, 1))).normalized()


func keep_in(p: Vector2, r: float) -> Vector2:
	var d := sdf(p) + r
	return p - normal_at(p) * d if d > 0.0 else p


func push_out(p: Vector2, r: float) -> Vector2:
	for tv in tvs:
		var d: Vector2 = p - tv.pos
		var m: float = r * 0.8 + 30.0
		if d.length_squared() < m * m:
			p = tv.pos + (d.normalized() if d != Vector2.ZERO else Vector2.RIGHT) * m
	return p


func edge_point(a: float) -> Vector2:
	var d := Vector2.from_angle(a)
	var p := G.CENTER
	for i in 24:
		p += d * maxf(-sdf(p), 0.5)
	return p


func random_spot(margin := 60.0, from_players := 0.0) -> Vector2:
	var p := G.CENTER
	for i in 30:
		p = G.CENTER + Vector2(randf_range(-half.x, half.x), randf_range(-half.y, half.y))
		if sdf(p) > -margin:
			continue
		var ok := true
		for q in players:
			if q.alive() and q.pos.distance_to(p) < from_players:
				ok = false
		for tv in tvs:
			if tv.pos.distance_to(p) < 70.0:
				ok = false
		if ok:
			return p
	return keep_in(p, margin)


## Somewhere on the floor within reach of a contestant, so the show follows them around.
func spot_near(p: Vector2, lo: float, hi: float, margin := 60.0) -> Vector2:
	var q := p
	for i in 24:
		q = p + Vector2.from_angle(randf() * TAU) * sqrt(randf_range(lo * lo, hi * hi))
		if sdf(q) < -margin and push_out(q, 26.0) == q:
			return q
	return push_out(keep_in(q, margin), 26.0)


func near_action(lo: float, hi: float, margin := 60.0) -> Vector2:
	var up := players.filter(func(q): return q.alive())
	return spot_near(up.pick_random().pos, lo, hi, margin) if up.size() > 0 else random_spot(margin)


func nearest_player(p: Vector2):
	var best = null
	var bd := INF
	for q in players:
		if q.alive():
			var d: float = q.pos.distance_squared_to(p)
			if d < bd:
				bd = d
				best = q
	return best


func _build_grid() -> void:
	grid.clear()
	bigs.clear()
	for e in enemies:
		if e.dead:
			continue
		if e.r * e.scale > 52.0:
			bigs.append(e)
			continue
		var key := int(e.pos.x / CELL) + int(e.pos.y / CELL) * 100
		if grid.has(key):
			grid[key].append(e)
		else:
			grid[key] = [e]


## Enemies whose body overlaps the circle.
func near(p: Vector2, rad: float) -> Array:
	var out: Array = []
	var m := rad + 52.0
	var y0 := int((p.y - m) / CELL)
	var y1 := int((p.y + m) / CELL)
	var x0 := int((p.x - m) / CELL)
	var x1 := int((p.x + m) / CELL)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var c = grid.get(x + y * 100)
			if c != null:
				for e in c:
					var l: float = rad + e.r * e.scale
					if not e.dead and e.pos.distance_squared_to(p) < l * l:
						out.append(e)
	for e in bigs:
		var l: float = rad + e.r * e.scale
		if not e.dead and e.pos.distance_squared_to(p) < l * l:
			out.append(e)
	return out


func later(delay: float, cb: Callable) -> void:
	timers.append([delay, cb])


# ---------------------------------------------------------------- lifecycle

func reset(n: int) -> void:
	players.clear()
	over = false
	var joy := Input.get_connected_joypads()
	for i in n:
		var p = Player.new()
		p.idx = i
		p.pos = G.CENTER + Vector2((i - (n - 1) * 0.5) * 90.0, 0)
		p.use_kb = i == 0
		if n == 1:
			p.pads.assign(joy)
		elif joy.size() == 1:
			if i == 1:
				p.pads.append(joy[0])
		elif joy.size() > i:
			p.pads.append(joy[i])
		players.append(p)
	wipe()


func wipe() -> void:
	for arr in [enemies, shots, eshots, haz, picks, tvs, timers, gates, exits, stock]:
		arr.clear()
	boss = null
	left = 0
	pending = 0
	spawning = false
	clearing = false
	slowmo = 0.0
	wind = Vector2.ZERO
	grid.clear()
	bigs.clear()


func build_room(r: Dictionary, tw: String, index: int, place := {}, heading := Vector2.RIGHT, ways: Array = []) -> void:
	wipe()
	setting = place
	room = r
	twist = tw
	half = r.half
	corner = r.corner
	room_t = 0.0
	_loop_scale = 1.0 + (0.35 if players.size() > 1 else 0.0) + (0.25 if index >= Rooms.LIST.size() else 0.0)
	G.fx.clear_stage()
	for d in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN]:
		var row := -1
		for q in ways:
			if q[0] == d:
				row = q[1]
		exits.append({"pos": edge_point(d.angle()), "dir": d, "row": row, "open": 0.0, "unlocked": false})
	for i in 14:  # evenly round the edge, not evenly round the clock
		gates.append({"pos": edge_point(Vector2(cos(i * TAU / 14.0 + 0.2) * half.x, sin(i * TAU / 14.0 + 0.2) * half.y).angle()), "open": 0.0})
	gates = gates.filter(func(g): return exits.all(func(e): return e.pos.distance_to(g.pos) > 200.0))
	for i in int(r.tvs * 2.5 * place.get("sets", 1.0)):
		var p := random_spot(110.0, 170.0)
		if p.distance_to(G.CENTER) > 130.0:
			if exits.any(func(e): return e.pos.distance_to(p) < 240.0):
				continue
			tvs.append({"pos": p, "hp": 6.0, "flash": 0.0, "sd": randf(), "ch": randi() % 5})
	for i in players.size():
		var pl = players[i]
		if pl.state == 0:
			# in through the opposite wall
			pl.pos = push_out(edge_point((-heading).angle()) + heading * 190.0 + heading.orthogonal() * (i - (players.size() - 1) * 0.5) * 90.0, pl.r)
			pl.aim = heading
			pl.vel = Vector2.ZERO
			pl.push = Vector2.ZERO
			pl.invuln = 2.0


func begin() -> void:
	spawning = true
	_sp = 0.1
	_wp = 3.0
	_pw = randf_range(11, 17)
	_pz = 4.0
	_pi = 2.0
	if room.has("boss"):
		left = 9999
		_sp = 3.5
		boss = Boss.create(room.boss, _loop_scale)
	else:
		left = int(room.total * _loop_scale * (1.8 if twist == "double" else (1.4 if twist == "tiny" else (0.7 if twist == "bighead" else 1.0))))


func remaining() -> int:
	return left + pending + enemies.size()


func done() -> bool:
	if not spawning:
		return false
	if room.has("boss"):
		return boss != null and boss.dead and boss.exploded
	return left <= 0 and pending <= 0 and enemies.is_empty()


func finish_room() -> void:
	spawning = false
	clearing = true
	left = 0
	for e in enemies.duplicate():
		kill(e, Vector2.ZERO)
	enemies.clear()
	for s in eshots:
		G.fx.sparks(s.pos, 3, s.col, 200)
	eshots.clear()
	haz = haz.filter(func(h): return h.k == "puddle" or h.friendly)
	wind = Vector2.ZERO


func out_of_contestants() -> bool:
	for p in players:
		if p.state != 2:
			return false
	return true


# ---------------------------------------------------------------- spawning

func spawn(kind: int, p: Vector2, style := 0):
	var e = E.new()
	e.setup(kind, p)
	match style:
		0: e.entered = false
		1: e.rise = 0.7
		2: e.drop_z = 900.0
	if twist == "bighead":
		e.scale = 1.55
		e.r *= 1.35
		e.hp *= 1.8
		e.pts *= 2
	elif twist == "tiny":
		e.scale = 0.62
		e.r *= 0.72
		e.hp = maxf(1.0, e.hp * 0.6)
		e.spd *= 1.3
	e.maxhp = e.hp
	enemies.append(e)
	return e


func _spawner(dt: float) -> void:
	if not spawning or over:
		return
	_sp -= dt
	var cap: int = int(room.cap * _loop_scale * (1.5 if twist == "double" else 1.0))
	if left > 0 and _sp <= 0.0 and enemies.size() + pending < cap:
		var full := clampf((enemies.size() + pending) / float(cap) * 1.6, 0.0, 1.0)
		_sp = room.get("pace", 2.3) * randf_range(0.7, 1.25) * (lerpf(0.28, 1.0, full) if not room.has("boss") else 1.0)
		# an empty stage is dead air: send in several crowds at once
		for burst in (1 + int(round(3.4 * (1.0 - full))) if not room.has("boss") else 2):
			if left > 0 and enemies.size() + pending < cap:
				_send_in(cap)
	# the audience is generous, in its way
	_wp -= dt * (3.2 if twist == "happy" else 1.0) * setting.get("guns", 1.0)
	if _wp <= 0.0:
		_wp = randf_range(8.0, 11.5)
		if _count_picks(2) < (8 if twist == "happy" else 5):
			toss_pick(2, randi_range(1, 10))
	_pw -= dt * setting.get("powers", 1.0)
	if _pw <= 0.0:
		_pw = randf_range(15, 22)
		toss_pick(3, _pick_power())
	_pz -= dt * (7.0 if twist == "jackpot" else 1.0) * setting.get("prizes", 1.0)
	if _pz <= 0.0:
		_pz = randf_range(4.0, 7.5)
		toss_pick(1, randi() % 8)
	if twist == "piano":
		_pi -= dt
		if _pi <= 0.0:
			_pi = randf_range(0.9, 1.7)
			var tgt = nearest_player(G.CENTER)
			piano(tgt.pos + tgt.vel * 0.5 if tgt and randf() < 0.4 else near_action(0.0, 700.0, 50.0), false)


func _send_in(cap: int) -> void:
	var tot := 0
	for x in room.pool:
		tot += x[1]
	var pickn := randi() % tot
	var kind: int = E.FAN
	for x in room.pool:
		pickn -= x[1]
		if pickn < 0:
			kind = x[0]
			break
	var g: Array = Rooms.GROUP[kind]
	var n: int = mini(randi_range(g[0], g[1]), left)
	n = mini(n, cap - enemies.size() - pending)
	if kind == E.DOUBLE:
		var have := 0
		for e in enemies:
			have += int(e.kind == E.DOUBLE)
		if have >= 3:
			kind = E.FAN
	left -= n
	spawn_group(kind, n)


func _pick_power() -> int:
	return [0, 0, 1, 1, 2, 2, 3, 4, 4, 5, 5][randi() % 11]


func _count_picks(k: int) -> int:
	var n := 0
	for p in picks:
		n += int(p.kind == k)
	return n


func spawn_group(kind: int, n: int, style := -1) -> void:
	if style < 0:
		if kind in [E.SOFA, E.BOOMOP]:
			style = 2
		elif kind in [E.POPUP, E.SHARK, E.DOUBLE]:
			style = 1
		else:
			var x := randf()
			style = 0 if x < 0.62 else (1 if x < 0.85 else 2)
	pending += n
	if style == 0:
		# mostly the doors near somebody; the rest come in behind them
		var g: Dictionary = gates.pick_random()
		var pl = players.pick_random() if players.size() > 0 else null
		if pl and randf() < 0.75:
			var by := gates.duplicate()
			by.sort_custom(func(x, y): return x.pos.distance_squared_to(pl.pos) < y.pos.distance_squared_to(pl.pos))
			g = by[randi() % 6]
		var nrm := normal_at(g.pos)
		for i in n:
			later(i * 0.1, func():
				pending -= 1
				g.open = 1.2
				spawn(kind, g.pos + nrm * 46.0 + nrm.orthogonal() * randf_range(-34, 34), 0))
	else:
		var c := near_action(330.0, 980.0, 110.0)
		for i in n:
			later(i * 0.07, func():
				pending -= 1
				var p := keep_in(c + Vector2.from_angle(randf() * TAU) * randf_range(0, 40.0 + n * 9.0), 40.0)
				spawn(kind, p, style))


# ---------------------------------------------------------------- damage

func hit_enemy(e, dmg: float, kb := Vector2.ZERO, by = null, spark := true) -> bool:
	if not e.hittable():
		return false
	e.hp -= dmg
	e.flash = 1.0
	if e.kind != E.BOSS:
		e.kb += kb * setting.get("kick", 1.0) / maxf(1.0, e.r / 22.0)
	if spark:
		G.fx.gibs(e.pos - kb.normalized() * e.r * 0.4, 3, Color(0.32, 0.02, 0.015) if e.kind != E.BOSS else Color(0.4, 0.33, 0.22), -kb.normalized(), 240)
	if e.hp <= 0.0:
		if by:
			by.kills += 1
		kill(e, kb.normalized())
	elif spark:
		Sfx.play("hit", -14)
	return true


func kill(e, d: Vector2) -> void:
	if e.dead or not e.on_death():
		return
	e.dead = true
	if e.kind == E.BOSS:
		e.boss_dead()
		return
	var fx = G.fx
	var show = G.show
	var pts: int = int(e.pts * show.mult())
	show.clout += pts
	show.on_kill(e)
	if e.pts >= 150 or show.overkill > 0.0:
		fx.say(e.pos + Vector2(0, -20), "+" + G.commas(pts), 22 if e.pts < 400 else 34, G.hot(G.PAPER, 1.1), 0.6)
	G.stage.corpse(e, d)
	fx.gibs(e.pos, 12 if e.r < 30.0 else 30, Color(0.3, 0.02, 0.015), d)
	fx.gibs(e.pos, 5 if e.r < 30.0 else 16, e.col.darkened(0.4).lerp(Color(0.4, 0.38, 0.34), 0.5), d)
	if e.kind not in [E.BALLOON, E.POPLET, E.GUST, E.PINATA]:
		fx.stamp(1, e.pos + Vector2(0, 16), e.r * 1.25, Color(0.24, 0.014, 0.01))
	Sfx.play("splat" if randf() < 0.3 else "boom1", -13, 1.4, 0.3)
	var p: Vector2 = e.pos
	match e.kind:
		E.BUZZ:
			later(0.04, explode.bind(p, 135.0, 7.0, G.RED, true))
		E.CAN:
			for i in 3:
				enemy_shot(3, p, Vector2.from_angle(randf() * TAU) * 170.0, G.GOLD)
		E.POPUP:
			if randf() < 0.45 and spawning:
				for i in 2:
					var c = spawn(E.POPLET, p + Vector2(i * 40 - 20, 0), 3)
					c.kb = Vector2(i * 700 - 350, -200)
		E.SOFA:
			explode(p, 170.0, 8.0, G.ORANGE)
			for i in 14:
				fx.gibs(p, 1, Color(0.5, 0.42, 0.3), Vector2.from_angle(randf() * TAU), 700)
			drop(1, randi() % 8, p)
			fx.freeze = 0.05
		E.BALLOON:
			fx.ring(p, 120, G.CYAN)
			Sfx.play("beep", -8, 2.0)
		E.BOOMOP:
			explode(p, 150.0, 6.0, G.ORANGE)
		E.GUST:
			fx.wave(p, 26.0)
			shove(p, 200.0, 500.0)
		E.PINATA:
			fx.boom(p, 210, G.PINK)
			fx.confetti(p, 160, 900, 3.0)
			fx.freeze = 0.1
			for i in 14:
				drop(1 if i < 5 else 0, randi() % 8, p, 420.0)
			drop(2, randi_range(1, 10), p, 200.0)
			show.pinata_popped()
	if show.overkill > 0.0 or twist == "boom":
		later(randf_range(0.04, 0.16), explode.bind(p, 92.0 if e.r < 30.0 else 150.0, 3.0, G.party(randi())))
	var x := randf()
	if x < 0.13:
		drop(0, 0, p)
	elif x < 0.145:
		drop(1, randi() % 8, p)
	elif x < 0.152:
		drop(2, randi_range(1, 10), p)


func explode(p: Vector2, rad: float, dmg: float, col := G.ORANGE, hurts := false) -> void:
	G.fx.boom(p, rad, col)
	for e in near(p, rad):
		if e.kind == E.SHARK and e.state != 2 and not e.dead and e.rise <= 0.0:
			e.state = 2  # flushed out
			e.st = 0.4
			e.a = (e.pos - p).normalized() * 200.0
		var d: Vector2 = e.pos - p
		hit_enemy(e, dmg, d.normalized() * 420.0, null, false)
	for s in eshots:
		if s.pos.distance_to(p) < rad:
			s.dead = true
	for tv in tvs.duplicate():
		if tv.pos.distance_to(p) < rad + 20.0:
			hit_tv(tv, dmg)
	if hurts:
		for q in players:
			if q.alive() and q.pos.distance_to(p) < rad * 0.82:
				q.hurt("an explosion")


func hit_tv(tv: Dictionary, dmg: float) -> void:
	tv.flash = 1.0
	tv.hp -= dmg
	if tv.hp <= 0.0 and tvs.has(tv):
		tvs.erase(tv)
		later(0.05, func():
			explode(tv.pos, 190.0, 9.0, G.CYAN, true)
			G.fx.gibs(tv.pos, 26, Color(0.5, 0.35, 0.25), Vector2.ZERO, 700)
			if randf() < 0.5:
				drop(0, 0, tv.pos))
		G.show.clout += int(250 * G.show.mult())


func shove(p: Vector2, rad: float, force: float) -> void:
	for e in near(p, rad):
		if e.kind != E.BOSS:
			e.kb += (e.pos - p).normalized() * force
	for s in eshots:
		if s.pos.distance_to(p) < rad:
			s.dead = true


# ---------------------------------------------------------------- factories

func shot(who, kind: int, p: Vector2, v: Vector2, dmg: float, r: float, life: float) -> Shot:
	var s := Shot.new()
	s.who = who
	s.kind = kind
	s.pos = p
	s.vel = v
	s.dmg = dmg
	s.r = r
	s.life = life
	shots.append(s)
	return s


# kinds: 0 orb, 1 homing paperwork, 2 lob (internal), 3 HA!, 4 playing card, 5 spring missile, 6 coin, 7 hail, 8 numeral
func enemy_shot(kind: int, p: Vector2, v: Vector2, col := G.PINK) -> Shot:
	var s := Shot.new()
	s.kind = kind
	s.pos = p
	s.vel = v
	s.col = col
	s.r = [10.0, 13.0, 16.0, 12.0, 12.0, 15.0, 11.0, 12.0, 17.0][kind]
	s.life = [5.0, 4.5, 1.0, 2.2, 4.0, 6.0, 5.0, 6.0, 6.0][kind]
	s.hp = 2.0 if kind == 5 else (1.0 if kind == 1 else 0.0)
	if eshots.size() < 420:
		eshots.append(s)
	return s


func lob(type: int, from: Vector2, to: Vector2, dur: float) -> void:
	var s := enemy_shot(2, from, Vector2.ZERO, Color(0.8, 0.6, 0.35))
	s.a = from
	s.b = keep_in(to, 20.0)
	s.life = dur
	s.bounces = type


func _haz(k: String, p: Vector2, r: float, life: float) -> Haz:
	var h := Haz.new()
	h.k = k
	h.pos = p
	h.r = r
	h.life = life
	haz.append(h)
	return h


func puddle(p: Vector2, r: float, life: float, type: int) -> void:
	if haz.size() < 170:
		_haz("puddle", p, r, life).type = type


func lightning(p: Vector2, delay: float) -> void:
	var h := _haz("bolt", keep_in(p, 10.0), 78.0, delay + 0.3)
	h.delay = delay


func shock(p: Vector2, maxr: float, col := G.ORANGE, speed := 520.0) -> void:
	var h := _haz("shock", p, 20.0, maxr / speed)
	h.w = speed
	h.col = col


## A telegraphed circle that calls back when it lands.
func mark(p: Vector2, r: float, delay: float, cb: Callable, col := G.RED) -> void:
	var h := _haz("mark", p, r, delay)
	h.cb = cb
	h.col = col


func beam(who, off: Vector2, ang: float, warn: float, life: float, spin: float, w := 40.0, col := G.RED) -> Haz:
	var h := _haz("beam", who.pos + off, 0.0, warn + life)
	h.who = who
	h.off = off
	h.ang = ang
	h.delay = warn
	h.spin = spin
	h.w = w
	h.col = col
	return h


func piano(p: Vector2, friendly: bool) -> void:
	var h := _haz("piano", keep_in(p, 30.0), 105.0, 1.05 if not friendly else 0.55)
	h.friendly = friendly


func camera_flash(e, d: Vector2) -> void:
	var o: Vector2 = e.pos + d * 16.0
	G.fx.glow(o, 260, Color(2.2, 2.2, 2.6, 0.8), 0.2)
	G.fx.ring(o, 330, Color(1.6, 1.6, 2.0, 0.5), 0.25, 8)
	Sfx.play("flash", -8)
	for p in players:
		if p.alive() and p.invuln <= 0.0:
			var to: Vector2 = p.pos - e.pos
			if to.length() < 400.0 and absf(d.angle_to(to)) < 0.45:
				p.dazzled = 1.3
				G.fx.flash(Color.WHITE, 0.55)
				G.fx.say(p.pos + Vector2(0, -50), "DAZZLED!", 26, G.PAPER)
	for i in 3:
		enemy_shot(0, o, d.rotated((i - 1) * 0.2) * 310.0, Color(1.0, 1.0, 0.7))


func drop(kind: int, id: int, p: Vector2, scatter := 60.0) -> void:
	if picks.size() > 90:
		return
	var k := Pick.new()
	k.kind = kind
	k.id = id
	k.from = p
	k.pos = keep_in(p + Vector2.from_angle(randf() * TAU) * randf_range(10.0, scatter), 34.0)
	k.fly = 1.0
	k.life = 13.0 if kind != 0 else 9.0
	k.val = 100 if kind == 0 else 1000
	picks.append(k)


func toss_pick(kind: int, id: int) -> void:
	var to := near_action(160.0, 900.0, 70.0)
	drop(kind, id, to, 5.0)
	var k: Pick = picks[-1]
	k.from = edge_point((to - G.CENTER).angle()) + (to - G.CENTER).normalized() * 90.0
	k.fly = 1.6
	k.life = 16.0


# ---------------------------------------------------------------- showstoppers

var _ss := randi() % 3

func showstopper(p) -> void:
	_ss = (_ss + 1) % 3
	G.fx.flash(Color.WHITE, 0.7)
	G.fx.shake(0.6)
	G.fx.freeze = 0.12
	Sfx.play("airhorn")
	Sfx.play("cheer", -6)
	p.invuln = maxf(p.invuln, 2.2)
	G.show.on_showstopper(_ss)
	match _ss:
		0:  # concerto in splat minor
			var targets := enemies.duplicate()
			targets.sort_custom(func(x, y): return x.pos.distance_squared_to(p.pos) < y.pos.distance_squared_to(p.pos))
			for i in 18:
				later(i * 0.09, func():
					var tp := near_action(0.0, 700.0, 30.0)
					for e in targets:
						if not e.dead:
							tp = e.pos
							targets.erase(e)
							break
					piano(tp, true))
		1:  # floor-polisher stampede
			for i in 7:
				later(i * 0.13, func():
					var h := _haz("zam", Vector2(p.pos.x - 1350.0, p.pos.y + (((i * 3) % 7) - 3) * 165.0), 80.0, 3.0)
					h.vel = Vector2(980, 0)
					h.friendly = true
					h.who = p)
		2:  # grand finale
			var o: Vector2 = p.pos
			for i in 36:
				later(i * 0.045, func():
					var q := keep_in(o + Vector2.from_angle(i * 0.75) * (70.0 + i * 20.0), 10.0)
					explode(q, 150.0, 9.0, G.party(i))
					G.fx.confetti(q, 8, 500))


# ---------------------------------------------------------------- the tick

func update(dt: float) -> void:
	var u := Time.get_ticks_usec()
	t += dt
	room_t += dt
	slowmo = maxf(0.0, slowmo - dt)
	var edt := dt * (0.4 if slowmo > 0.0 else 1.0)
	var i := 0
	while i < timers.size():
		timers[i][0] -= dt
		if timers[i][0] <= 0.0:
			var cb: Callable = timers[i][1]
			timers.remove_at(i)
			cb.call()
		else:
			i += 1
	_build_grid()
	u = G.lap("w.grid", u)
	for p in players:
		p.push += (wind + Vector2.from_angle(t * 0.4) * setting.get("breeze", 0.0) * (1.0 if spawning else 0.0)) * dt
		p.update(dt)
	u = G.lap("w.player", u)
	_spawner(dt)
	for e in enemies.duplicate():
		if not e.dead:
			e.update(edt)
	u = G.lap("w.enemy", u)
	_separate(dt)
	u = G.lap("w.sep", u)
	_shots(dt)
	u = G.lap("w.shots", u)
	_eshots(edt)
	u = G.lap("w.eshots", u)
	_hazards(dt)
	_picks(dt)
	u = G.lap("w.haz", u)
	for tv in tvs:
		tv.flash = maxf(0.0, tv.flash - dt * 8.0)
	for g in gates:
		g.open = maxf(0.0, g.open - dt)
	for e in exits:
		e.open = move_toward(e.open, 1.0 if e.unlocked else 0.0, dt * 1.8)
	enemies = enemies.filter(func(e): return not e.dead)
	shots = shots.filter(func(s): return not s.dead)
	eshots = eshots.filter(func(s): return not s.dead)
	haz = haz.filter(func(h): return h.t < h.life)
	picks = picks.filter(func(k): return k.life > 0.0)


func _separate(dt: float) -> void:
	var f := minf(1.0, dt * 9.0)
	for key in grid:
		var c: Array = grid[key]
		var n := c.size()
		for i in n:
			var a = c[i]
			for j in range(i + 1, n):
				var b = c[j]
				var d: Vector2 = a.pos - b.pos
				var m: float = (a.r + b.r) * 0.85
				var l := d.length_squared()
				if l < m * m and l > 0.01:
					l = sqrt(l)
					d *= (m - l) / l * 0.5 * f
					a.pos += d
					b.pos -= d


func floor_slow(p: Vector2) -> float:
	for h in haz:
		if h.k == "puddle" and h.type == 1 and h.pos.distance_squared_to(p) < h.r * h.r:
			return 0.55
	return 1.0


func _shots(dt: float) -> void:
	for s in shots:
		s.t += dt
		if s.t >= s.life and s.kind != 2:
			s.dead = true
			if s.kind == 6:
				explode(s.pos, 230.0, 12.0, G.CYAN)
				G.fx.confetti(s.pos, 40, 700)
			elif s.kind == 7:
				explode(s.pos, 280.0, 22.0, G.VIOLET)
				G.fx.wave(s.pos, 60.0, 1500, 0.6)
				G.fx.freeze = 0.06
				G.fx.flash(G.VIOLET, 0.3)
			elif s.kind == 3:
				explode(s.pos, 85.0, 3.0, G.GOLD)
			elif s.kind == 9:
				_strike_check(s)
			continue
		match s.kind:
			2:  # pie in flight
				var k: float = s.t / s.life
				s.pos = s.a.lerp(s.b, k) + Vector2(0, -150.0 * 4.0 * k * (1.0 - k))
				if k >= 1.0:
					s.dead = true
					explode(s.b, 118.0, s.dmg, Color(1.0, 0.8, 0.55))
					puddle(s.b, 85.0, 4.0, 0)
					G.fx.gibs(s.b, 12, Color(1, 0.97, 0.9), Vector2.ZERO, 500)
					Sfx.play("splat", -5)
				continue
			3:  # chicken with a grudge
				var best = null
				var bd := 520.0 * 520.0
				for e in enemies:
					if e.hittable() and not e.dead:
						var d2: float = e.pos.distance_squared_to(s.pos)
						if d2 < bd:
							bd = d2
							best = e
				var want: Vector2 = (best.pos - s.pos).normalized() if best else s.a
				s.vel = s.vel.lerp(want * 760.0, G.damp(6.0, dt))
				if randf() < dt * 22.0:
					G.fx.emit(0, 2.0, s.pos, Vector2(randf_range(-50, 50), 0), Color(1, 1, 0.9), 5, 0.7)
			6:  # disco ball
				s.vel *= exp(-1.3 * dt)
				s.tick -= dt
				if s.tick <= 0.0:
					s.tick = 0.085
					for i in 5:
						var b := shot(s.who, 0, s.pos, Vector2.from_angle(s.t * 2.3 + i * TAU / 5.0) * 1150.0, 1.4, 10.0, 0.7)
						b.col = G.party(i + int(s.t * 5.0))
						b.pierce = 1
					Sfx.play("zap", -16, 1.0 + 0.5 * sin(s.t * 6.0))
			7:  # black hole
				s.vel *= exp(-3.0 * dt)
				for e in near(s.pos, 380.0):
					if e.kind != E.BOSS:
						var d: Vector2 = s.pos - e.pos
						e.kb += (d.normalized() * 2600.0 + d.normalized().orthogonal() * 900.0) * dt
						e.slow = 0.3
						if d.length() < 44.0:
							hit_enemy(e, 14.0 * dt, Vector2.ZERO, s.who, false)
				for b in eshots:
					var d: Vector2 = s.pos - b.pos
					if d.length() < 330.0:
						b.vel += d.normalized() * 1900.0 * dt
						b.dead = b.dead or d.length() < 34.0
				if randf() < dt * 60.0:
					var a := Vector2.from_angle(randf() * TAU)
					G.fx.emit(1, 0.0, s.pos + a * 190.0, -a * 420.0 + a.orthogonal() * 260.0, G.hot(G.VIOLET), 5, 0.42, 0.3)
				s.pos += s.vel * dt
				s.pos = keep_in(s.pos, 30.0)
				continue
			8:  # feedback wave
				s.r = 30.0 + s.t * 170.0
				for b in eshots:
					if b.pos.distance_to(s.pos) < s.r:
						b.dead = true
						G.fx.sparks(b.pos, 3, b.col, 200)
			9:
				if randf() < dt * 30.0:
					G.fx.smoke(s.pos, 1, 20)
		s.pos += s.vel * dt
		if sdf(s.pos) > -s.r * 0.5:
			if s.bounces > 0:
				s.bounces -= 1
				s.vel = s.vel.bounce(normal_at(s.pos))
				s.pos = keep_in(s.pos, s.r + 1.0)
				s.hits.clear()
				G.fx.sparks(s.pos, 6, s.col, 350)
				Sfx.play("tink", -8)
				if s.kind == 9:
					G.fx.shake(0.12)
			elif s.kind == 6:
				s.vel = s.vel.bounce(normal_at(s.pos))
				s.pos = keep_in(s.pos, s.r + 1.0)
			else:
				s.dead = true
				if s.kind == 3:
					explode(s.pos, 85.0, 3.0, G.GOLD)
				elif s.kind == 9:
					_strike_check(s)
				elif s.kind != 8:
					G.fx.sparks(s.pos, 3, s.col, 260, 4, 0.2)
				continue
		if s.kind == 6:
			continue
		for tv in tvs:
			if s.pos.distance_to(tv.pos) < s.r + 28.0 and not s.hits.has(tv.pos):
				s.hits[tv.pos] = true
				hit_tv(tv, maxf(1.0, s.dmg))
				if s.pierce <= 0 or s.kind == 0:
					s.dead = true
				break
		if s.dead:
			continue
		for b in eshots:  # some mail can be returned to sender
			if b.hp > 0.0 and b.pos.distance_to(s.pos) < b.r + s.r:
				b.hp -= s.dmg
				if b.hp <= 0.0:
					b.dead = true
					if b.kind == 5:
						explode(b.pos, 80.0, 4.0)
					else:
						G.fx.confetti(b.pos, 5, 200, 0.8)
				if s.pierce <= 0:
					s.dead = true
					break
		for e in near(s.pos, s.r):
			if s.dead:
				break
			if s.hits.has(e.id) or not e.hittable():
				continue
			if e.kind == E.MIME and e.state == 1 and s.kind in [0, 1, 10] and s.vel.normalized().dot(e.dir) < -0.35:
				s.dead = true
				enemy_shot(0, s.pos, -s.vel * 0.27, Color(0.8, 0.95, 1.0))
				G.fx.sparks(s.pos, 4, Color(0.7, 0.95, 1.0), 300)
				Sfx.play("tink", -8, 0.8)
				break
			s.hits[e.id] = true
			var d: Vector2 = s.vel.normalized()
			match s.kind:
				3:
					s.dead = true
					explode(s.pos, 85.0, 3.0, G.GOLD)
				8:
					hit_enemy(e, s.dmg, d * 620.0, s.who)
					e.stun = maxf(e.stun, 0.35)
				9:
					if e.kind != E.BOSS:
						e.bowled = 0.7
						e.stun = 0.9
					var away: Vector2 = (e.pos - s.pos).normalized()
					hit_enemy(e, s.dmg * 0.5, (d + away).normalized() * 1500.0, s.who)
					Sfx.play("pins", -4)
				_:
					hit_enemy(e, s.dmg, d * 210.0, s.who)
					s.pierce -= 1
					if s.pierce < 0:
						s.dead = true


func _strike_check(s: Shot) -> void:
	if s.hits.size() >= 6:
		G.fx.say(s.pos, "STEEEE-RIKE!", 64, G.CYAN, 1.2)
		G.show.clout += int(2000 * G.show.mult())
		Sfx.play("ding")


func _eshots(dt: float) -> void:
	for s in eshots:
		s.t += dt
		if s.t >= s.life:
			s.dead = true
			if s.kind == 2:
				var rr := 80.0
				G.fx.boom(s.b, rr, G.ORANGE)
				G.fx.gibs(s.b, 10, Color(0.85, 0.7, 0.45), Vector2.ZERO, 450)
				for p in players:
					if p.alive() and p.pos.distance_to(s.b) < rr * 0.85:
						p.hurt("a hot potato")
			elif s.kind == 5:
				G.fx.boom(s.pos, 70, G.ORANGE)
			continue
		if s.kind == 2:
			var k: float = s.t / s.life
			s.pos = s.a.lerp(s.b, k) + Vector2(0, -190.0 * 4.0 * k * (1.0 - k))
			continue
		if s.kind == 1 or s.kind == 5:
			var tg = nearest_player(s.pos)
			if tg:
				var want: Vector2 = (tg.pos - s.pos).normalized() * (230.0 if s.kind == 1 else 300.0)
				s.vel = s.vel.lerp(want, G.damp(1.7, dt))
			if s.kind == 5 and randf() < dt * 30.0:
				G.fx.emit(1, 1.0, s.pos, Vector2.ZERO, Color(1.4, 0.7, 0.2, 0.7), 14, 0.3)
		s.pos += s.vel * dt
		if sdf(s.pos) > 6.0:
			s.dead = true
			G.fx.sparks(s.pos, 2, s.col, 160, 4, 0.2)
			continue
		for p in players:
			if p.alive() and p.pos.distance_to(s.pos) < p.r * 0.72 + s.r * 0.7:
				if p.dash_t > 0.0:
					continue
				s.dead = true
				p.hurt("a projectile")


func _hazards(dt: float) -> void:
	for h in haz:
		h.t += dt
		match h.k:
			"puddle":
				if h.type == 0:
					for e in near(h.pos, h.r * 0.7):
						e.slow = minf(e.slow, 0.35)
			"bolt":
				if h.t >= h.delay and h.type == 0:
					h.type = 1
					G.fx.boom(h.pos, 80, G.CYAN, true)
					G.fx.flash(G.CYAN, 0.12)
					Sfx.play("thunder", -9, 1.2)
					_hurt_circle(h.pos, h.r * 0.8, "the weather")
					for e in near(h.pos, h.r):
						if e.kind != E.BOSS and e.kind != E.BALLOON:
							hit_enemy(e, 3.0)
			"shock":
				h.r += h.w * dt
				for p in players:
					if p.alive() and not h.hits.has(p) and absf(p.pos.distance_to(h.pos) - h.r) < 20.0:
						h.hits[p] = true
						if p.dash_t <= 0.0:
							p.hurt("a shockwave")
			"mark":
				if h.t >= h.life and h.cb.is_valid():
					h.cb.call()
			"beam":
				if h.who == null or h.who.dead:
					h.t = h.life
					continue
				h.pos = h.who.pos + h.off
				if h.t > h.delay:
					h.ang += h.spin * dt
					var end: Vector2 = h.pos + Vector2.from_angle(h.ang) * 3600.0
					for p in players:
						if p.alive() and G.seg_dist(p.pos, h.pos, end) < h.w * 0.5 + p.r * 0.5:
							p.hurt("a laser")
					G.fx.shake(0.012)
			"piano":
				if h.t >= h.life:
					G.fx.gibs(h.pos, 30, Color(0.15, 0.12, 0.15), Vector2.ZERO, 700)
					G.fx.gibs(h.pos, 16, Color(0.8, 0.77, 0.66), Vector2.ZERO, 800)
					explode(h.pos, 150.0, 14.0, G.GOLD, not h.friendly)
					Sfx.play("piano", -3)
			"zam":
				h.pos += h.vel * dt
				for e in near(h.pos, 74.0):
					if not h.hits.has(e.id):
						h.hits[e.id] = true
						hit_enemy(e, 24.0, Vector2(900, randf_range(-300, 300)), h.who)
				for b in eshots:
					if b.pos.distance_to(h.pos) < 90.0:
						b.dead = true
				for tv in tvs.duplicate():
					if tv.pos.distance_to(h.pos) < 90.0:
						hit_tv(tv, 99.0)
				if randf() < dt * 40.0:
					G.fx.emit(0, 3.0, h.pos + Vector2(-70, randf_range(-40, 40)), Vector2(-80, 0), Color(0.8, 0.95, 1.0, 0.5), 26, 0.8)


func _hurt_circle(p: Vector2, r: float, why: String) -> void:
	for q in players:
		if q.alive() and q.pos.distance_to(p) < r:
			q.hurt(why)


func _picks(dt: float) -> void:
	for k in picks:
		if k.fly > 0.0:
			k.fly -= dt * 1.7
			if k.fly <= 0.0 and k.kind != 0:
				G.fx.ring(k.pos, 46, G.PAPER, 0.25, 5)
			continue
		k.t += dt
		if not clearing:
			k.life -= dt
		var p = nearest_player(k.pos)
		if p == null:
			continue
		var d: float = p.pos.distance_to(k.pos)
		var mag := 4000.0 if clearing and k.kind != 2 else (130.0 if k.kind == 0 else 80.0)
		if d < mag:
			k.vel = k.vel.lerp((p.pos - k.pos).normalized() * (1300.0 if clearing else 700.0), G.damp(9.0, dt))
			k.pos += k.vel * dt
		if d < p.r + 30.0:
			k.life = 0.0
			G.show.on_pick(k, p)


# ---------------------------------------------------------------- drawing
# People, props and the set are 3D (studio.gd). What is left: paint on the floor, and things in the air.

var _mpen


func draw_marks(c: Node2D) -> void:
	if _mpen == null:
		_mpen = Pen.new(c)
	if G.show.challenge.get("id", "") == "spot":
		var inside: bool = players.any(func(q): return q.alive() and G.show.in_spot(q.pos))
		_mpen.at(G.show.challenge.pos, 0.0, Vector2(1.0, G.stage.SQ))
		_mpen.circ(Vector2.ZERO, G.show.SPOT_R, Color(1.0, 0.9, 0.55, 0.16 if inside else 0.09))
		for i in 28:
			var a := i * TAU / 28.0 + t * 0.15
			_mpen.ring(Vector2.ZERO, G.show.SPOT_R, 9.0, Color(1.0, 0.88, 0.35, 0.95) if inside else Color(1.0, 0.97, 0.88, 0.7), a, a + 0.13)
	for p in players:
		if p.alive():
			Props.chalk(_mpen, p, t)
	for s in stock:
		if not s.sold:
			Shop.marks(_mpen, s, t)
	for h in haz:
		Props.haz_under(_mpen, h, t)
	for s in shots:
		Props.shot_mark(_mpen, s)
	for s in eshots:
		if s.kind == 2:
			Props.lob_mark(_mpen, s, t)
	_mpen.end()


func _draw() -> void:
	var u := Time.get_ticks_usec()
	var p = _pen
	for k in picks:
		Props.label(p, k)
	for s in shots:
		Props.shot(p, s, t)
	for pl in players:
		if pl.beam.size() > 1:
			Props.karaoke(p, pl, t)
	for s in eshots:
		Props.eshot(p, s, t)
	for h in haz:
		Props.haz_over(p, h, t)
	p.end()
	G.lap("DRAW.world", u)
