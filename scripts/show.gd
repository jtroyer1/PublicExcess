extends Node
## The television part: host, ratings clock, challenges, prizes and live chat.

const E = preload("res://scripts/enemy.gd")
const PRIZES := [
	["A SPEEDBOAT (LAKE SOLD SEPARATELY)", 9000], ["A SPORTS CAR WITH ONE CAREFUL GHOST", 12000], ["AN EMOTIONAL SUPPORT DUCK", 4500],
	["A TROPHY FOR WINNING THIS TROPHY", 3000], ["A GEM OF QUESTIONABLE PROVENANCE", 8000], ["A SOLID GOLD TOILET, LIGHTLY USED", 11000],
	["A LLAMA NAMED GERALD", 6500], ["A MYSTERY BOX (IT'S HUMMING)", 5000],
]
# Every line here, every weapon "yell", every twist and round "call" has a recording in voice/, named by the
# hash of its text. Change a line and it needs recording again: see voice/README.md.
const LINES := {
	"title": ["I'm Dazz Razzmatazz! You may remember me from absolutely nothing! Welcome to Public Excess!", "Filmed in front of a live studio audience! They cannot find the exit!", "Goooood evening, ladies, gentlemen and creditors! This! Is! Public Excess!", "Live! From a condemned furniture warehouse! It's the show they begged us not to make!", "Welcome, welcome, welcome! Big guns! Cheap prizes! No refunds!", "Put your hands together! Or whatever you've got left! It's Public Excess!", "Tonight's show is brought to you by a clerical error! Welcome to Public Excess!"],
	"start": ["I have waited thirty years for my big break! This is not it! Let's play!", "Contestants! You signed the waiver! On the back of a takeaway menu!", "Three strikes and you are out! Through the hole in the wall!", "The guns are real! The prizes are real! The set is plywood! Let's! Play!", "See that big arrow over your head? That's so the lawyers can find you!", "Follow the arrow! You are underneath it! For now!", "Rule one! Don't die! Rule two! Look, just try rule one!"],
	"kill": ["I went to drama school for this!", "My mother wanted me to be a dentist!", "And that is still the best thing on my resume!", "Ohhh! His mother is in the audience!", "And that is coming out of the deposit!", "We had one mop, ladies and gentlemen! It was him!", "He only came for the free sandwich!", "Clean-up on aisle everywhere!", "Nine years on the crew! Nobody knew his name!", "Beautiful! Horrible! Beautiful!", "Ooh! That was the caterer!", "Give him a hand, folks! He's missing one!", "He was two days from a speaking part!", "That one was a volunteer!", "Somebody tell his carpool!", "He still had my stapler!", "Best supporting corpse! Give him the trophy!", "I trained him! It shows!", "That's not in the script! There is no script!", "He said he'd die for this job! Finally! A team player!", "Don't worry, folks! He's insured! I'm kidding!"],
	"multi": ["What a massacre! What a show! What is that smell?", "Front row! That is why we gave you the ponchos!", "That's a station record! Please do not tell the station!", "More extras! We need more extras! And bigger bags!", "That was the whole night shift!", "Oh, the humanity! Oh, the overtime!", "There goes the softball team!"],
	"strike": ["Ooh, that hurt! I've had worse! I've had reviews!", "Steeee-rike! That is going to leave a mark!", "Ohhh! Right in the contestant!", "Is there a doctor in the house? No? Fantastic! Play on!", "Strike! Mind the carpet, it's rented!", "Ow! Did the arrow not help?", "That's one for the incident form! We are running out of forms!", "Rub some glitter on it! Keep going!"],
	"death": ["Oh, they died out there! I know the feeling! I used to do stand-up!", "And they are all over the stage tonight, folks!", "Send in the understudy! The other understudy!", "Down goes the contestant! What a finish! What a mess!", "They died doing what they signed for!", "Can we get a mop? Can we get a priest? Can we get a priest with a mop?", "Dead! On my show! Get in line!", "Leave the arrow! We need it for the next one!"],
	"overkill": ["It's Overkill O'Clock! Also known as the only good part!", "The clock strikes twelve! It's! Overkill! O'Clock!", "This is it! Kill the lights! Kill everything! It's Overkill O'Clock!", "It's Overkill O'Clock! Hide your grandmother! Hide my grandmother! She's in row two!"],
	"prize": ["Little money! Little prizes! Iiiii quit! Wait! I can't! I'm indentured!", "That is worth more than my salary! And my car! I live in my car!", "You've won it! You carry it!", "What a prize! Do not look at the price sticker!", "Congratulations! Do not ask whose it was!", "It's a brand new! Slightly used! Something!", "Retail value! Unknown! Resale value! Also unknown!"],
	"clear": ["Little money! Little prizes! Iiiii quit! Wait! I can't! I'm indentured!", "Magnificent! Somebody call my agent! Somebody find my agent!", "What a show! We are being watched by tens of people!", "That's the room! Somebody get the hose!", "And that's a wrap! And that's a body bag! We buy them in bulk!", "What a round! Mind the wet bit! All the wet bits!", "Is everybody dead? Wonderful! Is everybody paid? Moving on!", "And the crowd goes mild!", "Ten out of ten! From me! I can't count!"],
	"low": ["Do something exciting! My ex-wives are watching! All four of them!", "We're losing them, folks! Quick! Hurt something!", "They're switching to the fishing channel! Do something!", "I've seen livelier funerals! I've hosted livelier funerals!", "Somebody do something! I'm down to juggling!"],
	"wheel": ["The Wheel of Oh No! We stole it from a church raffle!", "It's time! For the Wheel! Of! Oh! No!", "Round and round it goes! My brother-in-law built it! Shoot the wheel!"],
	"boss": ["Our next guest gets a dressing room! I get changed in the van!", "Sweeps week, everybody! We spent the entire budget on this one!", "Our next guest needs no introduction! He needs a ramp!", "He's big! He's angry! He's my landlord!", "Please welcome a very special guest! He ate the last one!"],
	"dazz": ["You want something done right? Then you kill the contestant yourself!", "I do my own stunts! I can't afford not to!"],
	"dazz2": ["Overtime! I am not leaving this stage! And neither! Are! You!"],
	"part": ["That came right off! That was load-bearing!", "There goes a piece! We glue it back on for matinees!", "Ohhh! That was the expensive half!", "Somebody pick that up! It's a rental!", "That's not coming out of my paycheck! I don't get a paycheck!"],
	"half": ["Halfway dead! I had money on the other guy!", "He's wobbling, folks! So is the ceiling!", "He is not acting! He was never that good!", "Keep going! He took my parking space!", "Half off! Everything must go!"],
	"bossdead": ["The guest of honor has left the building! In several directions!", "Cancelled! Live on air! I have never been so jealous!", "He was our biggest star! He owed me forty dollars! He still does!", "He's gone to a better place! Literally any other place!", "Somebody tell his agent! Somebody tell him I'm available!"],
	"shop": ["Welcome to the gift shop! Nothing is a gift!", "The gift shop is open! I get four percent! Please! Buy something!", "Everything in the shop fell off a truck! I was driving the truck!", "The gift shop! Where every item has a story! And a smell!", "Shop till you drop! Most people do both!"],
	"bought": ["Sold! No refunds! No returns! No eye contact!", "Sold! To the person covered in blood!", "A sale! I can eat tonight!", "Excellent choice! I have no idea what it does!", "Sold! I'd gift wrap it, but I'm wearing the paper!", "Cha-ching! That's just me! We can't afford a register!"],
	"tat": ["You bought that? On purpose?", "Oh, what a terrible decision! Thank you!", "That was in my bathroom this morning!", "It does nothing! Like my agent!"],
	"broke": ["You can't afford it! Neither can I!", "Put it down! You break it, I have to pay for it!", "Your card was declined! It laughed!"],
	"wind": ["Hold on to your wigs! That is an industrial fan!", "It's the wind machine! Goodbye, hair! Goodbye, other hair!"],
	"challenge": ["Bonus challenge! I made it up just now! It shows!", "Bonus challenge! There's a voucher in it!", "Sudden sponsor challenge! Impress the man with the money!", "Challenge time! If you win, I have to find a prize! So don't!"],
	"chwin": ["You won! I've never won anything! Not even custody of the dog!", "They did it! I am furious! I mean, congratulations!", "Challenge complete! Applause! The sign is on, people! Applause!", "You did it! Now I have to go and find a prize!"],
	"chlose": ["You failed! Welcome to my world! It's damp!", "Ohhh, so close! Not really! Terrible!", "Challenge failed! Thank goodness! We never had the prize!", "You lost! But did you have fun? No? Same!"],
	"special": ["Spectacular! Expensive! That was my parking space!", "Now that! Is a showstopper!", "The insurance people have stopped answering the phone!", "I felt that in my fillings!", "That is going to be in the lawsuit!"],
	"continue": ["Please don't go! If you leave, I have to talk to the audience!", "Leaving so soon? We've got another one of you in the van!", "Come back! We already printed your face on the mugs!", "Don't go! It's so quiet out here! I can hear my thoughts! They're booing!"],
	"over": ["Same time tomorrow! Unless we're cancelled! Please! Somebody! Cancel us!", "That's all we have time for! And all the contestants we have!", "Goodnight, everybody! Leave by the hole in the wall!", "And remember, kids! Stay in school! Look at me!", "Goodnight! If you enjoyed the show, seek help!"],
	"win": ["You've won my job! It pays in soup! I'm free! I'm free!", "You beat the host! You beat the house! You beat the health inspector! The show! Is! Yours!", "Take the jacket! Take the microphone! Take my ex-wives! It's all yours!"],
	"ad": ["We'll be right back! Legally, we have to be!", "Don't you dare touch that dial! They paid us in cash!", "And now a word from people with money!"],
	"pinata": ["Loose piñata! Loose piñata! It has my car keys!", "There's a piñata loose in the building! He knows what he did!"],
	"exit": ["Pick a door! Any door! They're all terrible!", "Choose your exit! I can't! I'm under contract!", "Which way now? Don't ask me! I came in through a window!", "Behind one door, danger! Behind the others, also danger! It's a theme!"],
	"exitslow": ["Too slow! I've picked one for you! You're welcome!", "Time's up! I have seen glaciers choose faster!"],
	"lastdoor": ["One door left! It's the big one! It was lovely knowing you!", "Last door! Did you write a will? Put me in it!"],
	"bit": ["Give it up for our live studio audience! Eleven dollars an hour!", "Is everybody having a good time?", "Let me hear you scream!", "Are you ready for more?", "Who's your favorite host?", "Look at those smiling faces!", "Clap if you love me! Clap if you're being held here!", "One more time! With feeling!", "You've been a wonderful crowd!", "I love you people!"],
	"syndication": ["It's a rerun, folks! Just like my career!", "You thought it was over? Welcome to syndication, baby! It never ends!", "Another night! Another body count! Let's go again!", "We're back! By popular accident!"],
}
const NAMES := ["xX_popcorn_Xx", "gran_of_doom", "bleachers_bob", "LaserTina", "dave_unit9", "notarobot_4", "mildly_haunted", "couchgoblin", "SnackLord", "ad_break_enjoyer", "kevin?", "judge_mental", "MoistCritter", "stage_mum_99", "voidwatcher"]
const CHAT := {
	"idle": ["first", "is this a rerun", "my dad is an extra in this one", "who is paying for this", "is the picture meant to be brown", "mods ban the shark", "i used to buy sofas there", "do they get dental", "that llama deserves better", "hi mum", "this used to be a cooking show",
		"the arrow is my favourite character", "who holds the arrow up", "is that sofa ok", "i know that extra. he owes me a ladder", "my tv is off and i can still hear dazz", "is the duck single",
		"i applied for this and got the smell instead", "turn it up i'm vacuuming", "my cat has left the room", "taping over my wedding for this", "why is it always tuesday in there"],
	"kill": ["LMAOOO", "he had plans tonight", "SPLASH ZONE", "clip it clip it", "rip that guy specifically", "10/10 splat", "physics teacher in shambles", "i am eating soup why did i look",
		"put him back", "he had a coupon", "that was the nice one", "somebody's getting a very small coffin", "ok who had 'knees' in the sweepstake", "he'll feel that yesterday"],
	"hurt": ["F", "skill issue", "OOF", "walk it off champ", "my gran dodges better and she's a ghost", "that looked expensive",
		"the big arrow means DON'T hit that one", "have you tried not", "rub some prize on it", "that's going on the form"],
	"over": ["OVERKILL OVERKILL OVERKILL", "IT'S TIME", "AAAAAAAAA", "THE CLOCK THE CLOCK", "goodbye eardrums", "MY SOUP", "THE DUCK CAN'T LOOK"],
}

# The audience is hired by the hour. What they say back to a "bit" ("!" = the only sincere applause of the night)...
const REPLY := {
	"Give it up for our live studio audience! Eleven dollars an hour!": "Woo.",
	"Is everybody having a good time?": "Contractually.",
	"Let me hear you scream!": "That's extra.",
	"Are you ready for more?": "When do we eat?",
	"Who's your favorite host?": "Who's asking?",
	"Look at those smiling faces!": "This is just my face.",
	"Clap if you love me! Clap if you're being held here!": "!",
	"One more time! With feeling!": "Feeling costs double.",
	"You've been a wonderful crowd!": "Can we go now?",
	"I love you people!": "The agency loves you too.",
}
# ...and what they come out with on their own. Recorded by voice/make.py --crowd
const HECKLE := ["Woo.", "Yay.", "Hooray, I guess.", "Is it lunch yet?", "I was told there would be sandwiches.", "My parking runs out at nine.", "Some of it got on me.", "I'm only here for the eleven dollars.", "Is that real blood?", "Do we still get paid if we die?", "I had an audition today.", "He owes me money."]
# which cue card goes up after he has said something of each kind
const CARD := {"title": "applause", "start": "applause", "kill": "laugh", "death": "gasp", "strike": "gasp", "clear": "applause", "low": "boo", "chlose": "boo", "chwin": "applause", "over": "boo", "win": "applause", "prize": "gasp"}

const SPOT_R := 340.0       # the spotlight challenge; the lamp in studio.gd is sized from it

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
var next_life := 120000  # of everything ever earned, spent or not
var spent := 0           # in the gift shop
var bought := 0
var tat := 0             # things bought that do nothing
var shopped := false
var _half := false       # he has remarked on the boss being half dead
var excitement := 0.0
var _host: AudioStreamPlayer
var _bags := {}
var _queue: Array = []   # [line or key, priority, seconds until it is old news]
const POPDOWN := ["title", "start", "clear", "death", "boss", "win", "over", "special", "bit"]   # and anything of priority 3
var cuts := 0            # times he was interrupted; the tests expect none
var _quip := 5.0
var _gap := 0.0          # he is breathing; nothing new until this runs out
var _rest := 9.0         # since he last finished
var _said := ""          # key of the line in progress
var _bit_cd := 14.0
var _soon: Array = []    # [seconds, what to do]
var _crowd: AudioStreamPlayer
var cue := "applause"    # what the studio signs say, and for how long
var cue_t := 0.0
var heckle := {}         # {text, pos, t, dur}
var _chat_t := 0.0
var _low := 0.0


func _ready() -> void:
	_host = AudioStreamPlayer.new()
	_host.bus = "Host"
	_host.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_host)
	_crowd = AudioStreamPlayer.new()
	_crowd.bus = "Crowd"
	_crowd.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_crowd)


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
	spent = 0
	bought = 0
	tat = 0
	shopped = false
	challenge = {}
	ch_cd = 14.0


func mult() -> int:
	if overkill > 0.0:
		return 10
	return 1 + int(clock / 3.0)


## Host line. pri 0 chatter, 1 normal, 2 important, 3 must be heard. He always finishes a sentence:
## 2 and 3 wait their turn, anything less is dropped if he is busy or has only just stopped.
func say(key: String, pri := 1) -> void:
	if cap_t > 0.0 or _gap > 0.0 or (pri < 2 and _rest < 5.0):
		_enqueue(key, pri)
	else:
		_speak(key, pri)


func raw_say(s: String, pri := 1) -> void:
	say(s, pri)


func _enqueue(key: String, pri: int) -> void:
	if pri >= 2:
		_queue.append([key, pri, 18.0 if pri == 3 else 8.0])
	if pri == 3 and not _crowd.playing and cap_t <= 0.0:
		_gap = minf(_gap, 1.3)


## Forget a line that has not been said yet and no longer makes sense.
func unsay(key: String) -> void:
	_queue = _queue.filter(func(q): return q[0] != key)


func _next_line() -> void:
	if _queue.is_empty():
		return
	# the big announcements in order; otherwise whatever is most recent
	var at := _queue.size() - 1
	for i in _queue.size():
		if _queue[i][1] == 3:
			at = i
			break
	var q: Array = _queue[at]
	_queue = _queue.slice(at + 1)
	_speak(q[0], q[1])


func _speak(key: String, pri: int) -> void:
	var s := key
	if LINES.has(key):
		# work through all the material before repeating any of it
		var bag: Array = _bags.get(key, [])
		if bag.is_empty():
			bag = LINES[key].duplicate()
			bag.shuffle()
			if bag.size() > 1 and bag[-1] == caption:
				bag.push_front(bag.pop_back())
		_bags[key] = bag
		s = bag.pop_back()
	caption = s
	cap_dur = 1.3 + s.length() * 0.058
	if G.settings.host > 0.01:
		var f := G.voice_dir() + "%s.ogg" % s.md5_text().left(10)
		var v := AudioStreamOggVorbis.load_from_file(f) if FileAccess.file_exists(f) else null
		if v:
			if _host.playing:
				cuts += 1
			_host.stream = v
			_host.play()
			cap_dur = v.get_length() + 0.35
			Sfx.duck(cap_dur)
	cap_t = cap_dur
	cap_pri = pri
	_said = key
	if G.args.has("bot"):
		print("SAY %.1f for %.1f (rested %.1f) %s" % [G.hud.t, cap_dur, _rest, s])
	if pri == 3 or key in POPDOWN:
		G.hud.popdown(cap_dur)


func _process(_dt: float) -> void:
	_host.stream_paused = G.main.paused
	_crowd.stream_paused = G.main.paused


func hush() -> void:
	_queue.clear()
	_soon.clear()
	heckle = {}
	_gap = 0.0
	_crowd.stop()
	cap_t = 0.0
	_host.stop()


## He has stopped talking. The floor is open.
func _line_done() -> void:
	_rest = 0.0
	_gap = randf_range(2.8, 4.0)
	if REPLY.has(caption):
		var back: String = REPLY[caption]
		G.hud.popdown(2.4)
		if back == "!":
			_card("cheer", 0.3, -1.0)
			_gap = 3.4
		else:
			_card("applause", 0.1, -99.0)  # the card goes up. nothing happens
			_soon.append([0.9, heckled.bind(back)])
			_gap = 3.4 + back.length() * 0.05
	elif overkill <= 0.0 and randf() < 0.55:
		_card(CARD.get(_said, ["applause", "laugh"].pick_random()), 0.25, -10.0)
		if randf() < 0.45 and _queue.is_empty():
			_soon.append([1.5, heckled.bind(HECKLE.pick_random())])
			_gap += 2.0


## Up goes the card; after a moment to read it, so does the noise.
func _card(kind: String, delay: float, db: float) -> void:
	_soon.append([delay, func():
		cue = kind
		cue_t = 2.4])
	if db > -50.0:
		_soon.append([delay + 0.45, func(): Sfx.play(kind, db, 0.97)])


## One of the extras has something to say.
func heckled(s: String) -> void:
	if G.args.has("bot"):
		print("CROWD %.1f %s" % [G.hud.t, s])
	var all: Array = []  # same casting as voice/make.py: in order, four at a time
	for x in REPLY.values() + HECKLE:
		if x != "!" and not all.has(x):
			all.append(x)
	heckle = {"text": s, "t": 0.0, "dur": 1.6 + s.length() * 0.05, "who": 9 if s in ["Woo.", "Yay."] else all.find(s) % 4}
	var f := G.voice_dir() + "%s.ogg" % ("crowd:" + s).md5_text().left(10)
	if G.settings.host > 0.01 and FileAccess.file_exists(f):
		_crowd.stream = AudioStreamOggVorbis.load_from_file(f)
		_crowd.play()
		heckle.dur = maxf(heckle.dur, _crowd.stream.get_length() + 0.7)
		_gap = maxf(_gap, _crowd.stream.get_length() + 1.1)
		Sfx.duck(_crowd.stream.get_length())
	G.hud.popdown(heckle.dur)


func chatter(kind: String, n := 1) -> void:
	for i in n:
		chat.append([NAMES.pick_random(), CHAT[kind].pick_random(), G.party(randi()), 0.0])
	while chat.size() > 5:
		chat.pop_front()


func update(dt: float) -> void:
	if cap_t > 0.0:
		cap_t = maxf(0.0, cap_t - dt)
		if cap_t <= 0.0:
			_line_done()
	else:
		_gap -= dt
		_rest += dt
	cue_t -= dt
	for q in _soon:
		q[0] -= dt
	for q in _soon.filter(func(x): return x[0] <= 0.0):
		q[1].call()
	_soon = _soon.filter(func(x): return x[0] > 0.0)
	if heckle:
		heckle.t += dt
		if heckle.t > heckle.dur:
			heckle = {}
	for q in _queue:
		q[2] -= dt
	_queue = _queue.filter(func(q): return q[2] > 0.0)
	if cap_t <= 0.0 and _gap <= 0.0 and not _host.playing:
		_next_line()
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
				G.fx.say(G.cam + Vector2(0, -190), "%d CHAIN!" % combo, 60, G.PINK, 1.2)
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
	if w.boss and w.boss.bk != "dazz":
		var hp: Vector2 = w.boss.total_hp()
		if hp.y > 0.0 and hp.x / hp.y > 0.9:
			_half = false
		elif not _half and hp.x / maxf(hp.y, 1.0) < 0.5:
			_half = true
			say("half", 2)
	_bit_cd -= dt
	if _bit_cd <= 0.0 and overkill <= 0.0 and cap_t <= 0.0 and _gap <= 0.0 and _queue.is_empty() and not w.room.has("boss"):
		_bit_cd = randf_range(24.0, 38.0)
		say("bit", 2)
	if overkill > 0.0:
		var before := int(overkill)
		overkill -= dt
		if int(overkill) != before:
			Sfx.play("tick", 0, 0.8)
		if randf() < dt * 20.0:
			G.fx.confetti(G.to_world(Vector2(randf_range(150, 1770), 200)), 2, 200, 3.0)
		if overkill <= 0.0:
			overkill = 0.0
			unsay("overkill")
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
	if clout + spent >= next_life:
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
	G.hud.gags.last_words(e)
	kills += 1
	combo += 1
	combo_t = 1.1
	excitement = minf(1.0, excitement + 0.05)
	if overkill <= 0.0:
		clock += G.world.setting.get("clock", 1.0) * 9.0 / float(G.world.room.get("total", 70)) * (0.7 + minf(1.5, e.pts * 0.002))
		if clock >= 12.0:
			_strike_twelve()
	if randf() < 0.07:
		chatter("kill")
	if _quip <= 0.0 and randf() < 0.12:
		_quip = randf_range(13, 22)
		say("kill", 0)
		if randf() < 0.4:
			Sfx.play("laugh", -9)
	if challenge.get("id", "") == "speed":
		challenge.n += 1


func _strike_twelve() -> void:
	clock = 12.0
	overkill = 10.0
	for p in G.world.players:
		G.hud.gags.tag(p, "overkill", 3)
	excitement = 1.0
	G.fx.freeze = 0.25
	G.fx.flash(G.GOLD, 0.8)
	G.fx.wave(G.cam, 80, 1700, 0.9)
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
			if randf() < 0.25 and not G.world.clearing:
				say("prize", 0)
		2:
			p.give(k.id)
			G.hud.gags.tag(p, "gun", 1)
			var W: Dictionary = p.WEAPONS[k.id]
			G.fx.say(at, W.name + "!", 38, G.hot(W.col, 1.4), 1.3)
			G.fx.ring(p.pos, 90, W.col)
			Sfx.play("weapon", -4)
			if not G.world.clearing and (cap_pri < 2 or cap_t <= 0.0):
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

## A round light on a tilted floor is an oval.
func in_spot(at: Vector2) -> bool:
	var d: Vector2 = at - challenge.pos
	return Vector2(d.x, d.y / G.stage.SQ).length() < SPOT_R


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
		challenge.pos = w.keep_in(challenge.base + Vector2(cos(a) * 420.0, sin(a * 1.7) * 190.0), 220.0)
		for p in w.players:
			if p.alive() and in_spot(p.pos):
				challenge.n += dt
				break
	if challenge.n >= challenge.goal and challenge.id != "nohit":
		_ch_end(true)
	elif challenge.t <= 0.0:
		_ch_end(challenge.id == "nohit")


func _ch_start(id: String) -> void:
	var w = G.world
	var star = w.nearest_player(G.cam)
	var here: Vector2 = star.pos if star else G.CENTER
	match id:
		"speed":
			var g := 28 + mini(30, w.room.get("cap", 30) / 3)
			challenge = {"id": id, "name": "SPEED ROUND", "desc": "Splat %d baddies!" % g, "t": 12.0, "n": 0.0, "goal": float(g)}
		"spot":
			challenge = {"id": id, "name": "SPOTLIGHT HOG", "desc": "Stay in the spotlight!", "t": 16.0, "n": 0.0, "goal": 7.0, "pos": here, "base": here, "sd": randf() * 6.0}
		"nohit":
			challenge = {"id": id, "name": "DON'T TOUCH THE TALENT", "desc": "No strikes!", "t": 14.0, "n": 0.0, "goal": 1.0}
		"pinata":
			challenge = {"id": id, "name": "PIÑATA PANIC", "desc": "Pop it before it flees!", "t": 16.0, "n": 0.0, "goal": 1.0}
			w.spawn(E.PINATA, w.near_action(320.0, 700.0, 120.0), 2)
			say("pinata", 2)
		"cola":
			challenge = {"id": id, "name": "PRODUCT PLACEMENT", "desc": "Drink 6 Grub Colas!", "t": 14.0, "n": 0.0, "goal": 6.0}
			for i in 9:
				w.drop(4, 0, w.near_action(200.0, 950.0), 20)
				w.picks[-1].life = 14.0
	challenge.max = challenge.t
	challenge.age = 0.0
	Sfx.play("ding", -3)
	Sfx.play("roll", -9)
	if id != "pinata":
		say("challenge", 1)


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
		say("chwin", 1)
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
		say("chlose", 1)
		for i in 9:
			G.world.later(0.3 + i * 0.12, func():
				var q: Vector2 = G.world.random_spot(40)
				G.fx.gibs(q, 10, G.RED, Vector2.ZERO, 300)
				G.fx.stamp(1, q, 34, G.RED)
				Sfx.play("splat", -10, 1.2))
