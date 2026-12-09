extends ProducerBuilding

## Refinery: accepts any item that is not refined yet and outputs "refined <name>".
## The core gives Recipes.REFINED_BONUS x "refinery" upgrade times the points for refined items.


func _ready() -> void:
	building_type = "refinery"
	super._ready()


## The refinery has no recipe to choose.
func get_choices() -> Array:
	return []


func _craft_time() -> float:
	return maxf(Recipes.REFINERY_TIME * Autoload.upgrade_value("productivity"), 0.01)


func _can_accept_input(type: String) -> bool:
	if type.begins_with(Recipes.REFINED_PREFIX):
		return false
	return _total_input_count() < input_buffer_crafts


func _can_craft() -> bool:
	return _output_count() < output_capacity and _total_input_count() > 0


func _craft() -> void:
	for type in inventory.keys():
		if _input_count(type) > 0:
			_remove_from_inventory(type, 1)
			_add_output(Recipes.REFINED_PREFIX + type)
			break
	_update_hover_text()


func _total_input_count() -> int:
	var count := 0
	for type in inventory:
		count += _input_count(type)
	return count


func _recipe_text() -> String:
	var bonus := Recipes.REFINED_BONUS * Autoload.upgrade_value("refinery")
	return "any item → refined (x%.1f points in core)" % bonus
