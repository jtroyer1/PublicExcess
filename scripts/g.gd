extends Node
## Shared references, palette, settings and little helpers.

const SIZE := Vector2(1920, 1080)
const MID := Vector2(960, 540)            # middle of the screen
const WORLD := Vector2(3840, 2160)        # the whole warehouse, in simulation pixels
const CENTER := Vector2(1920, 1120)       # middle of the arena
# 1987, left in a shop window ever since
const PINK := Color(0.80, 0.27, 0.50)
const CYAN := Color(0.25, 0.62, 0.63)
const GOLD := Color(0.84, 0.64, 0.22)
const LIME := Color(0.52, 0.62, 0.26)
const VIOLET := Color(0.49, 0.32, 0.62)
const ORANGE := Color(0.84, 0.42, 0.14)
const RED := Color(0.74, 0.11, 0.09)
const INK := Color(0.07, 0.06, 0.055)
const PAPER := Color(0.90, 0.87, 0.78)
const PARTY: Array[Color] = [PINK, CYAN, GOLD, LIME, VIOLET, ORANGE]

var main
var world
var fx
var show
var stage
var hud

var cam := CENTER   # simulation point in the middle of the screen
var zoom := 1.0

var font: Font
var font_ui: Font
var font_hand: Font
var font_cc: Font
var settings := {
	"music": 0.6, "sfx": 0.8, "host": 1.0, "shake": 1.0,
	"flash": true, "crt": true, "fullscreen": false, "signs": true,
}
var hi := 0
var args := {}
var lite := false   # the browser version's simpler renderer, which needs the lights turned up: see studio.gd
var prof := {}   # filled only when the test bot is running


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	lite = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	font = _face("anton", ["Impact", "Haettenschweiler", "Anton", "Arial Black", "sans-serif"], 400)
	font_ui = _face("barlow", ["Bahnschrift", "Segoe UI", "Helvetica", "sans-serif"], 700)
	font_hand = _face("kalam", ["Segoe Print", "Ink Free", "Bradley Hand ITC", "Comic Sans MS", "cursive"], 700)
	font_cc = _face("inconsolata", ["Consolas", "Lucida Console", "Courier New", "monospace"], 700)
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	load_cfg()


## Whatever the computer has. A browser will not say, so that version brings its own.
func _face(file: String, names: Array, weight: int) -> Font:
	if OS.has_feature("web"):
		var v := FontVariation.new()
		v.base_font = load("res://web/fonts/%s.ttf" % file)
		v.variation_opentype = {"wght": weight}
		return v
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	return f


func load_cfg() -> void:
	if args.has("bot"):
		return
	var c := ConfigFile.new()
	var old := OS.get_user_data_dir().get_base_dir().path_join("Overkill O'Clock/overkill.cfg")  # the show's former name
	if c.load("user://excess.cfg") == OK or c.load(old) == OK:
		for k in settings.keys():
			settings[k] = c.get_value("settings", k, settings[k])
		hi = c.get_value("scores", "hi", 0)


func save_cfg() -> void:
	if args.has("bot"):
		return
	var c := ConfigFile.new()
	for k in settings.keys():
		c.set_value("settings", k, settings[k])
	c.set_value("scores", "hi", hi)
	c.save("user://excess.cfg")


## Draw text centred vertically on pos. align: 0 left, 1 centre, 2 right.
func text(c: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align := 1, outline := 0, ocol := INK, f: Font = null) -> void:
	if f == null:
		f = font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(pos.x - w * align * 0.5, pos.y + (f.get_ascent(size) - f.get_descent(size)) * 0.5)
	if outline > 0:
		ocol.a *= col.a
		c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, ocol)
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func wrap(s: String, size: int, width: float, f: Font = null) -> PackedStringArray:
	if f == null:
		f = font_ui
	var out := PackedStringArray()
	var line := ""
	for w in s.split(" "):
		var tryl := w if line == "" else line + " " + w
		if f.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and line != "":
			out.append(line)
			line = w
		else:
			line = tryl
	if line != "":
		out.append(line)
	return out


func commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


func party(i: int) -> Color:
	return PARTY[posmod(i, PARTY.size())]


## Slightly brighter. There is no budget for glowing.
func hot(c: Color, m := 1.8) -> Color:
	var o := c.lightened(clampf((m - 1.0) * 0.22, 0.0, 0.3))
	o.a = c.a
	return o


func to_screen(p: Vector2) -> Vector2:
	return (p - cam) * zoom + MID


func to_world(s: Vector2) -> Vector2:
	return (s - MID) / zoom + cam


func damp(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)


func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func lap(k: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	prof[k] = prof.get(k, 0) + now - since
	return now


## The recordings are read as plain files. In a finished build they sit in a folder next to the game.
func voice_dir() -> String:
	return "res://voice/" if OS.has_feature("editor") or OS.has_feature("web") else OS.get_executable_path().get_base_dir() + "/voice/"
