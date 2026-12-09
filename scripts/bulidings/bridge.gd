extends Building

## Bridge: crossing of two conveyor lines. An item entering from any side leaves on the
## opposite side. Horizontal (left/right) and vertical (up/down) lanes are independent;
## inside one lane the item that arrives first goes first.

## Items per second without the "transfer_speed" upgrade.
const BASE_SPEED := 3.0

## Lane 0 = horizontal, lane 1 = vertical. Empty string means the lane is free.
var _lane_item: Array[String] = ["", ""]
## Side through which the lane item leaves.
var _lane_exit: Array[int] = [0, 0]
## Progress of the lane item from 0 to 1.
var _lane_progress: Array[float] = [0.0, 0.0]


func _ready() -> void:
	inventory_capacity = 2
	transfer_speed = BASE_SPEED
	footprint = Vector2i.ONE
	is_transport = true
	rotates = false
	input_sides = [true, true, true, true]
	output_sides = [true, true, true, true]
	super._ready()


func accept_item(type: String, input_side: int = -1) -> bool:
	if input_side < 0:
		return false
	var lane := input_side % 2
	if not _lane_item[lane].is_empty():
		return false
	_lane_item[lane] = type
	_lane_exit[lane] = _opposite_side(input_side)
	_lane_progress[lane] = 0.0
	inventory[type] = int(inventory.get(type, 0)) + 1
	_record_transfer(_received_during_sample, type)
	return true


func _process(delta: float) -> void:
	transfer_speed = BASE_SPEED + Autoload.upgrade_value("transfer_speed")
	super._process(delta)
	for lane in 2:
		if _lane_item[lane].is_empty():
			continue
		_lane_progress[lane] += transfer_speed * delta
		if _lane_progress[lane] < 1.0:
			continue
		var exit_side := _lane_exit[lane]
		var target := building_at(cell + _dir_vec(exit_side))
		if target and output_to_building(target, _lane_item[lane], exit_side):
			_lane_item[lane] = ""
			_lane_progress[lane] = 0.0


func get_save_data() -> Dictionary:
	return {
		"lane_items": _lane_item.duplicate(),
		"lane_exits": _lane_exit.duplicate(),
		"lane_progress": _lane_progress.duplicate(),
	}


func load_save_data(data: Dictionary) -> void:
	inventory.clear()
	var saved_items = data.get("lane_items", [])
	var saved_exits = data.get("lane_exits", [])
	var saved_progress = data.get("lane_progress", [])
	for lane in 2:
		_lane_item[lane] = ""
		if saved_items is Array and lane < saved_items.size():
			_lane_item[lane] = str(saved_items[lane])
		if saved_exits is Array and lane < saved_exits.size():
			_lane_exit[lane] = posmod(int(saved_exits[lane]), 4)
		if saved_progress is Array and lane < saved_progress.size():
			_lane_progress[lane] = clampf(float(saved_progress[lane]), 0.0, 1.0)
		if not _lane_item[lane].is_empty():
			inventory[_lane_item[lane]] = int(inventory.get(_lane_item[lane], 0)) + 1
