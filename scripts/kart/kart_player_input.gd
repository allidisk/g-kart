class_name KartPlayerInput
extends Node
## Feeds the parent kart from the player's keyboard / controller.

@onready var kart: Kart = get_parent()


func _physics_process(_delta: float) -> void:
	kart.throttle = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
	kart.steer = Input.get_axis("steer_left", "steer_right")
	kart.drift_held = Input.is_action_pressed("drift")
	kart.use_item = Input.is_action_pressed("use_item")
	if Input.is_action_just_pressed("reset_kart"):
		kart.respawn()
