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

## Pause menu (Esc) and the time since the last autosave.
var pause_menu: CanvasLayer
## Upgrade shop (Tab). The game keeps running while it is open.
var upgrade_menu: CanvasLayer
var _autosave_elapsed: float = 0.0
## Short message under the timer ("Game saved"), hidden after _hint_time_left seconds.
var hint_label: Label
var _hint_time_left: float = 0.0

const GRID_COLOR := Color(1, 1, 1, 0.08)
## All placeable buildings (InventoryItem) – used to rebuild buildings from a save.
const BUILDING_LIST: Inventory = preload("res://scripts/players/inventory.tres")
const PAUSE_MENU_SCENE := preload("res://scripts/gui/pause_menu.tscn")
const UPGRADE_MENU_SCENE := preload("res://scripts/gui/upgrade_menu.tscn")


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
	hint_label = Label.new()
	hint_label.position = Vector2(10, 70)
	hint_label.add_theme_font_size_override("font_size", 16)
	hint_label.visible = false
	canvas.add_child(hint_label)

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

	pause_menu = PAUSE_MENU_SCENE.instantiate()
	pause_menu.stage = self
	add_child(pause_menu)
	upgrade_menu = UPGRADE_MENU_SCENE.instantiate()
	add_child(upgrade_menu)

	_load_world(SaveManager.pending_data)
	SaveManager.pending_data = {}

	Autoload.score_changed.connect(_on_score_changed)
	_on_score_changed(Autoload.score)
	_update_time_label()


func _on_score_changed(new_score: float) -> void:
	score_label.text = "Score: %d / %d" % [int(new_score), Config.target]
	if not game_finished and new_score >= Config.target:
		_finish_game()


func _process(delta):
	if _hint_time_left > 0.0:
		_hint_time_left -= delta
		hint_label.visible = _hint_time_left > 0.0
	if game_finished:
		return
	elapsed_time += delta
	_update_time_label()
	_autosave_elapsed += delta
	if _autosave_elapsed >= SaveManager.AUTOSAVE_SECONDS:
		save_game()
	if preview_building:
		var cell: Vector2i = get_snapped_cell()
		var local_pos: Vector2 = tile_map.map_to_local(cell)
		preview_building.position = local_pos
		if can_place(cell) and _can_afford(preview_item):
			preview_building.modulate = Color(1, 1, 1, 0.5)
		else:
			preview_building.modulate = Color(1, 0.3, 0.3, 0.5)


func _update_time_label() -> void:
	time_label.text = "Time: %s" % SaveManager.format_timer(elapsed_time)


func _finish_game() -> void:
	game_finished = true
	if preview_building:
		_cancel_preview()
	$World/Player.set_physics_process(false)
	finish_label.text = "You win!\nTime: %s" % SaveManager.format_timer(elapsed_time)
	finish_panel.visible = true
	save_game()


## Saves the world (autosave, pause menu). Returns true on success.
func save_game() -> bool:
	_autosave_elapsed = 0.0
	var ok := SaveManager.save_game(self)
	_show_hint("Game saved" if ok else "Saving failed!")
	return ok


func _show_hint(text: String) -> void:
	hint_label.text = text
	hint_label.visible = true
	_hint_time_left = 2.0


## Building entries for the save file.
func collect_buildings() -> Array:
	var result := []
	for building in building_to_cells:
		if not is_instance_valid(building):
			continue
		result.append({
			"type": str(building.get_meta("item_name", "")),
			"cell": [building.cell.x, building.cell.y],
			"facing": building.facing,
			"state": building.get_save_data(),
		})
	return result


## Restores timer and buildings from save data (empty data = fresh world).
## Config, score and upgrades are already restored by SaveManager.
func _load_world(data: Dictionary) -> void:
	if data.is_empty():
		return
	elapsed_time = maxf(float(data.get("header", {}).get("timer", 0.0)), 0.0)
	for entry in data.get("buildings", []):
		if not entry is Dictionary:
			continue
		var type := str(entry.get("type", ""))
		var item = _item_by_name(type)
		var saved_cell = entry.get("cell", [])
		if not item or not saved_cell is Array or saved_cell.size() != 2:
			push_warning("Save: skipping invalid building %s" % [entry])
			continue
		var cell := Vector2i(int(saved_cell[0]), int(saved_cell[1]))
		if not can_place(cell, item):
			push_warning("Save: skipping %s at %s (cell not free)" % [type, cell])
			continue
		var building: Node2D = item.scene.instantiate()
		$World.add_child(building)
		building.position = tile_map.map_to_local(cell)
		_register_building(building, item, cell, posmod(int(entry.get("facing", 0)), 4))
		var state = entry.get("state", {})
		if building.has_method("load_save_data") and state is Dictionary:
			building.load_save_data(state)


## Returns the InventoryItem with the given name, or null.
func _item_by_name(item_name: String):
	for item in BUILDING_LIST.items:
		if item and item.name == item_name:
			return item
	return null


func _input(event):
	if event.is_action_pressed("toggle_upgrades"):
		upgrade_menu.toggle()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_ESCAPE and not preview_building:
		if upgrade_menu.visible:
			upgrade_menu.close()
		else:
			pause_menu.open()
		get_viewport().set_input_as_handled()
		return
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


## Checks map bounds, free cells and the single-core rule. `item` defaults to the preview item.
func can_place(cell: Vector2i, item = null) -> bool:
	if item == null:
		item = preview_item
	if item.name == "core-shard" and core_placed:
		return false
	for x in range(item.footprint.x):
		for y in range(item.footprint.y):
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
	var price := Config.building_cost(preview_item.name)
	if not Autoload.spend(price):
		_show_hint("Not enough points (%s costs %d)" % [preview_item.name, price])
		return

	if preview_building.has_method("set_preview_mode"):
		preview_building.set_preview_mode(false)
	_register_building(preview_building, preview_item, cell, preview_rotation)
	preview_building.z_index = 0
	preview_building.modulate = Color(1, 1, 1, 1)

	# Keep placing the same item — restart preview with same rotation
	var item_to_continue = preview_item
	var saved_rotation = preview_rotation
	preview_building = null
	start_preview(item_to_continue)
	preview_rotation = saved_rotation
	_apply_preview_rotation()


## Marks the cells as occupied and finishes the placement of a real (non-preview) building.
func _register_building(building: Node2D, item, cell: Vector2i, rotation_index: int) -> void:
	var cells := []
	for x in range(item.footprint.x):
		for y in range(item.footprint.y):
			var occupied_cell: Vector2i = cell + Vector2i(x, y)
			occupied_cells[occupied_cell] = building
			cells.append(occupied_cell)
	building_to_cells[building] = cells
	building.set_meta("item_name", item.name)
	if building.has_method("setup"):
		building.setup(cell, rotation_index)
	if item.name == "core-shard":
		core_placed = true


func remove_building(building: Node2D):
	if not building_to_cells.has(building):
		return
	for cell in building_to_cells[building]:
		occupied_cells.erase(cell)
	building_to_cells.erase(building)
	var item_name := str(building.get_meta("item_name", ""))
	if item_name == "core-shard":
		core_placed = false
	# Full refund, so a misplaced building costs nothing.
	Autoload.add_points(Config.building_cost(item_name))
	building.queue_free()


func _can_afford(item) -> bool:
	return Autoload.score >= Config.building_cost(item.name)
