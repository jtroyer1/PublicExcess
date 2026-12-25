extends RefCounted
## The running order.

const E = preload("res://scripts/enemy.gd")

const ACTS := [
	{"name": "THE LIVING DEATH ROOM", "ca": Color(0.8, 0.52, 0.18), "paint": Color(0.42, 0.13, 0.27), "theme": 0},
	{"name": "STORM STUDIO 7", "ca": Color(0.45, 0.62, 0.45), "paint": Color(0.10, 0.31, 0.33), "theme": 1},
	{"name": "THE PENTHOUSE (CONDEMNED)", "ca": Color(0.74, 0.36, 0.26), "paint": Color(0.27, 0.13, 0.35), "theme": 2},
]

# pool entries: [kind, weight]
const LIST := [
	{"act": 0, "name": "MEET & GREET & FLEE", "call": "Round one! Meet and greet! And flee!", "tag": "Sign autographs. With bullets.", "half": Vector2(1520, 744), "corner": 180.0, "tvs": 4, "total": 210, "cap": 60, "pace": 1.25, "pool": [[E.FAN, 10], [E.CAN, 2]]},
	{"act": 0, "name": "CANNED GOODS", "call": "Round two! Canned goods! Canned laughter! Canned people!", "tag": "The laughter is fresh. The cans are not.", "half": Vector2(1600, 660), "corner": 640.0, "tvs": 6, "total": 310, "cap": 76, "pace": 1.1, "pool": [[E.FAN, 7], [E.CAN, 6], [E.BUZZ, 3]]},
	{"act": 0, "name": "RED CARPET RAMPAGE", "call": "Round three! It's a red carpet rampage! It was beige this morning!", "tag": "Who are you wearing? Is it him?", "half": Vector2(1560, 744), "corner": 120.0, "tvs": 5, "total": 390, "cap": 93, "pace": 1.05, "pool": [[E.FAN, 8], [E.PAP, 4], [E.BUZZ, 4], [E.SOFA, 1]]},
	{"act": 0, "name": "RERUN MARATHON", "call": "Round four! Rerun marathon! You will see these faces again!", "tag": "Haven't we killed you before?", "half": Vector2(1400, 744), "corner": 400.0, "tvs": 7, "total": 450, "cap": 109, "pace": 1.0, "pool": [[E.RERUN, 6], [E.FAN, 6], [E.CAN, 4], [E.BUZZ, 3], [E.SOFA, 1]]},
	{"act": 0, "name": "THE COUCH POTENTATE", "call": "Undefeated since nineteen eighty-seven! Weighing in at one entire sofa! The Couch! Potentate!", "tag": "Undefeated since 1987. Unmoved since 1986.", "half": Vector2(1600, 750), "corner": 240.0, "tvs": 4, "boss": "potentate", "cap": 30, "pool": [[E.FAN, 8], [E.CAN, 2], [E.BUZZ, 2]]},

	{"act": 1, "name": "PARTLY DEADLY", "call": "Round six! Tonight's forecast: partly deadly!", "tag": "100% chance of you.", "half": Vector2(1560, 744), "corner": 740.0, "tvs": 5, "total": 450, "cap": 101, "pace": 1.0, "pool": [[E.BALLOON, 3], [E.FAN, 8], [E.BUZZ, 4], [E.POPUP, 2]]},
	{"act": 1, "name": "CARD SHARKS AFTER DARK", "call": "Round seven! Card sharks, after dark! The house always bites!", "tag": "The house always bites.", "half": Vector2(1600, 744), "corner": 160.0, "tvs": 5, "total": 450, "cap": 101, "pace": 1.0, "pool": [[E.SHARK, 4], [E.CAN, 6], [E.PAP, 3], [E.GUST, 1], [E.FAN, 5]]},
	{"act": 1, "name": "POP-UP SHOP OF HORRORS", "call": "Round eight! The pop-up shop of horrors! Do not click anything!", "tag": "Do you accept cookies? They don't.", "half": Vector2(1440, 700), "corner": 320.0, "tvs": 8, "total": 480, "cap": 109, "pace": 0.95, "pool": [[E.POPUP, 5], [E.BUZZ, 5], [E.MIME, 3], [E.RERUN, 4], [E.POPLET, 4]]},
	{"act": 1, "name": "THE PERFECT SWARM", "call": "Round nine! The perfect swarm! Evacuate! Not you!", "tag": "Evacuate. Not you.", "half": Vector2(1600, 750), "corner": 480.0, "tvs": 6, "total": 570, "cap": 133, "pace": 0.8, "pool": [[E.FAN, 9], [E.CAN, 5], [E.BUZZ, 5], [E.BALLOON, 2], [E.GUST, 2], [E.SHARK, 2], [E.SOFA, 1]]},
	{"act": 1, "name": "DOPPLER, LORD OF WEATHER", "call": "He stole a parade float and he never gave it back! Doppler! Lord of weather!", "tag": "The parade float they never returned.", "half": Vector2(1600, 750), "corner": 748.0, "tvs": 4, "boss": "doppler", "cap": 30, "pool": [[E.BALLOON, 2], [E.FAN, 6], [E.CAN, 3]]},

	{"act": 2, "name": "INTERN ORIENTATION", "call": "Round eleven! Intern orientation! They are unpaid, and they are furious!", "tag": "Unpaid. Unarmed. Uncountable.", "half": Vector2(1580, 744), "corner": 100.0, "tvs": 5, "total": 520, "cap": 126, "pace": 0.85, "pool": [[E.INTERN, 7], [E.FAN, 8], [E.EAGLE, 3], [E.BUZZ, 3]]},
	{"act": 2, "name": "STUNT CASTING", "call": "Round twelve! Stunt casting! Any resemblance is contractual!", "tag": "Any resemblance is contractual.", "half": Vector2(1480, 744), "corner": 600.0, "tvs": 6, "total": 500, "cap": 110, "pace": 0.85, "pool": [[E.DOUBLE, 2], [E.BOOMOP, 2], [E.BUZZ, 5], [E.MIME, 3], [E.FAN, 8]]},
	{"act": 2, "name": "HOSTILE TAKEOVER", "call": "Round thirteen! It's a hostile takeover! Please hold for the next available bullet!", "tag": "Please hold for the next available bullet.", "half": Vector2(1600, 750), "corner": 260.0, "tvs": 8, "total": 670, "cap": 140, "pace": 0.7, "pool": [[E.EAGLE, 3], [E.SOFA, 2], [E.SHARK, 2], [E.INTERN, 5], [E.POPUP, 3], [E.FAN, 9], [E.RERUN, 3], [E.BUZZ, 4]]},
	{"act": 2, "name": "THE BOARD OF DIRECTORS", "call": "They cut the budget! They cut the crew! Now cut them! The Board! Of! Directors!", "tag": "They cut everything except themselves.", "half": Vector2(1600, 750), "corner": 180.0, "tvs": 4, "boss": "board", "cap": 30, "pool": [[E.INTERN, 6], [E.EAGLE, 2], [E.FAN, 4]]},
	{"act": 2, "name": "DAZZ RAZZMATAZZ", "call": "And now! Your host! Your judge! Your executioner! Meeee! Dazz! Razzmatazz!", "tag": "He also does the lighting.", "half": Vector2(1600, 750), "corner": 748.0, "tvs": 0, "boss": "dazz", "cap": 32, "theme": 3, "pool": [[E.FAN, 6], [E.BUZZ, 4], [E.RERUN, 2], [E.DOUBLE, 1]]},
]

# Where a room is set. Whatever was left standing in the warehouse. Rules are read by world.gd, player.gd and show.gd.
const SETTINGS := {
	"arcade": {"name": "THE ARCADE", "rule": "free play: more weapons", "theme": 0, "paint": Color(0.42, 0.13, 0.27), "light": Color(0.84, 0.95, 0.88), "guns": 2.0, "pool": [[E.POPUP, 1]], "call": "The arcade! Every machine is broken! So is everyone in it!"},
	"kitchen": {"name": "THE COOKING SHOW", "rule": "greasy floor, angry cans", "theme": 4, "paint": Color(0.62, 0.50, 0.20), "light": Color(1.0, 0.95, 0.82), "grip": 4.0, "pool": [[E.CAN, 4]], "call": "The cooking show kitchen! The chef quit! The food did not!"},
	"disco": {"name": "DISCO INFIRMARY", "rule": "the clock runs fast", "theme": 5, "paint": Color(0.36, 0.14, 0.42), "light": Color(0.80, 0.72, 1.0), "clock": 1.6, "pool": [[E.PAP, 2]], "call": "The disco! I met two of my wives here! They left together!"},
	"beach": {"name": "SPRING BREAK SPECIAL", "rule": "prizes wash ashore", "theme": 6, "paint": Color(0.14, 0.42, 0.50), "light": Color(1.0, 0.92, 0.74), "prizes": 3.0, "pool": [[E.SHARK, 1]], "call": "It's the beach! That is not sand! Do not ask!"},
	"carpark": {"name": "CAR PARK, LEVEL B", "rule": "twice as much explodes", "theme": 7, "paint": Color(0.58, 0.44, 0.08), "light": Color(0.80, 0.98, 0.80), "sets": 2.0, "pool": [[E.BUZZ, 2]], "call": "The car park! This is where I live! Mind the van!"},
	"storm": {"name": "THE WEATHER SET", "rule": "strong winds", "theme": 1, "paint": Color(0.10, 0.31, 0.33), "light": Color(0.80, 0.92, 0.98), "breeze": 950.0, "pool": [[E.BALLOON, 1]], "call": "The weather set! It rains in here! It's not supposed to!"},
	"ice": {"name": "CELEBRITIES ON ICE", "rule": "no brakes", "theme": 8, "paint": Color(0.30, 0.44, 0.58), "light": Color(0.80, 0.92, 1.0), "grip": 1.9, "pool": [[E.DOUBLE, 1]], "call": "Celebrities on ice! No celebrities! Very little ice!"},
	"moon": {"name": "THE MOON LANDING", "rule": "everything flies further", "theme": 9, "paint": Color(0.42, 0.42, 0.46), "light": Color(0.92, 0.94, 1.0), "kick": 2.6, "pool": [[E.EAGLE, 1]], "call": "The moon! The real one! I was the second take!"},
	"graveyard": {"name": "THE SOAP OPERA FINALE", "rule": "dim, and nobody stays dead", "theme": 10, "paint": Color(0.20, 0.23, 0.20), "light": Color(0.62, 0.78, 0.92), "level": 0.62, "pool": [[E.RERUN, 6]], "call": "The graveyard set! My career is third from the left!"},
	"penthouse": {"name": "THE PENTHOUSE", "rule": "room service: more power-ups", "theme": 2, "paint": Color(0.27, 0.13, 0.35), "light": Color(1.0, 0.90, 0.74), "powers": 2.2, "pool": [[E.INTERN, 2]], "call": "The penthouse! It's on the ground floor! We ran out of stairs!"},
}
# which sets each act can use; the first is where it opens
const TOUR := [["arcade", "kitchen", "disco", "beach", "carpark"], ["storm", "ice", "moon", "beach", "graveyard"], ["penthouse", "graveyard", "disco", "ice", "kitchen", "moon", "carpark"]]


## An act is a map five rooms long: way in on the left, boss at the far side. map.cols[column][row] is a node or null.
static func make_map(group: int) -> Dictionary:
	var tour: Array = TOUR[group] if group < TOUR.size() else SETTINGS.keys()
	var cols: Array = []
	for c in 5:
		var rows: Array = [null, null, null]
		var isb: bool = get_room(group * 5 + c).has("boss")
		if c == 0 or isb:
			rows[1] = {"set": tour[0], "mystery": false, "boss": isb}
		else:
			var q := randi() % 3
			for go in 80:  # shuffle until no door leads to more of the same
				var bag: Array = tour.duplicate()
				bag.shuffle()
				var same := false
				for r in 3:
					rows[r] = {"set": bag[r], "mystery": r == q, "boss": false}
					for r2 in 3:
						var was = cols[c - 1][r2]
						same = same or (absi(r - r2) < 2 and was != null and was.set == bag[r])
				if not same:
					break
		cols.append(rows)
	return {"group": group, "cols": cols, "at": Vector2i(0, 1), "path": [Vector2i(0, 1)]}


const GROUP := {
	E.FAN: [6, 12], E.CAN: [3, 6], E.PAP: [2, 3], E.POPUP: [2, 3], E.POPLET: [4, 7], E.SOFA: [1, 2], E.RERUN: [3, 5],
	E.BUZZ: [3, 6], E.SHARK: [1, 3], E.DOUBLE: [1, 2], E.MIME: [2, 3], E.BALLOON: [2, 3], E.EAGLE: [2, 4], E.BOOMOP: [1, 2],
	E.PINATA: [1, 1], E.GUST: [1, 2], E.INTERN: [4, 7],
}

# the Wheel of Oh No
const TWISTS := [
	{"id": "none", "name": "NOTHING?!", "call": "Nothing! Absolutely nothing! We ran out of ideas!", "desc": "We ran out of ideas. Carry on."},
	{"id": "double", "name": "DOUBLE TROUBLE", "call": "Double trouble! Twice the bodies! Twice the clout!", "desc": "Twice the baddies, twice the clout."},
	{"id": "bighead", "name": "BIG HEAD NIGHT", "call": "It's big head night! Enormous heads! Enormous targets!", "desc": "Enormous baddies. Enormous targets."},
	{"id": "butter", "name": "BUTTERED FLOOR", "call": "Buttered floor! Slip! Slide! Perish!", "desc": "Slip, slide, perish."},
	{"id": "dark", "name": "UNPAID ELECTRIC BILL", "call": "Nobody paid the electric bill! Bring your own torch!", "desc": "Bring your own torch."},
	{"id": "boom", "name": "EVERYTHING EXPLODES", "call": "Everything! Explodes! Everything!", "desc": "Everything. Explodes."},
	{"id": "happy", "name": "HAPPY HOUR", "call": "Happy hour! The weapons are on the house!", "desc": "Weapons are on the house."},
	{"id": "piano", "name": "PIANO WEATHER", "call": "Piano weather! Look up! Then don't!", "desc": "Look up. Then don't."},
	{"id": "tiny", "name": "TINY TERRORS", "call": "Tiny terrors! They're small! They're fast! They're furious about it!", "desc": "Small. Fast. Furious about it."},
	{"id": "jackpot", "name": "JACKPOT!", "call": "Jackpot! Jackpot! It's raining prizes!", "desc": "It is raining prizes. Hydrate."},
]


static func get_room(i: int) -> Dictionary:
	if i < LIST.size():
		return LIST[i]
	# Syndication: endless reruns, harder every time
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(i * 7919)
	var n := i - LIST.size()
	if n % 5 == 4:
		var bosses := [4, 9, 13, 14]
		return LIST[bosses[int(n / 5.0) % 4]]
	var d: Dictionary = LIST[[2, 3, 5, 6, 7, 8, 10, 11, 12][rng.randi() % 9]].duplicate(true)
	d.act = rng.randi() % 3
	d.name = "SYNDICATION #%d" % (n + 1)
	d.erase("call")
	d.tag = "Same show. Cheaper lawyers."
	d.total = int(d.total * (1.0 + n * 0.08))
	d.cap = mini(150, int(d.cap * 1.1) + n * 2)
	d.pace = maxf(0.4, d.pace * 0.85 - n * 0.01)
	for k in 3:
		d.pool.append([rng.randi() % 17, 3])
	d.pool = d.pool.filter(func(x): return x[0] != E.PINATA)
	return d
