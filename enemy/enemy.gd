class_name BaseEnemy    
extends CharacterBody3D

# --- AI & COMBAT SETTINGS ---
const SPEED = 3.5
const CHASE_RANGE = 12.0
const ATTACK_RANGE = 2.0
var attack_damage = 15

var max_health = 100
var health = 100

var is_attacking = false
var is_dead = false
var knockback: Vector3 = Vector3.ZERO # Knockback velocity storage

var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
var player: Node3D = null

@onready var health_bar = $SubViewport/ProgressBar
@onready var anim_player = $AnimationPlayer

func _ready():
	health_bar.max_value = max_health
	health_bar.value = health
	if is_inside_tree():
		player = get_tree().get_first_node_in_group("player")

func _physics_process(delta):
	if is_dead or not is_inside_tree():
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	# --- HANDLE KNOCKBACK FIRST ---
	if knockback.length() > 0.1:
		knockback = knockback.lerp(Vector3.ZERO, 10.0 * delta)
		velocity.x = knockback.x
		velocity.z = knockback.z
		move_and_slide()
		return # Pause chasing while being knocked back!
	else:
		knockback = Vector3.ZERO

	if is_attacking:
		move_and_slide()
		return

	if not player:
		if is_inside_tree():
			player = get_tree().get_first_node_in_group("player")
		if not player:
			return

	# 3D Distance check (Includes height/Y-axis so skeletons can hit players above them!)
	var distance_3d = global_position.distance_to(player.global_position)

	if distance_3d <= ATTACK_RANGE + 1.2:
		velocity.x = 0
		velocity.z = 0
		attack_player() # Skeletons can now strike players standing on them!

		
	elif distance_3d <= CHASE_RANGE:
		var target_pos = Vector3(player.global_position.x, global_position.y, player.global_position.z)
		
		if global_position.distance_to(target_pos) > 0.1:
			look_at(target_pos, Vector3.UP)
		
		var direction = (target_pos - global_position).normalized()
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
		
		if anim_player:
			if anim_player.has_animation("Rig_Medium_MovementBasic/Walking_A"):
				anim_player.play("Rig_Medium_MovementBasic/Walking_A")
			elif anim_player.has_animation("Rig_Medium_MovementBasic/Walk"):
				anim_player.play("Rig_Medium_MovementBasic/Walk")
				
	else:
		velocity.x = 0
		velocity.z = 0
		if anim_player:
			if anim_player.has_animation("Rig_Medium_General/Idle_A"):
				anim_player.play("Rig_Medium_General/Idle_A")
			elif anim_player.has_animation("Rig_Medium_General/Idle"):
				anim_player.play("Rig_Medium_General/Idle")

	move_and_slide()

func attack_player():
	is_attacking = true
	velocity.x = 0
	velocity.z = 0

	print("Skeleton is attacking you!")
	
	# PHASE 1: WIND-UP (Start animation)
	if anim_player:
		if anim_player.has_animation("Rig_Medium_General/Throw"):
			anim_player.play("Rig_Medium_General/Throw")
		elif anim_player.has_animation("Rig_Medium_General/Use_Item"):
			anim_player.play("Rig_Medium_General/Use_Item")
		
	# PHASE 2: WAIT FOR STRIKE MOMENT (0.75s wind-up delay)
	if not is_inside_tree(): return
	await get_tree().create_timer(0.75).timeout
	if not is_inside_tree(): return
	
	# PHASE 3: IMPACT! (Damage + Red Screen Flash + Knockback happen together!)
	if player and global_position.distance_to(player.global_position) <= ATTACK_RANGE + 1.5:
		if player.has_method("take_damage"):
			player.take_damage(attack_damage)
			
			if player.has_method("apply_knockback"):
				var knock_dir = (player.global_position - global_position).normalized()
				player.apply_knockback(knock_dir * 12.0)

	# PHASE 4: RECOVERY (Wait 0.55s for rest of swing to finish)
	if not is_inside_tree(): return
	await get_tree().create_timer(0.55).timeout
	
	is_attacking = false

func take_damage(amount):
	if is_dead:
		return
		
	health -= amount
	health = clamp(health, 0, max_health)
	health_bar.value = health
	
	# FLASH ENEMY WHITE ON HIT!
	flash_hit()
	
	print("Skeleton hit! Remaining Health: ", health)
	
	if health > 0:
		is_attacking = true
		
		if anim_player:
			if anim_player.has_animation("Rig_Medium_General/Hit_A"):
				anim_player.play("Rig_Medium_General/Hit_A")
			elif anim_player.has_animation("Rig_Medium_General/Hit_B"):
				anim_player.play("Rig_Medium_General/Hit_B")
				
		if not is_inside_tree(): return
		await get_tree().create_timer(0.4).timeout
		is_attacking = false
	else:
		die()

# RECEIVE KNOCKBACK
func apply_knockback(force: Vector3):
	knockback = force

func die():
	is_dead = true
	print("Skeleton defeated!")
	$CollisionShape3D.disabled = true
	$HealthBarSprite.visible = false
	
	if anim_player:
		if anim_player.has_animation("Rig_Medium_General/Death_A"):
			anim_player.play("Rig_Medium_General/Death_A")
		elif anim_player.has_animation("Rig_Medium_General/Death"):
			anim_player.play("Rig_Medium_General/Death")
			
		if is_inside_tree():
			await get_tree().create_timer(1.0).timeout
		
	queue_free()

func flash_hit():
	# Additive blend overlay (keeps original texture details visible!)
	var flash_mat = StandardMaterial3D.new()
	flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_mat.albedo_color = Color(0.5, 0.5, 0.5) # Crisp white flash

	var meshes = find_children("*", "MeshInstance3D")
	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.material_override = flash_mat

	# Snappy 0.05s flash (50 milliseconds)
	await get_tree().create_timer(0.05).timeout

	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.material_override = null
