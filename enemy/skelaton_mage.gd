extends BaseEnemy

@export var projectile_scene: PackedScene = preload("res://src/components/projectile.tscn")
@export var shoot_cooldown: float = 2.5
var can_shoot: bool = true

@onready var spawn_point: Node3D = $ProjectileSpawnPoint

func _ready() -> void:
	health = 60       # Mages have lower health
	max_health = 60
	stagger_max = 97.5 # High threshold: hard to interrupt casting despite low HP!
	stagger_decay_rate = 40.0 # Faster decay rate
	super._ready()

func _physics_process(delta: float) -> void:
	if check_void_death():
		return

	if is_dead or not player:
		super._physics_process(delta)
		return

	# Always handle gravity and knockback from BaseEnemy first!
	if not is_on_floor():
		velocity.y -= gravity * 2.0 * delta

	if knockback.length() > 0.1:
		knockback = knockback.lerp(Vector3.ZERO, 12.0 * delta)
		velocity.x = knockback.x
		velocity.z = knockback.z
		move_and_slide()
		return
	else:
		knockback = Vector3.ZERO

	if is_stunned:
		velocity.x = move_toward(velocity.x, 0.0, 15.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 15.0 * delta)
		move_and_slide()
		return

	var distance = global_position.distance_to(player.global_position)

	# If player is between 3 and 12 meters away, stop moving and cast spells!
	if distance <= 12.0 and distance >= 3.0:
		velocity.x = move_toward(velocity.x, 0.0, 15.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 15.0 * delta)
		
		# Turn to face the player
		var target_pos = Vector3(player.global_position.x, global_position.y, player.global_position.z)
		if global_position.distance_to(target_pos) > 0.1:
			look_at(target_pos, Vector3.UP)

		if can_shoot and not is_attacking:
			shoot_spell()
		
		move_and_slide()
	else:
		# Otherwise, run standard chasing movement from BaseEnemy
		super._physics_process(delta)

func shoot_spell() -> void:
	is_attacking = true
	can_shoot = false

	show_attack_indicator()

	# Play cast animation
	if anim_player and anim_player.has_animation("Rig_Medium_General/Throw"):
		anim_player.play("Rig_Medium_General/Throw")

	# Wind-up delay before projectile appears
	await get_tree().create_timer(0.4).timeout
	hide_attack_indicator()

	if is_dead or is_stunned: return

	# Spawn the projectile
	if projectile_scene:
		var proj = projectile_scene.instantiate()
		get_tree().current_scene.add_child(proj)
		
		# Position at the Mage's staff/hand spawn point
		var origin = spawn_point.global_position if spawn_point else global_position + Vector3(0, 1.3, 0)
		proj.global_position = origin
		
		# Aim toward player's chest height
		var aim_target = player.global_position + Vector3(0, 1.0, 0)
		proj.look_at(aim_target, Vector3.UP)

	# Cooldown delay
	await get_tree().create_timer(shoot_cooldown).timeout
	can_shoot = true
	if not is_stunned:
		is_attacking = false
