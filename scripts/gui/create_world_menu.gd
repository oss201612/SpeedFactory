extends Control

## New world: name (A-Z, space, _ and -, max 16 chars) and goal. Creates the save file
## right away and starts main_stage.

const MAIN_MENU_SCENE := "res://scripts/levels/main_menu.tscn"
const GAME_SCENE := "res://scripts/levels/main_stage.tscn"

@onready var name_edit: LineEdit = %NameEdit
@onready var difficulty_option: OptionButton = %DifficultyOption
@onready var error_label: Label = %ErrorLabel


func _ready() -> void:
	name_edit.max_length = SaveManager.NAME_MAX_LENGTH
	name_edit.text_changed.connect(_on_name_changed)
	name_edit.text_submitted.connect(func(_text): _on_create_pressed())
	for difficulty in Config.DIFFICULTIES:
		difficulty_option.add_item(difficulty["label"])
	difficulty_option.select(Config.DEFAULT_DIFFICULTY)
	%CreateButton.pressed.connect(_on_create_pressed)
	%BackButton.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU_SCENE))
	error_label.text = ""
	name_edit.grab_focus()


## Drops characters that are not allowed while typing.
func _on_name_changed(new_text: String) -> void:
	var clean := SaveManager.sanitize_name(new_text)
	if clean != new_text:
		var caret := name_edit.caret_column - (new_text.length() - clean.length())
		name_edit.text = clean
		name_edit.caret_column = clampi(caret, 0, clean.length())
	error_label.text = ""


func _on_create_pressed() -> void:
	var target: int = Config.DIFFICULTIES[difficulty_option.selected]["target"]
	var error := SaveManager.create_world(name_edit.text, target)
	if not error.is_empty():
		error_label.text = error
		return
	get_tree().change_scene_to_file(GAME_SCENE)
