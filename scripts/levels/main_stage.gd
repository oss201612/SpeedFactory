extends Node2D

@onready var tile_map: TileMap = $TileMap

var preview_building: Node2D
var preview_item
var preview_rotation: int = 0
var occupied_cells: Dictionary = {}         # cell → building
var building_to_cells: Dictionary = {}      # building → Array[Vector2i]
var score_label: Label
var time_label: Label
var finish_panel: PanelContainer
var finish_label: Label
var core_placed: bool = false
var elapsed_time: float = 0.0
var game_finished: bool = false
## Click window with building options (drill resource, recipe) and its state.
var choice_popup: PopupMenu
var choice_building: Building
var choice_ids: Array = []

const GRID_COLOR := Color(1, 1, 1, 0.08)


func _draw() -> void:
	var tile_size := Config.TILE_SIZE
	var w := Config.MAP_WIDTH_PX
	var h := Config.MAP_HEIGHT_PX
	for x in range(0, w + 1, tile_size):
		draw_line(Vector2(x, 0), Vector2(x, h), GRID_COLOR)
	for y in range(0, h + 1, tile_size):
		draw_line(Vector2(0, y), Vector2(w, y), GRID_COLOR)


func _ready() -> void:
	queue_redraw()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	score_label = Label.new()
	score_label.position = Vector2(10, 10)
	score_label.add_theme_font_size_override("font_size", 24)
	canvas.add_child(score_label)
	time_label = Label.new()
	time_label.position = Vector2(10, 42)
	time_label.add_theme_font_size_override("font_size", 20)
	canvas.add_child(time_label)

	finish_panel = PanelContainer.new()
	finish_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	finish_panel.custom_minimum_size = Vector2(420, 190)
	finish_panel.visible = false
	canvas.add_child(finish_panel)
	var finish_margin := MarginContainer.new()
	finish_margin.add_theme_constant_override("margin_left", 24)
	finish_margin.add_theme_constant_override("margin_top", 24)
	finish_margin.add_theme_constant_override("margin_right", 24)
	finish_margin.add_theme_constant_override("margin_bottom", 24)
	finish_panel.add_child(finish_margin)
	finish_label = Label.new()
	finish_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	finish_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	finish_label.add_theme_font_size_override("font_size", 26)
	finish_margin.add_child(finish_label)

	choice_popup = PopupMenu.new()
	canvas.add_child(choice_popup)
	choice_popup.id_pressed.connect(_on_choice_selected)

	Autoload.score_changed.connect(_on_score_changed)
	_on_score_changed(Autoload.score)
	_update_time_label()


func _on_score_changed(new_score: int) -> void:
	score_label.text = "Score: %d / %d" % [new_score, Config.target]
	if not game_finished and new_score >= Config.target:
		_finish_game()


func _process(delta):
	if game_finished:
		return
	elapsed_time += delta
	_update_time_label()
	if preview_building:
		var cell: Vector2i = get_snapped_cell()
		var local_pos: Vector2 = tile_map.map_to_local(cell)
		preview_building.position = local_pos
		if can_place(cell):
			preview_building.modulate = Color(1, 1, 1, 0.5)
		else:
			preview_building.modulate = Color(1, 0.3, 0.3, 0.5)


func _update_time_label() -> void:
	var total_seconds := int(elapsed_time)
	var minutes := total_seconds / 60
	var seconds := total_seconds % 60
	time_label.text = "Time: %02d:%02d" % [minutes, seconds]


func _finish_game() -> void:
	game_finished = true
	if preview_building:
		_cancel_preview()
	$World/Player.set_physics_process(false)
	finish_label.text = "You win!\nTime: %s" % _format_time(elapsed_time)
	finish_panel.visible = true


func _format_time(seconds_elapsed: float) -> String:
	var total_seconds := int(seconds_elapsed)
	return "%02d:%02d" % [total_seconds / 60, total_seconds % 60]


func _input(event):
	if game_finished:
		return
	if event.is_action_pressed("accept") and preview_building:
		try_place()
	if event is InputEventKey and event.pressed and not event.echo:
		if preview_building and event.keycode == KEY_R:
			preview_rotation = (preview_rotation + 1) % 4
			_apply_preview_rotation()
		if event.keycode == KEY_ESCAPE and preview_building:
			_cancel_preview()


## Rotates the preview sprite, unless the building keeps a fixed sprite (Building.rotates).
func _apply_preview_rotation() -> void:
	if not preview_building:
		return
	var rotates = preview_building.get("rotates")
	preview_building.rotation_degrees = preview_rotation * 90.0 if rotates != false else 0.0


## Mouse clicks on the map. Unhandled input, so clicks on GUI (building menu) are ignored.
## Right click: cancel the placement preview, otherwise remove the building under the cursor.
## Left click (no preview): open the choice window of the building under the cursor.
func _unhandled_input(event: InputEvent) -> void:
	if game_finished:
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if preview_building:
			_cancel_preview()
		else:
			var building = _building_under_mouse()
			if building:
				remove_building(building)
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_LEFT and not preview_building:
		var building = _building_under_mouse()
		if building is Building and _open_choice_popup(building):
			get_viewport().set_input_as_handled()


func _building_under_mouse():
	return occupied_cells.get(tile_map.local_to_map(get_global_mouse_position()))


## Shows the small window with the building's options (drill resource, recipe, ...).
## Returns false when the building has fewer than two options.
func _open_choice_popup(building: Building) -> bool:
	var choices: Array = building.get_choices()
	if choices.size() < 2:
		return false
	var selected := building.get_selected_choice()
	choice_popup.clear()
	choice_ids.clear()
	for i in choices.size():
		choice_popup.add_radio_check_item(choices[i]["label"], i)
		choice_popup.set_item_checked(i, choices[i]["id"] == selected)
		choice_ids.append(choices[i]["id"])
	choice_building = building
	choice_popup.reset_size()
	choice_popup.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))
	return true


func _on_choice_selected(index: int) -> void:
	if is_instance_valid(choice_building) and index >= 0 and index < choice_ids.size():
		choice_building.select_choice(choice_ids[index])
	choice_building = null


func _cancel_preview():
	preview_building.queue_free()
	preview_building = null
	preview_item = null
	preview_rotation = 0


func get_snapped_cell() -> Vector2i:
	var mouse_world: Vector2 = get_global_mouse_position()
	var cell: Vector2i = tile_map.local_to_map(mouse_world)
	var offset := Vector2i(
		preview_item.footprint.x / 2,
		preview_item.footprint.y / 2
	)
	cell -= offset
	return cell


func start_preview(item):
	if game_finished:
		return
	# Clicking the same item again cancels placement mode
	if preview_building and preview_item == item:
		_cancel_preview()
		return
	if preview_building:
		preview_building.queue_free()
	preview_item = item
	preview_rotation = 0
	preview_building = item.scene.instantiate()
	$World.add_child(preview_building)
	if preview_building.has_method("set_preview_mode"):
		preview_building.set_preview_mode(true)
	preview_building.modulate.a = 0.5


func can_place(cell: Vector2i) -> bool:
	if preview_item.name == "core-shard" and core_placed:
		return false
	for x in range(preview_item.footprint.x):
		for y in range(preview_item.footprint.y):
			var check_cell := cell + Vector2i(x, y)
			if not tile_map.get_used_rect().has_point(check_cell):
				return false
			var tile_data = tile_map.get_cell_source_id(0, check_cell)
			if tile_data == -1:
				return false
			if occupied_cells.has(check_cell):
				return false
	return true


func try_place():
	if not preview_building:
		return
	var cell = get_snapped_cell()
	if not can_place(cell):
		return

	var cells := []
	for x in range(preview_item.footprint.x):
		for y in range(preview_item.footprint.y):
			var occupied_cell: Vector2i = cell + Vector2i(x, y)
			occupied_cells[occupied_cell] = preview_building
			cells.append(occupied_cell)

	building_to_cells[preview_building] = cells

	if preview_building.has_method("setup"):
		preview_building.setup(cell, preview_rotation)
	if preview_building.has_method("set_preview_mode"):
		preview_building.set_preview_mode(false)

	preview_building.set_meta("item_name", preview_item.name)
	if preview_item.name == "core-shard":
		core_placed = true

	preview_building.z_index = 0
	preview_building.modulate = Color(1, 1, 1, 1)

	# Keep placing the same item — restart preview with same rotation
	var item_to_continue = preview_item
	var saved_rotation = preview_rotation
	preview_building = null
	start_preview(item_to_continue)
	preview_rotation = saved_rotation
	_apply_preview_rotation()


func remove_building(building: Node2D):
	if not building_to_cells.has(building):
		return
	for cell in building_to_cells[building]:
		occupied_cells.erase(cell)
	building_to_cells.erase(building)
	if building.get_meta("item_name", "") == "core-shard":
		core_placed = false
	building.queue_free()
