extends CharacterBody3D

# --- STATS ---
const SPEED = 7.0
const JUMP_VELOCITY = 10 # Lowered from 10.0 -> Stops jumping too high
const GRAVITY_MULTIPLIER = 2.9# 
const MOUSE_SENSITIVITY = 0.003

@export var void_y: float = -10.0

var max_health = 250
var health = 250

# --- COMBAT ---
var is_attacking = false
var attack_damage = 25
var attack_queued = false # Remembers clicks if you click fast!

# --- DOUBLE JUMP & JUMP BUFFERING ---
var jump_count = 0
const MAX_JUMPS = 2
const JUMP_BUFFER_TIME = 0.15
var jump_buffer_timer = 0.0

# --- SEPARATE COOLDOWNS FOR DODGE & LUNGE ---
var is_dodging = false
var is_invincible = false
var dodge_cooldown = false

var is_lunging = false
var lunge_cooldown = false

const DODGE_SPEED = 15.0
const LUNGE_SPEED = 16.5

# --- GUARD & PARRIES (Right Mouse Button) ---
var is_guarding = false
var guard_timer = 0.0
const PERFECT_GUARD_WINDOW = 0.2 # 200ms window for parry
const GUARD_SPEED_MULT = 0.4     # 60% slower movement while blocking

# --- HEAVY KNOCKBACK HIT ('F' Key) ---
var is_knockback_attacking = false
var knockback_cooldown = false
const KNOCKBACK_FORCE = 60.0
const KNOCKBACK_COOLDOWN_TIME = 1.2

var shake_tween: Tween = null
var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var camera = $Camera3D
@onready var attack_hitbox = $AttackHitbox
@onready var hitbox_collision = $AttackHitbox/CollisionShape3D
@onready var health_bar = $HUD/HealthBar
@onready var damage_overlay = $HUD/DamageOverlay
@onready var fps_label = get_node_or_null("HUD/FPSLabel")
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

func _process(_delta):
	if fps_label:
		fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

func _on_health_changed(current: float, maximum: float) -> void:
	health = current
	max_health = maximum
	if health_bar:
		health_bar.max_value = maximum
		health_bar.value = current

func _on_died() -> void:
	die()

func _on_hit_received(damage_amount: float, knockback_vec: Vector3, attacker: Node = null) -> void:
	if is_guarding:
		if guard_timer <= PERFECT_GUARD_WINDOW:
			# --- PERFECT GUARD / PARRY ---
			# 1. Restore 100% of damage taken
			if health_component:
				health_component.current_health = min(health_component.current_health + damage_amount, max_health)
				health_bar.value = health_component.current_health
				health = health_component.current_health
			
			# 2. Reflect 50% damage back to attacker & apply Instant Guaranteed Stagger Break!
			if attacker and is_instance_valid(attacker):
				var reflected_damage = damage_amount * 0.5
				if attacker.has_method("take_damage"):
					attacker.take_damage(reflected_damage)
				
				# Parry = Guaranteed Instant Stagger Break!
				if "stagger_max" in attacker and "stagger_resistance" in attacker and attacker.has_method("take_stagger_damage"):
					attacker.take_stagger_damage(attacker.stagger_max * attacker.stagger_resistance, self)
				elif attacker.has_method("apply_stun"):
					attacker.apply_stun(1.5)
					
				var pos = attacker.global_position if "global_position" in attacker else global_position
				AudioManager.spawn_damage_number(reflected_damage, pos, "crit")

			# 3. Ignore knockback & trigger juice
			shake_camera(0.25, 0.20)
			trigger_hitstop(0.10)
			AudioManager.play_hit_sound(global_position)
			print("PERFECT GUARD / PARRY!")
		else:
			# --- REGULAR BLOCK (75% Damage Reduction, 80% Knockback Reduction) ---
			var blocked_damage = damage_amount * 0.75
			if health_component:
				health_component.current_health = min(health_component.current_health + blocked_damage, max_health)
				health_bar.value = health_component.current_health
				health = health_component.current_health
			
			if knockback_vec != Vector3.ZERO:
				velocity += knockback_vec * 0.2 # 80% knockback reduction
				
			shake_camera(0.10, 0.05)
			flash_guard_overlay()
			print("BLOCKED! Reduced damage taken.")
	else:
		# UNBLOCKED HIT
		if knockback_vec != Vector3.ZERO:
			velocity += knockback_vec
		flash_damage_overlay()

func flash_damage_overlay():
	if damage_overlay:
		var prev_color = damage_overlay.color
		damage_overlay.color = Color(1.0, 0.0, 0.0, 0.15)
		damage_overlay.visible = true
		var t = create_tween()
		t.tween_interval(0.15)
		await t.finished
		damage_overlay.visible = false
		damage_overlay.color = prev_color

func flash_guard_overlay():
	if damage_overlay:
		var prev_color = damage_overlay.color
		damage_overlay.color = Color(0.2, 0.6, 1.0, 0.20) # Blue shield flash
		damage_overlay.visible = true
		var t = create_tween()
		t.tween_interval(0.10)
		await t.finished
		damage_overlay.visible = false
		damage_overlay.color = prev_color

func _unhandled_input(event):
	# 1. Press ESCAPE to toggle mouse cursor
	if Input.is_action_just_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# 2. Left-Click anywhere on screen to re-lock mouse
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()

	# 3. Rotate camera when mouse is captured
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
		camera.rotation.x = clamp(camera.rotation.x, deg_to_rad(-60), deg_to_rad(60))

	# 4. Heavy Knockback Hit ('F' Key) input event
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode == KEY_F or event.physical_keycode == KEY_F:
			if not knockback_cooldown and not is_attacking and not is_knockback_attacking:
				trigger_knockback_hit()

	# Press R to restart safely anytime
	if Input.is_action_just_pressed("restart"):
		GameManager.restart_game()

func _physics_process(delta):
	# Auto-die if player falls lower than void_y below arena
	if global_position.y < void_y:
		die()
		return

	if not is_on_floor():
		var effective_gravity = gravity * GRAVITY_MULTIPLIER
		if velocity.y < 0:
			effective_gravity *= 1.5
		velocity.y -= effective_gravity * delta
	else:
		jump_count = 0

	# --- JUMP BUFFERING & CONTINUOUS HOLD JUMP ---
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = JUMP_BUFFER_TIME

	if is_on_floor() and Input.is_action_pressed("jump"):
		velocity.y = JUMP_VELOCITY
		jump_count = 1
		jump_buffer_timer = 0.0
	elif jump_buffer_timer > 0.0:
		if is_on_floor():
			velocity.y = JUMP_VELOCITY
			jump_count = 1
			jump_buffer_timer = 0.0
		elif Input.is_action_just_pressed("jump") and jump_count < MAX_JUMPS:
			velocity.y = JUMP_VELOCITY
			jump_count += 1
			jump_buffer_timer = 0.0
		else:
			jump_buffer_timer -= delta

	# --- GUARD MECHANIC (Right Mouse Button) ---
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not is_attacking and not is_knockback_attacking:
		if not is_guarding:
			is_guarding = true
			guard_timer = 0.0
		else:
			guard_timer += delta
	else:
		is_guarding = false
		guard_timer = 0.0

	# --- HEAVY KNOCKBACK HIT ('F' Key) ---
	if (Input.is_key_pressed(KEY_F) or Input.is_physical_key_pressed(KEY_F) or Input.is_action_just_pressed("knockback_hit")) and not knockback_cooldown and not is_attacking and not is_knockback_attacking:
		trigger_knockback_hit()

	if Input.is_action_just_pressed("attack") and not is_guarding:
		if not is_attacking:
			attack()
		else:
			attack_queued = true

	var input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	
	# 1. SHIFT KEY = WASD Dodge Roll
	if Input.is_action_just_pressed("sprint") and not dodge_cooldown:
		trigger_dodge(input_dir)

	# 2. 'E' KEY = 3D Rocket Lunge
	if Input.is_key_pressed(KEY_E) and not lunge_cooldown:
		camera_forward_lunge()

	# Normal WASD Movement & Snappy Responsiveness
	if not is_dodging and not is_lunging:
		var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		
		# Slow down movement speed while holding guard
		var current_speed = SPEED * GUARD_SPEED_MULT if is_guarding else SPEED
		var target_vel_x = direction.x * current_speed if direction else 0.0
		var target_vel_z = direction.z * current_speed if direction else 0.0
		
		var decel_rate = 80.0 * delta
		velocity.x = move_toward(velocity.x, target_vel_x, decel_rate)
		velocity.z = move_toward(velocity.z, target_vel_z, decel_rate)

	move_and_slide()

# --- HEAVY KNOCKBACK HIT EXECUTION ('F' KEY) ---
func trigger_knockback_hit():
	is_knockback_attacking = true
	knockback_cooldown = true

	hitbox_collision.disabled = false
	shake_camera(0.25, 0.20)
	
	# Forward burst momentum
	var forward_burst = -transform.basis.z.normalized() * 10.0
	velocity.x += forward_burst.x
	velocity.z += forward_burst.z

	var hit_targets = []
	var timer = 0.0
	var hit_duration = 0.25

	# Active hit window loop to catch physics collisions across frames
	while timer < hit_duration:
		timer += get_process_delta_time()
		var targets = []
		for area in attack_hitbox.get_overlapping_areas():
			if area is HurtboxComponent:
				if area.get_parent() == self or area == hurtbox_component or area.team == "player":
					continue
				targets.append(area)
		
		for area in targets:
			var target_parent = area.get_parent()
			if area in hit_targets or (target_parent != null and target_parent in hit_targets):
				continue
			hit_targets.append(area)
			if target_parent != null:
				hit_targets.append(target_parent)

			# Calculate 2D horizontal direction outward from player
			var horiz_dir = Vector3(area.global_position.x - global_position.x, 0.0, area.global_position.z - global_position.z)
			if horiz_dir.length() < 0.1:
				horiz_dir = -transform.basis.z
				horiz_dir.y = 0.0
			horiz_dir = horiz_dir.normalized()

			# Heavy horizontal blast (60.0) + snappy vertical launch velocity (12.0 m/s)
			var knockback_vec = Vector3(horiz_dir.x * 60.0, 12.0, horiz_dir.z * 60.0)

			var target_is_airborne = false
			if target_parent and target_parent is CharacterBody3D and not target_parent.is_on_floor():
				target_is_airborne = true
			elif "global_position" in area and area.global_position.y > 0.8:
				target_is_airborne = true

			var damage_val = 26 if target_is_airborne else 15
			var stagger_val = 0.0 # F-key Heavy Knockback Strike deals pure knockback, no stagger damage!
			var strike_type = "air_juggle" if target_is_airborne else "kinetic"

			var target_is_staggered = false
			if target_parent and "is_staggered" in target_parent and target_parent.is_staggered:
				target_is_staggered = true
			elif "is_staggered" in area and area.is_staggered:
				target_is_staggered = true

			if target_is_staggered:
				damage_val = int(damage_val * 2.0)
				strike_type = "stagger_crit"

			# Deal damage + tuned knockback + heavy stagger damage
			area.take_hit(damage_val, knockback_vec, self, stagger_val)
			
			# Apply 1.2s Golden Stun to enemy
			if target_parent != null and target_parent.has_method("apply_stun"):
				target_parent.apply_stun(1.2)
			elif area.get_parent() != null and area.get_parent().has_method("apply_stun"):
				area.get_parent().apply_stun(1.2)
			
			var pos = area.global_position
			AudioManager.spawn_damage_number(damage_val, pos, strike_type)
			AudioManager.play_hit_sound(pos)
			spawn_impact_decal(pos, 2.5)
			trigger_hitstop(0.08 if (target_is_airborne or target_is_staggered) else 0.06)

		var frame_tween = create_tween()
		frame_tween.tween_interval(0.01)
		await frame_tween.finished

	hitbox_collision.disabled = true
	is_knockback_attacking = false

	# Cooldown timer starts after attack finishes (whether hit or miss)
	var cd = create_tween()
	cd.tween_interval(KNOCKBACK_COOLDOWN_TIME)
	await cd.finished
	knockback_cooldown = false

func spawn_impact_decal(pos: Vector3, size: float = 2.0):
	if get_tree() and get_tree().current_scene:
		var decal = Decal.new()
		get_tree().current_scene.add_child(decal)
		decal.global_position = Vector3(pos.x, 0.05, pos.z)
		decal.size = Vector3(size, 1.2, size)
		decal.modulate = Color(0.12, 0.05, 0.03, 0.75)
		decal.distance_fade_enabled = true
		decal.distance_fade_begin = 20.0
		decal.distance_fade_length = 8.0
		
		var t = decal.create_tween()
		t.tween_interval(15.0)
		t.tween_property(decal, "modulate:a", 0.0, 2.0)
		t.tween_callback(decal.queue_free)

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
			var speed_ratio = current_speed / SPEED
			var is_falling = not is_on_floor() and velocity.y < 0

			# Target states
			var target_node = target.get_parent() if target is HurtboxComponent else target
			var target_is_airborne = false
			if target_node:
				if target_node is CharacterBody3D and not target_node.is_on_floor():
					target_is_airborne = true
				elif "global_position" in target_node and target_node.global_position.y > 0.8:
					target_is_airborne = true

			var target_is_staggered = false
			if target_node and "is_staggered" in target_node and target_node.is_staggered:
				target_is_staggered = true

			# 1. HP Damage Multiplier (Capped for speed so fast hits don't deal insane HP damage)
			var damage_mult = clamp(speed_ratio, 1.0, 1.35)
			if is_falling:
				damage_mult *= 1.35
			if target_is_airborne:
				damage_mult *= 1.50 # Airborne juggle bonus
			if target_is_staggered:
				damage_mult *= 2.0  # 2.0x Staggered vulnerability bonus!
				
			var final_damage = int(attack_damage * damage_mult)

			# 2. Strike Type classification
			var is_kinetic_hit = speed_ratio >= 1.6
			var strike_type = "normal"
			if target_is_staggered:
				strike_type = "stagger_crit"
			elif target_is_airborne:
				strike_type = "air_juggle"
			elif is_kinetic_hit:
				strike_type = "kinetic"
			elif is_falling:
				strike_type = "crit"

			# 3. Decoupled Stagger & Knockback (HIGH SPEED = HUGE KNOCKBACK & STAGGER!)
			var final_stagger = 15.0
			if target_is_airborne:
				final_stagger = 25.0
			if is_kinetic_hit:
				final_stagger = max(final_stagger, 35.0 * speed_ratio) # High-speed momentum transfers into heavy stagger!

			# High speed momentum produces massive horizontal blast force!
			var knock_force = clamp(35.0 * (speed_ratio * 2.0 if is_kinetic_hit else speed_ratio), 25.0, 100.0)
			var knock_dir = -transform.basis.z.normalized()
			
			var up_pop = 5.0
			if target_is_staggered:
				up_pop = 8.5
			elif target_is_airborne:
				up_pop = 7.5
			elif is_kinetic_hit:
				up_pop = 8.0 # High-speed kinetic hits pop enemies up & back!
			elif strike_type == "crit":
				up_pop = 6.5
				
			var h_mult = 1.0 if is_kinetic_hit else (0.6 if (target_is_airborne or target_is_staggered) else 1.0)
			var knock_vec = Vector3(knock_dir.x * knock_force * h_mult, up_pop, knock_dir.z * knock_force * h_mult)
			
			if target is HurtboxComponent:
				target.take_hit(final_damage, knock_vec, self, final_stagger)
			
			if target_node and target_node.has_method("apply_stun"):
				if strike_type in ["kinetic", "crit", "air_juggle"] or is_kinetic_hit:
					target_node.apply_stun(0.4)
			
			var pos = target.global_position if "global_position" in target else global_position
			AudioManager.spawn_damage_number(final_damage, pos, strike_type)
			AudioManager.play_hit_sound(pos)
			
			if target_is_airborne:
				shake_camera(0.22, 0.15)
				trigger_hitstop(0.08)
			elif is_kinetic_hit:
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
	if is_invincible:
		return
	if health_component:
		health_component.take_damage(amount)

func on_dodge_success(_attacker: Node = null):
	print("Clean Dodge! Dodged incoming attack with i-frames.")

func die():
	set_physics_process(false)
	set_process_unhandled_input(false)
	GameManager.on_player_died()

func trigger_hitstop(duration: float = 0.04):
	Engine.time_scale = 0.05
	var tween = create_tween().set_ignore_time_scale(true)
	tween.tween_interval(duration)
	await tween.finished
	Engine.time_scale = 1.0

# 1. WASD DODGE ROLL (Shift)
func trigger_dodge(input_dir: Vector2):
	is_dodging = true
	is_invincible = true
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
	is_invincible = false
	
	var cd = create_tween()
	cd.tween_interval(0.3)
	await cd.finished
	dodge_cooldown = false

# 2. 3D ROCKET LUNGE ('E' Key)
func camera_forward_lunge():
	is_lunging = true
	lunge_cooldown = true
	
	var forward_3d = -camera.global_transform.basis.z.normalized()
	
	if velocity.y < 0 and forward_3d.y > -0.5:
		velocity.y = 0.0
		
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
