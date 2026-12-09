extends Control

## Main menu (start scene). Every menu is its own scene; buttons switch scenes.

const CREATE_WORLD_SCENE := "res://scripts/gui/create_world_menu.tscn"
const LOAD_MENU_SCENE := "res://scripts/gui/load_menu.tscn"
const TUTORIAL_SCENE := "res://scripts/gui/tutorial_menu.tscn"


func _ready() -> void:
	%Button.pressed.connect(_on_new_game_pressed)
	%Button2.pressed.connect(_on_load_pressed)
	%TutorialButton.pressed.connect(func(): get_tree().change_scene_to_file(TUTORIAL_SCENE))
	%Button3.pressed.connect(_on_exit_pressed)


func _on_new_game_pressed() -> void:
	get_tree().change_scene_to_file(CREATE_WORLD_SCENE)


func _on_load_pressed() -> void:
	get_tree().change_scene_to_file(LOAD_MENU_SCENE)


func _on_exit_pressed() -> void:
	get_tree().quit()
