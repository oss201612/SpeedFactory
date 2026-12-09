extends Building

## Splitter: one input from the back (left side when facing right), three outputs
## (left turn, straight, right turn). Outputs take turns one item at a time; a blocked
## output is skipped.

## Items per second without the "transfer_speed" upgrade.
const BASE_SPEED := 3.0

## Item currently inside the splitter.
var held_item: String = ""
## Progress of the held item from 0 to 1.
var item_progress: float = 0.0
## Index into _output_order() of the output that gets the next item.
var _next_output: int = 0


func _ready() -> void:
	inventory_capacity = 1
	transfer_speed = BASE_SPEED
	footprint = Vector2i.ONE
	is_transport = true
	input_sides = [false, false, false, false]
	output_sides = [false, false, false, false]
	super._ready()


func setup(c: Vector2i, dir: int) -> void:
	super.setup(c, dir)
	input_sides = [false, false, false, false]
	output_sides = [true, true, true, true]
	input_sides[_opposite_side(facing)] = true
	output_sides[_opposite_side(facing)] = false


func accept_item(type: String, input_side: int = -1) -> bool:
	if not held_item.is_empty():
		return false
	if input_side >= 0 and not _side_is_enabled(input_sides, input_side):
		return false
	held_item = type
	inventory[type] = 1
	item_progress = 0.0
	_record_transfer(_received_during_sample, type)
	return true


func _process(delta: float) -> void:
	transfer_speed = BASE_SPEED + Autoload.upgrade_value("transfer_speed")
	super._process(delta)
	if held_item.is_empty():
		return
	item_progress += transfer_speed * delta
	if item_progress >= 1.0:
		_try_output()


## The three output sides in round-robin order: left turn, straight, right turn.
func _output_order() -> Array[int]:
	var order: Array[int] = [posmod(facing - 1, 4), facing, posmod(facing + 1, 4)]
	return order


func _try_output() -> void:
	var order := _output_order()
	for i in order.size():
		var index := (_next_output + i) % order.size()
		var side: int = order[index]
		var target := building_at(cell + _dir_vec(side))
		if target and output_to_building(target, held_item, side):
			held_item = ""
			item_progress = 0.0
			_next_output = (index + 1) % order.size()
			return


func get_save_data() -> Dictionary:
	return {"item": held_item, "progress": item_progress, "next_output": _next_output}


func load_save_data(data: Dictionary) -> void:
	held_item = str(data.get("item", ""))
	inventory.clear()
	if not held_item.is_empty():
		inventory[held_item] = 1
	item_progress = clampf(float(data.get("progress", 0.0)), 0.0, 1.0)
	_next_output = posmod(int(data.get("next_output", 0)), 3)
