extends Control

const DIFFICULTIES := [
	{"label": "1 million point", "target": 1000000},
	{"label": "3 million points", "target": 3000000},
	{"label": "5 million points", "target": 5000000}
]

var content: VBoxContainer


func _ready() -> void:
	_build_main_menu()


func _create_content(title_text: String) -> VBoxContainer:
	for child in get_children():
		child.queue_free()

	var background := ColorRect.new()
	background.color = Color(0.06, 0.08, 0.12)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(360, 0)
	content.add_theme_constant_override("separation", 16)
	center.add_child(content)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	content.add_child(title)
	return content


func _add_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(360, 54)
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(callback)
	content.add_child(button)
	return button


func _build_main_menu() -> void:
	_create_content("SpeedFactory")
	_add_button("New Game", _show_difficulty_menu)
	_add_button("Load", _on_load_pressed)


func _show_difficulty_menu() -> void:
	_create_content("Select difficulty")
	for difficulty in DIFFICULTIES:
		_add_button(difficulty["label"], _start_new_game.bind(difficulty["target"]))
	_add_button("Back", _build_main_menu)


func _start_new_game(target: int) -> void:
	Config.target = target
	Autoload.reset_game()
	get_tree().change_scene_to_file("res://scripts/levels/main_stage.tscn")


func _on_load_pressed() -> void:
	pass
