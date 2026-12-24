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
	print("check complete, bad=", bad)
	get_tree().quit(bad)
