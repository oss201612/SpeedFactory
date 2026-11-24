extends Node

## Global game state: score and point multipliers.
## The player has no resource inventory, everything is converted to score in the core.

signal score_changed(new_score: int)

## Global multiplier for every item delivered to the core (for future upgrades).
var score_multiplier: float = 1.0
## Extra multiplier for items processed by a refinery ("refined " prefix).
var refined_multiplier: float = 2.0

var score: int = 0


func reset_game() -> void:
	score = 0
	score_multiplier = 1.0
	refined_multiplier = 2.0


## Points the core gives for one item, including all multipliers.
func item_value(type: String) -> int:
	var value := float(Recipes.base_points(type))
	if type.begins_with(Recipes.REFINED_PREFIX):
		value *= refined_multiplier
	return int(round(value * score_multiplier))


func add_score(type: String) -> void:
	score += item_value(type)
	score_changed.emit(score)
