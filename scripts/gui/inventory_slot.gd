extends Button

@onready var backgroundSprite: Sprite2D = $background
@onready var itemSprite: Sprite2D = $CenterContainer/Panel/item

func update(item: InventoryItem):
	if !item:
		itemSprite.visible = false
		tooltip_text = ""
	else:
		itemSprite.visible = true
		itemSprite.texture = item.texture
		tooltip_text = "%s\nCost: %d points" % [item.name, Config.building_cost(item.name)]
