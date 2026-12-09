extends Node

## Autoload "SaveManager": save files of worlds.
##
## One world = one JSON file "<name>.sf" in the saves directory:
##   header    name, points, timer, created, last_saved (unix seconds), version
##   config    Config.to_save()
##   autoload  Autoload.to_save()
##   upgrades  upgrade id -> level
##   buildings [{type, cell: [x, y], facing, state: {...}}]
## The file is created when a new world starts and saved again every AUTOSAVE_SECONDS
## (main_stage) or on demand from the pause menu.

const EXTENSION := ".sf"
const VERSION := 1
const AUTOSAVE_SECONDS := 300.0
const NAME_MAX_LENGTH := 16
## Allowed characters of a world name: basic English letters, space, "_" and "-".
const NAME_PATTERN := "^[A-Za-z _-]+$"
const INVALID_NAME_CHARS := "[^A-Za-z _-]"

## Path of the save file of the world being played ("" in menus before a world is chosen).
var current_path: String = ""
## Header of the world being played (name and creation time are kept between saves).
var current_header: Dictionary = {}
## Full data of the world that main_stage should build when it starts.
var pending_data: Dictionary = {}

var _saves_dir: String = ""


## Saves directory: "saves" next to the project (editor) or next to the game executable.
## Falls back to user://saves when that place is not writable.
func saves_dir() -> String:
	if not _saves_dir.is_empty():
		return _saves_dir
	var base := ProjectSettings.globalize_path("res://") if OS.has_feature("editor") \
		else OS.get_executable_path().get_base_dir()
	var dir := base.path_join("saves")
	if not _prepare_dir(dir):
		dir = ProjectSettings.globalize_path("user://saves")
		_prepare_dir(dir)
	_saves_dir = dir
	return _saves_dir


## Creates the directory and checks it is writable. The .gdignore file keeps the
## Godot editor from scanning save files.
func _prepare_dir(dir: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var marker := dir.path_join(".gdignore")
	if FileAccess.file_exists(marker):
		return true
	var file := FileAccess.open(marker, FileAccess.WRITE)
	if not file:
		return false
	file.close()
	return true


## Removes characters that are not allowed in a world name and cuts it to the max length.
func sanitize_name(text: String) -> String:
	var regex := RegEx.create_from_string(INVALID_NAME_CHARS)
	return regex.sub(text, "", true).substr(0, NAME_MAX_LENGTH)


## Returns an error message for an invalid world name, or "" when the name is fine.
func validate_name(world_name: String) -> String:
	if world_name.strip_edges().is_empty():
		return "Enter a world name."
	if world_name.length() > NAME_MAX_LENGTH:
		return "The name can have at most %d characters." % NAME_MAX_LENGTH
	if not RegEx.create_from_string(NAME_PATTERN).search(world_name):
		return "Use only letters A-Z, space, _ and -."
	if FileAccess.file_exists(_path_for(world_name)):
		return "A world with this name already exists."
	return ""


func _path_for(world_name: String) -> String:
	return saves_dir().path_join(world_name.strip_edges() + EXTENSION)


## Starts a new world: resets the game state, writes the first save and prepares
## main_stage to start empty. Returns an error message or "".
func create_world(world_name: String, target: int) -> String:
	world_name = world_name.strip_edges()
	var error := validate_name(world_name)
	if not error.is_empty():
		return error
	Autoload.reset_game()
	Config.target = target
	var now := int(Time.get_unix_time_from_system())
	current_header = {
		"name": world_name,
		"points": int(Autoload.score),
		"timer": 0.0,
		"created": now,
		"last_saved": now,
		"version": VERSION,
	}
	current_path = _path_for(world_name)
	var data := _build_data([], 0.0)
	if not _write(current_path, data):
		current_path = ""
		return "Could not write the save file."
	pending_data = data
	return ""


## Reads a save file, restores config, score and upgrades and prepares main_stage
## to rebuild the buildings. Returns an error message or "".
func load_world(path: String) -> String:
	var data := read_file(path)
	if data.is_empty():
		return "The save file is damaged or incomplete."
	Config.load_save(data.get("config", {}))
	Autoload.load_save(data.get("autoload", {}), data.get("upgrades", {}))
	current_header = data["header"].duplicate()
	current_path = path
	pending_data = data
	return ""


## Saves the running game. `stage` is main_stage (provides timer and buildings).
func save_game(stage) -> bool:
	if current_path.is_empty():
		push_warning("save_game: no world is loaded")
		return false
	var data := _build_data(stage.collect_buildings(), stage.elapsed_time)
	if not _write(current_path, data):
		return false
	current_header = data["header"]
	return true


func _build_data(buildings: Array, timer: float) -> Dictionary:
	var header := current_header.duplicate()
	header["points"] = int(Autoload.score)
	header["timer"] = snappedf(timer, 0.01)
	header["last_saved"] = int(Time.get_unix_time_from_system())
	header["version"] = VERSION
	# Key order is kept in the file (sort_keys = false), so the header comes first.
	return {
		"header": header,
		"config": Config.to_save(),
		"autoload": Autoload.to_save(),
		"upgrades": Autoload.upgrades_to_save(),
		"buildings": buildings,
	}


func _write(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		push_error("Cannot write save %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data, "\t", false))
	file.close()
	return true


## Reads and validates a save file. Returns {} for a damaged or incomplete file.
func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {}
	var data: Dictionary = parsed
	var header = data.get("header")
	if not header is Dictionary:
		return {}
	for key in ["name", "points", "timer", "created"]:
		if not header.has(key):
			return {}
	if not (header["name"] is String and _is_number(header["points"]) \
			and _is_number(header["timer"]) and _is_number(header["created"])):
		return {}
	if float(header["points"]) < 0 or float(header["timer"]) < 0:
		return {}
	if int(header.get("version", VERSION)) > VERSION:
		return {}
	for section in ["config", "autoload", "upgrades"]:
		if not data.get(section, {}) is Dictionary:
			return {}
	if not data.get("buildings", []) is Array:
		return {}
	return data


func _is_number(value) -> bool:
	return value is int or value is float


## Headers of all valid saves, newest save first. Each entry also has "path".
func list_saves() -> Array:
	var result := []
	var dir := DirAccess.open(saves_dir())
	if not dir:
		return result
	for file_name in dir.get_files():
		if not file_name.ends_with(EXTENSION):
			continue
		var path := saves_dir().path_join(file_name)
		var data := read_file(path)
		if data.is_empty():
			continue
		var entry: Dictionary = data["header"].duplicate()
		entry["path"] = path
		result.append(entry)
	result.sort_custom(func(a, b): return float(a.get("last_saved", a["created"])) > float(b.get("last_saved", b["created"])))
	return result


## Local date and time of a unix timestamp, e.g. "2026-12-08 14:05".
static func format_timestamp(unix_time: float) -> String:
	var bias_minutes := int(Time.get_time_zone_from_system().get("bias", 0))
	var dt := Time.get_datetime_dict_from_unix_time(int(unix_time) + bias_minutes * 60)
	return "%04d-%02d-%02d %02d:%02d" % [dt["year"], dt["month"], dt["day"], dt["hour"], dt["minute"]]


## Play time as "mm:ss" or "h:mm:ss".
static func format_timer(seconds: float) -> String:
	var total := int(seconds)
	if total >= 3600:
		return "%d:%02d:%02d" % [total / 3600, (total / 60) % 60, total % 60]
	return "%02d:%02d" % [total / 60, total % 60]
