extends ProducerBuilding

## Drill: produces copper, iron or charcoal without inputs. Click it to pick the resource.


func _ready() -> void:
	building_type = "drill"
	super._ready()
