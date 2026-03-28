class_name DialogSystem
extends RefCounted

var dialogs: Dictionary = {}
var last_played: Dictionary = {}

func _init():
	load_dialogs("res://data/dialogs.json")

func load_dialogs(path: String):
	if not FileAccess.file_exists(path):
		print("Dialog file not found: ", path)
		return
		
	var file = FileAccess.open(path, FileAccess.READ)
	var content = file.get_as_text()
	var json = JSON.parse_string(content)
	if json is Dictionary:
		dialogs = json

func get_dialog(category: String) -> String:
	if not dialogs.has(category): return ""
	
	var lines = dialogs[category]
	if lines.size() == 0: return ""
	if lines.size() == 1: return lines[0]
	
	# Avoid repeating the immediate last played line if possible
	var candidates = lines.duplicate()
	if last_played.has(category):
		var last = last_played[category]
		candidates.erase(last)
		if candidates.size() == 0:
			candidates = lines # Fallback
			
	var chosen = candidates.pick_random()
	last_played[category] = chosen
	return chosen
