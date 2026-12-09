class_name Recipes
extends RefCounted

## All production recipes in one place.
## Point values are never written by hand: a recipe without inputs is a base resource
## worth BASE_POINTS, every other item is worth the sum of its inputs x PRICE_MARKUP.
## Multipliers (upgrades, refinery bonus) are applied later in Autoload.item_value().

## Value of one base resource (copper, iron, charcoal, wood).
const BASE_POINTS: float = 1.0
## Crafted items are worth the sum of their inputs times this (+20 %).
const PRICE_MARKUP: float = 1.2
## Prefix added by the refinery. The core gives a bonus multiplier for such items.
const REFINED_PREFIX: String = "refined "
## Base bonus of refined items in the core; multiplied by the "refinery" upgrade.
const REFINED_BONUS: float = 2.0
## Seconds the refinery needs for one item (it has no recipe list).
const REFINERY_TIME: float = 1.0

## id: unique recipe id, building: which building can use it,
## output: produced item, inputs: item -> amount consumed per craft,
## time: seconds per craft (multiplied by the "productivity" upgrade).
const LIST: Array = [
	{"id": "drill_copper", "building": "drill", "output": "copper", "inputs": {}, "time": 0.25},
	{"id": "drill_iron", "building": "drill", "output": "iron", "inputs": {}, "time": 0.25},
	{"id": "drill_charcoal", "building": "drill", "output": "charcoal", "inputs": {}, "time": 0.25},

	{"id": "sawmill_wood", "building": "sawmill", "output": "wood", "inputs": {}, "time": 0.25},

	{"id": "smelter_charcoal", "building": "smelter", "output": "charcoal", "inputs": {"wood": 1}, "time": 0.5},
	{"id": "smelter_copper_bar", "building": "smelter", "output": "copper bar", "inputs": {"copper": 1, "charcoal": 1}, "time": 0.5},
	{"id": "smelter_iron_bar", "building": "smelter", "output": "iron bar", "inputs": {"iron": 1, "charcoal": 1}, "time": 0.5},
	{"id": "smelter_alloy", "building": "smelter", "output": "copper-iron alloy", "inputs": {"copper sheet": 1, "iron sheet": 1}, "time": 1.0},

	{"id": "press_copper_sheet", "building": "press", "output": "copper sheet", "inputs": {"copper bar": 1}, "time": 0.5},
	{"id": "press_iron_sheet", "building": "press", "output": "iron sheet", "inputs": {"iron bar": 1}, "time": 0.5},

	{"id": "workshop_tools", "building": "workshop", "output": "tools", "inputs": {"iron bar": 1, "wood": 1}, "time": 1.0},
	{"id": "workshop_wire", "building": "workshop", "output": "wire", "inputs": {"copper sheet": 1, "tools": 1}, "time": 1.0},
	{"id": "workshop_circuitry", "building": "workshop", "output": "circuitry", "inputs": {"wire": 1, "iron sheet": 1}, "time": 1.5},
	{"id": "workshop_parts", "building": "workshop", "output": "parts", "inputs": {"iron bar": 1, "tools": 1}, "time": 1.0},
	{"id": "workshop_mechanism", "building": "workshop", "output": "mechanism", "inputs": {"parts": 1, "tools": 1}, "time": 1.5},
	{"id": "workshop_machinery", "building": "workshop", "output": "machinery", "inputs": {"circuitry": 1, "mechanism": 1}, "time": 2.0},
]

## Cached base point values per item.
static var _points_cache: Dictionary = {}


## Returns every recipe usable by the given building type, in LIST order.
static func for_building(building_type: String) -> Array:
	var result := []
	for recipe in LIST:
		if recipe["building"] == building_type:
			result.append(recipe)
	return result


## Returns the recipe with the given id, or an empty dictionary.
static func find(id: String) -> Dictionary:
	for recipe in LIST:
		if recipe["id"] == id:
			return recipe
	return {}


## Base point value of an item without any multipliers.
## Crafted item = sum of its inputs x PRICE_MARKUP, so every processing step pays off.
## A refined item has the same base value as the original item.
## When an item has several recipes, the cheapest one counts (charcoal = 1).
static func base_points(item: String) -> float:
	if item.begins_with(REFINED_PREFIX):
		return base_points(item.substr(REFINED_PREFIX.length()))
	if _points_cache.has(item):
		return _points_cache[item]
	_points_cache[item] = 0.0 # guards against accidental recipe cycles
	var best := -1.0
	for recipe in LIST:
		if recipe["output"] != item:
			continue
		var inputs: Dictionary = recipe["inputs"]
		var value := 0.0
		if inputs.is_empty():
			value = BASE_POINTS
		else:
			for input in inputs:
				value += base_points(input) * int(inputs[input])
			value *= PRICE_MARKUP
		if best < 0.0 or value < best:
			best = value
	_points_cache[item] = maxf(best, 0.0)
	return _points_cache[item]


## Human readable recipe text for the choice window, e.g. "copper bar  (copper + charcoal)".
static func label(recipe: Dictionary) -> String:
	var inputs: Dictionary = recipe.get("inputs", {})
	if inputs.is_empty():
		return recipe["output"]
	var parts: Array[String] = []
	for input in inputs:
		var amount := int(inputs[input])
		parts.append(input if amount == 1 else "%dx %s" % [amount, input])
	return "%s  (%s)" % [recipe["output"], " + ".join(parts)]
