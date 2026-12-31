extends RefCounted
## Jokes that need no recording: the big arrows over the contestants, what the extras shout on their way in, and the
## paperwork afterwards. Owned by hud.gd, which draws it. Spoken lines live in show.gd.

const E = preload("res://scripts/enemy.gd")
const Props = preload("res://scripts/prop_art.gd")
const ARROW: Array[Color] = [Color(1.0, 0.86, 0.12), Color(0.2, 0.95, 1.0)]
const DARK := Color(0.03, 0.02, 0.03)
const SHEET := Color(0.80, 0.77, 0.68)
const PEN := Color(0.11, 0.13, 0.26)
const RED_PEN := Color(0.62, 0.08, 0.07)

# taped to a contestant's arrow, by occasion
const TAGS := {
	"start": ["this one is you", "you, unfortunately", "our insurance risk", "contestant, for now", "star of the show*", "somebody's child", "came for the parking"],
	"still": ["yes, still you", "arrow sold separately", "do not feed", "you are here", "please return to set", "arrow: $4. you: less", "wet paint", "follows you home", "this way up", "not a real arrow", "ask me about my arrow"],
	"ahead": ["the good one", "doing all the work", "carrying the other one", "the one we like"],
	"behind": ["the other one", "moral support", "being carried", "here for the snacks", "plus one"],
	"idle": ["furniture?", "part of the set now", "are you still there", "free to a good home", "has been unplugged"],
	"strike1": ["ow", "walk it off", "that's coming up lovely", "should have ducked"],
	"strike2": ["mostly bruise", "one more and you're a rug", "held together with tape", "has seen the light"],
	"gun": ["has not read the manual", "unlicensed", "should not have that", "pointy end forwards"],
	"combo1": ["a bit much", "rude", "needs a lie down"],
	"combo2": ["uninsurable", "very rude", "please stop clapping"],
	"combo3": ["HR has been informed", "wanted in nine states", "banned from bingo"],
	"overkill": ["a god (10 seconds)", "contents under pressure", "somebody hide the good chairs"],
	"dead": ["was you", "formerly you", "needs a mop", "you, but flat", "mind the you"],
	"back": ["the understudy", "same trousers, new person", "you again", "slightly used"],
	"last": ["last one in the van", "no more spares", "please be careful"],
	"doors": ["just browsing", "left. no, other left", "blocking the exit"],
	"broke": ["card declined", "window shopping", "poor"],
	"tat": ["will buy anything", "a fool and his clout", "no refunds"],
}

# shouted by whoever is wearing the costume. If you shoot them they do not get to finish.
const SHOUTS := {
	E.FAN: ["Sign my face!", "I named my ferret after you!", "You're taller on television!", "I've been queueing since Tuesday!", "My mum says hello!", "I love you! Hold still!", "Can I have your shoes? After?"],
	E.CAN: ["I'm mostly beans!", "Best before YOU!", "Do not shake me!", "May contain nuts!", "Rinse and recycle me!", "I've got a dent and a dream!"],
	E.PAP: ["Look miserable! Perfect!", "Who are you wearing?", "Chins up! All of them!", "This one's for page nine!", "Bleed to the left, darling!"],
	E.POPUP: ["You are our millionth victim!", "Are you sure? YES / ALSO YES", "Your warranty is dead! So are you!", "Closing this opens two more!"],
	E.POPLET: ["Wrong X!", "Me too!", "Close me!", "Pop!"],
	E.SOFA: ["Sit. Down.", "There's forty cents in me!", "You'll never get me up the stairs!", "I fold out!", "Mind the upholstery!"],
	E.RERUN: ["Didn't we do this already?", "Previously, on me...", "I die in this one!", "Stop me if you've seen this!"],
	E.BUZZ: ["WRONG!", "The answer was DUCK!", "Time's up! Everybody's!", "Please phrase it as a scream!"],
	E.SHARK: ["You'll need a bigger sofa!", "This fin is rented!", "I'm a method actor!", "I was promised water!"],
	E.DOUBLE: ["I'm the pretty one!", "I do my own stunts! And yours!", "Your mum likes me better!", "Which of us gets paid?"],
	E.MIME: ["(trapped in a box)", "(it is windy)", "(screams politely)", "(has found a rope)", "(needs the toilet)"],
	E.BALLOON: ["Partly me, turning to lightning!", "I'm under a lot of pressure!", "Do not let go of me!", "Outlook: you, scattered!"],
	E.EAGLE: ["You've been served!", "I bill by the screech!", "My client is also a bird!", "Objection!"],
	E.BOOMOP: ["Pretend I'm not here!", "Could you die a bit louder?", "One more for sound!", "I'm getting a hum!"],
	E.PINATA: ["It's not even my birthday!", "There's nothing in here! Honest!", "I'm full of bees!"],
	E.GUST: ["Sorry! Sorry! Sorry!", "Hold on to your wig!", "Pardon me!"],
	E.INTERN: ["Is this a paid position?", "I have a master's degree!", "Who do I ask about lunch?", "Your coffee is on the floor!", "Will this go on my resume?"],
}
const ANYBODY := ["Is this the queue for the toilet?", "I only came in for a lamp!", "What's my motivation?", "I'm not on until four!", "Which way is the camera?", "I'm in the union!", "Has anyone seen my other shoe?"]
const LAST_WORDS := ["ow", "worth it", "my good shirt!", "cut! CUT!", "was that my cue?", "tell my agent", "nobody said live rounds", "I had tickets", "not the wig!", "one star", "typical", "I'll wait in the car", "union rep!", "my deposit", "is this on camera?", "finally, a lie down"]

# who did it, for the form
const CULPRIT := {
	E.FAN: "an autograph hunter", E.CAN: "a tin of something", E.PAP: "a photographer. bad side", E.POPUP: "an advert", E.POPLET: "a smaller advert",
	E.SOFA: "a sofa. a slow one", E.RERUN: "somebody already dead", E.BUZZ: "a wrong answer", E.SHARK: "an indoor shark", E.DOUBLE: "yourself, technically",
	E.MIME: "a mime. nobody heard it", E.BALLOON: "a balloon", E.EAGLE: "a lawyer. a bird. both", E.BOOMOP: "the sound department", E.PINATA: "a party animal",
	E.GUST: "a light breeze", E.INTERN: "unpaid labour", E.BOSS: "tonight's special guest",
}
const FINAL := ["\"watch this\"", "\"is it loaded\"", "\"i've got this\"", "\"what does this button\"", "\"aaaaaa\" (sic)", "\"it's only a sofa\"", "\"hold my cola\"", "\"i can see my house\""]
const ACTION := ["rug moved to cover it", "blamed the contestant", "a moment's silence. skipped", "understudy woken up", "floor marked 'wet'", "sandwich reassigned", "nobody tell the council"]

var t := 0.0
var mouths: Array = []    # {e, at, text, t, dur, cut}
var form := {}
var _next := 2.0
var _words := 1.0
var _signs := [{}, {}]
var _bags := {}
var _combo := 0
var _was := -1


## Work through all the material before repeating any of it.
func _deal(key: String, from: Array) -> String:
	var bag: Array = _bags.get(key, [])
	if bag.is_empty():
		bag = from.duplicate()
		bag.shuffle()
	_bags[key] = bag
	return bag.pop_back()


func update(dt: float) -> void:
	t += dt
	var S = G.main.S
	var st: int = G.main.state
	if st != _was:
		_turn(st, S)
		_was = st
	for i in G.world.players.size():
		_sign_update(G.world.players[i], _signs[i], dt)
	_combos()
	_talk(dt, st == S.PLAY and G.show.overkill <= 0.0)
	_words -= dt
	if form:
		form.t += dt
		if form.t > 4.2:
			form = {}


func _turn(st: int, S) -> void:
	for pl in G.world.players:
		var s: Dictionary = _signs[pl.idx]
		if st == S.INTRO:
			_signs[pl.idx] = _new_sign()
			tag(pl, "start", 3)
		elif st == S.EXIT:
			tag(pl, "doors", 1)
		elif s.is_empty():
			_signs[pl.idx] = _new_sign()
	if st != S.PLAY:
		mouths.clear()


# ---------------------------------------------------------------- the arrows

func _new_sign() -> Dictionary:
	return {"text": "", "t": 0.0, "dur": 0.0, "pri": 0, "big": 1.0, "low": false, "tilt": 0.0, "a": 1.0, "idle": 0.0, "next": 7.0, "was": 0}


## Change what is taped to somebody's arrow. A better joke replaces a worse one.
func tag(pl, kind: String, pri := 1) -> void:
	var s: Dictionary = _signs[pl.idx]
	if s.is_empty() or (s.t < s.dur and pri < s.pri):
		return
	s.text = _deal(kind, TAGS[kind])
	s.t = 0.0
	s.dur = 1.9 + s.text.length() * 0.06
	s.pri = pri
	s.next = randf_range(7.0, 11.0)


func _sign_update(pl, s: Dictionary, dt: float) -> void:
	if s.is_empty():
		return
	var playing: bool = G.main.state == G.main.S.PLAY
	s.t += dt
	if pl.state != s.was:
		if pl.state == 1:
			tag(pl, "dead", 9)
		elif pl.state == 0:
			s.big = 1.0
			tag(pl, "last" if pl.lives == 1 else "back", 9)
		s.was = pl.state
	if playing or pl.state != 0:
		s.big = move_toward(s.big, 0.0, dt * 0.7)
	s.idle = s.idle + dt if playing and pl.alive() and pl.vel.length() < 40.0 and not pl.firing else 0.0
	if s.idle > 3.0:
		s.idle = -6.0
		tag(pl, "idle", 1)
	s.next -= dt
	if s.next <= 0.0 and s.t >= s.dur and pl.alive():
		var kind := "still"
		if G.world.players.size() > 1 and randf() < 0.6:
			var o = G.world.players[1 - pl.idx]
			if pl.kills != o.kills:
				kind = "ahead" if pl.kills > o.kills else "behind"
		tag(pl, kind, 0)
	# no room above: hang it underneath instead, pointing up
	var head: Vector2 = G.to_screen(pl.pos + Vector2(0, -74))
	var low: bool = head.y < (262.0 if s.low else 232.0)
	s.low = low
	var lean := 0.0
	for o in G.world.players:  # side by side: lean apart, so there is one over each head
		var d: Vector2 = G.to_screen(pl.pos) - G.to_screen(o.pos)
		if o != pl and o.state != 2 and absf(d.x) < 130.0 and absf(d.y) < 190.0:
			lean = signf(d.x) if absf(d.x) > 30.0 or s.tilt == 0.0 else signf(s.tilt)
			if lean == 0.0:
				lean = -1.0 if pl.idx == 0 else 1.0
	s.tilt = move_toward(s.tilt, lean, dt * 5.0)
	# never hide a bullet
	var mid: Vector2 = G.to_world(G.to_screen(pl.pos + Vector2(0, 34.0 if low else -74.0)) + Vector2(0, 50.0 if low else -50.0))
	var see := 1.0
	for b in G.world.eshots:
		if b.pos.distance_squared_to(mid) < 90.0 * 90.0:
			see = 0.55
			break
	s.a = move_toward(s.a, see, dt * 5.0)


func _combos() -> void:
	var n: int = G.show.combo
	for step in [[25, "combo1"], [60, "combo2"], [110, "combo3"]]:
		if _combo < step[0] and n >= step[0]:
			var top = null
			for pl in G.world.players:
				if pl.alive() and (top == null or pl.kills > top.kills):
					top = pl
			if top:
				tag(top, step[1], 2)
	_combo = n


## You are here. Plywood, a string of bulbs, and whatever somebody has taped to it. (Settings: player arrows)
func draw_signs(c: CanvasItem, p) -> void:
	var many: bool = G.world.players.size() > 1
	var notes: Array = []
	for pl in G.world.players:
		var s: Dictionary = _signs[pl.idx]
		if pl.state == 2 or s.is_empty():
			continue
		var out: bool = pl.state == 1
		var col: Color = ARROW[pl.idx] if not out else Color(0.5, 0.49, 0.46)
		var way := -1.0 if s.low else 1.0   # which way it points: 1 down, -1 up
		var k: float = 1.0 + 0.5 * smoothstep(0.0, 1.0, s.big)
		var bob: float = 8.0 * absf(sin(t * 4.5)) if not out else 0.0
		var at: Vector2 = G.to_screen(pl.pos + Vector2(0, 34.0 if s.low else -74.0)) - Vector2(-24.0 * s.tilt, (9.0 + bob) * way)
		var rot: float = 0.55 * s.tilt * way
		var up := Vector2(0, -1.0).rotated(rot) * way   # from the point to the flat end
		var a: float = s.a
		for pass_ in 2:  # shadow, then the thing itself
			c.draw_set_transform(at + (Vector2(5, 7) if pass_ == 0 else Vector2.ZERO), rot, Vector2(k, k * way))
			var d := Color(DARK, 0.4 * a) if pass_ == 0 else Color(DARK, a)
			c.draw_rect(Rect2(-35, -87, 70, 45), d)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-55, -43), Vector2(55, -43), Vector2(0, 7)]), d)
		c.draw_rect(Rect2(-30, -82, 60, 45), Color(col, a))
		c.draw_colored_polygon(PackedVector2Array([Vector2(-42, -38), Vector2(42, -38), Vector2(0, 0)]), Color(col, a))
		c.draw_rect(Rect2(-30, -82, 60, 5), Color(1, 1, 1, 0.35 * a))
		for i in 9:  # bulbs, chasing. The fourth one has gone
			var q: Vector2 = [Vector2(-26, -76), Vector2(-26, -60), Vector2(-26, -44), Vector2(-30, -33), Vector2(0, -8), Vector2(30, -33), Vector2(26, -44), Vector2(26, -60), Vector2(26, -76)][i]
			var lit: bool = posmod(i - int(t * 7.0), 3) == 0 and i != 3 and not out
			c.draw_circle(q, 3.6, Color(1, 1, 0.92, a) if lit else Color(col.darkened(0.45), a))
		c.draw_set_transform(at, rot, Vector2(k, k))
		var word := "YOU" if not many else "P%d" % (pl.idx + 1)
		G.text(c, Vector2(0, -56.0 * way), word, 25 if not many else 29, Color(DARK, a), 1)
		c.draw_set_transform(Vector2.ZERO)
		if s.t < s.dur:
			var w: float = G.font_hand.get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x + 26.0
			var q := at + up * (87.0 * k + 24.0)
			q.x += s.tilt * w * 0.4
			q.x = clampf(q.x, w * 0.5 + 10.0, 1910.0 - w * 0.5)
			for x in [-18.0, 18.0]:
				c.draw_line(at + up * 86.0 * k + up.orthogonal() * x * k * way, Vector2(q.x - x, q.y), DARK, 2.5)
			notes.append([q, s.text, pl.idx, RED_PEN if out else PEN])
	for n in notes:
		Props.tape(p, n[0], n[1], 23, 0.03 * sin(t * 3.0 + n[2]), SHEET, n[3])
	c.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- the extras

func _head(e) -> Vector2:
	return G.to_screen(e.pos + Vector2(0, -36.0 - e.r * 1.9))


func _said(m: Dictionary) -> int:
	return m.text.length() if m.cut else int(m.t * 24.0)


func _talk(dt: float, on: bool) -> void:
	for m in mouths:
		m.t += dt
		if m.cut:
			continue
		if m.e.dead:  # that is as far as they got
			var n := _said(m)
			if n < m.text.length():
				m.text = m.text.left(maxi(2, n)).strip_edges() + "-"
				m.dur = 1.1
			else:
				m.dur = 0.5
			m.cut = true
			m.t = 0.0
		else:
			m.at = _head(m.e)
	mouths = mouths.filter(func(m): return m.t < m.dur)
	_next -= dt
	if not on or _next > 0.0 or mouths.size() >= 2:
		return
	_next = 0.25
	for go in 12:  # somebody in shot, but not in the way
		if G.world.enemies.is_empty():
			return
		var e = G.world.enemies.pick_random()
		if e.dead or not e.entered or e.drop_z > 0.0 or e.rise > 0.0 or e.ghost > 0.0 or not SHOUTS.has(e.kind) or (e.kind == E.SHARK and e.state != 2):
			continue
		var at := _head(e)
		if not Rect2(150, 250, 1620, 690).has_point(at) or mouths.any(func(m): return m.at.distance_to(at) < 320.0):
			continue
		if G.world.players.any(func(pl): return pl.state != 2 and G.to_screen(pl.pos).distance_to(at) < 260.0):
			continue
		var s := _deal("any", ANYBODY) if randf() < 0.18 and e.kind != E.MIME else _deal("k%d" % e.kind, SHOUTS[e.kind])
		mouths.append({"e": e, "at": at, "text": s, "t": 0.0, "dur": 1.5 + s.length() * 0.065, "cut": false})
		_next = randf_range(1.6, 3.2)
		return


func last_words(e) -> void:
	if _words > 0.0 or G.show.overkill > 0.0 or e.kind in [E.MIME, E.BOSS] or mouths.any(func(m): return m.e == e):
		return
	_words = randf_range(1.8, 3.6)
	G.fx.say(e.pos + Vector2(0, -50), _deal("last", LAST_WORDS), 29, G.PAPER, 1.3)


func draw_mouths(c: CanvasItem, p) -> void:
	for m in mouths:
		var pop := 1.0 - pow(1.0 - clampf(m.t * 8.0, 0.0, 1.0), 3.0) if not m.cut else 1.0
		var al := clampf((m.dur - m.t) * 6.0, 0.0, 1.0)
		var w: float = G.font_hand.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 32.0
		var at := Vector2(clampf(m.at.x, w * 0.5 + 12.0, 1908.0 - w * 0.5), maxf(m.at.y - 46.0, 172.0))
		p.at(at, 0.0, Vector2.ONE * pop)
		p.rbox(-w * 0.5 + 4, -19, w, 46, 20, Color(0, 0, 0, 0.4 * al))
		var foot: Vector2 = (m.at - at).limit_length(48.0)
		p.poly(PackedVector2Array([Vector2(-11, 16), Vector2(11, 16), foot]), Color(SHEET, al))
		p.rbox(-w * 0.5, -23, w, 46, 20, Color(SHEET, al))
		G.text(c, Vector2(-w * 0.5 + 16.0, 0), m.text.left(_said(m)), 25, Color(RED_PEN if m.cut else PEN, al), 0, 0, G.INK, G.font_hand)
		p.end()


# ---------------------------------------------------------------- the paperwork

func incident(pl, by) -> void:
	var who := "nobody saw"
	if by is String:
		who = by
	elif by is Object and "kind" in by:
		who = CULPRIT.get(by.kind, who)
	elif by is Object:
		who = CULPRIT[E.BOSS]
	form = {"t": 0.0, "who": pl.idx + 1, "cause": who, "words": _deal("final", FINAL), "act": _deal("act", ACTION)}


func draw_form(c: CanvasItem) -> void:
	if form.is_empty():
		return
	var inn := 1.0 - pow(1.0 - clampf(form.t * 3.0 - 0.6, 0.0, 1.0), 3.0)
	var out := pow(clampf((form.t - 3.7) * 2.0, 0.0, 1.0), 2.0)
	c.draw_set_transform(Vector2(1432.0 + 520.0 * (1.0 - inn + out), 812.0), -0.02)
	c.draw_rect(Rect2(8, 10, 466, 204), Color(0, 0, 0, 0.45))
	c.draw_rect(Rect2(0, 0, 466, 204), SHEET)
	c.draw_rect(Rect2(0, 0, 466, 5), Color(1, 1, 1, 0.14))
	G.text(c, Vector2(18, 26), "INCIDENT FORM 9 (OUR LAST ONE)", 19, G.INK, 0, 0, G.INK, G.font_ui)
	c.draw_line(Vector2(18, 46), Vector2(448, 46), G.INK, 2)
	var rows := [["casualty", "contestant %d" % form.who], ["cause", form.cause], ["last words", form.words], ["action", form.act]]
	for i in 4:
		G.text(c, Vector2(18, 70 + i * 35), rows[i][0], 18, Color(G.INK, 0.7), 0, 0, G.INK, G.font_ui)
		G.text(c, Vector2(138, 70 + i * 35), rows[i][1], mini(23, int(545.0 / rows[i][1].length())), RED_PEN if i == 1 else PEN, 0, 0, G.INK, G.font_hand)
	c.draw_set_transform(Vector2.ZERO)
