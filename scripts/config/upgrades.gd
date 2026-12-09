class_name Upgrades
extends RefCounted

## All upgrades in one place, like Recipes.LIST.
## Value of an upgrade = base + per_level * level. max_level 0 means no cap.
## Price of the next level (points):
##   "exp"    cost_base * cost_growth ^ level   (multipliers – sell, refinery)
##   "linear" cost_base + cost_step * level     (everything else)
## format: how the value is shown in the upgrade menu.

const LIST: Array = [
	## Multiplies the points of every item delivered to the core.
	{"id": "sell", "name": "Sell multiplier", "base": 1.0, "per_level": 0.5, "max_level": 0,
		"cost": "exp", "cost_base": 500.0, "cost_growth": 2.0, "format": "mult"},
	## Multiplies the refined bonus (Recipes.REFINED_BONUS) of refined items.
	{"id": "refinery", "name": "Refinery multiplier", "base": 1.0, "per_level": 1.0, "max_level": 0,
		"cost": "exp", "cost_base": 1500.0, "cost_growth": 2.5, "format": "mult"},
	## Items per second added to transport buildings (conveyor, splitter, bridge).
	{"id": "transfer_speed", "name": "Transfer speed", "base": 0.0, "per_level": 0.5, "max_level": 10,
		"cost": "linear", "cost_base": 150.0, "cost_step": 150.0, "format": "speed"},
	## How many items one conveyor carries at once (batch size).
	{"id": "conveyor_batch", "name": "Conveyor batch", "base": 1.0, "per_level": 1.0, "max_level": 5,
		"cost": "linear", "cost_base": 400.0, "cost_step": 400.0, "format": "count"},
	## Multiplier of every recipe time (-10 % per level).
	{"id": "productivity", "name": "Productivity", "base": 1.0, "per_level": -0.1, "max_level": 5,
		"cost": "linear", "cost_base": 300.0, "cost_step": 300.0, "format": "time"},
]


## Returns the upgrade definition with the given id, or an empty dictionary.
static func find(id: String) -> Dictionary:
	for upgrade in LIST:
		if upgrade["id"] == id:
			return upgrade
	return {}


## Level 0 for every upgrade (state of a new world).
static func default_levels() -> Dictionary:
	var levels := {}
	for upgrade in LIST:
		levels[upgrade["id"]] = 0
	return levels


## Clamps a level to 0..max_level (max_level 0 = no cap).
static func clamp_level(id: String, level: int) -> int:
	var upgrade := find(id)
	var max_level := int(upgrade.get("max_level", 0))
	level = maxi(level, 0)
	return mini(level, max_level) if max_level > 0 else level


## True when the upgrade cannot be bought any more.
static func is_maxed(id: String, level: int) -> bool:
	var max_level := int(find(id).get("max_level", 0))
	return max_level > 0 and level >= max_level


## Effective value of an upgrade at the given level.
static func value(id: String, level: int) -> float:
	var upgrade := find(id)
	if upgrade.is_empty():
		push_warning("Unknown upgrade: %s" % id)
		return 0.0
	return float(upgrade["base"]) + float(upgrade["per_level"]) * clamp_level(id, level)


## Price in points of going from `level` to `level + 1`.
static func cost(id: String, level: int) -> int:
	var upgrade := find(id)
	if upgrade.is_empty():
		return 0
	if upgrade["cost"] == "exp":
		return int(round(float(upgrade["cost_base"]) * pow(float(upgrade["cost_growth"]), level)))
	return int(round(float(upgrade["cost_base"]) + float(upgrade["cost_step"]) * level))


## Value as text for the upgrade menu, e.g. "x1.5", "+1.0 /s", "3 items", "90 % time".
static func format_value(id: String, level: int) -> String:
	var amount := value(id, level)
	match find(id).get("format", ""):
		"mult":
			return "x%.1f" % amount
		"speed":
			return "+%.1f /s" % amount
		"count":
			return "%d item%s" % [int(amount), "" if int(amount) == 1 else "s"]
		"time":
			return "%d %% time" % int(round(amount * 100.0))
	return "%.2f" % amount
