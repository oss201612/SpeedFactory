extends CharacterBody2D

@export var max_spd: float = 750.0
@export var accel: float = 4000.0
@export var friction: float = 5000.0
@export var inventory: Inventory

func _ready():
	z_index = 1


func _physics_process(delta):
	position.x = clamp(position.x, 16, Config.MAP_WIDTH_PX-16)
	position.y = clamp(position.y, 16, Config.MAP_HEIGHT_PX-16)

	var input_direction = Vector2(
		Input.get_action_strength("right") - Input.get_action_strength("left"),
		Input.get_action_strength("down") - Input.get_action_strength("up")
	).normalized()

	if input_direction != Vector2.ZERO:
		var target_velocity = input_direction * max_spd
		velocity = velocity.move_toward(target_velocity, accel * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	look_at(get_global_mouse_position())
	move_and_slide()
