extends Control

## Building-choice menu (4x3 slots) with a building info panel above it.
## Both are always visible. Clicking a slot starts the placement preview.
## The info panel shows placeholders until the mouse hovers over a building.

## Rows of the info panel, in display order. Buildings fill them via show_info().
const INFO_ROWS: Array[String] = ["Building", "Status", "Speed", "Recipe", "Stored", "In", "Out"]
const PLACEHOLDER := "—"
const INFO_FONT_SIZE := 15
## Gap between the info panel and the menu.
const INFO_GAP := 4.0
## Inner padding of the info panel and gap between the name and value columns.
const INFO_MARGIN := 8
const INFO_COLUMN_GAP := 10

@onready var inventory: Inventory = preload("res://scripts/players/inventory.tres")
@onready var slots: Array = $NinePatchRect/GridContainer.get_children()

var _info_panel: PanelContainer
## Row name -> value Label.
var _info_values: Dictionary = {}
## Building whose info is shown, or null when showing placeholders.
var _info_owner: Object = null


func _ready() -> void:
	connectSlots()
	visible = true
	update()
	_create_info_panel()

func update():
	for i in range(min(inventory.items.size(), slots.size())):
		slots[i].update(inventory.items[i])

func connectSlots():
	var index = 0
	for slot in slots:
		var callable = Callable(onSlotClicked)
		callable = callable.bind(slot, index)
		index = index + 1
		slot.pressed.connect(callable)

func onSlotClicked(slot, index):
	if index >= inventory.items.size():
		return
	var item = inventory.items[index]
	get_tree().root.get_node("MainStage").start_preview(item)


## Shows the info of a hovered building. `data` maps row names to text.
func show_info(building: Object, data: Dictionary) -> void:
	_info_owner = building
	for row in INFO_ROWS:
		_info_values[row].text = str(data.get(row, PLACEHOLDER))
	_refresh_info_size()


## Returns to placeholders, but only if `building` is the building currently shown.
func clear_info(building: Object) -> void:
	if building != _info_owner:
		return
	_info_owner = null
	for row in INFO_ROWS:
		_info_values[row].text = PLACEHOLDER
	_refresh_info_size()


func _create_info_panel() -> void:
	var menu_rect: NinePatchRect = $NinePatchRect
	var width: float = menu_rect.size.x * menu_rect.scale.x

	_info_panel = PanelContainer.new()
	_info_panel.name = "BuildingInfo"
	_info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_panel.custom_minimum_size = Vector2(width, 0)
	add_child(_info_panel)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, INFO_MARGIN)
	_info_panel.add_child(margin)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", INFO_COLUMN_GAP)
	grid.add_theme_constant_override("v_separation", 2)
	margin.add_child(grid)

	for row in INFO_ROWS:
		var key := Label.new()
		key.text = row + ":"
		key.modulate = Color(1, 1, 1, 0.65)
		key.add_theme_font_size_override("font_size", INFO_FONT_SIZE)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(key)

		var value := Label.new()
		value.text = PLACEHOLDER
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.add_theme_font_size_override("font_size", INFO_FONT_SIZE)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(value)
		_info_values[row] = value

	# Autowrap labels have no width before the first layout and would report a too tall
	# minimum size. Give the value column a fixed width so the height is right from the start.
	var key_width := 0.0
	for i in range(0, grid.get_child_count(), 2):
		key_width = maxf(key_width, (grid.get_child(i) as Control).get_minimum_size().x)
	var value_width := width - 2 * INFO_MARGIN - INFO_COLUMN_GAP - key_width
	for row in INFO_ROWS:
		_info_values[row].custom_minimum_size.x = maxf(value_width, 40.0)

	_info_panel.resized.connect(_place_info_panel)
	_refresh_info_size()
	_refresh_info_size.call_deferred()


## Shrinks/grows the panel to its content after the text changed.
func _refresh_info_size() -> void:
	if _info_panel:
		_info_panel.reset_size()
		_place_info_panel()


## Keeps the panel directly above the menu, growing upwards.
func _place_info_panel() -> void:
	_info_panel.position = Vector2(0, -_info_panel.size.y - INFO_GAP)
