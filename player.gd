extends CharacterBody3D

const SPEED := 6.0
const JUMP_SPEED := 5.0
const MOUSE_SENSITIVITY := 0.0025
const MAX_PITCH := deg_to_rad(85.0)

@onready var camera: Camera3D = $Camera3D
@onready var spawn_transform := global_transform
@onready var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	var direction := Vector3.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var axes := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		direction = transform.basis * Vector3(axes.x, 0, axes.y)
		if is_on_floor() and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_SPEED

	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	velocity.y -= gravity * delta
	move_and_slide()

	if global_position.y < -8.0:
		global_transform = spawn_transform
		camera.rotation.x = 0.0
		velocity = Vector3.ZERO
