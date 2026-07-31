extends CharacterBody3D

# --- STATS ---
const SPEED = 7.0
const JUMP_VELOCITY = 9 # Lowered from 10.0 -> Stops jumping too high
const GRAVITY_MULTIPLIER = 3 # Increased to 4x Earth gravity -> Heavy & snappy!
const MOUSE_SENSITIVITY = 0.003

var max_health = 250
var health = 250

# --- COMBAT ---
var is_attacking = false
var attack_damage = 25
var attack_queued = false # Remembers clicks if you click fast!

# --- DOUBLE JUMP ---
var jump_count = 0
const MAX_JUMPS = 2

# --- SEPARATE COOLDOWNS FOR DODGE & LUNGE ---
var is_dodging = false
var dodge_cooldown = false

var is_lunging = false
var lunge_cooldown = false

const DODGE_SPEED = 20.0
const LUNGE_SPEED = 22.0

var shake_tween: Tween = null



var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var camera = $Camera3D
@onready var attack_hitbox = $AttackHitbox
@onready var hitbox_collision = $AttackHitbox/CollisionShape3D
@onready var health_bar = $HUD/HealthBar
@onready var damage_overlay = $HUD/DamageOverlay
@onready var health_component: HealthComponent = get_node_or_null("HealthComponent")
@onready var hurtbox_component: HurtboxComponent = get_node_or_null("HurtboxComponent")

func _ready():
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hitbox_collision.disabled = true
	add_to_group("player")
	
	if health_component:
		health_component.max_health = max_health
		health_component.current_health = health
		health_component.health_changed.connect(_on_health_changed)
		health_component.died.connect(_on_died)

	if hurtbox_component:
		hurtbox_component.hit_received.connect(_on_hit_received)
		
	health_bar.max_value = max_health
	health_bar.value = health

func _on_health_changed(current: float, maximum: float) -> void:
	health = current
	max_health = maximum
	if health_bar:
		health_bar.max_value = maximum
		health_bar.value = current

func _on_died() -> void:
	die()

func _on_hit_received(damage_amount: float, knockback_vec: Vector3) -> void:
	if knockback_vec != Vector3.ZERO:
		velocity += knockback_vec
	flash_damage_overlay()

func flash_damage_overlay():
	if damage_overlay:
		damage_overlay.visible = true
		var t = create_tween()
		t.tween_interval(0.15)
		await t.finished
		damage_overlay.visible = false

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

	# Press R to restart safely anytime
	if Input.is_action_just_pressed("restart"):
		GameManager.restart_game()

func _physics_process(delta):
	if not is_on_floor():
		var effective_gravity = gravity * GRAVITY_MULTIPLIER
		if velocity.y < 0:
			effective_gravity *= 1.5
		velocity.y -= effective_gravity * delta
	else:
		jump_count = 0 # Reset jumps when touching ground!

	# DOUBLE JUMP
	if Input.is_action_just_pressed("jump") and jump_count < MAX_JUMPS:
		velocity.y = JUMP_VELOCITY
		jump_count += 1

	if Input.is_action_just_pressed("attack"):
		if not is_attacking:
			attack()
		else:
			attack_queued = true

	var input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	
	# 1. SHIFT KEY = WASD Dodge Roll
	if Input.is_action_just_pressed("sprint") and not dodge_cooldown:
		trigger_dodge(input_dir)

	# 2. RMB / E KEY = 3D Rocket Lunge
	if Input.is_action_just_pressed("lunge") and not lunge_cooldown:
		camera_forward_lunge()

	# Normal WASD Movement & Snappy Responsiveness (Runs when not actively dodging/lunging)
	if not is_dodging and not is_lunging:
		var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		
		var target_vel_x = direction.x * SPEED if direction else 0.0
		var target_vel_z = direction.z * SPEED if direction else 0.0
		
		# Snappy acceleration & friction rate (80.0 * delta = ~0.25s full momentum recovery/stop)
		var decel_rate = 80.0 * delta
		velocity.x = move_toward(velocity.x, target_vel_x, decel_rate)
		velocity.z = move_toward(velocity.z, target_vel_z, decel_rate)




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
		var targets = []
		for area in attack_hitbox.get_overlapping_areas():
			if area is HurtboxComponent:
				# Ignore player's own hurtbox and teammates!
				if area.get_parent() == self or area == hurtbox_component or area.team == "player":
					continue
				targets.append(area)
		
		for target in targets:
			if target in hit_targets:
				continue
			hit_targets.append(target)
			if target is HurtboxComponent and target.get_parent() != null:
				hit_targets.append(target.get_parent())
			
			var current_speed = velocity.length()
			var speed_multiplier = clamp(current_speed / SPEED, 1.0, 3.0)
			var is_falling = not is_on_floor() and velocity.y < 0
			if is_falling:
				speed_multiplier *= 1.5
				
			var final_damage = int(attack_damage * speed_multiplier)
			var strike_type = "normal"
			if speed_multiplier >= 2.0:
				strike_type = "kinetic"
			elif is_falling:
				strike_type = "crit"
				
			var knock_force = clamp(25.0 * speed_multiplier, 25.0, 50.0)
			var knock_dir = -transform.basis.z.normalized()
			
			if target is HurtboxComponent:
				target.take_hit(final_damage, knock_dir * knock_force)
			
			var pos = target.global_position if "global_position" in target else global_position
			AudioManager.spawn_damage_number(final_damage, pos, strike_type)
			AudioManager.play_hit_sound(pos)
			
			if speed_multiplier >= 1.8:
				shake_camera(0.20, 0.12)
				trigger_hitstop(0.08)
			else:
				trigger_hitstop(0.04)

		var frame_tween = create_tween()
		frame_tween.tween_interval(0.01)
		await frame_tween.finished

	hitbox_collision.disabled = true
	
	var recovery = create_tween()
	recovery.tween_interval(0.1)
	await recovery.finished
	is_attacking = false

	if attack_queued:
		attack()

func shake_camera(duration: float = 0.20, intensity: float = 0.12):
	var base_pos = Vector3(0, 0.5, 0)
	if shake_tween and shake_tween.is_running():
		shake_tween.kill()
	camera.position = base_pos
	
	shake_tween = create_tween()
	var steps = 5
	var step_time = duration / steps
	for i in range(steps):
		var offset = Vector3(randf_range(-intensity, intensity), randf_range(-intensity, intensity), 0)
		shake_tween.tween_property(camera, "position", base_pos + offset, step_time)
	shake_tween.tween_property(camera, "position", base_pos, step_time)


func take_damage(amount):
	if health_component:
		health_component.take_damage(amount)

func die():
	set_physics_process(false)         # Immediately stop player physics
	set_process_unhandled_input(false) # Ignore further inputs
	
	GameManager.on_player_died()       # Safely restart level via GameManager!

func trigger_hitstop(duration: float = 0.04):
	Engine.time_scale = 0.05
	
	# Node-bound tween that automatically dies if player/scene dies!
	var tween = create_tween().set_ignore_time_scale(true)
	tween.tween_interval(duration)
	await tween.finished
	
	Engine.time_scale = 1.0

# 1. WASD DODGE ROLL (Shift)
func trigger_dodge(input_dir: Vector2):
	is_dodging = true
	dodge_cooldown = true
	
	var dodge_dir = Vector3.ZERO
	if input_dir != Vector2.ZERO:
		dodge_dir = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	else:
		dodge_dir = -transform.basis.z.normalized()
		
	if is_lunging:
		velocity += dodge_dir * DODGE_SPEED
	else:
		velocity.x = dodge_dir.x * DODGE_SPEED
		velocity.z = dodge_dir.z * DODGE_SPEED
	
	var t = create_tween()
	t.tween_interval(0.15)
	await t.finished
	is_dodging = false
	
	var cd = create_tween()
	cd.tween_interval(0.3)
	await cd.finished
	dodge_cooldown = false

# 2. 3D ROCKET LUNGE (RMB / E) - CANCELS DOWNWARD FALL FOR MID-AIR RECOVERY!
func camera_forward_lunge():
	is_lunging = true
	lunge_cooldown = true
	
	var forward_3d = -camera.global_transform.basis.z.normalized()
	
	# Reset downward gravity fall momentum when aiming forward or up so you can recover back onto platforms!
	if velocity.y < 0 and forward_3d.y > -0.5:
		velocity.y = 0.0
		
	# MOMENTUM STACKING: Adds 22.0 speed in full 3D camera direction!
	velocity += forward_3d * LUNGE_SPEED
	
	shake_camera(0.18, 0.1)
	
	var t = create_tween()
	t.tween_interval(0.15)
	await t.finished
	is_lunging = false
	
	var cd = create_tween()
	cd.tween_interval(0.3)
	await cd.finished
	lunge_cooldown = false
