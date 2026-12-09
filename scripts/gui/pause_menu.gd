extends CanvasLayer

## Pause menu opened with Esc in main_stage. Pauses the game tree while visible.

const MAIN_MENU_SCENE := "res://scripts/levels/main_menu.tscn"
const LOAD_MENU_SCENE := "res://scripts/gui/load_menu.tscn"

## Set by main_stage before adding the menu to the tree.
var stage: Node

@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	%ResumeButton.pressed.connect(close)
	%SaveButton.pressed.connect(_on_save_pressed)
	%LoadButton.pressed.connect(_on_load_pressed)
	%MainMenuButton.pressed.connect(_on_main_menu_pressed)
	%ExitButton.pressed.connect(_on_exit_pressed)


func open() -> void:
	status_label.text = ""
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _save() -> bool:
	var ok: bool = stage.save_game()
	status_label.text = "Game saved." if ok else "Saving failed!"
	return ok


func _on_save_pressed() -> void:
	_save()


func _on_load_pressed() -> void:
	_change_scene(LOAD_MENU_SCENE)


func _on_main_menu_pressed() -> void:
	if _save():
		_change_scene(MAIN_MENU_SCENE)


func _on_exit_pressed() -> void:
	if _save():
		get_tree().quit()


func _change_scene(path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
