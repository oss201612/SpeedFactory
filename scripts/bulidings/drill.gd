extends ProducerBuilding

## Drill: produces copper, iron or charcoal without inputs. Click it to pick the resource.


func _ready() -> void:
	building_type = "drill"
	craft_time = 0.25
	super._ready()
