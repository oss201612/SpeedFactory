extends Node

## Global game state: score and upgrade levels.
## The player has no resource inventory, everything is converted to score in the core.
## Score is also the currency: buildings and upgrades are paid with it.

signal score_changed(new_score: float)
## Emitted after an upgrade level changed (upgrade menu refreshes itself).
signal upgrades_changed

## Points. Float, because crafted items are worth fractions (sum of inputs x 1.2).
var score: float = 0.0
## Upgrade id -> level (see Upgrades.LIST).
var upgrades: Dictionary = Upgrades.default_levels()


func reset_game() -> void:
	score = Config.STARTING_POINTS
	upgrades = Upgrades.default_levels()


## Effective value of an upgrade with the current level.
func upgrade_value(id: String) -> float:
	return Upgrades.value(id, int(upgrades.get(id, 0)))


## Points the core gives for one item, including all multipliers.
func item_value(type: String) -> float:
	var value := Recipes.base_points(type)
	if type.begins_with(Recipes.REFINED_PREFIX):
		value *= Recipes.REFINED_BONUS * upgrade_value("refinery")
	return value * upgrade_value("sell")


func add_score(type: String) -> void:
	add_points(item_value(type))


func add_points(amount: float) -> void:
	score += amount
	score_changed.emit(score)


## Pays `amount` points if the player has them. Returns false (and pays nothing) otherwise.
func spend(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if score < amount:
		return false
	add_points(-amount)
	return true


## Price of the next level of an upgrade, or -1 when it is maxed.
func upgrade_cost(id: String) -> int:
	var level := int(upgrades.get(id, 0))
	return -1 if Upgrades.is_maxed(id, level) else Upgrades.cost(id, level)


## Buys the next level of an upgrade. Returns false when maxed or too expensive.
func buy_upgrade(id: String) -> bool:
	var price := upgrade_cost(id)
	if price < 0 or not spend(price):
		return false
	upgrades[id] = int(upgrades.get(id, 0)) + 1
	upgrades_changed.emit()
	return true


## Data stored in the save file ("autoload" and "upgrades" sections).
func to_save() -> Dictionary:
	return {"score": snappedf(score, 0.01)}


func upgrades_to_save() -> Dictionary:
	return upgrades.duplicate()


## Restores score and upgrade levels from save data. Unknown upgrades are ignored.
func load_save(autoload_data: Dictionary, upgrade_data: Dictionary) -> void:
	score = maxf(float(autoload_data.get("score", 0.0)), 0.0)
	upgrades = Upgrades.default_levels()
	for id in upgrades:
		if upgrade_data.has(id):
			upgrades[id] = Upgrades.clamp_level(id, int(upgrade_data[id]))
	upgrades_changed.emit()
