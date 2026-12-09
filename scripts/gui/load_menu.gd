extends Control

## Load world: a table of saves (name, points, time, created, Play button).
## Shows only a "chickens" text when there are no saves.

const MAIN_MENU_SCENE := "res://scripts/levels/main_menu.tscn"
const GAME_SCENE := "res://scripts/levels/main_stage.tscn"
const COLUMNS: Array[String] = ["Name", "Points", "Time", "Created", ""]
const FONT_SIZE := 18

@onready var table: GridContainer = %SaveTable
@onready var scroll: ScrollContainer = %Scroll
@onready var empty_label: Label = %EmptyLabel
@onready var error_label: Label = %ErrorLabel


func _ready() -> void:
	%BackButton.pressed.connect(func(): get_tree().change_scene_to_file(MAIN_MENU_SCENE))
	error_label.text = ""
	_fill_table()


func _fill_table() -> void:
	for child in table.get_children():
		child.queue_free()
	var saves := SaveManager.list_saves()
	empty_label.visible = saves.is_empty()
	scroll.visible = not saves.is_empty()
	if saves.is_empty():
		return
	table.columns = COLUMNS.size()
	for column in COLUMNS:
		_add_cell(column, true)
	for save in saves:
		_add_cell(str(save["name"]))
		_add_cell(str(int(save["points"])))
		_add_cell(SaveManager.format_timer(float(save["timer"])))
		_add_cell(SaveManager.format_timestamp(float(save["created"])))
		var play := Button.new()
		play.text = "Play"
		play.custom_minimum_size = Vector2(90, 36)
		play.add_theme_font_size_override("font_size", FONT_SIZE)
		play.pressed.connect(_on_play_pressed.bind(str(save["path"])))
		table.add_child(play)


func _add_cell(text: String, is_header: bool = false) -> void:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	if is_header:
		label.modulate = Color(1, 1, 1, 0.6)
	table.add_child(label)


func _on_play_pressed(path: String) -> void:
	var error := SaveManager.load_world(path)
	if not error.is_empty():
		error_label.text = error
		return
	get_tree().change_scene_to_file(GAME_SCENE)
