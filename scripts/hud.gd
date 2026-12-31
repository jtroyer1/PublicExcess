extends Node2D
## Scoreboard, host booth, the clock, and every full-screen card in the show.

const Pen = preload("res://scripts/pen.gd")
const Boss = preload("res://scripts/boss.gd")
const Rooms = preload("res://scripts/rooms.gd")
const E = preload("res://scripts/enemy.gd")
const Player = preload("res://scripts/player.gd")
const Props = preload("res://scripts/prop_art.gd")
const Show = preload("res://scripts/show.gd")
const Gags = preload("res://scripts/gags.gd")

const ADS := [
	{"brand": "GRISTLE-O'S", "line": "The breakfast cereal that fights back.", "small": "Do not eat after it has made eye contact. Call 555-0142.", "a": Color(0.72, 0.42, 0.14), "b": Color(0.24, 0.09, 0.07), "icon": 0},
	{"brand": "GRUB COLA", "line": "Now with thirty percent more grub.", "small": "The wriggling is how you know it's working. Call 555-0118.", "a": Color(0.46, 0.56, 0.2), "b": Color(0.09, 0.14, 0.08), "icon": 1},
	{"brand": "LAST RESORT RESORTS", "line": "You can check in.", "small": "Beach is a car park. Sharks are staff. Call 555-0166.", "a": Color(0.4, 0.58, 0.6), "b": Color(0.09, 0.13, 0.19), "icon": 2},
	{"brand": "HONEST GARY'S LIMBS", "line": "Pre-owned. Mostly left ones.", "small": "Unit 9, behind the tyre place. Cash only. Call 555-0109.", "a": Color(0.74, 0.58, 0.24), "b": Color(0.17, 0.11, 0.12), "icon": 3},
	{"brand": "SLUMBR", "line": "The mattress that decides when you wake up.", "small": "One hundred night trial. Then an actual trial. Call 555-0177.", "a": Color(0.5, 0.47, 0.6), "b": Color(0.1, 0.09, 0.14), "icon": 4},
	{"brand": "ARROWS BY GARY", "line": "As seen directly over your head.", "small": "Cannot be removed. We have tried. Call 555-0109. Yes, the limbs man.", "a": Color(0.86, 0.72, 0.16), "b": Color(0.16, 0.1, 0.2), "icon": 5},
	{"brand": "DR. MOLAR AT HOME", "line": "One string. One door. One smile.", "small": "Door not included. Smile not guaranteed. Doctor not a doctor. Call 555-0131.", "a": Color(0.66, 0.72, 0.68), "b": Color(0.07, 0.16, 0.17), "icon": 6},
	{"brand": "CRUMBLE & SON", "line": "If it's still standing, we're not finished.", "small": "Formerly Crumble & Sons. Formerly a building firm. Call 555-0188.", "a": Color(0.7, 0.4, 0.26), "b": Color(0.15, 0.12, 0.09), "icon": 7},
	{"brand": "LOW-FAT LARD", "line": "All of the lard. None of the questions.", "small": "Voted best lard by the people who make the lard. Call 555-0150.", "a": Color(0.74, 0.6, 0.5), "b": Color(0.2, 0.08, 0.1), "icon": 8},
]
const TAGLINES := ["live from a condemned furniture warehouse", "no contestants were harmed before filming", "now in some colour", "sponsored by nobody, despite several letters", "the prizes are real. the exits are painted on"]
const BREAKS := ["the extras are on their break too", "somebody is mopping. take your time", "dazz is still talking. we have muted him", "please do not feed the contestants", "your arrow is being held by a professional"]
const CLAUSES := ["small print: the arrow stays with the show.", "small print: 'alive' is used here as a figure of speech.", "small print: the sofa is not liable for the sofa.", "small print: this is also a raffle ticket."]
const MENU := ["one contestant", "two contestants", "settings", "how to survive", "quit"]
const SHEET := Color(0.80, 0.77, 0.68)
const PEN := Color(0.11, 0.13, 0.26)
const RED_PEN := Color(0.62, 0.08, 0.07)

var t := 0.0
var _pen
var banners: Array = []
var stamps: Array = []   # big red strike Xs
var _board: ColorRect
var gags := Gags.new()


func _ready() -> void:
	_pen = Pen.new(self)
	_board = ColorRect.new()
	_board.size = Vector2(1920, 122)
	_board.show_behind_parent = true
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/panel.gdshader")
	_board.material = m
	add_child(_board)


const TV_TOP := -260.0
const TV_LOW := 362.0
var _tv_t := 0.0      # since it came down
var _tv_hold := 0.0   # how long it still has to stay
var _tv_y := TV_TOP
var _tv_v := 0.0
var _tv_rot := 0.0
var _tv_w := 0.0
var _tv_landed := false
var _tv_crowd := false
var _tv_cut := 0.0    # static, when the picture changes
var _tv_x := 1692.0
var _tv_duck := false   # wound up out of the way of a contestant
var tv_time := [0.0, 0.0]   # tests: seconds on show, seconds over a contestant


func update(dt: float) -> void:
	t += dt
	if not G.main.paused and G.main.panel == "":
		gags.update(dt)
	if not G.main.paused:
		_tv_move(dt)
	if banners.size() > 0:
		banners[0].t += dt
		if banners[0].t > banners[0].dur:
			banners.pop_front()
	for s in stamps:
		s[0] += dt
	stamps = stamps.filter(func(s): return s[0] < 1.0)
	var S = G.main.S
	_board.visible = not (G.main.state in [S.LOAD, S.TITLE, S.ADS])
	queue_redraw()


## The host insists on being seen: an old set winched down from the rafters, on the side with less going on.
func popdown(dur: float) -> void:
	if _tv_y <= TV_TOP:  # otherwise it is already out: stop it wherever it is and send it back down
		_tv_t = 0.0
		_tv_v = 0.0
		_tv_rot = 0.09 * (1.0 if randf() < 0.5 else -1.0)
		_tv_w = 0.0
		_tv_landed = false
		_tv_x = 1692.0
		if G.world.clearing:  # the way on is to the right
			_tv_x = 228.0
		elif G.world.room.has("boss"):  # the guest of honour comes on from the right
			_tv_x = 228.0
			for pl in G.world.players:
				var q: Vector2 = G.to_screen(pl.pos)
				if G.main.state == G.main.S.PLAY and q.x < 520.0 and q.y < 620.0:
					_tv_x = 1692.0
		elif G.main.state == G.main.S.PLAY and G.world.players.size() > 0:
			var x := 0.0
			for pl in G.world.players:
				x += G.to_screen(pl.pos).x / G.world.players.size()
			_tv_x = 1692.0 if x < 960.0 else 228.0
		_tv_duck = false
		_tv_dodge()
		Sfx.play("toss", -5, 0.5)
	_tv_hold = dur + 0.5


## Is somebody playing where the television hangs, or about to be?
func _tv_over(x: float, margin: float) -> bool:
	var S = G.main.S
	if not G.main.state in [S.INTRO, S.PLAY, S.CLEAR, S.EXIT]:
		return false
	var low := 545.0 if G.show.heckle.is_empty() else 640.0
	var r := Rect2(x - 220.0, 0, 440.0, low).grow(margin)
	for pl in G.world.players:
		if pl.alive():
			var q: Vector2 = G.to_screen(pl.pos)
			if r.has_point(q) or r.has_point(q + pl.vel * G.zoom * 0.3) or r.has_point(q + pl.vel * G.zoom * 0.15):
				return true
	return false


## Never in front of a contestant. Up it goes, and down again on the other side, or where it was once they have left.
func _tv_dodge() -> void:
	if _tv_y > TV_TOP:
		if not _tv_duck and _tv_over(_tv_x, 50.0):
			_tv_duck = true
		return
	_tv_duck = _tv_over(_tv_x, 110.0)
	if _tv_duck and not G.world.clearing and not G.world.room.has("boss") and not _tv_over(1920.0 - _tv_x, 110.0):
		_tv_x = 1920.0 - _tv_x
		_tv_duck = false
	if not _tv_duck:
		_tv_t = 0.35
		_tv_v = 0.0
		_tv_landed = false


## It falls, the chains go taut, it bounces and swings. Then somebody turns the handle the other way.
func _tv_move(dt: float) -> void:
	_tv_hold -= dt
	if _tv_hold <= 0.0 and _tv_y <= TV_TOP:
		return
	_tv_t += dt
	_tv_dodge()
	if G.args.has("bot") and _tv_y > TV_TOP:
		tv_time[0] += dt
		for pl in G.world.players:
			if pl.alive() and Rect2(_tv_x - 215.0, _tv_y - 175.0, 430.0, 350.0).has_point(G.to_screen(pl.pos)):
				tv_time[1] += dt
	var left := minf(dt, 0.1)
	while left > 0.0:  # small steps, so a slow frame cannot throw it through the floor
		var h := minf(left, 0.008)
		left -= h
		if _tv_hold > 0.0 and not _tv_duck:
			_tv_v += 4200.0 * h
			_tv_y += _tv_v * h
			if _tv_y > TV_LOW:
				_tv_y = TV_LOW
				if not _tv_landed:
					_tv_landed = true
					_tv_w += 0.55 * signf(_tv_rot + 0.001)
					Sfx.play("bowl", -7, 1.5)
				_tv_v = -_tv_v * 0.3 if _tv_v > 160.0 else 0.0
		else:
			_tv_v = maxf(_tv_v - 5200.0 * h, -1500.0)
			_tv_y = maxf(TV_TOP, _tv_y + _tv_v * h)
		_tv_w += (-34.0 * _tv_rot - 2.0 * _tv_w) * h
		_tv_rot += _tv_w * h


## Is the television showing the audience? Only when it is their turn.
func crowd_cam() -> bool:
	var on: bool = _tv_y > TV_TOP and G.show.cap_t <= 0.0 and (not G.show.heckle.is_empty() or (G.show.cue_t > 0.0 and G.show.REPLY.has(G.show.caption)))
	if on != _tv_crowd:
		_tv_crowd = on
		_tv_cut = 1.0
	return on


func _tv() -> void:
	if _tv_y <= TV_TOP:
		return
	var p = _pen
	var rot := _tv_rot - 0.012
	var c := Vector2(_tv_x - _tv_rot * 150.0, _tv_y)
	for sx in [-120.0, 120.0]:
		var foot := c + Vector2(sx, -168).rotated(rot)
		var y := foot.y
		while y > -10.0:  # chain
			p.at(Vector2(lerpf(_tv_x + sx, foot.x, clampf(y / maxf(foot.y, 1.0), 0.0, 1.0)), y))
			p.rbox(-4, -9, 8, 18, 4, Color(0.09, 0.085, 0.08))
			p.rbox(-2, -6, 4, 12, 2, Color(0.4, 0.38, 0.34))
			y -= 15.0
	p.at(c + Vector2(12, 16), rot)
	p.rbox(-215, -170, 430, 345, 24, Color(0, 0, 0, 0.42))
	p.at(c, rot)
	p.rbox(-215, -170, 430, 345, 24, Color(0.16, 0.10, 0.055))
	p.rbox(-209, -165, 418, 333, 20, Color(0.33, 0.22, 0.125))
	for i in 9:  # wood effect
		p.box(-200, -152 + i * 36, 400, 2, Color(0.2, 0.125, 0.07, 0.5))
	p.rbox(-196, -153, 340, 278, 26, Color(0.03, 0.03, 0.03))
	var scr := Rect2(-186, -143, 320, 256)
	draw_texture_rect((G.stage.crowd_vp if _tv_crowd else G.stage.host_vp).get_texture(), scr, false)
	_tv_cut = maxf(0.0, _tv_cut - 0.07)
	var fuzz := maxf(_tv_cut, clampf(1.0 - (_tv_t - 0.3) * 2.6, 0.0, 1.0))
	if fuzz > 0.0 or fmod(_tv_t, 3.7) < 0.05:  # nobody has adjusted the aerial since 1987
		for i in 26:
			var g := randf()
			draw_rect(Rect2(scr.position.x, scr.position.y + i * scr.size.y / 26.0, scr.size.x, scr.size.y / 26.0 + 1.0), Color(g, g, g, maxf(fuzz, 0.3) * randf_range(0.5, 1.0)))
	for i in 32:
		draw_rect(Rect2(scr.position.x, scr.position.y + i * 8.0, scr.size.x, 2.0), Color(0, 0, 0, 0.16))
	draw_colored_polygon(PackedVector2Array([Vector2(-180, -138), Vector2(-60, -138), Vector2(-140, 20), Vector2(-180, 60)]), Color(1, 1, 1, 0.045))
	for i in 3:
		p.circ(Vector2(176, -118 + i * 48), 16, Color(0.08, 0.07, 0.06))
		p.circ(Vector2(176, -118 + i * 48), 12, Color(0.55, 0.5, 0.4))
		p.ln(Vector2(176, -118 + i * 48), Vector2(176, -118 + i * 48) + Vector2.from_angle(i * 2.1 + 0.6) * 11.0, 3, Color(0.1, 0.09, 0.08))
	for i in 6:
		p.box(160, 36 + i * 12, 32, 5, Color(0.08, 0.06, 0.04))
	p.end()
	draw_set_transform(c, rot)
	Props.tape(p, c + Vector2(-26, 146).rotated(rot), "STUDIO AUDIENCE  (rented)" if _tv_crowd else "DAZZ RAZZMATAZZ  (host, apparently)", 19, rot - 0.02)
	p.end()
	draw_set_transform(Vector2.ZERO)


## big banners fill the screen; the rest stay out of the way of the shooting
func banner(text: String, sub := "", col := G.GOLD, dur := 1.7, big := false) -> void:
	if banners.size() > 1:
		banners.pop_back()
	banners.append({"text": text, "sub": sub, "col": col, "dur": dur, "t": 0.0, "big": big})


func strike(p) -> void:
	stamps.append([0.0, p.strikes, p.idx])
	if p.strikes < 3:
		gags.tag(p, "strike%d" % p.strikes, 2)


func _draw() -> void:
	var u := Time.get_ticks_usec()
	var S = G.main.S
	var st: int = G.main.state
	match st:
		S.LOAD: _load_screen()
		S.TITLE: _title()
		_:
			if st == S.ADS:
				_ad()
			else:
				_bars()
				_challenge()
				_pointers()
				_boss_bar()
				if st == S.PLAY: gags.draw_mouths(self, _pen)
				if st == S.INTRO: _intro()
				if st == S.CLEAR: _clear()
				if st == S.WHEEL: _wheel()
				if st == S.EXIT:
					_shop()
					_doors()
				if st == S.INTRO or st == S.EXIT: _map(Vector2(34, 742))
				if st == S.CONTINUE: _continue()
				if st == S.OVER: _over()
				if G.settings.signs and st in [S.INTRO, S.PLAY, S.CLEAR, S.EXIT]:
					gags.draw_signs(self, _pen)
				if st == S.PLAY or st == S.CONTINUE: gags.draw_form(self)
				_heckle()
				if st != S.OVER and st != S.WHEEL:
					_banner()
					_strikes()
	if st != S.LOAD and st != S.ADS:
		_tv()
	if G.main.paused:
		_osd("PAUSE", 1, 190.0)
		_pause()
	elif G.main.panel == "settings":
		_settings()
	elif G.main.panel == "how":
		_how()
	_pen.end()
	G.lap("DRAW.hud", u)


func _dim(a: float) -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.015, 0.013, 0.012, a))


func _hand(pos: Vector2, s: String, size: int, col := PEN, align := 0) -> void:
	G.text(self, pos, s, size, col, align, 0, G.INK, G.font_hand)


func _ui(pos: Vector2, s: String, size: int, col := G.PAPER, align := 1) -> void:
	G.text(self, pos + Vector2(2, 2), s, size, Color(0, 0, 0, col.a * 0.8), align, 0, G.INK, G.font_ui)
	G.text(self, pos, s, size, col, align, 0, G.INK, G.font_ui)


## A sheet of paper that has been through the photocopier too many times.
func _paper(r: Rect2, col := SHEET, lined := true) -> void:
	draw_rect(Rect2(r.position + Vector2(9, 12), r.size), Color(0, 0, 0, 0.45))
	draw_rect(r, col)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 5)), Color(1, 1, 1, 0.14))
	draw_rect(Rect2(r.position + Vector2(r.size.x - 7, 0), Vector2(7, r.size.y)), Color(0, 0, 0, 0.06))
	if lined:
		var y := r.position.y + 62.0
		while y < r.end.y - 14.0:
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0.3, 0.38, 0.5, 0.13), 1.5)
			y += 31.0
	var q := r.end - Vector2(120, 96)  # coffee
	draw_arc(q, 46, 0.4, 5.9, 48, Color(0.36, 0.22, 0.1, 0.17), 6.0, true)
	draw_arc(q, 43, 2.0, 6.6, 40, Color(0.36, 0.22, 0.1, 0.12), 3.0, true)


# ---------------------------------------------------------------- always-on furniture

## Scoreboard numbers on hinged cards, some of which hang properly.
func _flip(x: float, y: float, s: String, w: float, h: float, col := G.PAPER) -> void:
	for i in s.length():
		var oy := sin(i * 5.3 + 1.0) * 1.4
		_pen.rbox(x + 1, y + oy + 3, w - 3, h, 3, Color(0, 0, 0, 0.5))
		_pen.rbox(x, y + oy, w - 3, h, 3, Color(0.085, 0.082, 0.078))
		G.text(self, Vector2(x + (w - 3) * 0.5, y + oy + h * 0.5), s[i], int(h * 0.82), col.darkened(0.06 * (i % 3)))
		_pen.box(x, y + oy, w - 3, h * 0.5, Color(1, 1, 1, 0.045))
		_pen.box(x, y + oy + h * 0.5 - 1.0, w - 3, 2.0, Color(0, 0, 0, 0.75))
		x += w


func _bars() -> void:
	var p = _pen
	var show = G.show
	draw_rect(Rect2(0, 122, 1920, 7), Color(0.05, 0.045, 0.04))
	draw_rect(Rect2(0, 129, 1920, 8), Color(0, 0, 0, 0.35))
	for x in [10.0, 474.0, 1450.0, 1910.0]:  # four of the original twelve screws
		p.circ(Vector2(x, 12), 4.5, Color(0.36, 0.35, 0.33))
		p.ln(Vector2(x - 3, 10), Vector2(x + 3, 14), 1.5, Color(0.1, 0.1, 0.1))
	for pl in G.world.players:
		_player_panel(pl, 22.0 if pl.idx == 0 else 1478.0)
	# the host, on the only monitor that still works
	p.rbox(488, 6, 146, 112, 9, Color(0.05, 0.045, 0.04))
	p.rbox(486, 4, 146, 112, 9, Color(0.47, 0.43, 0.34))
	p.rbox(494, 11, 117, 97, 7, Color(0.03, 0.03, 0.03))
	draw_texture_rect(G.stage.host_vp.get_texture(), Rect2(497, 14, 111, 89), false)
	for i in 3:
		p.circ(Vector2(621.5, 26 + i * 20), 5, Color(0.2, 0.19, 0.17))
	p.circ(Vector2(621.5, 96), 3, Color(0.75, 0.12, 0.08) if show.cap_t > 0.0 else Color(0.25, 0.07, 0.06))
	# closed captions
	if show.cap_t > 0.0:
		var size := 18
		var lines := _cc_wrap(">> " + show.caption, size, 236.0)
		if lines.size() > 5:
			size = 15
			lines = _cc_wrap(">> " + show.caption, size, 236.0)
		var lh := size + 4.0
		var y0 := 60.0 - (lines.size() - 1) * lh * 0.5
		for i in lines.size():
			var w: float = G.font_cc.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			draw_rect(Rect2(642, y0 + i * lh - lh * 0.5, w + 12, lh), Color(0.01, 0.01, 0.01, 0.95))
			G.text(self, Vector2(648, y0 + i * lh), lines[i], size, Color(0.88, 0.88, 0.85), 0, 0, G.INK, G.font_cc)
	_clock_face(Vector2(960, 74), 68.0)
	# clout
	Props.tape(p, Vector2(1104, 22), "clout", 17, -0.03)
	_flip(1056, 38, "%07d" % int(show.shown_clout), 36, 50)
	var m: int = show.mult()
	_flip(1056, 92, "x%d" % m, 22, 27, G.PAPER if m == 1 else (G.GOLD if m < 10 else G.RED.lightened(0.25)))
	if show.combo > 4:
		_hand(Vector2(1136, 105), "%d in a row" % show.combo, 19, Color(G.PAPER, 0.35 + 0.5 * show.combo_t))
	if G.world.players.size() < 2:  # running order, on an index card
		var w = G.world
		draw_set_transform(Vector2(1690, 60), 0.012)
		draw_rect(Rect2(-212, -47, 430, 100), Color(0, 0, 0, 0.4))
		draw_rect(Rect2(-216, -52, 430, 100), SHEET)
		draw_line(Vector2(-216, -18), Vector2(214, -18), Color(0.6, 0.15, 0.12, 0.45), 1.5)
		for i in 2:
			draw_line(Vector2(-216, 8 + i * 24), Vector2(214, 8 + i * 24), Color(0.3, 0.38, 0.5, 0.22), 1.2)
		var nm: String = w.room.get("name", "").to_lower()
		_hand(Vector2(-204, -35), "round %d" % (G.main.round_i + (0 if G.main.state == G.main.S.WHEEL else 1)), 19)
		_hand(Vector2(-204, -5), nm, mini(21, int(640.0 / maxf(1.0, nm.length()))))
		if not w.room.has("boss") and G.main.state == G.main.S.PLAY:
			_hand(Vector2(204, -35), "%d to go" % w.remaining(), 19, RED_PEN, 2)
		if w.twist != "none":
			var tw: Dictionary = Rooms.TWISTS.filter(func(x): return x.id == w.twist)[0]
			_hand(Vector2(-204, 24), "+ " + tw.name.to_lower(), 19, RED_PEN)
		draw_set_transform(Vector2.ZERO)
	# bottom strip: the station's one graphic
	draw_rect(Rect2(0, 1042, 1920, 38), Color(0.045, 0.043, 0.042, 0.96))
	_stripes(Rect2(0, 1032, 1920, 10), 0.85)
	p.circ(Vector2(24, 1061), 7, Color(0.7, 0.1, 0.07) if fmod(t, 1.6) < 1.0 else Color(0.25, 0.05, 0.04))
	G.text(self, Vector2(40, 1061), "CH.66 PUBLIC ACCESS '87", 18, Color(0.76, 0.74, 0.67), 0, 0, G.INK, G.font_cc)
	var viewers := int(212 + show.kills * 1.7 + show.clock * 31 + sin(t * 0.4) * 9)
	G.text(self, Vector2(300, 1061), "%d watching" % viewers, 17, Color(0.5, 0.49, 0.44), 0, 0, G.INK, G.font_cc)
	var x := 1900.0
	for i in range(show.chat.size() - 1, -1, -1):
		var c: Array = show.chat[i]
		var wn: float = G.font_ui.get_string_size(c[0] + ": ", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var wt: float = G.font_ui.get_string_size(c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		x -= wn + wt
		if x < 480.0:
			break
		var al := clampf(c[3] * 5.0, 0, 1)
		G.text(self, Vector2(x, 1061), c[0] + ": ", 17, Color(c[2].lerp(G.PAPER, 0.35).darkened(0.12), al), 0, 0, G.INK, G.font_ui)
		G.text(self, Vector2(x + wn, 1061), c[1], 17, Color(G.PAPER.darkened(0.15), al * 0.9), 0, 0, G.INK, G.font_ui)
		x -= 34.0


func _cc_wrap(s: String, size: int, w: float) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in s.split(" "):
		var tri := word if line == "" else line + " " + word
		if G.font_cc.get_string_size(tri, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w and line != "":
			out.append(line)
			line = word
		else:
			line = tri
	out.append(line)
	return out


func _player_panel(pl, x: float) -> void:
	var p = _pen
	var c: Color = Player.COLS[pl.idx]
	Props.tape(p, Vector2(x + 82, 22), "contestant %d" % (pl.idx + 1), 17, -0.015, c.lightened(0.42))
	if pl.state == 2:
		Props.tape(p, Vector2(x + 210, 78), "has left the show", 30, -0.03, SHEET, RED_PEN)
		return
	for i in mini(pl.lives, 9):  # understudies: one hard hat each
		var q := Vector2(x + 190 + i * 27, 22)
		p.circ(q + Vector2(1, 2), 10, Color(0, 0, 0, 0.5))
		p.circ(q, 10, Color(0.72, 0.7, 0.65))
		p.rbox(q.x - 7, q.y - 3, 14, 7, 3, Color(0.08, 0.08, 0.09))
	for i in 3:  # three strikes, on hinged cards
		var on: bool = i < pl.strikes
		p.rbox(x + 2 + i * 39, 44, 35, 34, 3, Color(0, 0, 0, 0.5))
		p.rbox(x + i * 39, 42, 35, 34, 3, Color(0.56, 0.07, 0.05) if on else Color(0.095, 0.09, 0.085))
		G.text(self, Vector2(x + 17.5 + i * 39, 60), "X", 30, G.PAPER if on else Color(1, 1, 1, 0.1))
		p.box(x + i * 39, 58, 35, 2, Color(0, 0, 0, 0.6))
	var W: Dictionary = Player.WEAPONS[pl.weapon]
	_hand(Vector2(x + 128, 60), W.name.to_lower(), 23, Color(0.86, 0.83, 0.74))
	p.rbox(x, 86, 282, 24, 3, Color(0.03, 0.028, 0.025))
	var f: float = 1.0 if pl.infinite() else clampf(pl.ammo / W.ammo, 0, 1)
	if f > 0.02:
		p.box(x + 4, 90, 274 * f, 16, Color(0.62, 0.45, 0.13) if f > 0.25 or pl.infinite() else Color(0.6, 0.13, 0.08))
		p.box(x + 4, 90, 274 * f, 5, Color(1, 1, 1, 0.13))
	for i in 9:
		p.box(x + 4 + (i + 1) * 27.4, 90, 1.5, 16, Color(0, 0, 0, 0.45))
	G.text(self, Vector2(x + 141, 98), "∞" if pl.infinite() else ("%.0f" % ceilf(pl.ammo)), 17, G.PAPER, 1, 5)
	for i in 3:
		var q := Vector2(x + 308 + i * 36, 98)
		if i < pl.showstoppers:
			p.star(q + Vector2(1, 2), 15, Color(0, 0, 0, 0.5), 5, 0.45, i * 0.3)
			p.star(q, 15, Color(0.8, 0.62, 0.2), 5, 0.45, i * 0.3)
		else:
			p.ring(q, 9, 2, Color(0, 0, 0, 0.45))
	var px := x + 410.0
	for b in [[pl.skates, 11.0, 0], [pl.doubles, 15.0, 2], [G.world.slowmo, 6.0, 5]]:
		if b[0] > 0.0:
			p.circ(Vector2(px - 14, 60), 12, Props.PCOL[b[2]])
			p.ring(Vector2(px - 14, 60), 14, 3, G.PAPER, -PI / 2, -PI / 2 + TAU * minf(1.0, b[0] / b[1]))
			px -= 34


## Liberated from a school.
func _clock_face(c: Vector2, r: float) -> void:
	var p = _pen
	var show = G.show
	var ok: bool = show.overkill > 0.0
	var near_mid: float = clampf((show.clock - 9.0) / 3.0, 0, 1)
	p.at(c, 0.05 + sin(t * 26.0) * 0.012 * near_mid)
	p.circ(Vector2(4, 6), r + 1, Color(0, 0, 0, 0.5))
	p.circ(Vector2.ZERO, r, Color(0.09, 0.088, 0.085))
	p.ring(Vector2.ZERO, r - 3, 2, Color(1, 1, 1, 0.12), 3.4, 5.4)
	p.circ(Vector2.ZERO, r - 8, Color(0.82, 0.78, 0.66) if not ok else Color(0.78, 0.4, 0.3).lerp(Color(0.6, 0.14, 0.1), 0.5 + 0.5 * sin(t * 9.0)))
	var ang: float = (show.clock / 12.0 if not ok else show.overkill / 10.0) * TAU
	if ang > 0.02:
		var pts := PackedVector2Array([Vector2.ZERO])
		var n := maxi(3, int(ang * 7.0))
		for i in n + 1:
			pts.append(Vector2.from_angle(-PI * 0.5 + minf(ang, TAU - 0.01) * i / n) * (r - 9))
		p.poly(pts, Color(0.62, 0.13, 0.09, 0.26 + 0.22 * near_mid))
	for i in 60:
		var d := Vector2.from_angle(i * TAU / 60.0)
		p.ln(d * (r - 10), d * (r - (17 if i % 5 == 0 else 13)), 2.4 if i % 5 == 0 else 1.0, Color(0.1, 0.09, 0.08))
	for i in [0, 3, 6, 9]:
		G.text(self, Vector2.from_angle(i * TAU / 12.0 - PI * 0.5) * (r - 27), str(12 if i == 0 else i), 19, Color(0.1, 0.09, 0.08), 1, 0, G.INK, G.font_ui)
	var hd := Vector2.from_angle(ang - PI * 0.5)
	p.ln(-hd * 9, hd * (r - 34), 6, Color(0.07, 0.065, 0.06))
	var md := Vector2.from_angle(ang * 12.0 - PI * 0.5)
	p.ln(-md * 10, md * (r - 18), 3.5, Color(0.07, 0.065, 0.06))
	var sd := Vector2.from_angle(floorf(t) * TAU / 60.0 - PI * 0.5)
	p.ln(-sd * 14, sd * (r - 14), 1.5, Color(0.65, 0.1, 0.07))
	p.circ(Vector2.ZERO, 4.5, Color(0.07, 0.065, 0.06))
	p.ln(Vector2(12, -52), Vector2(24, -26), 1.2, Color(1, 1, 1, 0.5))  # cracked in transit
	p.ln(Vector2(24, -26), Vector2(49, -14), 1.2, Color(1, 1, 1, 0.5))
	p.ln(Vector2(24, -26), Vector2(18, 4), 1.0, Color(1, 1, 1, 0.35))
	if ok:
		G.text(self, Vector2(0, 2), "%d" % ceili(show.overkill), 62, G.PAPER, 1, 10)
	p.end()


func _challenge() -> void:
	var ch: Dictionary = G.show.challenge
	if ch.is_empty() or G.main.state != G.main.S.PLAY:
		return
	ch.age += 0.016
	var y := lerpf(80.0, 176.0, minf(1.0, ch.age * 4.0))
	var p = _pen
	# a runner holds up a cue card
	draw_rect(Rect2(664, y - 24, 600, 66), Color(0, 0, 0, 0.4))
	draw_rect(Rect2(660, y - 30, 600, 66), SHEET)
	var line: String = ch.name.to_lower() + ": " + ch.desc
	_hand(Vector2(960, y - 9), line, mini(23, int(1000.0 / maxf(1.0, line.length()))), PEN, 1)
	p.box(680, y + 16, 560, 10, Color(0, 0, 0, 0.18))
	p.box(680, y + 16, 560 * clampf(ch.t / ch.max, 0, 1), 10, PEN if ch.t > 4.0 or fmod(t, 0.4) < 0.2 else RED_PEN)
	if ch.id in ["speed", "cola", "spot"]:
		Props.tape(p, Vector2(1318, y), "%d / %d" % [int(ch.n), int(ch.goal)], 22, 0.04)


## Bits of tape stuck to the edge of the monitor, pointing at whatever is out of shot.
## An extra, going off script.
func _heckle() -> void:
	var h: Dictionary = G.show.heckle
	if h.is_empty():
		return
	var pop := 1.0 - pow(1.0 - clampf(h.t * 7.0, 0, 1), 3.0)
	var al := clampf((h.dur - h.t) * 5.0, 0, 1)
	var w: float = G.font_hand.get_string_size(h.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 44.0
	var c := Vector2(clampf(_tv_x, w * 0.5 + 24.0, 1896.0 - w * 0.5), maxf(_tv_y + 236.0, 200.0))
	var d := Vector2(-0.1, -1.0).normalized()
	draw_set_transform(c, 0.0, Vector2.ONE * pop)
	var tail := PackedVector2Array([d.orthogonal() * 13.0, d * 62.0, -d.orthogonal() * 13.0])
	draw_colored_polygon(tail, Color(SHEET, al))
	_pen.at(c, 0.0, Vector2.ONE * pop)
	_pen.rbox(-w * 0.5 + 4, -23, w, 54, 24, Color(0, 0, 0, 0.35 * al))
	_pen.rbox(-w * 0.5, -28, w, 54, 24, Color(SHEET, al))
	_pen.end()
	draw_set_transform(c, 0.0, Vector2.ONE * pop)
	_hand(Vector2(0, -2), h.text, 30, Color(PEN, al), 1)
	draw_set_transform(Vector2.ZERO)


func _pointers() -> void:
	var w = G.world
	if G.main.state != G.main.S.PLAY:
		return
	var near := Rect2(20, 150, 1880, 880)
	var few: bool = w.remaining() <= 14 and not w.room.has("boss")
	var by := {}
	for e in w.enemies:
		var q: Vector2 = G.to_screen(e.pos)
		if e.dead or near.has_point(q):
			continue
		if e.kind == E.BOSS:
			if e.bk != "arm" and e.bk != "hand" and e.bk != "board":
				_pointer(q, RED_PEN, 1.5, 1.0)
			continue
		if e.kind == E.PINATA:
			_pointer(q, G.PINK.lightened(0.2), 1.3, 1.0)
			continue
		var k := int(roundf((q - G.MID).angle() / TAU * 14.0))
		if not by.has(k):
			by[k] = [Vector2.ZERO, 0]
		by[k][0] += q
		by[k][1] += 1
	for k in by:
		var n: int = by[k][1]
		_pointer(by[k][0] / n, RED_PEN, 1.25 if few else 0.62 + 0.05 * minf(n, 10.0), 0.95 if few else 0.6)
	for k in w.picks:
		if k.kind in [1, 2, 3, 4] and k.fly <= 0.0:
			var q: Vector2 = G.to_screen(k.pos)
			if not near.has_point(q) and q.distance_to(G.MID) < 1900.0:
				_pointer(q, Color(0.86, 0.68, 0.24) if k.kind != 2 else Color(0.5, 0.72, 0.42), 0.85, 0.9)
	if G.show.challenge.get("id", "") == "spot":
		var q: Vector2 = G.to_screen(G.show.challenge.pos)
		if not near.has_point(q):
			_pointer(q, G.PAPER, 1.4, 1.0)


func _pointer(q: Vector2, c: Color, sc: float, al: float) -> void:
	var d := q - G.MID
	var at := Vector2(clampf(q.x, 34.0, 1886.0), clampf(q.y, 166.0, 1014.0))
	draw_set_transform(at + Vector2(3, 4), d.angle(), Vector2.ONE * sc)
	var pts := PackedVector2Array([Vector2(17, 0), Vector2(-5, -15), Vector2(-3, -6), Vector2(-19, -5), Vector2(-18, 6), Vector2(-3, 6), Vector2(-6, 15)])
	draw_colored_polygon(pts, Color(0, 0, 0, 0.45 * al))
	draw_set_transform(at, d.angle(), Vector2.ONE * sc)
	draw_colored_polygon(pts, Color(c, al))
	draw_set_transform(Vector2.ZERO)


func _boss_bar() -> void:
	var b = G.world.boss
	if b == null or b.dead or G.main.state != G.main.S.PLAY:
		return
	var h: Vector2 = b.total_hp()
	var p = _pen
	var f := clampf(h.x / maxf(h.y, 1.0), 0, 1)
	p.rbox(462, 1000, 1000, 30, 3, Color(0, 0, 0, 0.5))
	p.rbox(460, 997, 1000, 30, 3, Color(0.05, 0.045, 0.04))
	p.box(465, 1002, 990 * f, 20, Color(0.5, 0.09, 0.06))
	p.box(465, 1002, 990 * f, 6, Color(1, 1, 1, 0.1))
	for i in 9:
		p.box(465 + (i + 1) * 99.0, 1002, 2, 20, Color(0, 0, 0, 0.5))
	G.text(self, Vector2(960, 1012), Boss.NAMES[b.bk], 20, G.PAPER, 1, 5)


## Lower thirds from a character generator nobody has the manual for.
func _banner() -> void:
	if banners.is_empty():
		return
	var b: Dictionary = banners[0]
	var a := minf(clampf(b.t * 9.0, 0, 1), clampf((b.dur - b.t) * 6.0, 0, 1))
	if b.big:
		var size := mini(104, int(1500.0 / maxf(8.0, b.text.length()) * 1.6))
		draw_rect(Rect2(0, 360, 1920, 170 if b.sub != "" else 130), Color(0.03, 0.028, 0.026, 0.84 * a))
		_stripes(Rect2(0, 344, 1920, 16), a)
		G.text(self, Vector2(964, 430), b.text, size, Color(0, 0, 0, a))
		G.text(self, Vector2(960, 426), b.text, size, Color(b.col.lerp(G.PAPER, 0.35), a))
		if b.sub != "":
			_ui(Vector2(960, 500), b.sub, 28, Color(G.PAPER, a))
		return
	var size := 34
	var w: float = maxf(G.font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, G.font_ui.get_string_size(b.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x) + 60.0
	var hh := 84.0 if b.sub != "" else 54.0
	var y := 940.0 - hh
	draw_rect(Rect2(140, y, w, hh), Color(0.15, 0.09, 0.25, 0.93 * a))
	draw_rect(Rect2(140, y, w, 3), Color(0.62, 0.6, 0.52, a))
	_stripes(Rect2(140, y - 9, w, 9), a)
	G.text(self, Vector2(172, y + 30), b.text, size, Color(0, 0, 0, a), 0)
	G.text(self, Vector2(170, y + 28), b.text, size, Color(G.PAPER, a), 0)
	if b.sub != "":
		G.text(self, Vector2(170, y + 62), b.sub, 21, Color(0.78, 0.76, 0.68, a), 0, 0, G.INK, G.font_ui)


func _strikes() -> void:
	for s in stamps:
		var k: float = s[0]
		var a := clampf((1.0 - k) * 3.0, 0, 1) * 0.85
		var n: int = s[1]
		for i in n:
			var c := Vector2(960 + (i - (n - 1) * 0.5) * 130, 250)
			draw_rect(Rect2(c - Vector2(52, 52), Vector2(108, 108)), Color(0, 0, 0, a * 0.5))
			draw_rect(Rect2(c - Vector2(56, 56), Vector2(108, 108)), Color(0.5, 0.06, 0.045, a))
			G.text(self, c - Vector2(2, 0), "X", 104, Color(G.PAPER, a))


# ---------------------------------------------------------------- cards

func _load_screen() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.03, 0.03, 0.03))
	var cols := [Color(0.62, 0.62, 0.6), Color(0.6, 0.57, 0.16), Color(0.18, 0.52, 0.53), Color(0.19, 0.5, 0.17), Color(0.5, 0.18, 0.47), Color(0.52, 0.14, 0.11), Color(0.13, 0.15, 0.45)]
	for i in 7:
		draw_rect(Rect2(i * 1920.0 / 7.0, 0, 1920.0 / 7.0 + 1, 760), cols[i].darkened(0.25))
	draw_rect(Rect2(0, 760, 1920, 320), Color(0.06, 0.06, 0.065))
	draw_rect(Rect2(420, 400, 1080, 240), Color(0.03, 0.03, 0.03, 0.96))
	G.text(self, Vector2(960, 466), "PLEASE STAND BY", 74, G.PAPER)
	var tips := ["Plugging everything into one socket...", "Asking the audience to sit nearer the front...", "Peeling the price stickers off the prizes...", "Moving a filing cabinet away from the fire exit...", "Hanging an arrow over somebody...", "Telling the extras it is a cooking show..."]
	G.text(self, Vector2(960, 546), tips[int(Sfx.progress * (tips.size() - 0.01))], 26, Color(0.76, 0.74, 0.67), 1, 0, G.INK, G.font_cc)
	draw_rect(Rect2(560, 590, 800, 14), Color(0.16, 0.16, 0.15))
	draw_rect(Rect2(560, 590, 800 * Sfx.progress, 14), Color(0.62, 0.45, 0.13))


## Letters cut out of whatever was in the skip.
func _letter(c: Vector2, s: String, size: float, i: int) -> void:
	var rot := sin(i * 4.7 + 0.6) * 0.06 + sin(t * 0.7 + i) * 0.006
	var bg: Color = [Color(0.62, 0.17, 0.36), Color(0.62, 0.46, 0.28), Color(0.76, 0.56, 0.18), Color(0.12, 0.42, 0.45), Color(0.36, 0.23, 0.48)][(i * 3) % 5]
	var w := size * 0.72
	draw_line(c + Vector2(-w * 0.3, -size * 0.5), Vector2(c.x - w * 0.3, 0), Color(0.03, 0.03, 0.03), 2.0)
	draw_line(c + Vector2(w * 0.3, -size * 0.5), Vector2(c.x + w * 0.3, 0), Color(0.03, 0.03, 0.03), 2.0)
	draw_set_transform(c, rot)
	draw_rect(Rect2(-w * 0.5 + 8, -size * 0.5 + 11, w, size), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(-w * 0.5, -size * 0.5, w, size), bg)
	draw_rect(Rect2(-w * 0.5, -size * 0.5, w, 5), Color(1, 1, 1, 0.16))
	draw_rect(Rect2(-w * 0.5, size * 0.5 - 7, w, 7), Color(0, 0, 0, 0.25))
	for j in 3:  # corrugation showing through
		draw_line(Vector2(-w * 0.5, -size * 0.2 + j * size * 0.24), Vector2(w * 0.5, -size * 0.2 + j * size * 0.24 + 2), Color(0, 0, 0, 0.09), 3.0)
	G.text(self, Vector2(3, 5), s, int(size * 0.92), Color(0, 0, 0, 0.45))
	G.text(self, Vector2.ZERO, s, int(size * 0.92), SHEET if bg.get_luminance() < 0.42 else Color(0.09, 0.075, 0.065))
	draw_set_transform(Vector2.ZERO)


func _title() -> void:
	var p = _pen
	_dim(0.5)
	# a sunset, cut out of four sheets of card
	for i in 11:
		var y0 := 70.0 + i * 44.0
		var hh := 44.0 - i * 2.6
		var pts := PackedVector2Array()
		for q in 9:
			var yy := y0 + hh * q / 8.0
			pts.append(Vector2(960 + sqrt(maxf(0.0, 90000.0 * 1.0 - pow(yy - 330.0, 2.0))) * 1.75, yy))
		for q in 9:
			pts.append(Vector2(1920 - pts[8 - q].x, pts[8 - q].y))
		if pts[4].x > 1000.0:
			draw_colored_polygon(pts, Color(0.74, 0.50, 0.14).lerp(Color(0.60, 0.13, 0.36), i / 10.0) * Color(1, 1, 1, 0.8))
	_stripes(Rect2(0, 556, 1920, 26), 0.85)
	_osd("PLAY", 0)
	var w1 := "PUBLIC"
	var w2 := "EXCESS"
	for i in 6:
		_letter(Vector2(960 + (i - 2.5) * 158, 190 + sin(i * 2.1) * 7), w1[i], 200, i)
	for i in 6:
		_letter(Vector2(960 + (i - 2.5) * 158, 408 + sin(i * 1.7 + 1.0) * 6), w2[i], 200, i + 9)
	_wall_clock(Vector2(1540, 300), 84)
	Props.tape(p, Vector2(960, 535), TAGLINES[int(t / 7.0) % TAGLINES.size()], 25, -0.012)
	for i in MENU.size():
		var on: bool = G.main.menu_i == i
		var y := 640.0 + i * 66.0
		if on:
			Props.tape(p, Vector2(960, y), MENU[i], 37, 0.012 * (1 if i % 2 else -1))
		else:
			_hand(Vector2(962, y + 2), MENU[i], 33, Color(0, 0, 0, 0.8), 1)
			_hand(Vector2(960, y), MENU[i], 33, Color(0.78, 0.75, 0.66), 1)
	_ui(Vector2(960, 1010), "best clout: " + G.commas(G.hi), 23, Color(0.76, 0.7, 0.55))
	var pads := Input.get_connected_joypads().size()
	G.text(self, Vector2(1896, 1056), "%d gamepad%s detected" % [pads, "" if pads == 1 else "s"], 18, Color(1, 1, 1, 0.4), 2, 0, G.INK, G.font_ui)


func _wall_clock(c: Vector2, r: float) -> void:
	var p = _pen
	p.at(c, 0.06)
	p.circ(Vector2(7, 10), r, Color(0, 0, 0, 0.5))
	p.circ(Vector2.ZERO, r, Color(0.09, 0.088, 0.085))
	p.circ(Vector2.ZERO, r - 9, Color(0.82, 0.78, 0.66))
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12)
		p.ln(d * (r - 11), d * (r - 20), 4 if i % 3 == 0 else 2, Color(0.1, 0.09, 0.08))
	p.ln(Vector2(0, 9), Vector2(0, -r * 0.5), 7, Color(0.07, 0.065, 0.06))
	p.ln(Vector2(2, 10), Vector2(-r * 0.09, -r * 0.72), 4.5, Color(0.07, 0.065, 0.06))
	var sd := Vector2.from_angle(floorf(t) * TAU / 60.0 - PI * 0.5)
	p.ln(-sd * 14, sd * (r - 16), 2, Color(0.65, 0.1, 0.07))
	p.circ(Vector2.ZERO, 5.5, Color(0.07, 0.065, 0.06))
	p.end()


## Station colours.
func _stripes(r: Rect2, a: float) -> void:
	var cs := [Color(0.62, 0.16, 0.37), Color(0.74, 0.36, 0.13), Color(0.78, 0.60, 0.20), Color(0.13, 0.46, 0.48)]
	for i in 4:
		draw_rect(Rect2(r.position.x, r.position.y + r.size.y * i / 4.0, r.size.x, r.size.y / 4.0), Color(cs[i], a))


## Somebody is taping this. mode: 0 play, 1 pause
func _osd(s: String, mode: int, y := 60.0) -> void:
	var c := Color(0.86, 0.88, 0.84, 0.85)
	for o in [Vector2(3, 3), Vector2.ZERO]:
		var k := Color(0, 0, 0, 0.7) if o != Vector2.ZERO else c
		G.text(self, Vector2(56, y) + o, s, 40, k, 0, 0, G.INK, G.font_cc)
		var x := 70.0 + G.font_cc.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		if mode == 0:
			draw_colored_polygon(PackedVector2Array([Vector2(x, y - 14) + o, Vector2(x + 24, y) + o, Vector2(x, y + 14) + o]), k)
		else:
			draw_rect(Rect2(Vector2(x, y - 14) + o, Vector2(8, 28)), k)
			draw_rect(Rect2(Vector2(x + 14, y - 14) + o, Vector2(8, 28)), k)
		var n := int(t)
		G.text(self, Vector2(56, y + 44) + o, "SP  %d:%02d:%02d" % [n / 3600, n / 60 % 60, n % 60], 28, k, 0, 0, G.INK, G.font_cc)
		G.text(self, Vector2(56, y + 80) + o, "DEC 24 1987", 28, k, 0, 0, G.INK, G.font_cc)


## The slate.
func _intro() -> void:
	_osd("PLAY", 0, 190.0)
	var k: float = G.main.st
	var r: Dictionary = G.world.room
	var isb: bool = r.has("boss")
	var inn := 1.0 - pow(1.0 - minf(1.0, k * 3.2), 3.0)
	var out := pow(clampf((k - 2.5) * 3.0, 0, 1), 2.0)
	var o := Vector2(960, lerpf(1500.0, 590.0, inn) + out * 900.0)
	var rot := -0.02 + 0.015 * sin(k * 2.0)
	draw_set_transform(o, rot)
	draw_rect(Rect2(-468, -206, 960, 430), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(-480, -220, 960, 430), Color(0.085, 0.09, 0.088))
	draw_rect(Rect2(-480, -220, 960, 430), Color(0.36, 0.28, 0.18), false, 9.0)
	for q in [[-300, 90, 260, 26], [120, -40, 300, 30], [-60, 140, 420, 22]]:  # last week's chalk
		draw_rect(Rect2(q[0], q[1], q[2], q[3]), Color(1, 1, 1, 0.025))
	_sticks(0.0, 0.0)
	var chalk := Color(0.86, 0.86, 0.8, 0.94)
	var lab := Color(0.6, 0.6, 0.55)
	draw_line(Vector2(-476, -100), Vector2(476, -100), Color(0.5, 0.5, 0.46), 2)
	draw_line(Vector2(-476, 118), Vector2(476, 118), Color(0.5, 0.5, 0.46), 2)
	for x in [-160.0, 160.0]:
		draw_line(Vector2(x, -176), Vector2(x, -100), Color(0.5, 0.5, 0.46), 2)
	var place: Dictionary = Rooms.SETTINGS[G.main.here().set]
	for q in [[-466.0, "SCENE", str(r.act + 1)], [-146.0, "TAKE", str(G.main.round_i + 1)], [174.0, "SOUND", "probably"]]:
		G.text(self, Vector2(q[0], -160), q[1], 17, lab, 0, 0, G.INK, G.font_ui)
		_hand(Vector2(q[0] + 170, -132), q[2], 40, chalk, 1)
	_hand(Vector2(0, -64), (Rooms.ACTS[r.act].name if isb else place.name).to_lower(), 27, Color(chalk, 0.7), 1)
	_hand(Vector2(0, 8), r.name.to_lower(), mini(62, int(1220.0 / r.name.length())), chalk if not isb else Color(0.9, 0.5, 0.42), 1)
	_hand(Vector2(0, 78), r.tag, mini(27, int(1500.0 / r.tag.length())), Color(chalk, 0.75), 1)
	if G.world.twist != "none":
		var tw: Dictionary = Rooms.TWISTS.filter(func(x): return x.id == G.world.twist)[0]
		_hand(Vector2(0, 162), "note: " + tw.name.to_lower(), 32, Color(0.88, 0.7, 0.35), 1)
	elif not isb:
		_hand(Vector2(0, 162), place.rule, 30, Color(0.62, 0.8, 0.62), 1)
	else:
		G.text(self, Vector2(-466, 162), "PROD.  PUBLIC EXCESS      DIR.  resigned", 22, lab, 0, 0, G.INK, G.font_ui)
	# clap
	var open := 0.32 * (1.0 - pow(clampf((k - 1.95) * 9.0, 0, 1), 2.0))
	draw_set_transform_matrix(Transform2D(rot, o) * Transform2D(-open, Vector2(-480, -222)))
	_sticks(480.0, -44.0)
	draw_set_transform(Vector2.ZERO)


func _sticks(ox: float, oy: float) -> void:
	draw_rect(Rect2(-480 + ox, -220 + oy + (222 if ox > 0.0 else 0), 960, 42), Color(0.82, 0.8, 0.72))
	var y := -220 + oy + (222 if ox > 0.0 else 0)
	for i in 9:
		var x := -470.0 + ox + i * 108.0
		var s := 24.0 if ox > 0.0 else -24.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + maxf(0, s), y), Vector2(x + 52 + maxf(0, s), y), Vector2(x + 52 + maxf(0, -s), y + 42), Vector2(x + maxf(0, -s), y + 42)]), Color(0.07, 0.07, 0.07))


func _clear() -> void:
	var k: float = G.main.st
	if k < 0.5:
		return
	var e := 1.0 - pow(1.0 - minf(1.0, (k - 0.5) * 3.5), 3.0)
	draw_set_transform(Vector2(960, lerpf(1400, 430, e)), -0.018)
	_paper(Rect2(-430, -140, 860, 280), SHEET, false)
	_hand(Vector2(0, -70), "that's a wrap", 72, PEN, 1)
	if k > 1.1:
		_hand(Vector2(0, 26), "room bonus  +" + G.commas(G.main.room_bonus), 36, RED_PEN, 1)
	if k > 1.6:
		_hand(Vector2(0, 88), G.main.room_note.to_lower(), 24, Color(PEN, 0.8), 1)
	draw_set_transform(Vector2.ZERO)


## What it says on each door, held up by a runner.
func _doors() -> void:
	var m = G.main
	var p = _pen
	var pop := 1.0 - pow(1.0 - clampf(m.st * 3.0, 0, 1), 3.0)
	for e in G.world.exits:
		if not e.unlocked:
			continue
		var node: Dictionary = m.map.cols[m.map.at.x + 1][e.row]
		var q: Vector2 = G.to_screen(e.pos)
		var c: Vector2 = q - e.dir * Vector2(250, 128)
		c = Vector2(clampf(c.x, 240.0, 1680.0), clampf(c.y, 236.0, 928.0))
		var nr := 1.0
		for pl in G.world.players:  # do not stand in front of the talent
			if pl.alive():
				nr = minf(nr, clampf((G.to_screen(pl.pos).distance_to(c) - 90.0) / 90.0, 0.25, 1.0))
		var place: Dictionary = Rooms.SETTINGS[node.set]
		var nm: String = "somewhere" if node.mystery else (Rooms.get_room(m.round_i + 1).name if node.boss else place.name)
		var rule: String = "spin the wheel. double bonus" if node.mystery else ("the boss. bring a will" if node.boss else place.rule)
		draw_set_transform(c, 0.02 * sin(t * 2.0 + e.dir.angle()), Vector2.ONE * pop)
		draw_rect(Rect2(-188, -48, 390, 108), Color(0, 0, 0, 0.42 * nr))
		draw_rect(Rect2(-196, -56, 390, 108), Color(SHEET, nr))
		draw_rect(Rect2(-196, -56, 104, 108), Color(RED_PEN if node.boss else (Color(0.36, 0.23, 0.48) if node.mystery else Color(place.paint.darkened(0.1))), nr))
		_hand(Vector2(-80, -20), nm.to_lower(), mini(31, int(430.0 / nm.length())), Color(PEN, nr))
		_hand(Vector2(-80, 22), rule, mini(20, int(440.0 / rule.length())), Color(RED_PEN, nr))
		p.at(c + Vector2(-144, -2), 0.0, Vector2(1.45, 1.45))
		_symbol("boss" if node.boss else ("?" if node.mystery else node.set), Color(SHEET, nr))
		# the arrow
		p.at(c + e.dir * (Vector2(226, 86) + Vector2.ONE * 7.0 * sin(t * 7.0)), e.dir.angle())
		p.poly(PackedVector2Array([Vector2(24, 0), Vector2(-8, -24), Vector2(-8, -9), Vector2(-26, -9), Vector2(-26, 9), Vector2(-8, 9), Vector2(-8, 24)]), Color(0.45, 0.85, 0.45))
		p.end()
	draw_set_transform(Vector2.ZERO)
	_ui(Vector2(1610, 1000), "CHOOSE AN EXIT  %d" % maxi(0, ceili(m.DITHER - m.st)), 32, G.PAPER if m.st < m.DITHER - 5.0 or fmod(t, 0.4) < 0.2 else RED_PEN.lightened(0.4))


## Price tags.
func _shop() -> void:
	var w = G.world
	if w.stock.is_empty():
		return
	var pop := 1.0 - pow(1.0 - clampf(G.main.st * 2.5 - 0.3, 0, 1), 3.0)
	var top := INF
	for s in w.stock:
		var q: Vector2 = G.to_screen(s.pos)
		top = minf(top, q.y)
		var c := q + Vector2(0, 92)
		var al := 1.0
		for pl in w.players:
			if pl.alive() and G.to_screen(pl.pos).distance_to(c) < 80.0:
				al = 0.45
		var rich: bool = G.show.clout >= w.Shop.price(s)
		draw_set_transform(c, 0.03 * sin(s.pos.x), Vector2.ONE * pop)
		draw_rect(Rect2(-100, -40, 210, 104), Color(0, 0, 0, 0.4 * al))
		draw_rect(Rect2(-105, -46, 210, 104), Color(SHEET, al))
		_hand(Vector2(0, -24), s.nm, mini(24, int(355.0 / s.nm.length())), Color(PEN, al), 1)
		_hand(Vector2(0, 4), s.joke, mini(18, int(365.0 / s.joke.length())), Color(G.INK, 0.75 * al), 1)
		G.text(self, Vector2(0, 36), G.commas(s.paid if s.sold else w.Shop.price(s)), 29, Color(Color(0.1, 0.4, 0.14) if rich or s.sold else RED_PEN, al), 1)
		if s.sold:
			Props.tape(_pen, c + Vector2(-52, -14), "sold", 26, -0.2, Color(0.75, 0.2, 0.14), G.PAPER)
			_pen.end()
	draw_set_transform(Vector2.ZERO)
	if pop > 0.9:
		var mid: float = G.to_screen(G.CENTER).x
		Props.tape(_pen, Vector2(mid, top - 92), "dazz's gift shop: stand on it, you bought it", 25, -0.012, Color(0.86, 0.74, 0.36), RED_PEN)
		_pen.end()
		draw_set_transform(Vector2.ZERO)


## The floor plan. In on the left, boss at the far side.
func _map(o: Vector2) -> void:
	var m = G.main
	var p = _pen
	var at_: Vector2i = m.map.at
	var pos := func(c: int, r: int) -> Vector2: return Vector2(50 + c * 82, 74 + r * 56)
	draw_set_transform(o, -0.012)
	_paper(Rect2(0, 0, 432, 236), SHEET, false)
	_hand(Vector2(16, 24), "floor plan (do not photocopy)", 17, Color(PEN, 0.75))
	for c in 4:
		for r in 3:
			if m.map.cols[c][r] == null:
				continue
			for r2 in 3:
				var n = m.map.cols[c + 1][r2]
				if n == null or (absi(r2 - r) > 1 and not n.boss):
					continue
				var a: Vector2 = pos.call(c, r)
				var b: Vector2 = pos.call(c + 1, r2)
				var walked: bool = m.map.path.has(Vector2i(c, r)) and m.map.path.has(Vector2i(c + 1, r2))
				var next: bool = at_ == Vector2i(c, r)
				draw_line(a, b, Color(RED_PEN, 0.95) if walked else Color(PEN, 0.75 if next else 0.2), 5.0 if walked else (3.0 if next else 2.0), true)
	for c in 5:
		for r in 3:
			var n = m.map.cols[c][r]
			if n == null:
				continue
			var q: Vector2 = pos.call(c, r)
			var been: bool = m.map.path.has(Vector2i(c, r))
			var gone: bool = c <= at_.x and not been
			var bg: Color = RED_PEN if n.boss else (Color(0.36, 0.23, 0.48) if n.mystery and not been else Rooms.SETTINGS[n.set].paint.darkened(0.1))
			var s := 25.0 if n.boss else 21.0
			draw_rect(Rect2(q - Vector2(s, s), Vector2(s, s) * 2.0), Color(bg.lerp(SHEET, 0.72 if gone else 0.0), 1.0))
			p.at(o + q.rotated(-0.012), -0.012, Vector2(0.62, 0.62) * s / 21.0)
			_symbol("boss" if n.boss else ("?" if n.mystery and not been else n.set), Color(SHEET, 0.5 if gone else 1.0))
			p.end()
			draw_set_transform(o, -0.012)
			if Vector2i(c, r) == at_:
				draw_arc(q, 34.0 + 2.0 * sin(t * 5.0), 0.2, TAU - 0.1, 32, RED_PEN, 4.0, true)
	draw_set_transform(Vector2.ZERO)


## Door symbols, about 60 across, centred. The pen must already be in place.
func _symbol(id: String, c: Color) -> void:
	var p = _pen
	var hole := Color(0, 0, 0, 0.55 * c.a)
	match id:
		"boss": p.circ(Vector2(0, -5), 21, c); p.rbox(-12, 8, 24, 16, 4, c); p.circ(Vector2(-8, -5), 6, hole); p.circ(Vector2(8, -5), 6, hole); p.box(-5, 14, 2, 9, hole); p.box(3, 14, 2, 9, hole)
		"?": p.ring(Vector2(0, -9), 12, 7, c, -PI * 0.95, PI * 0.45); p.ln(Vector2(2, 2), Vector2(0, 10), 7, c); p.circ(Vector2(0, 21), 4.5, c)
		"arcade": p.rbox(-22, 10, 44, 13, 4, c); p.ln(Vector2(0, 12), Vector2(7, -12), 6, c); p.circ(Vector2(8, -15), 10, c); p.circ(Vector2(-13, 9), 4, c)
		"kitchen": p.circ(Vector2(-7, 4), 18, c); p.circ(Vector2(-7, 4), 13, hole); p.ln(Vector2(6, -9), Vector2(25, -25), 8, c); p.circ(Vector2(-9, 5), 6, c)
		"disco":
			p.ln(Vector2(0, -28), Vector2(0, -14), 3, c); p.circ(Vector2(0, 5), 20, c)
			for i in 3:
				p.ln(Vector2(-18, -4 + i * 9), Vector2(18, -4 + i * 9), 2, hole); p.ln(Vector2(-9 + i * 9, -13), Vector2(-9 + i * 9, 23), 2, hole)
		"beach": p.poly(PackedVector2Array([Vector2(-26, 0), Vector2(-19, -14), Vector2(-7, -22), Vector2(7, -22), Vector2(19, -14), Vector2(26, 0)]), c); p.ln(Vector2(0, -2), Vector2(0, 25), 4, c); p.ln(Vector2(-22, 25), Vector2(22, 25), 4, c)
		"carpark": p.rbox(-26, -3, 52, 16, 5, c); p.poly(PackedVector2Array([Vector2(-17, -3), Vector2(-10, -17), Vector2(11, -17), Vector2(18, -3)]), c); p.circ(Vector2(-14, 14), 7, c); p.circ(Vector2(14, 14), 7, c); p.circ(Vector2(-14, 14), 3, hole); p.circ(Vector2(14, 14), 3, hole)
		"storm": p.poly(PackedVector2Array([Vector2(6, -27), Vector2(-15, 4), Vector2(-1, 4)]), c); p.poly(PackedVector2Array([Vector2(-6, 27), Vector2(15, -4), Vector2(1, -4)]), c)
		"ice":
			for i in 6:
				var d := Vector2.from_angle(i * PI / 3.0); p.ln(Vector2.ZERO, d * 26.0, 4, c); p.ln(d * 16.0, d * 16.0 + d.rotated(0.8) * 9.0, 3, c); p.ln(d * 16.0, d * 16.0 + d.rotated(-0.8) * 9.0, 3, c)
		"moon": p.ring(Vector2(0, 0), 16, 13, c, PI * 0.35, PI * 1.65); p.star(Vector2(15, 0), 9, c)
		"graveyard": p.rbox(-16, -24, 32, 40, 14, c); p.box(-16, 0, 32, 23, c); p.box(-2, -15, 4, 22, hole); p.box(-8, -9, 16, 4, hole); p.box(-25, 21, 50, 4, c)
		"penthouse": p.poly(PackedVector2Array([Vector2(-25, -14), Vector2(-12, 2), Vector2(0, -22), Vector2(12, 2), Vector2(25, -14), Vector2(20, 18), Vector2(-20, 18)]), c); p.box(-20, 20, 40, 5, c)


func _wheel() -> void:
	var p = _pen
	var m = G.main
	_dim(minf(0.72, m.st * 2.0))
	var c := Vector2(960, 610)
	var n := Rooms.TWISTS.size()
	var rad := 335.0
	var cols := [Color(0.5, 0.15, 0.1), Color(0.62, 0.55, 0.4), Color(0.18, 0.28, 0.32), Color(0.6, 0.43, 0.14), Color(0.27, 0.31, 0.17)]
	p.at(c)
	p.circ(Vector2(12, 18), rad + 22, Color(0, 0, 0, 0.5))
	p.circ(Vector2.ZERO, rad + 20, Color(0.3, 0.21, 0.125))
	p.circ(Vector2.ZERO, rad + 14, Color(0.42, 0.31, 0.19))
	for i in n:
		var a0: float = m.wheel_a + i * TAU / n
		var pts := PackedVector2Array([Vector2.ZERO])
		for j in 17:
			pts.append(Vector2.from_angle(a0 + TAU / n * j / 16.0) * rad)
		p.poly(pts, cols[i % 5])
	for i in 6:  # wood grain and old varnish
		p.ring(Vector2.ZERO, 70 + i * 48, 2, Color(0, 0, 0, 0.12), m.wheel_a + i, m.wheel_a + i + 4.4)
	for i in n:
		var a0: float = m.wheel_a + i * TAU / n
		p.at(c)
		p.ln(Vector2.ZERO, Vector2.from_angle(a0) * rad, 3, Color(0.06, 0.05, 0.045))
		p.circ(Vector2.from_angle(a0) * (rad + 8), 5, Color(0.55, 0.55, 0.56))
		draw_set_transform(c, a0 + PI / n)
		var nm: String = Rooms.TWISTS[i].name
		G.text(self, Vector2(rad - 18, 0), nm, mini(28, int(400.0 / nm.length()) + 6), SHEET if i % 5 != 1 else G.INK, 2)
	p.at(c)
	p.circ(Vector2.ZERO, 44, Color(0.24, 0.17, 0.1))
	p.circ(Vector2.ZERO, 14, Color(0.5, 0.5, 0.5))
	p.ln(Vector2(-8, -5), Vector2(8, 5), 3, Color(0.12, 0.12, 0.12))
	p.at(c + Vector2(0, -rad - 14), sin(m.wheel_a * n * 1.0) * 0.12 * minf(1.0, m.wheel_v))
	p.poly(PackedVector2Array([Vector2(-20, -50), Vector2(28, -50), Vector2(4, 34)]), Color(0, 0, 0, 0.5))
	p.poly(PackedVector2Array([Vector2(-24, -54), Vector2(24, -54), Vector2(0, 30)]), Color(0.66, 0.62, 0.52))
	p.end()
	Props.tape(p, Vector2(960, 172), "the wheel of oh no", 50, -0.015)
	if m.wheel_state == 0:
		if fmod(t, 0.9) < 0.65:
			_ui(Vector2(960, 1006), "SHOOT TO STOP THE WHEEL", 36)
	elif m.wheel_state == 2:
		var tw: Dictionary = Rooms.TWISTS[m.wheel_pick]
		draw_set_transform(Vector2(960, 610), -0.02)
		_paper(Rect2(-480, -100, 960, 200), SHEET, false)
		_hand(Vector2(0, -28), tw.name.to_lower(), 60, RED_PEN, 1)
		_hand(Vector2(0, 52), tw.desc.to_lower(), 27, PEN, 1)
		draw_set_transform(Vector2.ZERO)


## Local advertising. Shot on the same afternoon, in the same car park.
func _ad() -> void:
	var p = _pen
	var ad: Dictionary = ADS[G.main.ad_i % ADS.size()]
	var k: float = G.main.ad_t
	for i in 27:
		draw_rect(Rect2(0, i * 40, 1920, 41), ad.b.lerp(ad.b.darkened(0.55), i / 26.0))
	p.at(Vector2(963, 336), 0.0, Vector2(3.4, 3.4))
	p.ell(Vector2(4, 48), 64, 9, Color(0, 0, 0, 0.35))
	p.o = 1.2
	p.at(Vector2(960, 330), sin(t * 1.4) * 0.02, Vector2(3.4, 3.4))
	match int(ad.icon):
		0:
			p.orbox(-26, -40, 52, 78, 4, ad.a)
			p.eyes(Vector2(0, -8), 11, 9, Vector2.from_angle(t), true)
			p.opoly(PackedVector2Array([Vector2(-20, 10), Vector2(20, 10), Vector2(14, 28), Vector2(-14, 28)]), Color(0.3, 0.0, 0.05))
			for i in 5:
				p.poly(PackedVector2Array([Vector2(-18 + i * 7.4, 10), Vector2(-11 + i * 7.4, 10), Vector2(-14.5 + i * 7.4, 17)]), Color.WHITE)
		1:
			p.orbox(-19, -36, 38, 72, 8, ad.a); p.txt(Vector2(0, -6), "GRUB", 15, G.INK); p.txt(Vector2(0, 12), "COLA", 14, G.PINK)
			p.oln(Vector2(0, -36), Vector2(8 + sin(t * 8) * 6, -54), 8, Color(1.0, 0.8, 0.7))
			p.circ(Vector2(9 + sin(t * 8) * 6, -56), 1.6, G.INK)
		2:
			p.oell(Vector2(0, 28), 46, 12, Color(1.0, 0.85, 0.5)); p.oln(Vector2(0, 24), Vector2(8, -18), 7, Color(0.5, 0.3, 0.15))
			for i in 5:
				p.oell(Vector2(8, -20) + Vector2.from_angle(PI + i * 0.78 + sin(t * 2) * 0.1) * 17, 14, 5, Color(0.2, 0.7, 0.3))
			p.opoly(PackedVector2Array([Vector2(-52, 40), Vector2(-42, 14), Vector2(-30, 40)]), Color(0.5, 0.6, 0.7))
		3:
			for i in 4:
				var o: Transform2D = p.sub(Vector2(-36 + i * 24, 0), sin(t * 4.0 + i) * 0.25)
				p.orbox(-6, -20, 12, 44, 5, [Color(0.95, 0.7, 0.5), Color(0.5, 0.8, 0.5), Color(0.6, 0.6, 1.0), Color(0.8, 0.8, 0.85)][i]); p.oc(Vector2(0, -26), 9, [Color(0.95, 0.7, 0.5), Color(0.5, 0.8, 0.5), Color(0.6, 0.6, 1.0), Color(0.8, 0.8, 0.85)][i])
				p.pop(o)
		4:
			p.orbox(-50, -4, 100, 28, 10, Color.WHITE); p.orbox(-46, -18, 30, 18, 8, ad.a); p.eyes(Vector2(10, 8), 10, 7, Vector2.from_angle(t * 0.6), true); p.txt(Vector2(36, -26 - fmod(t * 14, 16)), "Z", 18, ad.a)
		5:
			var y := -6.0 * absf(sin(t * 4.0))
			p.opoly(PackedVector2Array([Vector2(-14, -44 + y), Vector2(14, -44 + y), Vector2(14, -14 + y), Vector2(28, -14 + y), Vector2(0, 14 + y), Vector2(-28, -14 + y), Vector2(-14, -14 + y)]), ad.a)
			p.txt(Vector2(0, -26 + y), "YOU", 12, G.INK)
			p.oc(Vector2(0, 30), 10, Color(0.95, 0.75, 0.6)); p.eyes(Vector2(0, 28), 4, 3.4, Vector2.UP)
		6:
			p.orbox(24, -46, 34, 88, 2, Color(0.42, 0.28, 0.16)); p.oc(Vector2(31, 2), 3.4, G.GOLD)
			p.ln(Vector2(31, 2), Vector2(-24, 10 + sin(t * 9.0) * 1.5), 1.4, G.PAPER)
			p.orbox(-46, -24, 40, 34, 13, Color(0.95, 0.93, 0.84)); p.orbox(-44, 4, 14, 26, 6, Color(0.95, 0.93, 0.84)); p.orbox(-22, 4, 14, 26, 6, Color(0.95, 0.93, 0.84))
			p.eyes(Vector2(-26, -8), 8, 6.5, Vector2.RIGHT); p.circ(Vector2(-26, 5), 3.6, Color(0.3, 0.05, 0.06))
		7:
			var o: Transform2D = p.sub(Vector2(0, 40), 0.16 + 0.05 * sin(t * 1.7))
			p.orbox(-28, -62, 56, 62, 2, ad.a); p.opoly(PackedVector2Array([Vector2(-36, -62), Vector2(0, -88), Vector2(36, -62)]), Color(0.36, 0.16, 0.12))
			p.orbox(-7, -24, 14, 24, 2, Color(0.25, 0.17, 0.1)); p.orbox(-21, -50, 12, 12, 1, Color(0.6, 0.75, 0.8)); p.orbox(9, -50, 12, 12, 1, Color(0.6, 0.75, 0.8))
			p.pop(o)
			p.oln(Vector2(46, 40), Vector2(24, 2), 5, Color(0.5, 0.36, 0.2))
		8:
			p.orbox(-34, -14, 68, 50, 6, ad.a); p.oell(Vector2(0, -16), 38, 10, Color(0.96, 0.93, 0.84)); p.oell(Vector2(6, -24), 18, 9, Color(0.96, 0.93, 0.84))
			p.txt(Vector2(0, 12), "LARD", 20, G.INK); p.oln(Vector2(12, -26), Vector2(30, -56), 4, Color(0.7, 0.7, 0.72))
	p.end()
	p.o = 3.5
	draw_rect(Rect2(0, 590, 1920, 122), Color(0, 0, 0, 0.42))
	G.text(self, Vector2(965, 656), ad.brand, 104, Color(0, 0, 0, 0.75))
	G.text(self, Vector2(960, 650), ad.brand, 104, ad.a.lightened(0.3))
	if k > 0.5:
		_ui(Vector2(960, 776), ad.line, 42)
	if k > 1.2:
		_ui(Vector2(960, 842), ad.small, 24, Color(G.PAPER, 0.75))
	G.text(self, Vector2(1890, 1044), "FIRE TO SKIP", 20, Color(1, 1, 1, 0.5), 2, 0, G.INK, G.font_cc)
	G.text(self, Vector2(30, 1044), "PAID PROGRAMMING", 20, Color(1, 1, 1, 0.5), 0, 0, G.INK, G.font_cc)


func _continue() -> void:
	_dim(minf(0.66, G.main.st))
	var left := clampi(9 - int(maxf(0.0, G.main.st - 1.0)), 0, 9)
	draw_set_transform(Vector2(960, 560), 0.012)
	_paper(Rect2(-450, -330, 900, 660))
	G.text(self, Vector2(-400, -286), "FORM 27-B: RENEWAL OF CONTRACT", 25, G.INK, 0, 0, G.INK, G.font_ui)
	draw_line(Vector2(-400, -262), Vector2(400, -262), G.INK, 2)
	_hand(Vector2(-400, -200), "the contestant agrees to be shot at again.", 29)
	_hand(Vector2(-400, -138), "cost: half their clout.", 29)
	_hand(Vector2(-400, -76), "understudies left in the van: %d" % G.main.credits, 29)
	G.text(self, Vector2(0, 74), str(left), 190, Color(RED_PEN, 0.9))
	draw_line(Vector2(-400, 244), Vector2(180, 244), G.INK, 2)
	_hand(Vector2(-400, 302), CLAUSES[G.main.credits % CLAUSES.size()], 19, Color(PEN, 0.8))
	G.text(self, Vector2(-400, 266), "SIGN HERE (FIRE)", 20, G.INK, 0, 0, G.INK, G.font_ui)
	if fmod(t, 0.9) < 0.6:
		_hand(Vector2(-396, 214), "x", 42, RED_PEN)
	draw_set_transform(Vector2.ZERO)


## Final invoice.
func _over() -> void:
	var p = _pen
	var show = G.show
	var k: float = G.main.st
	var won: bool = G.main.won
	_dim(minf(0.7, k))
	var e := 1.0 - pow(1.0 - minf(1.0, k * 2.0), 3.0)
	var o := Vector2(960, lerpf(1700, 590, e))
	draw_set_transform(o, -0.008)
	_paper(Rect2(-620, -440, 1240, 880))
	G.text(self, Vector2(-570, -400), "PUBLIC EXCESS  /  FINAL STATEMENT", 24, G.INK, 0, 0, G.INK, G.font_ui)
	G.text(self, Vector2(570, -400), "NOT A RECEIPT", 24, G.INK, 2, 0, G.INK, G.font_ui)
	draw_line(Vector2(-570, -376), Vector2(570, -376), G.INK, 2.5)
	_hand(Vector2(0, -318), "congratulations, it's your problem now" if won else "thanks for playing. mind the body.", 46, RED_PEN if not won else PEN, 1)
	var counts := {}
	for id in show.prizes:
		counts[id] = counts.get(id, 0) + 1
	var i := 0
	for id in counts:
		if k < 0.6 + i * 0.18:
			break
		var q := Vector2(-560.0 if i % 2 == 0 else 20.0, -222.0 + (i / 2) * 72.0)
		var pic: Vector2 = o + q + Vector2(26, 0)
		p.at(pic, 0.0, Vector2(0.8, 0.8))
		Props.prize(p, id)
		draw_set_transform(o, -0.008)
		_hand(q + Vector2(62, 0), Show.PRIZES[id][0].to_lower(), 17)
		_hand(q + Vector2(530, 0), "x%d" % counts[id], 22, RED_PEN, 2)
		i += 1
	if counts.is_empty():
		_hand(Vector2(0, -130), "prizes: none. not even the duck.", 32, PEN, 1)
	draw_line(Vector2(-570, 90), Vector2(570, 90), G.INK, 2)
	G.text(self, Vector2(-560, 150), "TOTAL CLOUT", 30, G.INK, 0, 0, G.INK, G.font_ui)
	G.text(self, Vector2(560, 150), G.commas(show.clout + show.spent), 82, G.INK, 2)
	_hand(Vector2(0, 236), "%d dismissed  /  best run %d  /  %d strikes  /  reached round %d" % [show.kills, show.best_combo, show.strikes_taken, G.main.round_i + 1], 24, PEN, 1)
	if show.bought > 0:
		_hand(Vector2(0, 278), "%s of that went to the gift shop%s" % [G.commas(show.spent), "" if show.tat == 0 else ", on things like a shoelace"], 21, RED_PEN, 1)
	if G.main.new_hi:
		Props.tape(p, o + Vector2(-190, 154), "station record", 25, -0.05, Color(0.86, 0.74, 0.36), RED_PEN)
		draw_set_transform(o, -0.008)
	if k > 2.0:
		_hand(Vector2(0, 322), "fire: " + ("syndication (it never ends)" if won else "back to the green room"), 32, Color(RED_PEN, 0.65 + 0.35 * sin(t * 4.0)), 1)
		if won:
			_hand(Vector2(0, 376), "esc: retire", 24, PEN, 1)
	draw_set_transform(Vector2.ZERO)


## Clipboard.
func _panel(title: String, h: float) -> float:
	_dim(0.66)
	var y := 540.0 - h * 0.5
	draw_rect(Rect2(462, y - 18, 1000, h + 42), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(452, y - 28, 1000, h + 42), Color(0.27, 0.18, 0.105))
	_paper(Rect2(480, y, 944, h), SHEET, false)
	_pen.rbox(850, y - 48, 220, 44, 6, Color(0.42, 0.43, 0.44))
	_pen.rbox(880, y - 62, 160, 30, 8, Color(0.33, 0.34, 0.35))
	_hand(Vector2(960, y + 50), title.to_lower(), 44, RED_PEN, 1)
	draw_line(Vector2(530, y + 88), Vector2(1370, y + 88), Color(G.INK, 0.5), 2)
	return y + 92.0


func _row(y: float, on: bool, left_s: String, right_s: String) -> void:
	if on:  # highlighter pen
		draw_rect(Rect2(516, y - 24, 880, 48), Color(0.86, 0.72, 0.2, 0.55))
	_hand(Vector2(540, y), left_s.to_lower(), 28, PEN)
	_hand(Vector2(1372, y), right_s.to_lower(), 28, RED_PEN if on else PEN, 2)


func _settings() -> void:
	var y := _panel("SETTINGS", 702)
	var s: Dictionary = G.settings
	var rows := [["MUSIC", "< %d%% >" % int(s.music * 100)], ["SOUND EFFECTS", "< %d%% >" % int(s.sfx * 100)], ["THE HOST", "< %d%% >" % int(s.host * 100)],
		["SCREEN SHAKE", "< %d%% >" % int(s.shake * 100)], ["BRIGHT FLASHES", "ON" if s.flash else "OFF"], ["FILM GRAIN", "ON" if s.crt else "OFF"], ["FULLSCREEN", "ON" if s.fullscreen else "OFF"], ["PLAYER ARROWS", "ON" if s.signs else "OFF"], ["BACK", ""]]
	for i in rows.size():
		_row(y + 48 + i * 62, G.main.panel_i == i, rows[i][0], rows[i][1])


func _pause() -> void:
	if G.main.panel == "settings":
		_settings()
		return
	if G.main.panel == "how":
		_how()
		return
	var y := _panel("PLEASE STAND BY", 390)
	for i in 4:
		_row(y + 56 + i * 64, G.main.panel_i == i, ["BACK TO THE CARNAGE", "SETTINGS", "HOW TO SURVIVE", "QUIT TO TITLE"][i], "")
	_hand(Vector2(960, y + 352), BREAKS[int(G.world.t) % BREAKS.size()], 25, SHEET, 1)


func _how() -> void:
	var y := _panel("HOW TO SURVIVE", 800)
	var L := [["move", "WASD", "Left stick"], ["aim and fire", "Mouse, or arrow keys", "X, or right stick"], ["dash (through bullets)", "Space / right mouse", "RB or A"], ["showstopper (the star)", "E or Q", "LB or RT"], ["pause", "Esc or P", "Start"]]
	G.text(self, Vector2(900, y + 28), "KEYBOARD + MOUSE", 21, G.INK, 0, 0, G.INK, G.font_ui)
	G.text(self, Vector2(1190, y + 28), "GAMEPAD", 21, G.INK, 0, 0, G.INK, G.font_ui)
	for i in L.size():
		_hand(Vector2(530, y + 76 + i * 46), L[i][0], 25, RED_PEN)
		G.text(self, Vector2(900, y + 76 + i * 46), L[i][1], 24, G.INK, 0, 0, G.INK, G.font_ui)
		G.text(self, Vector2(1190, y + 76 + i * 46), L[i][2], 24, G.INK, 0, 0, G.INK, G.font_ui)
	var tips := ["Kills wind the clock. When it strikes twelve, it's Overkill O'Clock:", "x10 clout, infinite ammo, and everything you kill explodes. Clout buys things in the gift shop.", "Taking a hit is a strike and winds the clock back. Three strikes costs a life.", "TV sets are full of TNT. Buzzers explode near anyone, including their friends.", "Two contestants: P1 on keyboard + mouse, P2 on gamepad (or two gamepads)."]
	for i in tips.size():
		G.text(self, Vector2(952, y + 340 + i * 48), tips[i], 23, G.INK if i > 1 else RED_PEN, 1, 0, G.INK, G.font_ui)
	_hand(Vector2(952, y + 636), "fire or esc to go back", 27, PEN, 1)
