extends CharacterBody3D

# --- STATS ---
const SPEED = 7.0
const JUMP_VELOCITY = 9 # Lowered from 10.0 -> Stops jumping too high
const GRAVITY_MULTIPLIER = 3 # Increased to 4x Earth gravity -> Heavy & snappy!
const MOUSE_SENSITIVITY = 0.003

var max_health = 100
var health = 100

# --- COMBAT ---
var is_attacking = false
var attack_damage = 25
var attack_queued = false # Remembers clicks if you click fast!

var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var camera = $Camera3D
@onready var attack_hitbox = $AttackHitbox
@onready var hitbox_collision = $AttackHitbox/CollisionShape3D
@onready var health_bar = $HUD/HealthBar

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hitbox_collision.disabled = true
	add_to_group("player")
	
	health_bar.max_value = max_health
	health_bar.value = health

func _unhandled_input(event):
	# 1. Press ESCAPE to toggle mouse cursor
	if Input.is_action_just_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# 2. Left-Click anywhere on screen to re-lock mouse and re-enter the game!
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled() # Prevents swinging weapon on re-entry click

	# 3. Rotate camera when mouse is captured
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-60), deg_to_rad(60))

func _physics_process(delta):
	# Snappy Gravity & Fast-Falling
	if not is_on_floor():
		var effective_gravity = gravity * GRAVITY_MULTIPLIER
		
		# Fall 1.5x faster when coming down!
		if velocity.y < 0:
			effective_gravity *= 1.5
			
		velocity.y -= effective_gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	if Input.is_action_just_pressed("attack"):
		if not is_attacking:
			attack()
		else:
			attack_queued = true

	var input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()

func attack():
	is_attacking = true
	attack_queued = false

	hitbox_collision.disabled = false
	var hit_targets = []
	var timer = 0.0
	var swing_duration = 0.25

	# Active swing window
	while timer < swing_duration:
		timer += get_process_delta_time()
		var bodies = attack_hitbox.get_overlapping_bodies()
		
		for body in bodies:
			if body != self and body not in hit_targets and body.has_method("take_damage"):
				hit_targets.append(body)
				body.take_damage(attack_damage)
				
				# Play 3D Hit Sound & Freeze Frame (Hitstop) on Contact
				AudioManager.play_hit_sound(body.global_position)
				trigger_hitstop()
				
				if body.has_method("apply_knockback"):
					var knock_dir = -transform.basis.z.normalized()
					body.apply_knockback(knock_dir * 25.0)
					
		await get_tree().process_frame

	hitbox_collision.disabled = true
	
	await get_tree().create_timer(0.1).timeout
	is_attacking = false

	if attack_queued:
		attack()

func take_damage(amount):
	health = clamp(health - amount, 0, max_health)
	health_bar.value = health
	if health <= 0:
		die()

func die():
	get_tree().reload_current_scene()

func trigger_hitstop(duration: float = 0.04):
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
