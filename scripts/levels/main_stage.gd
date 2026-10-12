extends Node2D

@onready var tile_map: TileMap = $TileMap

var preview_building: Node2D
var preview_item
var preview_rotation: int = 0
var occupied_cells: Dictionary = {}         # cell → building
var building_to_cells: Dictionary = {}      # building → Array[Vector2i]
var score_label: Label
var core_placed: bool = false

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
	Autoload.score_changed.connect(_on_score_changed)
	_on_score_changed(Autoload.score)


func _on_score_changed(new_score: int) -> void:
	score_label.text = "Score: %d" % new_score


func _process(_delta):
	if preview_building:
		var cell: Vector2i = get_snapped_cell()
		var local_pos: Vector2 = tile_map.map_to_local(cell)
		preview_building.position = local_pos
		if can_place(cell):
			preview_building.modulate = Color(1, 1, 1, 0.5)
		else:
			preview_building.modulate = Color(1, 0.3, 0.3, 0.5)


func _input(event):
	if event.is_action_pressed("accept") and preview_building:
		try_place()
	if event is InputEventKey and event.pressed and not event.echo:
		if preview_building and event.keycode == KEY_R:
			preview_rotation = (preview_rotation + 1) % 4
			preview_building.rotation_degrees = preview_rotation * 90.0
		if event.keycode == KEY_ESCAPE and preview_building:
			_cancel_preview()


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
	preview_building.rotation_degrees = saved_rotation * 90.0


func remove_building(building: Node2D):
	if not building_to_cells.has(building):
		return
	for cell in building_to_cells[building]:
		occupied_cells.erase(cell)
	building_to_cells.erase(building)
	building.queue_free()
