extends Building

## Bridge: crossing of two conveyor lines. An item entering from any side leaves on the
## opposite side. Horizontal (left/right) and vertical (up/down) lanes are independent;
## inside one lane the item that arrives first goes first.

## Lane 0 = horizontal, lane 1 = vertical. Empty string means the lane is free.
var _lane_item: Array[String] = ["", ""]
## Side through which the lane item leaves.
var _lane_exit: Array[int] = [0, 0]
## Progress of the lane item from 0 to 1.
var _lane_progress: Array[float] = [0.0, 0.0]


func _ready() -> void:
	inventory_capacity = 2
	transfer_speed = 3.0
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
