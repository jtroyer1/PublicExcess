extends SceneTree
## Used by web/build.sh: waits for the sounds to be synthesised, then saves them for the browser version.


func _process(_dt: float) -> bool:
	var sfx := root.get_node("Sfx")
	if not sfx.ready_flag:
		return false
	var r := Resource.new()
	r.set_meta("bank", sfx.bank)
	r.set_meta("tracks", sfx.tracks)
	var err := ResourceSaver.save(r, sfx.BAKED, ResourceSaver.FLAG_COMPRESS)
	print("baked %d sounds, %d tunes, error %d" % [sfx.bank.size(), sfx.tracks.size(), err])
	quit(err)
	return true
