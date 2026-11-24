extends Building

## Core: converts every received item straight into score. Nothing is stored.


func _ready() -> void:
	footprint = Vector2i(3, 3)
	rotates = false
	super._ready()


## Accepts any item from any side and adds its point value (with multipliers) to the score.
func accept_item(type: String, input_side: int = -1) -> bool:
	if input_side >= 0 and not _side_is_enabled(input_sides, input_side):
		return false
	_record_transfer(_received_during_sample, type)
	Autoload.add_score(type)
	_set_status(true)
	return true
