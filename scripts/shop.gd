extends RefCounted
## The gift shop. Opens between rooms, on the floor, while you are choosing a door. Nothing in it is a gift.

const REACH := 74.0
const WAIT := 0.8        # how long you have to stand on it, so nobody buys a shoelace by accident

const USED := ["one careful owner. briefly", "still warm", "fell off a truck", "the serial number is a sticker", "ex-display. ex-owner", "smells of the last contestant"]
const TAT := [
	["dazz's headshot", "signed. by the printer", 3], ["one (1) shoelace", "the other one is extra", 0],
	["bottled applause", "best before 1986", 4], ["air guitar", "strings not included", 3],
	["dazz's sofa fund", "he sleeps in a car", 5], ["emotional support brick", "it listens", 4],
	["commemorative napkin", "used. commemoratively", 2], ["half a trophy", "for half a win", 3],
	["gerald's memoirs", "'llama no more'", 6], ["a nervous duck", "it saw everything", 2],
	["decoy wallet", "yours was the real one", 7], ["seat 14b", "still occupied", 5],
	["the deposit", "you won't get it back", 4], ["a map of the exits", "blank", 7],
]


## Looks enough like a pickup (world.gd) for studio.gd to draw it.
class Stock:
	var kind := 0
	var id := 0
	var pos := Vector2.ZERO
	var from := Vector2.ZERO
	var fly := 0.0
	var life := 99.0
	var what := ""         # gun life cover star cola bag tat
	var nm := ""
	var joke := ""
	var base := 0
	var sold := false
	var paid := 0
	var hold := 0.0        # somebody is standing on it
	var ready := false     # everybody has been off it since the doors opened
	var told := false      # that they cannot afford it


static func stock(w, round_i: int) -> Array:
	var out: Array = []
	var guns := range(1, w.Player.WEAPONS.size())
	guns.shuffle()
	var useful := ["life", "cover", "star"]
	useful.shuffle()
	if w.players.any(func(p): return p.strikes > 0):
		useful.push_front("cola")
	var third: String = ["bag", "gun", useful[1]].pick_random()
	for what in ["gun", useful[0], third, "tat"]:
		var s := Stock.new()
		s.what = what
		match what:
			"gun":
				s.kind = 2
				s.id = guns.pop_back()
				s.nm = "used " + w.Player.WEAPONS[s.id].name.to_lower()
				s.joke = USED.pick_random()
				s.base = 20000
			"life": _fill(s, 3, 3, "a fresh contract", "one extra life. sign in blood", 60000)
			"cover": _fill(s, 3, 1, "insurance", "two hits. terms apply", 30000)
			"star": _fill(s, 3, 4, "an encore", "one showstopper", 25000)
			"cola": _fill(s, 4, 0, "medicinal cola", "wipes your strikes. and enamel", 15000)
			"bag": _fill(s, 1, 7, "mystery bag", "no refunds. no peeking", 18000)
			"tat":
				var t: Array = TAT.pick_random()
				_fill(s, 1, t[2], t[0], t[1], [900, 1500, 2500, 4000].pick_random())
		s.pos = w.push_out(w.keep_in(G.CENTER + Vector2((out.size() - 1.5) * 400.0, 40.0), 60.0), 40.0)
		s.from = s.pos
		out.append(s)
	return out


static func _fill(s: Stock, kind: int, id: int, nm: String, joke: String, base: int) -> void:
	s.kind = kind
	s.id = id
	s.nm = nm
	s.joke = joke
	s.base = base


## Dearer every round, and dearer again every time he sees you reach for your wallet.
static func price(s: Stock) -> int:
	var p: float = s.base * (1.0 + 0.6 * G.main.round_i) * pow(1.12, G.show.bought)
	return int(snappedf(p, 100.0 if p < 20000.0 else 1000.0)) - 1


static func update(w, dt: float) -> void:
	for s in w.stock:
		if s.sold:
			continue
		var who = null
		for p in w.players:
			if p.alive() and p.pos.distance_to(s.pos) < REACH:
				who = p
		if who == null:
			s.ready = true
			s.told = false
			s.hold = maxf(0.0, s.hold - dt * 3.0)
		elif s.ready and not s.told:
			s.hold += dt
			if s.hold >= WAIT:
				_ring_up(w, s, who)


static func _ring_up(w, s: Stock, p) -> void:
	var show = G.show
	var at: Vector2 = p.pos + Vector2(0, -80)
	var no := ""
	match s.what:
		"cover": no = "ALREADY INSURED!" if p.insurance >= 3 else ""
		"star": no = "POCKETS FULL!" if p.showstoppers >= 3 else ""
		"cola": no = "YOU'RE FINE!" if p.strikes == 0 else ""
	var cost := price(s)
	if no == "" and show.clout < cost:
		no = "CAN'T AFFORD IT!"
		show.say("broke", 1)
		G.hud.gags.tag(p, "broke", 2)
	if no != "":
		s.told = true
		s.hold = 0.0
		G.fx.say(at, no, 34, G.RED, 1.2)
		Sfx.play("buzzer", -8)
		return
	show.clout -= cost
	show.spent += cost
	show.bought += 1
	s.sold = true
	s.paid = cost
	Sfx.play("prize", -2)
	Sfx.play("ding", -4)
	G.fx.confetti(s.pos, 30, 480)
	G.fx.say(at, "-" + G.commas(cost), 34, G.RED, 1.4)
	var got: String = s.what
	if got == "bag":
		got = ["life", "gun", "gun", "cover", "star", "tat", "tat"].pick_random()
		G.fx.say(at + Vector2(0, -44), {"life": "AN EXTRA LIFE!", "gun": "A GUN!", "cover": "INSURANCE!", "star": "AN ENCORE!", "tat": "ANOTHER BAG!"}[got], 34, G.GOLD, 1.6)
	match got:
		"gun":
			var g: int = s.id if s.what == "gun" else randi_range(1, p.WEAPONS.size() - 1)
			p.give(g)
			p.ammo = p.WEAPONS[g].ammo * 2.0  # second-hand, but he throws in the box
			G.fx.ring(p.pos, 90, p.WEAPONS[g].col)
		"life": p.lives += 1
		"cover": p.insurance = mini(3, p.insurance + 2)
		"star": p.showstoppers = mini(3, p.showstoppers + 1)
		"cola": p.strikes = 0
		"tat":
			show.tat += 1
			G.hud.gags.tag(p, "tat", 2)
	show.unsay("shop")
	show.unsay("exit")
	show.say("tat" if got == "tat" else "bought", 2)


## Chalk on the floor under each thing, filling up while you make your mind up.
static func marks(p, s: Stock, t: float) -> void:
	p.at(s.pos + Vector2(0, 22), 0.0, Vector2(1.0, G.stage.SQ))
	var c := Color(0.95, 0.82, 0.4) if G.show.clout >= price(s) else Color(0.75, 0.2, 0.14)
	p.circ(Vector2.ZERO, REACH, Color(0, 0, 0, 0.35))
	for i in 12:
		var a := i * TAU / 12.0 + t * 0.4
		p.ring(Vector2.ZERO, REACH, 6.0, Color(c, 0.85), a, a + 0.3)
	if s.hold > 0.0:
		p.ring(Vector2.ZERO, REACH - 14.0, 14.0, G.PAPER, -PI * 0.5, -PI * 0.5 + TAU * minf(1.0, s.hold / WAIT))
