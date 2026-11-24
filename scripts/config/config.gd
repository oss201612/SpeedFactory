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

var target: int = 1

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

	
