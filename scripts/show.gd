extends Node
## The television part: host, ratings clock, challenges, prizes and live chat.

const E = preload("res://scripts/enemy.gd")
const PRIZES := [
	["A SPEEDBOAT (LAKE SOLD SEPARATELY)", 9000], ["A SPORTS CAR WITH ONE CAREFUL GHOST", 12000], ["AN EMOTIONAL SUPPORT DUCK", 4500],
	["A TROPHY FOR WINNING THIS TROPHY", 3000], ["A GEM OF QUESTIONABLE PROVENANCE", 8000], ["A SOLID GOLD TOILET, LIGHTLY USED", 11000],
	["A LLAMA NAMED GERALD", 6500], ["A MYSTERY BOX (IT'S HUMMING)", 5000],
]
const LINES := {
	"title": ["Good evening. It is nearly Overkill O'Clock. Please ignore the smell.", "Live from the warehouse. The one with the police tape. We took the tape down."],
	"start": ["Contestants, you signed the waiver. It was on the back of a takeaway menu.", "Three strikes and you're out. The door is behind the filing cabinet.", "Remember, the prizes are real. The set is not. Do not lean on the set."],
	"kill": ["Ooh. His mother is in tonight.", "That's coming out of the deposit.", "We had one mop. It was him.", "He was only here for the free sandwich.", "Cleanup on, well, everywhere.", "He'd worked here nine years. Nobody knew his name.", "Lovely. Horrible. Lovely.", "That was the caterer."],
	"multi": ["The cleaner has left. Not just the room.", "We are going to need more extras. And more bin bags.", "I'm told that's a record. I'm told not to say what for.", "Front row, that's why we gave you the ponchos."],
	"strike": ["Strike. We have a first aid tin. It has biscuits in it.", "Ooh. Walk it off. Or crawl. Crawling's fine.", "Medic? No? No. We let the medic go.", "That's a strike. Mind the carpet, it's rented."],
	"death": ["And they're all over the set tonight.", "We'd show that again, but the tape machine's broken.", "Send in the understudy. The other understudy.", "They died doing what they signed for."],
	"overkill": ["That's twelve. It's Overkill O'Clock. Somebody kill the lights.", "The clock has struck. Fire regulations no longer apply."],
	"weapon": ["Careful with that. It's borrowed.", "The props department would like it noted that they advised against this."],
	"prize": ["You've won that. You'll have to carry it yourself.", "What a prize. The sticker says four ninety-nine. Ignore the sticker.", "Congratulations. Please don't ask whose it was."],
	"clear": ["That's the room. Somebody get the lights. Somebody get the hose.", "And that's a wrap. And that's a body bag. We buy them in bulk.", "Well done. Mind the wet bit. All the wet bits."],
	"low": ["We're losing them. Quick, hurt something.", "Viewers are switching to the fishing."],
	"wheel": ["It's the Wheel of Oh No. My brother-in-law made it. Shoot it to stop it.", "Round it goes. It isn't balanced. Shoot the wheel, please."],
	"boss": ["Sweeps week. We've spent the entire budget on this next one.", "Our next guest needs no introduction. He needs a ramp."],
	"dazz": ["Fine. I'll do it myself. I do everything else round here."],
	"dazz2": ["Overtime. I'm not being paid for this. Nobody is."],
	"part": ["That came right off. That was load bearing."],
	"wind": ["That's the industrial fan. We could not afford weather."],
	"challenge": ["Bonus challenge. There's a voucher in it.", "Word from the sponsor. He'd like to see something."],
	"chwin": ["Challenge complete. I now have to find you a prize.", "They did it. Applause. The sign's on, people. Applause."],
	"chlose": ["Challenge failed. Good. We didn't have the prize.", "Oh dear. Oh well."],
	"special": ["Now that cost money.", "The insurance people have stopped answering the phone."],
	"continue": ["Leaving so soon? There's another one of you in the van."],
	"over": ["That's all we have time for. And all we have contestants for.", "Goodnight. Please leave by the hole in the wall."],
	"win": ["You've beaten the host, the house and the health inspector. The show is yours. So is the debt."],
	"ad": ["We'll be back after these. They paid in cash."],
	"pinata": ["That's a loose piñata. It has my car keys in it."],
}
const NAMES := ["xX_popcorn_Xx", "gran_of_doom", "bleachers_bob", "LaserTina", "dave_unit9", "notarobot_4", "mildly_haunted", "couchgoblin", "SnackLord", "ad_break_enjoyer", "kevin?", "judge_mental", "MoistCritter", "stage_mum_99", "voidwatcher"]
const CHAT := {
	"idle": ["first", "is this a rerun", "my dad is an extra in this one", "who is paying for this", "is the picture meant to be brown", "mods ban the shark", "i used to buy sofas there", "do they get dental", "that llama deserves better", "hi mum", "this used to be a cooking show"],
	"kill": ["LMAOOO", "he had plans tonight", "SPLASH ZONE", "clip it clip it", "rip that guy specifically", "10/10 splat", "physics teacher in shambles", "i am eating soup why did i look"],
	"hurt": ["F", "skill issue", "OOF", "walk it off champ", "my gran dodges better and she's a ghost", "that looked expensive"],
	"over": ["OVERKILL OVERKILL OVERKILL", "IT'S TIME", "AAAAAAAAA", "THE CLOCK THE CLOCK", "goodbye eardrums"],
}

var clock := 0.0            # 0..12; at twelve, all hell
var overkill := 0.0
var clout := 0
var shown_clout := 0.0
var prizes: Array = []
var caption := ""
var cap_t := 0.0
var cap_dur := 0.0
var cap_pri := 0
var chat: Array = []
var challenge := {}
var ch_cd := 14.0
var combo := 0
var combo_t := 0.0
var best_combo := 0
var kills := 0
var strikes_taken := 0
var next_life := 120000
var excitement := 0.0
var _voice := ""
var _quip := 5.0
var _chat_t := 0.0
var _low := 0.0


func _ready() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var v := DisplayServer.tts_get_voices_for_language("en")
		if v.size() > 0:
			_voice = v[0]


func reset() -> void:
	clock = 0.0
	overkill = 0.0
	clout = 0
	shown_clout = 0
	prizes.clear()
	kills = 0
	combo = 0
	best_combo = 0
	strikes_taken = 0
	next_life = 120000
	challenge = {}
	ch_cd = 14.0


func mult() -> int:
	if overkill > 0.0:
		return 10
	return 1 + int(clock / 3.0)


## Host line. pri 0 chatter, 1 normal, 2 important, 3 shut up and listen.
func say(key: String, pri := 1) -> void:
	if cap_t > 0.0 and pri <= cap_pri and pri < 3:
		return
	raw_say(LINES[key].pick_random() if LINES.has(key) else key, pri)


func raw_say(s: String, pri := 1) -> void:
	caption = s
	cap_dur = 1.3 + s.length() * 0.058
	cap_t = cap_dur
	cap_pri = pri
	if G.settings.voice and _voice != "":
		DisplayServer.tts_stop()
		DisplayServer.tts_speak(s, _voice, 0 if G.args.has("mute") else int(75 * G.settings.sfx), 0.85, 1.12)
		Sfx.duck(cap_dur * 0.8)


func hush() -> void:
	if _voice != "":
		DisplayServer.tts_stop()


func chatter(kind: String, n := 1) -> void:
	for i in n:
		chat.append([NAMES.pick_random(), CHAT[kind].pick_random(), G.party(randi()), 0.0])
	while chat.size() > 5:
		chat.pop_front()


func update(dt: float) -> void:
	cap_t = maxf(0.0, cap_t - dt)
	shown_clout = lerpf(shown_clout, clout, G.damp(9.0, dt))
	if absf(shown_clout - clout) < 2.0:
		shown_clout = clout
	excitement = maxf(0.0, excitement - dt * 0.6)
	_quip -= dt
	for c in chat:
		c[3] += dt
	_chat_t -= dt
	if _chat_t <= 0.0:
		_chat_t = randf_range(1.2, 3.2)
		chatter("over" if overkill > 0.0 else ("kill" if combo > 8 else "idle"))
	if combo_t > 0.0:
		combo_t -= dt
		if combo_t <= 0.0:
			if combo >= 25:
				G.fx.say(G.CENTER + Vector2(0, -120), "%d CHAIN!" % combo, 60, G.PINK, 1.2)
				clout += combo * 100
				Sfx.play("applause", -5)
				if _quip < 2.0:
					say("multi")
			best_combo = maxi(best_combo, combo)
			combo = 0
	Sfx.heat = clampf(clock / 9.0, 0.0, 1.0) if overkill <= 0.0 else 1.0


## Only while a room is live.
func play_update(dt: float) -> void:
	var w = G.world
	if overkill > 0.0:
		var before := int(overkill)
		overkill -= dt
		if int(overkill) != before:
			Sfx.play("tick", 0, 0.8)
		if randf() < dt * 20.0:
			G.fx.confetti(Vector2(randf_range(150, 1770), 200), 2, 200, 3.0)
		if overkill <= 0.0:
			overkill = 0.0
			clock = 3.0
			Sfx.play("sad", -12, 1.4)
	else:
		clock = maxf(0.0, clock - dt * (0.05 + clock * 0.012))
		if clock < 0.4 and kills > 30:
			_low += dt
			if _low > 9.0:
				_low = 0.0
				say("low")
				Sfx.play("boo", -7)
		else:
			_low = 0.0
	if clout >= next_life:
		next_life = int(next_life * 2.6)
		for p in w.players:
			if p.state == 2:
				p.state = 1
				p.lives = 1
				p.respawn = 0.5
			else:
				p.lives += 1
		G.hud.banner("CONTRACT EXTENDED!", "Extra life. Read the small print.", G.LIME)
		Sfx.play("fanfare", -2)
	_challenges(dt)


func on_kill(e) -> void:
	kills += 1
	combo += 1
	combo_t = 1.1
	excitement = minf(1.0, excitement + 0.05)
	if overkill <= 0.0:
		clock += 9.0 / float(G.world.room.get("total", 70)) * (0.7 + minf(1.5, e.pts * 0.002))
		if clock >= 12.0:
			_strike_twelve()
	if randf() < 0.07:
		chatter("kill")
	if _quip <= 0.0 and randf() < 0.12:
		_quip = randf_range(8, 14)
		say("kill", 0)
		if randf() < 0.4:
			Sfx.play("laugh", -9)
	if challenge.get("id", "") == "speed":
		challenge.n += 1


func _strike_twelve() -> void:
	clock = 12.0
	overkill = 10.0
	excitement = 1.0
	G.fx.freeze = 0.25
	G.fx.flash(G.GOLD, 0.8)
	G.fx.wave(G.CENTER, 80, 1700, 0.9)
	G.fx.shake(0.8)
	Sfx.play("bell", 2)
	Sfx.play("siren", -8)
	Sfx.play("cheer", -2)
	say("overkill", 3)
	G.hud.banner("IT'S OVERKILL O'CLOCK!", "x10 CLOUT  ·  INFINITE AMMO  ·  EVERYBODY EXPLODES", G.GOLD, 1.7, true)
	chatter("over", 5)
	for i in 10:
		G.fx.confetti(G.world.edge_point(i * TAU / 10.0), 24, 800, 3.0)


func on_strike(p, _by) -> void:
	strikes_taken += 1
	if overkill <= 0.0:
		clock = maxf(0.0, clock - 2.5)
	G.hud.strike(p)
	Sfx.play("buzzer", -8, 1.3)
	Sfx.play("gasp", -6)
	chatter("hurt", 2)
	if p.strikes < 3:
		say("strike")
	if challenge.get("id", "") == "nohit":
		_ch_end(false)


func on_death(_p) -> void:
	say("death", 2)
	Sfx.play("boo", -8)
	chatter("hurt", 3)


func on_showstopper(i: int) -> void:
	excitement = 1.0
	G.hud.banner(["CONCERTO IN SPLAT MINOR", "GLOSS BOSS STAMPEDE", "THE GRAND FINALE"][i], "SHOWSTOPPER!", G.PINK)
	say("special", 2)


func on_pick(k, p) -> void:
	var at: Vector2 = p.pos + Vector2(0, -56)
	match k.kind:
		0:
			clout += 100 * mult()
			Sfx.play("star", -8)
		1:
			var pr: Array = PRIZES[k.id]
			var v: int = pr[1] * maxi(1, mult() / 2)
			clout += v
			prizes.append(k.id)
			G.fx.say(at, pr[0], 25, G.hot(G.GOLD, 1.3), 1.7)
			G.fx.say(at + Vector2(0, 28), "+" + G.commas(v), 30, G.LIME, 1.4)
			G.fx.confetti(p.pos, 18, 420)
			Sfx.play("prize", -5)
			excitement = minf(1.0, excitement + 0.3)
			if randf() < 0.25:
				say("prize", 0)
		2:
			p.give(k.id)
			var W: Dictionary = p.WEAPONS[k.id]
			G.fx.say(at, W.name + "!", 38, G.hot(W.col, 1.4), 1.3)
			G.fx.ring(p.pos, 90, W.col)
			Sfx.play("weapon", -4)
			if cap_pri < 2 or cap_t <= 0.0:
				raw_say(W.yell, 1)
		3:
			_power(k.id, p, at)
		4:
			Sfx.play("weapon", -6, 1.4)
			G.fx.say(at, "SLURP!", 26, G.LIME)
			if challenge.get("id", "") == "cola":
				challenge.n += 1


func _power(id: int, p, at: Vector2) -> void:
	var names: Array = G.world.Props.POWERS
	G.fx.say(at, names[id] + "!", 34, G.hot(G.world.Props.PCOL[id], 1.4), 1.2)
	G.fx.ring(p.pos, 120, G.world.Props.PCOL[id])
	Sfx.play("weapon", -3, 1.25)
	match id:
		0: p.skates = 11.0
		1: p.insurance = mini(3, p.insurance + 2)
		2: p.doubles = 15.0
		3: p.lives += 1
		4: p.showstoppers = mini(3, p.showstoppers + 1)
		5: G.world.slowmo = 6.0


func pinata_gone() -> void:
	if challenge.get("id", "") == "pinata":
		_ch_end(false)


func pinata_popped() -> void:
	Sfx.play("cheer", -3)
	if challenge.get("id", "") == "pinata":
		_ch_end(true)


# ---------------------------------------------------------------- bonus challenges

func _challenges(dt: float) -> void:
	var w = G.world
	if challenge.is_empty():
		ch_cd -= dt
		if ch_cd <= 0.0 and w.spawning and (w.room.has("boss") or w.left > 25):
			_ch_start(["speed", "spot", "nohit", "pinata", "cola"][randi() % 5] if not w.room.has("boss") else ["nohit", "spot", "cola"][randi() % 3])
		return
	challenge.t -= dt
	if challenge.id == "spot":
		var a: float = challenge.t * 0.7 + challenge.sd
		challenge.pos = G.CENTER + Vector2(cos(a) * w.half.x * 0.55, sin(a * 1.7) * w.half.y * 0.5)
		for p in w.players:
			if p.alive() and p.pos.distance_to(challenge.pos) < 120.0:
				challenge.n += dt
				break
	if challenge.n >= challenge.goal and challenge.id != "nohit":
		_ch_end(true)
	elif challenge.t <= 0.0:
		_ch_end(challenge.id == "nohit")


func _ch_start(id: String) -> void:
	var w = G.world
	match id:
		"speed":
			var g := 28 + mini(30, w.room.get("cap", 30) / 3)
			challenge = {"id": id, "name": "SPEED ROUND", "desc": "Splat %d baddies!" % g, "t": 12.0, "n": 0.0, "goal": float(g)}
		"spot":
			challenge = {"id": id, "name": "SPOTLIGHT HOG", "desc": "Stay in the spotlight!", "t": 16.0, "n": 0.0, "goal": 7.0, "pos": G.CENTER, "sd": randf() * 6.0}
		"nohit":
			challenge = {"id": id, "name": "DON'T TOUCH THE TALENT", "desc": "No strikes!", "t": 14.0, "n": 0.0, "goal": 1.0}
		"pinata":
			challenge = {"id": id, "name": "PIÑATA PANIC", "desc": "Pop it before it flees!", "t": 16.0, "n": 0.0, "goal": 1.0}
			w.spawn(E.PINATA, w.random_spot(120, 300), 2)
			say("pinata", 2)
		"cola":
			challenge = {"id": id, "name": "PRODUCT PLACEMENT", "desc": "Drink 6 Grub Colas!", "t": 14.0, "n": 0.0, "goal": 6.0}
			for i in 9:
				w.drop(4, 0, w.random_spot(60, 100), 20)
				w.picks[-1].life = 14.0
	challenge.max = challenge.t
	challenge.age = 0.0
	Sfx.play("ding", -3)
	Sfx.play("roll", -9)
	if id != "pinata":
		say("challenge", 2)


func _ch_end(win: bool) -> void:
	var nm: String = challenge.name
	challenge = {}
	ch_cd = randf_range(15, 24)
	G.world.picks = G.world.picks.filter(func(k): return k.kind != 4)
	if win:
		clout += 7500 * mult()
		excitement = 1.0
		G.hud.banner("CHALLENGE COMPLETE!", nm + "  ·  +" + G.commas(7500 * mult()), G.LIME)
		Sfx.play("fanfare")
		Sfx.play("applause", -3)
		say("chwin", 2)
		var w = G.world
		w.toss_pick(2, randi_range(1, 10))
		w.toss_pick(3, w._pick_power())
		for i in 4:
			w.toss_pick(1, randi() % 8)
		if overkill <= 0.0:
			clock = minf(11.9, clock + 2.0)
	else:
		G.hud.banner("CHALLENGE FAILED", "The audience is disappointed, and armed with tomatoes.", G.RED)
		Sfx.play("sad", -3)
		say("chlose", 2)
		for i in 9:
			G.world.later(0.3 + i * 0.12, func():
				var q: Vector2 = G.world.random_spot(40)
				G.fx.gibs(q, 10, G.RED, Vector2.ZERO, 300)
				G.fx.stamp(1, q, 34, G.RED)
				Sfx.play("splat", -10, 1.2))
