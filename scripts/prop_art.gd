extends RefCounted
## Everything that is still 2D: tape and paint on the floor, things in flight, labels, and the prize catalogue.

const INK := Color(0.07, 0.06, 0.055)
const TAPE := Color(0.80, 0.75, 0.58)
const WARN := Color(0.70, 0.12, 0.07)
const POWERS := ["ROLLER SKATES", "INSURANCE", "BODY DOUBLES", "CONTRACT EXTENSION", "ENCORE", "SLO-MO REPLAY"]
const PCOL := [Color(0.45, 0.55, 0.22), Color(0.28, 0.46, 0.5), Color(0.6, 0.3, 0.4), Color(0.62, 0.15, 0.12), Color(0.7, 0.52, 0.16), Color(0.4, 0.34, 0.5)]


## A strip of masking tape with marker pen on it. Every label in the building is one of these.
static func tape(p, at: Vector2, s: String, size: int, rot := 0.0, col := TAPE, ink := INK) -> void:
	var w: float = G.font_hand.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 1.1
	var h := size * 1.32
	p.at(at, rot)
	p.c.draw_rect(Rect2(-w * 0.5 + 2, -h * 0.5 + 3, w, h), Color(0, 0, 0, 0.35))
	var pts := PackedVector2Array([Vector2(-w * 0.5, -h * 0.5), Vector2(w * 0.5, -h * 0.5)])
	for i in 4:  # torn end
		pts.append(Vector2(w * 0.5 + (3.0 if i % 2 else -2.0), -h * 0.5 + h * (i + 1) / 5.0))
	pts.append(Vector2(w * 0.5, h * 0.5))
	pts.append(Vector2(-w * 0.5, h * 0.5))
	for i in 4:
		pts.append(Vector2(-w * 0.5 + (3.0 if i % 2 else -2.0), h * 0.5 - h * (i + 1) / 5.0))
	p.poly(pts, col)
	p.box(-w * 0.5, -h * 0.5, w, h * 0.12, Color(1, 1, 1, 0.12))
	G.text(p.c, Vector2.ZERO, s, size, Color(ink, 0.95), 1, 0, INK, G.font_hand)
	p.end()


static func chalk(p, pl, t: float) -> void:
	p.at(pl.pos + Vector2(0, 32))
	var c: Color = pl.COLS[pl.idx].lightened(0.35)
	for i in 9:
		var a := i * TAU / 9.0 + t * 0.5
		var a1 := a + 0.42
		p.ln(Vector2(cos(a) * 34, sin(a) * 25), Vector2(cos(a1) * 34, sin(a1) * 25), 6.0, Color(c.lightened(0.3), 0.95))
	if pl.insurance > 0:
		for i in pl.insurance:
			p.c.draw_arc(Vector2.ZERO, 44 + i * 8, 0, TAU, 30, Color(0.75, 0.82, 0.82, 0.55), 3.0)
	if pl.dash_cd > 0.0 and pl.dash_cd < 0.7:
		p.ring(Vector2.ZERO, 22, 3, Color(1, 1, 1, 0.3), -PI * 0.5, -PI * 0.5 + TAU * (1.0 - pl.dash_cd / 0.75))


## Spray-painted warning, done in a hurry.
static func _warning(p, r: float, k: float, col := WARN) -> void:
	p.ell(Vector2.ZERO, r * k, r * k * 0.8, Color(col, 0.28))
	for i in 14:
		var a := i * TAU / 14.0
		p.ln(Vector2(cos(a) * r, sin(a) * r * 0.8), Vector2(cos(a + 0.29) * r, sin(a + 0.29) * r * 0.8), 7.0, Color(col, 0.9))
	for s in [-1.0, 1.0]:
		p.ln(Vector2(-r * 0.3 * s, -r * 0.24), Vector2(r * 0.3 * s, r * 0.24), 9.0, Color(col, 0.5 + 0.4 * k))


static func haz_under(p, h, _t: float) -> void:
	p.at(h.pos + Vector2(0, 20))
	match h.k:
		"puddle":
			var a := clampf((h.life - h.t) * 1.2, 0.0, 1.0) * clampf(h.t * 8.0, 0.0, 1.0)
			var c := Color(0.50, 0.46, 0.37, 0.5 * a) if h.type == 0 else Color(0.11, 0.055, 0.025, 0.55 * a)
			for i in 13:  # drips and flecks round the edge
				var d: Vector2 = Vector2.from_angle(i * 2.4 + h.pos.y) * h.r * (0.62 + 0.38 * absf(sin(i * 3.7 + h.pos.x)))
				p.ell(Vector2(d.x, d.y * 0.76), 5.0 + 9.0 * absf(sin(i * 5.1)), 4.0 + 6.0 * absf(sin(i * 5.1)), c)
			for i in 6:
				var q: Vector2 = Vector2.from_angle(i * 1.05 + h.pos.x) * h.r * (0.35 + 0.12 * sin(i * 2.0 + h.pos.y))
				p.ell(q * Vector2(1, 0.76), h.r * 0.38, h.r * 0.28, c)
			p.ell(Vector2.ZERO, h.r * 0.5, h.r * 0.36, c.lightened(0.12))
		"bolt":
			if h.t < h.delay:
				_warning(p, h.r, clampf(h.t / maxf(h.delay, 0.01), 0, 1), Color(0.78, 0.6, 0.12))
		"mark": _warning(p, h.r, clampf(h.t / h.life, 0, 1))
		"shock":
			var a: float = 1.0 - h.t / h.life
			p.ring(Vector2.ZERO, h.r, 22, Color(0.62, 0.52, 0.38, 0.3 + 0.45 * a))
			p.ring(Vector2.ZERO, h.r - 14, 6, Color(0.86, 0.8, 0.66, 0.75 * a))
		"piano":
			var k: float = h.t / h.life
			if not h.friendly:
				_warning(p, 118, k)
			p.ell(Vector2.ZERO, 40 + 70 * k, 26 + 48 * k, Color(0, 0, 0, 0.3 + 0.5 * k))
		"zam":
			p.ell(Vector2(-60, 0), 110, 52, Color(0.35, 0.42, 0.42, 0.25))


static func lob_mark(p, s, _t: float) -> void:
	p.at(s.b + Vector2(0, 20))
	_warning(p, 72, s.t / s.life)


static func shot_mark(p, s) -> void:
	if s.kind == 2:
		p.at(s.a.lerp(s.b, s.t / s.life) + Vector2(0, 30))
		p.ell(Vector2.ZERO, 17, 10, Color(0, 0, 0, 0.5))
	elif s.kind == 7:
		p.at(s.pos + Vector2(0, 20))
		for i in 4:
			p.ell(Vector2.ZERO, 95 - i * 18, 62 - i * 12, Color(0, 0, 0, 0.3))


static func label(p, k) -> void:
	if k.fly > 0.0 or (k.life < 3.0 and fmod(k.life, 0.24) < 0.1):
		return
	if k.kind == 2:
		tape(p, k.pos + Vector2(0, 40), G.world.Player.WEAPONS[k.id].name.to_lower(), int(14.0 / G.zoom), 0.05 * sin(k.pos.x))
	elif k.kind == 3:
		tape(p, k.pos + Vector2(0, 36), POWERS[k.id].to_lower(), int(14.0 / G.zoom), 0.05 * sin(k.pos.x), PCOL[k.id].lightened(0.35))
	elif k.kind == 1:
		p.at(k.pos + Vector2(0, -44 + 3.0 * sin(k.t * 5.0)), 0.0, Vector2.ONE / G.zoom)
		p.poly(PackedVector2Array([Vector2(-8, -9), Vector2(8, -9), Vector2(0, 5)]), Color(0.86, 0.7, 0.3, 0.9))
	elif k.kind == 4:
		tape(p, k.pos + Vector2(0, 30), "drink", int(13.0 / G.zoom), 0.04)


static func shot(p, s, t: float) -> void:
	match s.kind:
		0:  # tracer
			p.at(s.pos, s.vel.angle())
			p.box(-26, -1.6, 34, 3.2, Color(1.0, 0.72, 0.36, 0.4))
			p.box(-9, -1.8, 17, 3.6, Color(1.0, 0.93, 0.74))
		1:
			p.at(s.pos, s.t * 25.0 + s.life * 90.0)
			p.box(-5, -3, 10, 6, s.col.lerp(G.PAPER, 0.45))
		6:
			p.at(s.pos)
			for i in 5:
				p.ln(Vector2.ZERO, Vector2.from_angle(s.t * 2.3 + i * TAU / 5) * 70, 4, Color(1.0, 0.95, 0.8, 0.16))
		7:
			var g := minf(1.0, s.t * 3.0)
			p.at(s.pos)
			for i in 4:
				p.ring(Vector2.ZERO, (64 - i * 10 + sin(t * 12.0 + i) * 4) * g, 5, Color(0.16, 0.14, 0.15, 0.55), t * (3 + i), t * (3 + i) + 4.2)
			p.circ(Vector2.ZERO, 30 * g, Color(0.45, 0.4, 0.36, 0.5))
			p.circ(Vector2.ZERO, 27 * g, Color(0.005, 0.005, 0.005))
			tape(p, s.pos + Vector2(0, 48), "50% off", 17, 0.1 * sin(t * 9.0), Color(0.75, 0.2, 0.14), G.PAPER)
		8:
			_howl(p, s, t)


const HOWL: Array[Color] = [Color(0.45, 1.0, 0.95), Color(0.35, 0.62, 1.0), Color(0.66, 0.4, 1.0), Color(1.0, 0.36, 0.82)]

## Feedback has a face, and it is not happy to be here. Coloured echoes trail behind it.
static func _howl(p, s, t: float) -> void:
	var u: float = s.t / s.life
	var a: float = minf(1.0, s.t * 14.0) * (1.0 - u * u)
	var d: Vector2 = s.vel.normalized()
	for i in range(3, -1, -1):  # the oldest echo first
		var r: float = maxf(12.0, s.r * (1.0 - i * 0.11))
		p.at(s.pos - d * (s.r * 0.8 + i * (10.0 + 16.0 * u)), d.angle() + 0.05 * sin(t * 23.0 + i * 1.9))
		var c: Color = HOWL[i]
		var wisp := PackedVector2Array()
		for k in 13:
			var q := -0.95 + 1.9 * k / 12.0
			wisp.append(Vector2.from_angle(q) * (r + 3.0 * sin(q * 9.0 + t * 30.0 + i)))
		for k in 13:  # ragged behind, like a sheet
			var q := 0.95 - 1.9 * k / 12.0
			wisp.append(Vector2.from_angle(q) * r * (0.58 + 0.09 * sin(k * 2.6 + t * 17.0 + i)))
		p.poly(wisp, Color(c, a * (0.5 - i * 0.07)))
		p.ring(Vector2.ZERO, r + 3.0, 15.0 - i * 2.0, Color(c, a * (0.55 - i * 0.08)), -0.95, 0.95)
		p.ring(Vector2.ZERO, r, 6.0 - i, Color(c.lightened(0.55), a * (1.0 - i * 0.16)), -0.9, 0.9)
	p.at(s.pos - d * s.r * 0.8 + d * s.r * 0.8, d.angle())
	var f: float = s.r / 60.0
	for e in [-1.0, 1.0]:
		p.ell(Vector2(5.0 * f, 13.0 * e * f), 6.0 * f, 4.2 * f, Color(0.05, 0.02, 0.12, a * 0.8))
	p.ell(Vector2(-9.0 * f, 0), 5.0 * f, (6.0 + 2.0 * sin(t * 40.0)) * f, Color(0.05, 0.02, 0.12, a * 0.8))


## An industrial cutting laser with a microphone taped to it.
static func karaoke(p, pl, t: float) -> void:
	p.at(Vector2.ZERO)
	var w: float = 3.0 + 5.0 * pl.hold + 1.5 * sin(t * 70.0)
	for i in pl.beam.size() - 1:
		var a: Vector2 = pl.beam[i]
		var b: Vector2 = pl.beam[i + 1]
		p.ln(a, b, w * 2.6, Color(0.55, 0.85, 0.7, 0.13))
		p.ln(a, b, w, Color(0.6, 0.92, 0.76, 0.6))
		p.ln(a, b, w * 0.4, Color(0.97, 1.0, 0.95))


static func eshot(p, s, t: float) -> void:
	p.at(s.pos)
	match s.kind:
		0:  # rubber riot rounds, still hot
			p.circ(Vector2.ZERO, s.r + 3, Color(0.08, 0.03, 0.02))
			p.circ(Vector2.ZERO, s.r, Color(0.86, 0.3, 0.1))
			p.circ(Vector2(-2, -2), s.r * 0.5, Color(1.0, 0.84, 0.56))
		3:
			var f: float = clampf((s.life - s.t) * 3.0, 0, 1)
			p.alpha = f
			p.at(s.pos, s.t * 2.0)
			p.obox(-15, -9, 30, 18, G.PAPER)
			G.text(p.c, Vector2.ZERO, "ha", 16, Color(INK, f), 1, 0, INK, G.font_hand)
			p.alpha = 1.0
		8:
			p.at(s.pos, 0.2 * sin(t * 5.0 + s.bounces))
			G.text(p.c, Vector2(2, 3), str(s.bounces), 36, Color(0, 0, 0, 0.7), 1, 8)
			G.text(p.c, Vector2.ZERO, str(s.bounces), 36, G.GOLD, 1, 7)


static func haz_over(p, h, t: float) -> void:
	match h.k:
		"bolt":
			if h.t > h.delay:  # mains electricity, straight off the lighting rig
				p.at(Vector2.ZERO)
				var a: float = 1.0 - (h.t - h.delay) / 0.3
				var q := Vector2(h.pos.x + randf_range(-60, 60), 118)
				var goal: Vector2 = h.pos + Vector2(0, 20)
				while q.y < goal.y:
					var n := Vector2(lerpf(q.x, goal.x, 0.35) + randf_range(-34, 34), q.y + randf_range(35, 80))
					if n.y >= goal.y:
						n = goal
					p.ln(q, n, 11, Color(0.6, 0.72, 1.0, 0.25 * a))
					p.ln(q, n, 3.5, Color(0.95, 0.97, 1.0, a))
					q = n
		"beam":
			var fade := clampf((h.life - h.t) * 6.0, 0, 1)
			p.at(h.pos, h.ang)
			if h.t < h.delay:
				p.box(0, -1.5, 3600, 3, Color(0.85, 0.12, 0.08, 0.45 + 0.4 * sin(t * 40.0)))
				p.box(0, -h.w * 0.5, 3600, h.w, Color(0.7, 0.1, 0.06, 0.1))
			else:
				var w: float = h.w * fade * (1.0 + 0.06 * sin(t * 50.0))
				p.box(0, -w * 0.62, 3600, w * 1.24, Color(0.95, 0.5, 0.2, 0.22))
				p.box(0, -w * 0.42, 3600, w * 0.84, Color(1.0, 0.72, 0.4, 0.62))
				p.box(0, -w * 0.18, 3600, w * 0.36, Color(1.0, 0.95, 0.84))


## Catalogue photo for the results sheet.
static func prize(p, id: int) -> void:
	p.o = 2.0
	match id:
		0:
			p.opoly(PackedVector2Array([Vector2(-26, 2), Vector2(28, -4), Vector2(18, 15), Vector2(-20, 15)]), G.CYAN); p.orbox(-10, -12, 18, 13, 3, G.PAPER)
		1:
			p.orbox(-28, -4, 56, 15, 6, G.RED); p.orbox(-12, -15, 26, 13, 5, Color(0.4, 0.5, 0.55)); p.oc(Vector2(-15, 12), 6, INK); p.oc(Vector2(16, 12), 6, INK)
		2:
			p.oell(Vector2(0, 5), 19, 13, G.GOLD); p.oc(Vector2(11, -11), 10, G.GOLD); p.poly(PackedVector2Array([Vector2(19, -13), Vector2(30, -8), Vector2(19, -5)]), G.ORANGE); p.circ(Vector2(13, -13), 2.6, INK)
		3:
			p.orbox(-12, -20, 24, 24, 7, G.GOLD); p.obox(-3, 4, 6, 9, G.GOLD); p.orbox(-12, 12, 24, 7, 2, Color(0.4, 0.26, 0.16))
		4: p.opoly(PackedVector2Array([Vector2(-20, -8), Vector2(-10, -18), Vector2(10, -18), Vector2(20, -8), Vector2(0, 18)]), G.VIOLET)
		5: p.orbox(-14, -22, 28, 17, 4, G.GOLD); p.oell(Vector2(0, 0), 18, 9, G.GOLD.lightened(0.2)); p.orbox(-9, 6, 18, 12, 4, G.GOLD)
		6:
			p.orbox(-16, -4, 28, 15, 6, Color(0.7, 0.62, 0.5)); p.orbox(6, -26, 9, 26, 4, Color(0.7, 0.62, 0.5)); p.orbox(6, -28, 17, 10, 4, Color(0.7, 0.62, 0.5))
			for x in [-13.0, -5.0, 3.0, 9.0]:
				p.oln(Vector2(x, 10), Vector2(x, 19), 4, Color(0.7, 0.62, 0.5))
		_: p.orbox(-19, -14, 38, 31, 3, G.PINK); p.box(-4, -14, 8, 31, G.GOLD); p.txt(Vector2(0, 2), "?", 22, G.PAPER, 4)
	p.o = 3.5
