extends Node

# Core world settings
const TILE_SIZE: int = 32

const MAP_WIDTH_TILES: int = 128
const MAP_HEIGHT_TILES: int = 128

# Derived values (pixels)
const MAP_WIDTH_PX: int = MAP_WIDTH_TILES * TILE_SIZE
const MAP_HEIGHT_PX: int = MAP_HEIGHT_TILES * TILE_SIZE

const FULLSCREEN_SIZE  = Vector2i(1920, 1080)
const WINDOWED_SIZE    = Vector2i(1600, 900) # 16:9 but smaller

## Selectable difficulties for a new world (score to reach).
## Hours are estimates for an average player, from a simulated economy. Upgrades multiply
## income, so time grows much slower than the target (2x points is far less than 2x time).
const DIFFICULTIES := [
	{"label": "Short: 15 million points (~1.5 h)", "target": 15000000},
	{"label": "Normal: 40 million points (~3 h)", "target": 40000000},
	{"label": "Long: 75 million points (~4.5 h)", "target": 75000000},
]
## Index into DIFFICULTIES preselected in the new world menu.
const DEFAULT_DIFFICULTY: int = 1

## Points a new world starts with (enough for a core, a drill and a few conveyors).
const STARTING_POINTS: float = 100.0

## Price of each building in points, by InventoryItem name. Removing a building refunds it.
const BUILDING_COSTS := {
	"core-shard": 0,
	"conveyor": 2,
	"bridge": 8,
	"splitter": 12,
	"drill": 25,
	"sawmill": 25,
	"smelter": 60,
	"press": 80,
	"workshop": 150,
	"refinary": 400,
}


static func building_cost(item_name: String) -> int:
	return int(BUILDING_COSTS.get(item_name, 0))


## Score needed to win the current world.
var target: int = 1


func _ready() -> void:
	# F11 must work in the pause menu too.
	process_mode = Node.PROCESS_MODE_ALWAYS


## Data stored in the save file ("config" section).
func to_save() -> Dictionary:
	return {"target": target}


func load_save(data: Dictionary) -> void:
	target = maxi(int(data.get("target", DIFFICULTIES[0]["target"])), 1)


func _process(_delta):
	if Input.is_action_just_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		


func toggle_fullscreen():
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		DisplayServer.window_set_size(FULLSCREEN_SIZE)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(WINDOWED_SIZE)

	
