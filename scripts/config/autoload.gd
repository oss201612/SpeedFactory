extends Node

signal score_changed(new_score: int)

const RESOURCE_COLORS := {
	"copper": Color(0.8, 0.4, 0.1),
	"iron":   Color(0.7, 0.7, 0.8),
	"sand":   Color(0.9, 0.8, 0.3),
	"lead":   Color(0.4, 0.35, 0.5)
}

const SCORE_VALUES := {
	"copper": 5,
	"iron":   5,
	"sand":   1,
	"lead":   5
}

var resources := {
	"iron":   0,
	"copper": 0,
	"sand":   0,
	"lead":   0
}

var score: int = 0


func can_afford(cost: Dictionary) -> bool:
	for type in cost:
		if resources.get(type, 0) < cost[type]:
			return false
	return true


func spend(cost: Dictionary):
	for type in cost:
		resources[type] -= cost[type]


func add_resource(type: String, amount: int):
	if resources.has(type):
		resources[type] += amount


func add_score(type: String):
	score += SCORE_VALUES.get(type, 0)
	score_changed.emit(score)
