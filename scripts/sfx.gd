extends Node
## Every sound in the show is synthesised at boot, on a thread. No samples, no assets.
## The browser has no spare thread, so web/build.sh does this beforehand and packs the result (BAKED).

const R := 22050
const BAKED := "res://web/sounds.res"
enum { SIN, SQR, SAW, TRI, NOI }

var bank := {}
var tracks := {}  # name -> [base, hot]
var progress := 0.0
var ready_flag := false
var _thread: Thread
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}
var _loops := {}
var _ma: AudioStreamPlayer
var _mb: AudioStreamPlayer
var _track := ""
var _want := ""
var heat := 0.0
var _duck := 0.0
var _dip := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "Sfx", "Host", "Crowd"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Master")
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.55
	rv.wet = 0.095
	rv.dry = 0.95
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), rv)
	# the music comes out of one speaker, bolted to a pillar
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 170.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), hp)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 4600.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), lp)
	# the host has the good microphone, the big amplifier and an empty warehouse to shout in
	var hb := AudioServer.get_bus_index("Host")
	var eq := AudioEffectEQ6.new()
	for q in [[0, -9.0], [1, 3.0], [2, 0.0], [3, 2.0], [4, 4.0], [5, -2.0]]:
		eq.set_band_gain_db(q[0], q[1])
	AudioServer.add_bus_effect(hb, eq)
	var sl := AudioEffectDelay.new()
	sl.tap1_delay_ms = 115.0
	sl.tap1_level_db = -18.0
	sl.tap1_pan = -0.35
	sl.tap2_delay_ms = 210.0
	sl.tap2_level_db = -25.0
	sl.tap2_pan = 0.35
	AudioServer.add_bus_effect(hb, sl)
	var hr := AudioEffectReverb.new()
	hr.room_size = 0.62
	hr.damping = 0.55
	hr.wet = 0.075
	hr.dry = 1.0
	AudioServer.add_bus_effect(hb, hr)
	var hl := AudioEffectHardLimiter.new()
	hl.ceiling_db = -1.0
	hl.pre_gain_db = 7.0
	AudioServer.add_bus_effect(hb, hl)
	# the audience does not have a microphone, they are just near one
	var cb := AudioServer.get_bus_index("Crowd")
	var ch := AudioEffectHighPassFilter.new()
	ch.cutoff_hz = 160.0
	AudioServer.add_bus_effect(cb, ch)
	var cr := AudioEffectReverb.new()
	cr.room_size = 0.5
	cr.wet = 0.1
	cr.dry = 1.0
	AudioServer.add_bus_effect(cb, cr)
	var cl := AudioEffectHardLimiter.new()
	cl.ceiling_db = -2.0
	cl.pre_gain_db = 6.0
	AudioServer.add_bus_effect(cb, cl)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in 28:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_pool.append(p)
	_ma = AudioStreamPlayer.new()
	_mb = AudioStreamPlayer.new()
	for m in [_ma, _mb]:
		m.bus = "Music"
		add_child(m)
	apply_volume()
	if ResourceLoader.exists(BAKED):
		var r := load(BAKED)
		bank = r.get_meta("bank")
		tracks = r.get_meta("tracks")
		progress = 1.0
		ready_flag = true
		return
	_thread = Thread.new()
	_thread.start(_build)


func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()


func apply_volume() -> void:
	for b in [["Music", G.settings.music], ["Sfx", G.settings.sfx], ["Host", G.settings.host], ["Crowd", G.settings.host]]:
		var i := AudioServer.get_bus_index(b[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(b[1], 0.0001)))
		AudioServer.set_bus_mute(i, b[1] <= 0.01)


func _process(dt: float) -> void:
	if ready_flag and _thread and _thread.is_started():
		_thread.wait_to_finish()
	if ready_flag and _want != _track:
		_track = _want
		if tracks.has(_track):
			_ma.stream = tracks[_track][0]
			_mb.stream = tracks[_track][1]
			_ma.play()
			_mb.play()
		else:
			_ma.stop()
			_mb.stop()
	_duck = maxf(0.0, _duck - dt)
	# when the host speaks, everybody else pipes down
	_dip = move_toward(_dip, 1.0 if _duck > 0.0 and G.settings.host > 0.01 else 0.0, dt * (9.0 if _duck > 0.0 else 3.0))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sfx"), linear_to_db(maxf(G.settings.sfx, 0.0001)) - 5.0 * _dip)
	var d := -6.0 if _duck > 0.0 else 0.0
	_ma.volume_db = lerpf(_ma.volume_db, 1.0 + d, G.damp(8, dt))
	_mb.volume_db = lerpf(_mb.volume_db, linear_to_db(clampf(heat, 0.001, 1.0)) + d, G.damp(5, dt))


func music(n: String) -> void:
	_want = n


func pitch(p: float) -> void:
	_ma.pitch_scale = p
	_mb.pitch_scale = p


func duck(t: float) -> void:
	_duck = maxf(_duck, t)


func play(n: String, db := 0.0, p := 1.0, jitter := 0.06) -> void:
	if not ready_flag or not bank.has(n):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last.get(n, -1000)) < 38:
		return
	_last[n] = now
	if n in ["applause", "cheer", "laugh", "gasp", "boo"]:  # somebody holds up the matching card
		G.show.cue = n
		G.show.cue_t = maxf(G.show.cue_t, 1.8)
	var a := _pool[_next]
	_next = (_next + 1) % _pool.size()
	a.stream = bank[n]
	a.volume_db = db
	a.pitch_scale = p * randf_range(1.0 - jitter, 1.0 + jitter)
	a.play()


func loop(n: String, on: bool, db := 0.0, p := 1.0) -> void:
	if not ready_flag:
		return
	if not _loops.has(n):
		if not on:
			return
		var a := AudioStreamPlayer.new()
		a.bus = "Sfx"
		a.stream = bank[n]
		add_child(a)
		_loops[n] = a
	var q: AudioStreamPlayer = _loops[n]
	if on:
		q.volume_db = db
		q.pitch_scale = p
		if not q.playing:
			q.play()
	elif q.playing:
		q.stop()


# ---------------------------------------------------------------- synthesis

func _v(buf: PackedFloat32Array, t0: float, dur: float, f0: float, f1: float, w: int, vol: float, atk := 0.004, pw := 2.0, lp := 1.0) -> PackedFloat32Array:
	var n := int(dur * R)
	var s := int(t0 * R)
	if buf.size() < s + n:
		buf.resize(s + n)
	var f := f0
	var mul := pow(f1 / f0, 1.0 / n)
	var ph := 0.0
	var y := 0.0
	var x := 0.0
	var hold := 0.0
	var ai := 1.0 / maxf(1.0, atk * R)
	for i in n:
		f *= mul
		ph += f / R
		if ph >= 1.0:
			ph -= floorf(ph)
			hold = randf() * 2.0 - 1.0
		if w == SIN:
			x = sin(ph * TAU)
		elif w == SQR:
			x = 1.0 if ph < 0.5 else -1.0
		elif w == SAW:
			x = ph * 2.0 - 1.0
		elif w == TRI:
			x = absf(ph * 4.0 - 2.0) - 1.0
		else:
			x = hold
		y += (x - y) * lp
		var kk := 1.0 - float(i) / n
		buf[s + i] += y * vol * minf(1.0, i * ai) * pow(kk, pw)
	return buf


func _wav(b: PackedFloat32Array, looped := false, gain := 1.0) -> AudioStreamWAV:
	var by := PackedByteArray()
	by.resize(b.size() * 2)
	for i in b.size():
		var x := b[i] * gain
		x = x / (1.0 + absf(x) * 0.35)  # soft clip
		by.encode_s16(i * 2, int(clampf(x, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = R
	w.data = by
	if looped:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = b.size()
	return w


func _n() -> PackedFloat32Array:
	return PackedFloat32Array()


func _build() -> void:
	seed(666)
	var b: PackedFloat32Array
	b = _v(_n(), 0, .09, 980, 240, SQR, .32, .001, 2.0, .6); b = _v(b, 0, .05, 6000, 2000, NOI, .22); bank.shoot = _wav(b)
	b = _v(_n(), 0, .24, 7000, 900, NOI, .7, .001, 2.5, .7); b = _v(b, 0, .16, 240, 60, SIN, .7); bank.shotgun = _wav(b)
	b = _v(_n(), 0, .2, 260, 620, TRI, .5, .01); bank.toss = _wav(b)
	b = _v(_n(), 0, .26, 900, 140, NOI, .7, .002, 1.8, .4); b = _v(b, 0, .18, 160, 70, SIN, .6); bank.splat = _wav(b)
	b = _v(_n(), 0, .07, 700, 1500, SAW, .4, .004, .6, .5); b = _v(b, .07, .16, 1500, 520, SAW, .45, .002, 1.2, .5); bank.squawk = _wav(b)
	b = _v(_n(), 0, .16, 1700, 900, SAW, .25, .002, 1.4); b = _v(b, 0, .16, 1730, 880, SQR, .16); bank.vinyl = _wav(b)
	b = _v(_n(), 0, .13, 2100, 700, SIN, .35); bank.zap = _wav(b)
	b = _v(_n(), 0, .4, 180, 520, SAW, .3, .02, .8, .35); b = _v(b, 0, .4, 187, 535, SAW, .3, .02, .8, .35); bank.sonic = _wav(b)
	b = _v(_n(), 0, .3, 90, 60, TRI, .9, .004, 1.2); b = _v(b, 0, .3, 500, 200, NOI, .3, .01, 1.0, .2); bank.bowl = _wav(b)
	b = _v(_n(), 0, .35, 2400, 800, NOI, .6, .001, 3.0); b = _v(b, 0, .1, 1400, 500, TRI, .5); b = _v(b, .05, .1, 1100, 400, TRI, .5); b = _v(b, .1, .1, 1250, 450, TRI, .4); bank.pins = _wav(b)
	b = _v(_n(), 0, .06, 420, 160, SQR, .3, .001, 1.6, .5); b = _v(b, 0, .04, 3000, 1500, NOI, .2); bank.gat = _wav(b)
	b = _v(_n(), 0, 1.7, 320, 38, SAW, .4, .1, .5, .25); b = _v(b, 0, 1.7, 326, 40, SAW, .4, .1, .5, .25); bank.hole = _wav(b)
	b = _v(_n(), 0, .5, 220, 220, SAW, .22, .001, 0.0, .5); b = _v(b, 0, .5, 440, 440, SQR, .1, .001, 0.0); b = _v(b, 0, .5, 332, 332, SAW, .15, .001, 0.0, .5); bank.beam = _wav(b, true)
	progress = 0.12
	b = _v(_n(), 0, .3, 3200, 260, NOI, .9, .001, 2.2, .6); b = _v(b, 0, .26, 170, 38, SIN, 1.0); bank.boom1 = _wav(b)
	b = _v(_n(), 0, .7, 2600, 110, NOI, 1.0, .001, 2.2, .5); b = _v(b, 0, .55, 140, 26, SIN, 1.3, .001, 1.4); bank.boom2 = _wav(b)
	b = _v(_n(), 0, 1.5, 2200, 60, NOI, 1.1, .001, 2.0, .45); b = _v(b, 0, 1.2, 110, 20, SIN, 1.5, .001, 1.2); b = _v(b, .12, .8, 1500, 100, NOI, .6, .02, 2.0, .4); bank.boom3 = _wav(b)
	b = _v(_n(), 0, .05, 900, 500, SQR, .22); bank.hit = _wav(b)
	b = _v(_n(), 0, .06, 2600, 2200, TRI, .4); bank.tink = _wav(b)
	b = _v(_n(), 0, .07, 1200, 1210, TRI, .4); b = _v(b, .05, .13, 1800, 1810, TRI, .4); bank.star = _wav(b)
	b = _n()
	for i in 5:
		b = _v(b, i * .055, .2, [523., 659., 784., 1047., 1319.][i], [523., 659., 784., 1047., 1319.][i], SQR, .2, .003, 1.6, .5)
	bank.prize = _wav(b)
	b = _v(_n(), 0, .1, 300, 600, SAW, .4, .003, 1., .5); b = _v(b, .08, .1, 450, 900, SAW, .4, .003, 1., .5); b = _v(b, .16, .24, 600, 1210, SAW, .4, .003, 1.5, .5); bank.weapon = _wav(b)
	b = _v(_n(), 0, .4, 700, 90, SAW, .7, .001, 1.4, .5); b = _v(b, 0, .3, 3000, 400, NOI, .6); bank.hurt = _wav(b)
	b = _v(_n(), 0, .25, 500, 2600, NOI, .5, .05, 1.2, .5); bank.dash = _wav(b)
	b = _v(_n(), 0, .75, 118, 114, SAW, .6, .002, .15, .5); b = _v(b, 0, .75, 125, 121, SQR, .4, .002, .15, .5); bank.buzzer = _wav(b)
	b = _v(_n(), 0, .9, 1568, 1568, SIN, .5, .001, 2.5); b = _v(b, 0, .6, 3136, 3136, SIN, .25, .001, 3.); b = _v(b, .18, .9, 2093, 2093, SIN, .5, .001, 2.5); bank.ding = _wav(b)
	b = _v(_n(), 0, .07, 2400, 1800, SQR, .25, .001, 3.); bank.tick = _wav(b)
	b = _v(_n(), 0, .05, 1300, 1300, SQR, .2); bank.uimove = _wav(b)
	b = _v(_n(), 0, .08, 900, 900, SQR, .25); b = _v(b, .07, .2, 1350, 1350, SQR, .25); bank.uiok = _wav(b)
	b = _n()
	for i in 4:
		var ff: float = [311., 294., 277., 262.][i]
		b = _v(b, i * .3, .3 if i < 3 else .9, ff, ff * (.985 if i < 3 else .88), SAW, .4, .02, .4, .3)
		b = _v(b, i * .3, .3 if i < 3 else .9, ff * 1.008, ff * (.99 if i < 3 else .87), SAW, .3, .02, .4, .3)
	bank.sad = _wav(b)
	progress = 0.25
	b = _n()
	var fan := [[0., 67], [.11, 67], [.22, 67], [.33, 72], [.66, 70], [.88, 74], [1.05, 76]]
	for x in fan:
		for iv in [0, 4, 7, 12]:
			var fq := _hz(x[1] + iv - 5)
			b = _v(b, x[0], .3 if x[0] < 1. else 1.0, fq, fq, SAW, .15, .01, .8, .42)
	bank.fanfare = _wav(b)
	b = _n()
	for i in 22:
		b = _v(b, i * .045, .06, 1500 + i * 30, 900, NOI, .2 + i * .025, .001, 2., .5)
		b = _v(b, i * .045, .06, 180, 150, TRI, .2 + i * .02)
	bank.roll = _wav(b)
	b = _v(_n(), 0, .8, 9000, 700, NOI, 1.0, .001, 1.6, .9); b = _v(b, .05, 1.1, 120, 28, SIN, 1.0, .001, 1.3); bank.thunder = _wav(b)
	b = _v(_n(), 0, .9, 3000, 150, NOI, .7, .001, 2.5, .5)
	for nn in [38, 41, 45, 49, 52, 56, 61, 64, 68, 73]:
		b = _v(b, randf() * .05, 1.6, _hz(nn), _hz(nn), TRI, .22, .001, 1.6)
	bank.piano = _wav(b)
	b = _n()
	for i in 3:
		b = _v(b, i * .17, .15 if i < 2 else .6, 466, 460, SAW, .35, .004, .2, .6)
		b = _v(b, i * .17, .15 if i < 2 else .6, 470, 465, SQR, .3, .004, .2, .6)
	bank.airhorn = _wav(b)
	b = _n()
	for i in 6:
		b = _v(b, i * .3, .3, 500, 1000, SAW, .25, .01, .1, .4); b = _v(b, i * .3, .3, 250, 500, SQR, .2, .01, .1, .4)
	bank.siren = _wav(b)
	b = _v(_n(), 0, 1.6, 1046, 1046, SIN, .5, .001, 1.4); b = _v(b, 0, 1.6, 523, 523, SIN, .6, .001, 1.4); b = _v(b, 0, 1.6, 1478, 1478, SIN, .3, .001, 2.); b = _v(b, 0, 1.6, 262, 262, TRI, .5, .001, 1.2); bank.bell = _wav(b)
	b = _v(_n(), 0, .22, 3800, 300, NOI, .5, .001, 2.0, .9); b = _v(b, 0, .3, 5200, 7000, SIN, .16, .001, 1.); bank.flash = _wav(b)
	b = _v(_n(), 0, .5, 300, 1800, TRI, .4, .01, .4); bank.rewind = _wav(b)
	b = _v(_n(), 0, .1, 1400, 1400, SQR, .3, .001, .3, .5); bank.beep = _wav(b)
	progress = 0.35
	# the audience
	b = _crowd(2.6, 230, .16, 1.2); bank.applause = _wav(b)
	b = _crowd(3.4, 420, .2, .9)
	for i in 16:
		var fc := randf_range(420, 900)
		b = _v(b, randf() * .5, randf_range(1.2, 2.6), fc, fc * randf_range(.9, 1.3), SAW, .05, .3, 1., .22)
	bank.cheer = _wav(b)
	b = _n()
	for i in 14:
		var fc := randf_range(130, 210)
		b = _v(b, randf() * .25, randf_range(1., 1.7), fc, fc * .8, SAW, .1, .25, 1., .14)
	bank.boo = _wav(b, false, 1.6)
	b = _n()
	for i in 30:
		var fc := randf_range(260, 560)
		var ts := randf() * .5
		for j in 5:
			b = _v(b, ts + j * .16, .11, fc * (1. - j * .05), fc * .8, SAW, .06, .01, 1., .3)
	bank.laugh = _wav(b, false, 1.4)
	b = _n()
	for i in 14:
		var fc := randf_range(300, 480)
		b = _v(b, randf() * .1, .9, fc, fc * 1.35, SAW, .07, .15, .8, .2)
	bank.gasp = _wav(b, false, 1.4)
	progress = 0.5
	_compose()
	progress = 1.0
	ready_flag = true


func _crowd(dur: float, claps: int, vol: float, pw: float) -> PackedFloat32Array:
	var b := _n()
	b = _v(b, 0, dur, 1800, 1500, NOI, vol * .6, .2, pw, .3)
	for i in claps:
		var ts := pow(randf(), 1.3) * (dur - .05)
		b = _v(b, ts, .03, randf_range(1500, 5000), 900, NOI, vol * randf_range(.4, 1.6) * (1. - ts / dur), .001, 2., .6)
	return b


func _hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


# ---------------------------------------------------------------- original soundtrack

var _cache := {}


func _inst(id: String, m: int, dur: float) -> PackedFloat32Array:
	var key := "%s%d_%.3f" % [id, m, dur]
	if _cache.has(key):
		return _cache[key]
	var f := _hz(m)
	var b := _n()
	match id:
		"kick": b = _v(b, 0, .2, 150, 38, SIN, 1.0, .001, 1.4)
		"snare": b = _v(b, 0, .24, 5200, 2600, NOI, .42, .001, .12, .75); b = _v(b, 0, .12, 230, 150, TRI, .6)  # the big gated one
		"clap": b = _v(b, 0, .03, 4000, 3000, NOI, .5); b = _v(b, .025, .15, 4000, 1500, NOI, .5, .001, 2.4, .6)
		"hat": b = _v(b, 0, .05, 11000, 9000, NOI, .2, .001, 2.4)
		"ohat": b = _v(b, 0, .18, 11000, 9000, NOI, .2, .001, 1.6)
		"tom": b = _v(b, 0, .3, f * 2.0, f * .9, SIN, .8, .001, 1.1); b = _v(b, 0, .2, 2500, 900, NOI, .14, .001, .4, .5)
		"bass": b = _v(b, 0, dur, f, f, SAW, .42, .004, .7, .2); b = _v(b, 0, dur, f, f, SQR, .22, .004, .9, .14); b = _v(b, 0, dur, f * .5, f * .5, SIN, .25)
		"stab":  # brass, by way of a keyboard shop
			for d in [.993, 1.0, 1.007]:
				b = _v(b, 0, dur, f * d, f * d, SAW, .1, .014, .6, .62)
		"pad":
			for d in [.996, 1.005]:
				b = _v(b, 0, dur, f * d, f * d, SAW, .06, .05, .4, .16)
		"lead": b = _v(b, 0, dur, f, f, SQR, .13, .006, .7, .45); b = _v(b, 0, dur, f * 1.004, f * 1.004, SAW, .09, .006, .7, .5)
		"arp": b = _v(b, 0, dur, f, f, SQR, .09, .002, 1.6, .5)
		"bell": b = _v(b, 0, dur, f, f, SIN, .2, .001, 2.); b = _v(b, 0, dur * .6, f * 3., f * 3., SIN, .07, .001, 2.5)
		"walk": b = _v(b, 0, dur, f, f, TRI, .5, .004, 1.2); b = _v(b, 0, .03, 900, 300, NOI, .08)
	_cache[key] = b
	return b


func _mix(dst: PackedFloat32Array, t: float, id: String, m: int, dur := .2, vol := 1.0) -> void:
	var src := _inst(id, m, snappedf(dur, .001))
	var s := int(t * R)
	var total := dst.size()
	for i in src.size():
		dst[(s + i) % total] += src[i] * vol  # wraps, so loops are seamless


func _canvas(secs: float) -> PackedFloat32Array:
	var b := _n()
	b.resize(int(secs * R))
	return b


func _compose() -> void:
	# --- STAGE: drum machine, synth bass, brass, 126 bpm
	var s := 60.0 / 126.0 / 4.0
	var a := _canvas(s * 128)
	var h := _canvas(s * 128)
	var roots := [38, 38, 34, 36, 38, 41, 43, 33]
	var minor := [true, true, false, false, true, false, true, false]
	var bl := [[0, 0], [2, 0], [3, 12], [4, 0], [6, 0], [7, 12], [8, 0], [10, 0], [11, 12], [12, 0], [14, 10], [15, 12]]
	var riff := [
		[[0, 74, 3], [3, 77, 3], [6, 74, 2], [10, 72, 2], [12, 69, 4]],
		[[2, 69, 2], [4, 72, 2], [6, 74, 4], [11, 77, 2], [13, 79, 3]],
		[[0, 82, 4], [4, 81, 2], [6, 77, 4], [12, 74, 4]],
		[[0, 79, 3], [3, 76, 3], [6, 72, 4], [12, 76, 2], [14, 79, 2]],
		[[0, 81, 3], [3, 77, 3], [6, 74, 4], [11, 77, 2], [13, 81, 3]],
		[[0, 84, 4], [5, 81, 2], [8, 77, 4], [13, 81, 3]],
		[[0, 82, 3], [3, 79, 3], [6, 74, 2], [8, 79, 2], [10, 82, 2], [12, 86, 4]],
		[[0, 85, 4], [4, 81, 4], [8, 76, 4], [12, 73, 4]],
	]
	for bar in 8:
		var t0 := bar * 16 * s
		for q in 4:
			_mix(a, t0 + q * 4 * s, "kick", 0)
			_mix(a, t0 + (q * 4 + 2) * s, "ohat", 0, .2, .7)
		for q in [4, 12]:
			_mix(a, t0 + q * s, "snare", 0, .2, .8)
			_mix(h, t0 + q * s, "clap", 0, .2, .7)
		for q in 16:
			_mix(h, t0 + q * s, "hat", 0, .2, .9 if q % 4 == 2 else .55)
		for n in bl:
			_mix(a, t0 + n[0] * s, "bass", roots[bar] + n[1], s * 1.7, .8)
		var third: int = 3 if minor[bar] else 4
		for q in [0, 3, 6, 11]:
			for iv in [0, third, 7, 10 if minor[bar] else 12]:
				_mix(a, t0 + q * s, "stab", roots[bar] + 24 + iv, s * 2.2, .55)
		for q in 16:
			var iv2: int = [0, third, 7, 12][q % 4] + (12 if q % 8 > 3 else 0)
			_mix(h, t0 + q * s, "arp", roots[bar] + 36 + iv2, s * 1.5, .7)
		for n in riff[bar]:
			_mix(h, t0 + n[0] * s, "lead", n[1], n[2] * s, 1.0)
		if bar == 7:
			for q in 4:
				_mix(a, t0 + (12 + q) * s, "tom", 50 - q * 3, .25, .8)
		progress = 0.5 + bar * 0.02
	tracks.stage = [_wav(a, true, .8), _wav(h, true, .85)]
	# --- BOSS: ratings emergency, 156 bpm
	s = 60.0 / 156.0 / 4.0
	a = _canvas(s * 128)
	h = _canvas(s * 128)
	var br := [28, 28, 29, 28, 28, 31, 29, 27]
	for bar in 8:
		var t0 := bar * 16 * s
		for q in [0, 3, 6, 8, 11, 14]:
			_mix(a, t0 + q * s, "kick", 0, .2, .9)
		for q in [4, 12]:
			_mix(a, t0 + q * s, "snare", 0)
		for q in 8:
			_mix(a, t0 + q * 2 * s, "bass", br[bar] + (12 if q in [3, 6] else 0), s * 1.8, .95)
			_mix(a, t0 + q * 2 * s, "hat", 0, .2, .9)
		for iv in [0, 3, 6, 12]:
			_mix(a, t0, "stab", br[bar] + 24 + iv, s * 5, .8)
			_mix(a, t0 + 6 * s, "stab", br[bar] + 25 + iv, s * 3, .6)
			_mix(h, t0, "pad", br[bar] + 36 + iv, s * 16, .9)
		for q in 16:
			_mix(h, t0 + q * s, "arp", br[bar] + 48 + [0, 6, 3, 9, 12, 9, 6, 3][q % 8], s * 1.4, .95)
		for q in [2, 6, 10, 13, 14, 15]:
			_mix(h, t0 + q * s, "tom", 45 - (q % 4) * 3, .25, .55)
		progress = 0.7 + bar * 0.015
	tracks.boss = [_wav(a, true, .85), _wav(h, true, .85)]
	# --- LOBBY: closing credits on a Tuesday, 108 bpm
	s = 60.0 / 108.0 / 4.0
	a = _canvas(s * 128)
	h = _canvas(s * 128)
	var lr := [41, 43, 40, 45, 38, 43, 36, 36]
	var ch := [[57, 60, 64, 69], [59, 62, 67, 71], [55, 59, 62, 67], [57, 60, 64, 67], [57, 60, 65, 69], [59, 62, 65, 71], [55, 60, 64, 71], [55, 60, 64, 70]]
	var tune := [[[0, 76, 6], [6, 74, 2], [8, 72, 6]], [[0, 74, 6], [6, 79, 8]], [[0, 71, 4], [4, 74, 4], [8, 79, 6]], [[0, 76, 10], [12, 72, 4]],
		[[0, 77, 6], [6, 76, 2], [8, 74, 6]], [[0, 74, 4], [4, 77, 4], [8, 83, 6]], [[0, 84, 10], [12, 79, 4]], [[2, 76, 4], [8, 74, 3], [12, 70, 4]]]
	for bar in 8:
		var t0 := bar * 16 * s
		for q in [0, 7, 8]:
			_mix(a, t0 + q * s, "kick", 0, .2, .8)
		for q in [4, 12]:
			_mix(a, t0 + q * s, "snare", 0, .2, .75)
		for q in 8:
			_mix(a, t0 + q * 2 * s, "hat", 0, .2, .8 if q % 2 else .5)
			_mix(a, t0 + q * 2 * s, "bass", lr[bar] + (12 if q in [3, 7] else 0), s * 1.7, .7)
		for m in ch[bar]:
			_mix(a, t0, "pad", m, s * 16, 1.3)
			for q in [0, 6, 10]:
				_mix(a, t0 + q * s, "bell", m, s * 5, .55)
		for q in 16:
			_mix(a, t0 + q * s, "arp", ch[bar][q % 4] + 12, s * 1.4, .4)
		for n in tune[bar]:
			_mix(a, t0 + n[0] * s, "lead", n[1], n[2] * s, .75)
		if bar == 7:
			for q in 4:
				_mix(a, t0 + (12 + q) * s, "tom", 50 - q * 3, .25, .8)
		progress = 0.85 + bar * 0.015
	tracks.lobby = [_wav(a, true, .8), _wav(h, true, .1)]
	_cache.clear()
