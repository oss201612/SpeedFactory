extends Node2D
class_name Building

## Shared parent for every placeable building.
## It owns storage, side configuration, transfer statistics, and the hover display.

## The two states shown in the building status bar.
enum BuildingStatus {
	RUNNING,
	SLEEPING
}

## Current operating state of this building.
@export var status: BuildingStatus = BuildingStatus.RUNNING
## Maximum number of items that can be stored at one time.
@export var inventory_capacity: int = 1
## Maximum transfer speed, expressed as items per second.
@export var transfer_speed: float = 1.0
## Building footprint in map cells, used to size the hover area.
@export var footprint: Vector2i = Vector2i.ONE
## Unused: prices live in Config.BUILDING_COSTS (by InventoryItem name).
@export var cost: int = 0
## Whether the sprite rotates with `facing`. Multi-cell buildings without a direction keep it
## off, because rotating around the top-left cell would move the sprite off its footprint.
@export var rotates: bool = true
## Map cell occupied by the top-left corner of this building.
var cell: Vector2i
## Direction the building faces: 0 right, 1 down, 2 left, 3 up.
var facing: int = 0
## Items currently stored by resource name and amount.
var inventory: Dictionary = {}
## Whether each side can receive items: right, down, left, up.
var input_sides: Array[bool] = [true, true, true, true]
## Whether each side can send items: right, down, left, up.
var output_sides: Array[bool] = [true, true, true, true]

## Number of items received during the current measurement window.
var _received_during_sample: Dictionary = {}
## Number of items sent during the current measurement window.
var _sent_during_sample: Dictionary = {}
## Per-resource transfer timestamps used for the rolling throughput window.
var _measured_received_rates: Dictionary = {}
var _measured_sent_rates: Dictionary = {}
var _received_timestamps: Dictionary = {}
var _sent_timestamps: Dictionary = {}
## Length of the lazy throughput measurement window.
@export_range(3.0, 5.0, 0.5) var throughput_sample_seconds: float = 5.0
## Elapsed time in the current throughput measurement window.
var _sample_elapsed: float = 0.0
## True after at least one complete five-second sample has been observed.
var _has_completed_sample: bool = false
## Collision area used to detect mouse hovering.
var _hover_area: Area2D
## Building menu that owns the shared info panel (gui/inventory.gd).
var _info_menu
## True while the mouse is over this building and its info is shown in the panel.
var _is_inspected: bool = false
## Transport buildings (conveyor, later splitter/bridge) move items between buildings.
## Items are only passed when at least one side of the transfer is a transport building,
## so production buildings never exchange items directly.
var is_transport: bool = false


## Creates the hover collision and finds the shared info panel.
func _ready() -> void:
	_create_hover_area()
	_info_menu = get_tree().root.get_node_or_null("MainStage/World/Player/CanvasLayer/Inventory")


## A removed building must not leave its data in the info panel.
func _exit_tree() -> void:
	if _is_inspected and is_instance_valid(_info_menu):
		_info_menu.clear_info(self)
	_is_inspected = false


## Updates placement data and rotates the building to its facing direction.
func setup(new_cell: Vector2i, direction: int) -> void:
	cell = new_cell
	facing = posmod(direction, 4)
	rotation_degrees = facing * 90.0 if rotates else 0.0
	_update_hover_shape()


## Options shown in the click window, as [{"id": String, "label": String}].
## The window opens only when a building offers two or more options.
func get_choices() -> Array:
	return []


## Id of the currently selected option, or an empty string.
func get_selected_choice() -> String:
	return ""


## Applies an option picked in the click window.
func select_choice(_id: String) -> void:
	pass


## Building state for the save file ("state" of the building entry). Must be JSON friendly.
func get_save_data() -> Dictionary:
	return {"inventory": inventory.duplicate()}


## Restores the state from get_save_data(). Called after setup().
func load_save_data(data: Dictionary) -> void:
	inventory = _int_dictionary(data.get("inventory", {}))


## Converts a dictionary read from JSON (numbers are floats) to item -> positive int.
static func _int_dictionary(value) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for key in value:
			var amount := int(value[key])
			if amount > 0:
				result[str(key)] = amount
	return result


## Accepts one item when storage, state, and the requested input side allow it.
## The optional side is the side through which the item enters.
func accept_item(type: String, input_side: int = -1) -> bool:
	if status != BuildingStatus.RUNNING:
		return false
	if input_side >= 0 and not _side_is_enabled(input_sides, input_side):
		return false
	if _stored_item_count() >= inventory_capacity:
		return false
	inventory[type] = int(inventory.get(type, 0)) + 1
	_record_transfer(_received_during_sample, type)
	return true


## Removes one item and records it as output, if the requested output side is valid.
func output_item(type: String, output_side: int = -1) -> bool:
	if output_side >= 0 and not _side_is_enabled(output_sides, output_side):
		return false
	if int(inventory.get(type, 0)) <= 0:
		return false
	inventory[type] -= 1
	if inventory[type] <= 0:
		inventory.erase(type)
	_record_transfer(_sent_during_sample, type)
	return true


## Sends one stored item to a neighboring building on the selected output side.
func output_to_building(target: Building, type: String, output_side: int) -> bool:
	if not target or target == self or not (is_transport or target.is_transport):
		return false
	if output_side >= 0 and not _side_is_enabled(output_sides, output_side):
		return false
	if int(inventory.get(type, 0)) <= 0:
		return false
	# Ask the destination first, so a rejected item never leaves this building.
	if not target.accept_item(type, _opposite_side(output_side)):
		return false
	output_item(type, output_side)
	return true


## Returns the main stage node, or null outside the game scene.
func _main_stage() -> Node:
	return get_tree().root.get_node_or_null("MainStage")


## Returns the building occupying a map cell, or null.
func building_at(map_cell: Vector2i) -> Building:
	var ms = _main_stage()
	if not ms:
		return null
	return ms.occupied_cells.get(map_cell) as Building


## Converts a side index into a map-cell offset.
func _dir_vec(side: int) -> Vector2i:
	match posmod(side, 4):
		0: return Vector2i(1, 0)
		1: return Vector2i(0, 1)
		2: return Vector2i(-1, 0)
		_: return Vector2i(0, -1)


## Returns every map cell touching a side of the footprint (corners excluded).
func _adjacent_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for x in range(footprint.x):
		cells.append(cell + Vector2i(x, -1))
		cells.append(cell + Vector2i(x, footprint.y))
	for y in range(footprint.y):
		cells.append(cell + Vector2i(-1, y))
		cells.append(cell + Vector2i(footprint.x, y))
	return cells


## Determines on which side of the footprint an adjacent cell lies.
func _side_to_cell(neighbor: Vector2i) -> int:
	if neighbor.x < cell.x:
		return 2
	if neighbor.x >= cell.x + footprint.x:
		return 0
	if neighbor.y < cell.y:
		return 3
	return 1


## Changes the status only when it differs, so the hover text is not rebuilt every frame.
func _set_status(running: bool) -> void:
	if (status == BuildingStatus.RUNNING) != running:
		set_running(running)


## Text for the "Recipe" row of the info panel, overridden by production buildings.
func _recipe_text() -> String:
	return "—"


## Marks the building as active or inactive and updates the hover text.
func set_running(running: bool) -> void:
	status = BuildingStatus.RUNNING if running else BuildingStatus.SLEEPING
	_update_hover_text()


## Enables or disables gameplay and inspection behavior for placement previews.
func set_preview_mode(preview: bool) -> void:
	set_process(not preview)
	if _hover_area:
		_hover_area.monitoring = not preview
		_hover_area.input_pickable = not preview


## Returns the number of stored items across all resource types.
func _stored_item_count() -> int:
	var count := 0
	for amount in inventory.values():
		count += int(amount)
	return count


## Updates throughput counters only while the building is being inspected.
func _process(delta: float) -> void:
	if not _is_inspected:
		return
	_sample_elapsed += delta
	_prune_transfer_timestamps(_received_timestamps)
	_prune_transfer_timestamps(_sent_timestamps)
	if _sample_elapsed >= throughput_sample_seconds:
		_measured_received_rates = _calculate_rolling_rates(_received_timestamps)
		_measured_sent_rates = _calculate_rolling_rates(_sent_timestamps)
		_has_completed_sample = true
	_update_hover_text()


## Builds the mouse-sensitive area without requiring every scene to add UI nodes.
func _create_hover_area() -> void:
	_hover_area = Area2D.new()
	_hover_area.name = "HoverArea"
	_hover_area.input_pickable = true
	var shape := CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	_hover_area.add_child(shape)
	add_child(_hover_area)
	_hover_area.mouse_entered.connect(_on_mouse_entered)
	_hover_area.mouse_exited.connect(_on_mouse_exited)
	_update_hover_shape()


## Resizes the hover collision to the building's footprint.
func _update_hover_shape() -> void:
	if not _hover_area or _hover_area.get_child_count() == 0:
		return
	var collision := _hover_area.get_child(0) as CollisionShape2D
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(footprint) * 32.0
	collision.shape = rectangle
	collision.position = rectangle.size / 2.0


## Fills the info panel and starts a fresh, lazy throughput sample.
func _on_mouse_entered() -> void:
	_sample_elapsed = 0.0
	_received_during_sample.clear()
	_sent_during_sample.clear()
	_received_timestamps.clear()
	_sent_timestamps.clear()
	_measured_received_rates.clear()
	_measured_sent_rates.clear()
	_has_completed_sample = false
	_is_inspected = true
	_update_hover_text()


## Returns the info panel to placeholders.
func _on_mouse_exited() -> void:
	_is_inspected = false
	if _info_menu:
		_info_menu.clear_info(self)


## Sends status, recipe, stored items and items-per-minute to the shared info panel.
func _update_hover_text() -> void:
	if not _is_inspected or not _info_menu:
		return
	var stored := "empty"
	if not inventory.is_empty():
		var values: Array[String] = []
		for type in inventory:
			values.append("%s x%d" % [type, inventory[type]])
		stored = ", ".join(values)
	var in_text := "measuring..."
	var out_text := "measuring..."
	if _has_completed_sample:
		in_text = "%s /min" % _rate_text(_measured_received_rates)
		out_text = "%s /min" % _rate_text(_measured_sent_rates)
	_info_menu.show_info(self, {
		"Building": str(get_meta("item_name", name)),
		"Status": "RUNNING" if status == BuildingStatus.RUNNING else "SLEEPING",
		"Speed": "%.2f /s" % transfer_speed,
		"Recipe": _recipe_text(),
		"Stored": stored,
		"In": in_text,
		"Out": out_text,
	})


## Converts the most recent five seconds of transfers into per-minute rates.
func _calculate_rolling_rates(timestamps: Dictionary) -> Dictionary:
	var rates := {}
	for type in timestamps:
		rates[type] = float(timestamps[type].size()) / throughput_sample_seconds * 60.0
	return rates


## Removes transfer events older than the rolling measurement window.
func _prune_transfer_timestamps(timestamps: Dictionary) -> void:
	for type in timestamps.keys():
		var recent: Array[float] = []
		for event_time in timestamps[type]:
			if _sample_elapsed - float(event_time) <= throughput_sample_seconds:
				recent.append(float(event_time))
		if recent.is_empty():
			timestamps.erase(type)
		else:
			timestamps[type] = recent


## Formats stable per-minute resource rates.
func _rate_text(counts: Dictionary) -> String:
	if counts.is_empty():
		return "0"
	var values: Array[String] = []
	for type in counts:
		values.append("%s %.1f" % [type, counts[type]])
	return ", ".join(values)


## Checks that a side index is valid and enabled.
func _side_is_enabled(sides: Array[bool], side: int) -> bool:
	return side >= 0 and side < 4 and sides[side]


## Gets the side directly opposite the supplied side.
func _opposite_side(side: int) -> int:
	return posmod(side + 2, 4)


## Records one transfer for the currently visible sample.
func _record_transfer(counter: Dictionary, type: String) -> void:
	counter[type] = int(counter.get(type, 0)) + 1
	# is_same: `==` compares dictionary contents, so two equal counters would be mixed up.
	var timestamp_map := _received_timestamps if is_same(counter, _received_during_sample) else _sent_timestamps
	if not timestamp_map.has(type):
		timestamp_map[type] = []
	timestamp_map[type].append(_sample_elapsed)
