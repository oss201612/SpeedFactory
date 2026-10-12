extends Node2D

var direction: int = 0   # 0=right  1=down  2=left  3=up
var cell: Vector2i
var held_item: String = ""
var item_progress: float = 0.0

const SPEED: float = 1.5   # tiles per second

var _item_dot: Polygon2D


func _ready():
	_item_dot = Polygon2D.new()
	_item_dot.polygon = PackedVector2Array([
		Vector2(-5, -5), Vector2(5, -5), Vector2(5, 5), Vector2(-5, 5)
	])
	_item_dot.visible = false
	add_child(_item_dot)   # added after Sprite2D → renders on top


func setup(c: Vector2i, dir: int):
	cell = c
	direction = dir
	rotation_degrees = dir * 90.0


func accept_item(type: String) -> bool:
	if not held_item.is_empty():
		return false
	held_item = type
	item_progress = 0.0
	return true


func _process(delta):
	if held_item.is_empty():
		return
	item_progress += SPEED * delta
	_item_dot.position = Vector2(-16.0 + 32.0 * clampf(item_progress, 0.0, 1.0), 0)
	if item_progress >= 1.0:
		_try_output()


func _try_output():
	var ms = get_tree().root.get_node_or_null("MainStage")
	if not ms:
		return
	var next_cell = cell + _dir_vec()
	var next = ms.occupied_cells.get(next_cell)
	if next and next.has_method("accept_item"):
		if next.accept_item(held_item):
			held_item = ""
			item_progress = 0.0


func _dir_vec() -> Vector2i:
	match direction:
		0: return Vector2i(1, 0)
		1: return Vector2i(0, 1)
		2: return Vector2i(-1, 0)
		3: return Vector2i(0, -1)
	return Vector2i(1, 0)
