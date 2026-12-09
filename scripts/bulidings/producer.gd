class_name ProducerBuilding
extends Building

## Shared logic for production buildings (drill, sawmill, smelter, press, workshop, refinery).
## A building uses one recipe from Recipes.LIST at a time. If it has several recipes, the player
## picks one by clicking the building. Items are accepted from and sent to every side, but only
## through transport buildings (conveyor, splitter, bridge).

## Recipe group in Recipes.LIST: "drill", "sawmill", "smelter", "press", "workshop".
@export var building_type: String = ""
## How many crafts worth of each input may wait in the building.
@export var input_buffer_crafts: int = 2
## Maximum finished items waiting for a free conveyor.
@export var output_capacity: int = 4

## Currently selected recipe (a dictionary from Recipes.LIST) or empty.
var recipe: Dictionary = {}
## Finished items waiting to leave. They are also counted in `inventory` for the hover panel.
var _outputs: Dictionary = {}
## Progress of the current craft in seconds.
var _craft_timer: float = 0.0
## Adjacent cell to try first next time, so outputs alternate between connected conveyors.
var _next_output_index: int = 0


func _ready() -> void:
	footprint = Vector2i(2, 2)
	rotates = false
	input_sides = [true, true, true, true]
	output_sides = [true, true, true, true]
	super._ready()
	var recipes := Recipes.for_building(building_type)
	if recipe.is_empty() and not recipes.is_empty():
		_apply_recipe(recipes[0])
	transfer_speed = 1.0 / _craft_time()


## Seconds per craft: the recipe time multiplied by the "productivity" upgrade.
func _craft_time() -> float:
	var base_time := float(recipe.get("time", 1.0))
	return maxf(base_time * Autoload.upgrade_value("productivity"), 0.01)


func get_choices() -> Array:
	var choices := []
	for option in Recipes.for_building(building_type):
		choices.append({"id": option["id"], "label": Recipes.label(option)})
	return choices


func get_selected_choice() -> String:
	return recipe.get("id", "")


func select_choice(id: String) -> void:
	var option := Recipes.find(id)
	if not option.is_empty() and id != get_selected_choice():
		_apply_recipe(option)


## Switches the recipe. Items stored for the old recipe are discarded.
func _apply_recipe(option: Dictionary) -> void:
	recipe = option
	inventory.clear()
	_outputs.clear()
	_craft_timer = 0.0
	_update_hover_text()


func accept_item(type: String, input_side: int = -1) -> bool:
	if input_side >= 0 and not _side_is_enabled(input_sides, input_side):
		return false
	if not _can_accept_input(type):
		return false
	inventory[type] = int(inventory.get(type, 0)) + 1
	_record_transfer(_received_during_sample, type)
	return true


## True when the item is an input of the current recipe and its buffer is not full.
func _can_accept_input(type: String) -> bool:
	var inputs: Dictionary = recipe.get("inputs", {})
	if not inputs.has(type):
		return false
	return _input_count(type) < int(inputs[type]) * input_buffer_crafts


func _process(delta: float) -> void:
	var craft_time := _craft_time()
	transfer_speed = 1.0 / craft_time
	super._process(delta)
	_push_outputs()
	if _can_craft():
		_set_status(true)
		_craft_timer += delta
		if _craft_timer >= craft_time:
			_craft_timer = 0.0
			_craft()
	else:
		_set_status(false)


## True when there is room for the result and all inputs are present.
func _can_craft() -> bool:
	if recipe.is_empty() or _output_count() >= output_capacity:
		return false
	var inputs: Dictionary = recipe["inputs"]
	for input in inputs:
		if _input_count(input) < int(inputs[input]):
			return false
	return true


## Consumes the inputs and creates one result.
func _craft() -> void:
	var inputs: Dictionary = recipe["inputs"]
	for input in inputs:
		_remove_from_inventory(input, int(inputs[input]))
	_add_output(recipe["output"])
	_update_hover_text()


## Sends at most one finished item per frame to an adjacent transport building.
func _push_outputs() -> void:
	if _outputs.is_empty():
		return
	var cells := _adjacent_cells()
	for i in cells.size():
		var index := (_next_output_index + i) % cells.size()
		var neighbor := cells[index]
		var target := building_at(neighbor)
		if not target or target == self:
			continue
		for type in _outputs.keys():
			if output_to_building(target, type, _side_to_cell(neighbor)):
				_outputs[type] -= 1
				if _outputs[type] <= 0:
					_outputs.erase(type)
				_next_output_index = index + 1
				return


func _add_output(type: String) -> void:
	inventory[type] = int(inventory.get(type, 0)) + 1
	_outputs[type] = int(_outputs.get(type, 0)) + 1


func _remove_from_inventory(type: String, amount: int) -> void:
	inventory[type] = int(inventory.get(type, 0)) - amount
	if inventory[type] <= 0:
		inventory.erase(type)


## Number of stored items of a type that are inputs (not finished outputs).
func _input_count(type: String) -> int:
	return int(inventory.get(type, 0)) - int(_outputs.get(type, 0))


## Number of finished items waiting to leave.
func _output_count() -> int:
	var count := 0
	for amount in _outputs.values():
		count += int(amount)
	return count


func get_save_data() -> Dictionary:
	return {
		"recipe": get_selected_choice(),
		"inventory": inventory.duplicate(),
		"outputs": _outputs.duplicate(),
		"craft_timer": _craft_timer,
	}


func load_save_data(data: Dictionary) -> void:
	var saved_recipe := Recipes.find(str(data.get("recipe", "")))
	if not saved_recipe.is_empty() and saved_recipe["building"] == building_type:
		_apply_recipe(saved_recipe)
	inventory = _int_dictionary(data.get("inventory", {}))
	_outputs = _int_dictionary(data.get("outputs", {}))
	# Outputs are part of the inventory; never keep more outputs than stored items.
	for type in _outputs.keys():
		_outputs[type] = mini(_outputs[type], int(inventory.get(type, 0)))
		if _outputs[type] <= 0:
			_outputs.erase(type)
	_craft_timer = maxf(float(data.get("craft_timer", 0.0)), 0.0)


func _recipe_text() -> String:
	if recipe.is_empty():
		return "none"
	var text := Recipes.label(recipe)
	if get_choices().size() > 1:
		text += "  [click to change]"
	return text
