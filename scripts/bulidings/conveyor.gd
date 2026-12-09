extends Building

## Conveyor: takes items from its back side and moves them to the building in front.
## It carries a batch of up to Autoload.upgrade_value("conveyor_batch") items; items that
## join while the batch is moving ride along. Speed = BASE_SPEED + "transfer_speed" upgrade.

const BASE_SPEED := 1.5

## Items on the belt in arrival order.
var items: Array[String] = []
## Progress of the batch from 0 to 1.
var item_progress: float = 0.0

## Marker for the moving item. Kept hidden: items have no color or texture on the belt.
var _item_dot: Polygon2D


## Creates the moving-item marker and shared building UI.
func _ready() -> void:
	transfer_speed = BASE_SPEED
	footprint = Vector2i.ONE
	is_transport = true
	input_sides = [false, false, false, false]
	output_sides = [false, false, false, false]
	super._ready()
	_item_dot = Polygon2D.new()
	_item_dot.polygon = PackedVector2Array([
		Vector2(-5, -5), Vector2(5, -5), Vector2(5, 5), Vector2(-5, 5)
	])
	_item_dot.visible = false
	add_child(_item_dot)


func setup(c: Vector2i, dir: int) -> void:
	super.setup(c, dir)
	input_sides = [false, false, false, false]
	output_sides = [false, false, false, false]
	input_sides[_opposite_side(facing)] = true
	output_sides[facing] = true


## Batch size from the "conveyor_batch" upgrade.
func _capacity() -> int:
	return maxi(int(Autoload.upgrade_value("conveyor_batch")), 1)


## Adds an item to the batch if there is room and the entering side is valid.
func accept_item(type: String, input_side: int = -1) -> bool:
	if items.size() >= _capacity():
		return false
	if input_side >= 0 and not _side_is_enabled(input_sides, input_side):
		return false
	if items.is_empty():
		item_progress = 0.0
	items.append(type)
	inventory[type] = int(inventory.get(type, 0)) + 1
	_record_transfer(_received_during_sample, type)
	return true


## Advances the batch and tries to deliver it when it reaches the end.
func _process(delta: float) -> void:
	transfer_speed = BASE_SPEED + Autoload.upgrade_value("transfer_speed")
	super._process(delta)
	if items.is_empty():
		return
	item_progress += transfer_speed * delta
	_item_dot.position = Vector2(-16.0 + 32.0 * clampf(item_progress, 0.0, 1.0), 0)
	if item_progress >= 1.0:
		_try_output()


## Sends as many batch items as the building in front accepts.
func _try_output() -> void:
	var next := building_at(cell + _dir_vec(facing))
	if not next:
		return
	while not items.is_empty() and output_to_building(next, items[0], facing):
		items.pop_front()
	if items.is_empty():
		item_progress = 0.0


func get_save_data() -> Dictionary:
	return {"items": items.duplicate(), "progress": item_progress}


func load_save_data(data: Dictionary) -> void:
	items.clear()
	inventory.clear()
	var saved = data.get("items", [])
	if saved is Array:
		for type in saved:
			items.append(str(type))
			inventory[str(type)] = int(inventory.get(str(type), 0)) + 1
	item_progress = clampf(float(data.get("progress", 0.0)), 0.0, 1.0)
