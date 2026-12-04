extends RefCounted

const PATH := "user://gorillaz-save.json"
var cleared: Array = []
var muted := false
var music := true
var touch := true
var reduced_motion := false
var intro_seen := false
var best_shards := 0

func load_file(path := PATH) -> void:
	var source := ""
	if OS.has_feature("web") and path == PATH:
		var stored = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('atomic-gorillaz-v1')}catch(e){return null}})()")
		if stored is String:
			source = stored
	if source.is_empty():
		if not FileAccess.file_exists(path):
			return
		source = FileAccess.get_file_as_string(path)
	var parser := JSON.new()
	if parser.parse(source) != OK:
		return
	var parsed = parser.data
	if not parsed is Dictionary or parsed.get("version") != 1:
		return
	cleared.clear()
	var stages = parsed.get("cleared", [])
	if stages is Array:
		for value in stages:
			if (value is int or value is float) and value == int(value) and int(value) in range(4) and not int(value) in cleared:
				cleared.append(int(value))
	muted = parsed.get("muted", false) == true
	music = parsed.get("music", true) == true
	touch = parsed.get("touch", true) == true
	reduced_motion = parsed.get("reduced_motion", false) == true
	intro_seen = parsed.get("intro_seen", false) == true
	var shards = parsed.get("best_shards", 0)
	best_shards = clampi(int(shards), 0, 999999) if shards is int or shards is float else 0

func write_file(path := PATH) -> Error:
	var serialized := JSON.stringify({"version": 1, "cleared": cleared, "muted": muted, "music": music, "touch": touch, "reduced_motion": reduced_motion, "intro_seen": intro_seen, "best_shards": best_shards})
	# Browser saves must survive an immediate reload, before Godot's filesystem sync.
	if OS.has_feature("web") and path == PATH:
		var stored = JavaScriptBridge.eval("(function(){try{localStorage.setItem('atomic-gorillaz-v1',%s);return true}catch(e){return false}})()" % JSON.stringify(serialized))
		return OK if stored == true else ERR_CANT_CREATE
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(serialized)
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path)

func unlock_count() -> int:
	var count := 1
	while count < 4 and cleared.has(count - 1):
		count += 1
	return count
