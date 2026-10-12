extends Control

var isOpen : bool = false
var preview_rect: TextureRect


@onready var inventory: Inventory = preload("res://scripts/players/inventory.tres")
@onready var slots: Array = $NinePatchRect/GridContainer.get_children()



func _ready() -> void:
	connectSlots()
	update()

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

func open():
	visible = true
	isOpen = true

func close():
	visible = false
	isOpen = false

func _input(event):
	if event.is_action_pressed("toggle_inventory"):
		if(isOpen == false):
			open()
		else:
			close()	
func onSlotClicked(slot, index):
	var item = inventory.items[index]
	get_tree().root.get_node("MainStage").start_preview(item)


	
