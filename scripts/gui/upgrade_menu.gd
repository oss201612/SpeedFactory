extends CanvasLayer

## Upgrade shop opened with Tab in main_stage. A table with every upgrade from Upgrades.LIST:
## name, level, current -> next value, price and a buy button. The game keeps running.

const FONT_SIZE := 18
const COLUMNS: Array[String] = ["Upgrade", "Level", "Effect", "Cost", ""]

@onready var table: GridContainer = %UpgradeTable
@onready var points_label: Label = %PointsLabel

## Upgrade id -> {"level": Label, "effect": Label, "cost": Label, "button": Button}.
var _rows: Dictionary = {}


func _ready() -> void:
	visible = false
	%CloseButton.pressed.connect(close)
	_build_table()
	Autoload.score_changed.connect(_on_score_changed)
	Autoload.upgrades_changed.connect(_refresh)
	_refresh()


func _on_score_changed(_score: float) -> void:
	if visible:
		_refresh()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	_refresh()
	visible = true


func close() -> void:
	visible = false


func _build_table() -> void:
	table.columns = COLUMNS.size()
	for column in COLUMNS:
		var header := _add_label(column)
		header.modulate = Color(1, 1, 1, 0.6)
	for upgrade in Upgrades.LIST:
		var id: String = upgrade["id"]
		_add_label(upgrade["name"])
		var row := {
			"level": _add_label(""),
			"effect": _add_label(""),
			"cost": _add_label(""),
		}
		var button := Button.new()
		button.text = "Upgrade"
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(110, 36)
		button.add_theme_font_size_override("font_size", FONT_SIZE)
		button.pressed.connect(_on_buy_pressed.bind(id))
		table.add_child(button)
		row["button"] = button
		_rows[id] = row


func _add_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	table.add_child(label)
	return label


## Updates levels, effects, prices and enables only the affordable buttons.
func _refresh() -> void:
	if not is_node_ready():
		return
	points_label.text = "Points: %d" % int(Autoload.score)
	for upgrade in Upgrades.LIST:
		var id: String = upgrade["id"]
		var row: Dictionary = _rows[id]
		var level := int(Autoload.upgrades.get(id, 0))
		var max_level := int(upgrade["max_level"])
		row["level"].text = "%d / %d" % [level, max_level] if max_level > 0 else str(level)
		var price := Autoload.upgrade_cost(id)
		if price < 0:
			row["effect"].text = Upgrades.format_value(id, level)
			row["cost"].text = "MAX"
			row["button"].disabled = true
		else:
			row["effect"].text = "%s → %s" % [Upgrades.format_value(id, level), Upgrades.format_value(id, level + 1)]
			row["cost"].text = str(price)
			row["button"].disabled = Autoload.score < price


func _on_buy_pressed(id: String) -> void:
	Autoload.buy_upgrade(id)
