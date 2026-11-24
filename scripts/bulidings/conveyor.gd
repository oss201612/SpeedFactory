extends Building

## Conveyor: takes items from its back side and moves them to the building in front.

## Item currently moving across the conveyor.
var held_item: String = ""
## Progress of the moving item from 0 to 1.
var item_progress: float = 0.0

## Marker for the moving item. Kept hidden: items have no color or texture on the belt.
var _item_dot: Polygon2D


## Creates the moving-item marker and shared building UI.
func _ready() -> void:
	inventory_capacity = 1
	transfer_speed = 1.5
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


## Starts moving an item if the conveyor is empty and the entering side is valid.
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


## Advances the item and tries to deliver it when it reaches the end.
func _process(delta: float) -> void:
	super._process(delta)
	if held_item.is_empty():
		return
	item_progress += transfer_speed * delta
	_item_dot.position = Vector2(-16.0 + 32.0 * clampf(item_progress, 0.0, 1.0), 0)
	if item_progress >= 1.0:
		_try_output()


## Attempts to send the moving item to the building in front of the conveyor.
func _try_output() -> void:
	var next := building_at(cell + _dir_vec(facing))
	if next and output_to_building(next, held_item, facing):
		held_item = ""
		item_progress = 0.0
