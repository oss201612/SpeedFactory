extends Camera2D

func _ready():
	limit_left = 0
	limit_top = 0
	limit_right = Config.MAP_WIDTH_PX
	limit_bottom = Config.MAP_HEIGHT_PX
