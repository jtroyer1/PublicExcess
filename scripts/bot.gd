extends Node
## Test contestant. godot --path . -- --bot --round=3 --secs=60 --shots=C:/dir [--god] [--players=2] [--title]
## Plays the real game, logs balance and frame times, takes screenshots, quits.
## --quick only draws the frames around each screenshot, for machines with no graphics card. Run it with --fixed-fps 60.

var t := 0.0
var shot_i := 0
var next_shot := 1.0
var log_t := 0.0
var worst := 0.0
var frames := 0
var acc := 0.0
var started := false
var peak := 0
var state_was := -1
var strafe := 1.0
var _rec := {}


func _ready() -> void:
	get_window().unfocusable = true
	G.main.god = G.args.has("god")
	if G.args.has("mix"):  # how loud is everybody? (dB, over the whole run)
		for b in ["Host", "Music", "Sfx", "Master"]:
			var e := AudioEffectRecord.new()
			AudioServer.add_bus_effect(AudioServer.get_bus_index(b), e)
			e.set_recording_active(true)
			_rec[b] = e
	if G.args.has("input"):
		add_child(load("res://tests/input_test.gd").new())
		G.args["title"] = ""
	if not G.args.has("title"):
		G.main.bot = self


func think(p) -> Array:
	var w = G.world
	if G.main.state == G.main.S.EXIT:
		if G.main.st < 14.0:  # a little shopping first
			for s in w.stock:
				if not s.sold and not s.told and G.show.clout >= w.Shop.price(s):
					return [((s.pos - p.pos) / 40.0).limit_length(1.0) if s.ready else Vector2.UP, Vector2.UP, false, false, false]
		var open: Array = w.exits.filter(func(e): return e.unlocked)
		var to: Vector2 = (open[G.main.round_i % open.size()].pos - p.pos).normalized()
		return [to.rotated(0.9 * sin(t * 2.0)), to, false, false, false]
	if G.args.has("corners"):  # tests: run from one top corner of the screen to the other
		var to := Vector2(300.0 if fmod(t, 10.0) < 5.0 else 1620.0, 330.0)
		return [((to - G.to_screen(p.pos)) / 60.0).limit_length(1.0), Vector2.UP, true, false, false]
	if G.args.has("challenge") and G.show.challenge.is_empty() and G.main.state == G.main.S.PLAY:
		G.show._ch_start(G.args.challenge)
	var best = null
	var bd := INF
	var flee := Vector2.ZERO
	for e in w.enemies:
		var d: float = e.pos.distance_to(p.pos)
		if e.hittable() and d < bd:
			bd = d
			best = e
		if d < 190.0 + e.r:
			flee += (p.pos - e.pos).normalized() * (190.0 + e.r - d) / 60.0
	for s in w.eshots:
		var d: float = s.pos.distance_to(p.pos)
		if d < 130.0:
			var side: Vector2 = s.vel.orthogonal().normalized()
			flee += side * signf(side.dot(p.pos - s.pos) + 0.01) * (130.0 - d) / 45.0
	for h in w.haz:
		if h.k in ["bolt", "mark", "piano"] and not h.friendly:
			var d: float = h.pos.distance_to(p.pos)
			if d < h.r + 50.0:
				flee += (p.pos - h.pos).normalized() * 3.0
	var mv := flee
	if flee.length() < 0.6:
		var goal: Vector2 = p.pos
		var pd := 520.0
		for k in w.picks:
			var d: float = k.pos.distance_to(p.pos)
			if d < pd and k.fly <= 0.0:
				pd = d
				goal = k.pos
		mv += (goal - p.pos).limit_length(120.0) / 120.0
	mv += (G.CENTER - p.pos) / 2600.0
	if best and bd > 620.0:
		mv += (best.pos - p.pos).normalized() * 0.8
	if randf() < 0.01:
		strafe = -strafe
	mv += p.aim.orthogonal() * 0.35 * strafe
	var aim: Vector2 = (best.pos + best.vel * 0.12 - p.pos).normalized() if best else p.aim
	return [mv.limit_length(1.0), aim, best != null and bd < 1100.0, flee.length() > 2.4, w.enemies.size() > 34 or (p.strikes == 2 and flee.length() > 2.0)]


func _process(dt: float) -> void:
	var m = G.main
	t += dt
	if m.state == m.S.LOAD:
		t = 0.0
		return
	if not started and not G.args.has("title"):
		started = true
		m.start_game(int(G.args.get("players", "1")), int(G.args.get("round", "1")) - 1)
		if G.args.has("twist"):
			G.world.twist = G.args.twist
		if G.args.has("weapon"):
			for p in G.world.players:
				p.give(int(G.args.weapon))
		if G.args.has("overkill"):
			G.show.clock = 11.8
	if m.state != state_was:
		state_was = m.state
		print("[%.1f] state=%s at=%s round=%d clout=%d kills=%d" % [t, m.S.keys()[m.state], str(m.map.path.map(func(q): return ("BOSS" if m.map.cols[q.x][q.y].boss else m.map.cols[q.x][q.y].set))) if m.map else "-", m.round_i + 1, G.show.clout, G.show.kills])
		next_shot = minf(next_shot, t + 1.3)
	if m.state == m.S.WHEEL and m.st > 1.2 and m.wheel_state == 0:
		m.press_ok()
	if m.state == m.S.CONTINUE and m.st > 2.0:
		m.press_ok()
	if G.args.has("weapon"):
		for p in G.world.players:
			if p.weapon == 0 and p.alive():
				p.give(int(G.args.weapon))
	frames += 1
	acc += dt
	worst = maxf(worst, dt)
	peak = maxi(peak, G.world.enemies.size())
	log_t += dt
	if log_t > 5.0:
		var pl = G.world.players[0] if G.world.players.size() else null
		print("[%.1f] fps=%.0f cpu=%.1fms worst=%.0fms enemies=%d peak=%d left=%d shots=%d/%d haz=%d lives=%s strikes=%s clock=%.1f kills=%d boss=%s" % [t, frames / acc, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, worst * 1000.0, G.world.enemies.size(), peak, G.world.left, G.world.shots.size(), G.world.eshots.size(), G.world.haz.size(), pl.lives if pl else -1, pl.strikes if pl else -1, G.show.clock, G.show.kills, G.world.boss.total_hp() if G.world.boss else "-"])
		var pf := ""
		for k in G.prof:
			pf += "%s=%.2f " % [k, G.prof[k] / 1000.0 / frames]
		print("        ms/frame: ", pf)
		G.prof.clear()
		log_t = 0.0
		frames = 0
		acc = 0.0
		worst = 0.0
	if G.args.has("quick") and not G.args.has("input"):  # everything here is animated by script, so nothing is missed; frame counts need --fixed-fps
		RenderingServer.render_loop_enabled = t >= next_shot - 0.05 or m.state == m.S.LOAD
	if G.args.has("shots") and t >= next_shot:
		next_shot = t + float(G.args.get("every", "4"))
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		if G.args.has("portrait"):  # the host's own camera
			im = G.stage.host_vp.get_texture().get_image()
		elif G.args.has("crop"):  # native pixels around the contestant
			var k := im.get_width() / 1920.0
			var q: Vector2 = G.to_screen(G.world.players[0].pos if G.world.players.size() > 0 else G.CENTER) * k
			im = im.get_region(Rect2i(Vector2i(q) - Vector2i(480, 270), Vector2i(960, 540)).intersection(Rect2i(Vector2i.ZERO, im.get_size())))
		else:
			im.resize(1280, 720, Image.INTERPOLATE_LANCZOS)
		im.save_jpg("%s/%s_%03d.jpg" % [G.args.shots, G.args.get("tag", "s"), shot_i], 0.88)
		shot_i += 1
	if t > float(G.args.get("secs", "30")):
		for b in _rec:
			var w: AudioStreamWAV = _rec[b].get_recording()
			w.save_to_wav("%s/mix_%s.wav" % [G.args.shots, b])
		print("HOST interrupted=%d" % G.show.cuts)
		print("SHOP bought=%d spent=%d tat=%d" % [G.show.bought, G.show.spent, G.show.tat])
		print("TV on show %.1fs, over a contestant %.1fs" % G.hud.tv_time)
		print("BOT DONE clout=%d kills=%d round=%d" % [G.show.clout, G.show.kills, m.round_i + 1])
		get_tree().quit()
