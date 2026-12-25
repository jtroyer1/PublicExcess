extends Node
## Loads every script and shader; prints anything that fails. Run: godot --headless --path . res://tests/check.tscn

func _ready() -> void:
	var bad := 0
	for d in ["res://scripts", "res://shaders"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd") or f.ends_with(".gdshader"):
				var r = load(d + "/" + f)
				if r == null or (r is GDScript and not r.can_instantiate()):
					print("BAD ", f)
					bad += 1
	var said: Array = []
	for v in load("res://scripts/show.gd").LINES.values():
		said.append_array(v)
	for v in load("res://scripts/player.gd").WEAPONS:
		if v.yell != "":
			said.append(v.yell)
	for v in load("res://scripts/rooms.gd").LIST + load("res://scripts/rooms.gd").TWISTS + load("res://scripts/rooms.gd").SETTINGS.values():
		said.append(v.call)
	var extras: Array = load("res://scripts/show.gd").HECKLE + load("res://scripts/show.gd").REPLY.values()
	for v in extras:
		if v != "!":
			said.append("crowd:" + v)
	var mute := 0
	for v in said:
		var f := "res://voice/%s.ogg" % String(v).md5_text().left(10)
		if not FileAccess.file_exists(f) or AudioStreamOggVorbis.load_from_file(f) == null:
			print("NOT RECORDED: ", v)
			mute += 1
	print("host lines=%d, not recorded=%d" % [said.size(), mute])
	bad += mute
	print("check complete, bad=", bad)
	get_tree().quit(bad)
