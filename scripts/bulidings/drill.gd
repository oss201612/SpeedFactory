extends Node2D

var produces: String = "copper"
var production_rate: float = 1.0
var timer := 0.0
var cell: Vector2i


func setup(c: Vector2i, _dir: int):
	cell = c


func _process(delta):
	timer += delta
	if timer >= 1.0:
		timer = 0.0
		_produce()


func _produce():
	var ms = get_tree().root.get_node_or_null("MainStage")
	if ms:
		for neighbor in _adjacent_cells():
			var building = ms.occupied_cells.get(neighbor)
			if building and building.has_method("accept_item"):
				if building.accept_item(produces):
					return
	# fallback: add directly to global store if no conveyor connected
	Autoload.add_resource(produces, int(production_rate))


func _adjacent_cells() -> Array:
	var cells := []
	# all cells bordering a 2x2 footprint
	for x in range(-1, 3):
		cells.append(cell + Vector2i(x, -1))
		cells.append(cell + Vector2i(x, 2))
	for y in range(0, 2):
		cells.append(cell + Vector2i(-1, y))
		cells.append(cell + Vector2i(2, y))
	return cells
