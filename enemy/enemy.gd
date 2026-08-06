class_name BaseEnemy    
extends CharacterBody3D

# --- AI & COMBAT SETTINGS ---
const SPEED = 3.5
const CHASE_RANGE = 12.0
const ATTACK_RANGE = 2.0

var max_health = 100
var health = 100

var is_attacking = false
var is_dead = false
var is_stunned: bool = false
var knockback: Vector3 = Vector3.ZERO # Knockback velocity storage

var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")
var player: Node3D = null

@onready var health_bar = $SubViewport/ProgressBar
@onready var stagger_bar: ProgressBar = get_node_or_null("SubViewport/StaggerBar")
@onready var anim_player = $AnimationPlayer
@onready var health_component: HealthComponent = get_node_or_null("HealthComponent")
@onready var hurtbox_component: HurtboxComponent = get_node_or_null("HurtboxComponent")
@onready var hitbox_component: HitboxComponent = get_node_or_null("HitboxComponent")
@onready var hitbox_collision = get_node_or_null("HitboxComponent/CollisionShape3D")
@onready var attack_indicator: Label3D = get_node_or_null("AttackIndicator")
@onready var stagger_indicator: Label3D = get_node_or_null("StaggerIndicator")

# --- STAGGER METER SETTINGS ---
@export var stagger_max: float = 75.0
@export var stagger_decay_rate: float = 30.0
@export var stagger_grace_period: float = 1.5
@export var stagger_break_duration: float = 3.0

var stagger: float = 0.0
var stagger_resistance: float = 1.0  # multiplier, increases by 1.5x after each break
var time_since_last_stagger_hit: float = 0.0
var is_staggered: bool = false
var _stagger_tween: Tween = null

@export var is_boss: bool = false
@export var void_y: float = -10.0
var boss_multiplier: float = 1.0
var _boss_stats_applied: bool = false

func _ready():
	if health_component:
		health_component.max_health = max_health
		health_component.current_health = health
		health_component.health_changed.connect(_on_health_changed)
		health_component.died.connect(_on_died)
	
	if hurtbox_component:
		hurtbox_component.hit_received.connect(_on_hit_received)

	if hitbox_collision:
		hitbox_collision.disabled = true

	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health

	if stagger_bar:
		_setup_stagger_bar_style()
		stagger_bar.max_value = stagger_max
		stagger_bar.value = stagger

	if is_inside_tree():
		player = get_tree().get_first_node_in_group("player")

	if is_boss or _boss_stats_applied:
		var mult = boss_multiplier if boss_multiplier > 1.0 else 5.0
		_boss_stats_applied = false
		apply_boss_stats(mult)

	_setup_enemy_materials()

func _setup_enemy_materials() -> void:
	var outline_shader = preload("res://shaders/character_outline.gdshader")
	var outline_mat = ShaderMaterial.new()
	outline_mat.shader = outline_shader
	outline_mat.set_shader_parameter("outline_color", Color(0.18, 0.03, 0.03, 1.0) if is_boss else Color(0.08, 0.05, 0.10, 1.0))
	outline_mat.set_shader_parameter("outline_thickness", 0.012 if is_boss else 0.008)

	var meshes = find_children("*", "MeshInstance3D")
	for mesh in meshes:
		if is_instance_valid(mesh):
			var count = mesh.get_surface_override_material_count()
			if count > 0:
				for i in range(count):
					var mat = mesh.get_surface_override_material(i)
					if mat is StandardMaterial3D:
						mat.rim_enabled = true
						mat.rim = 0.8
						mat.rim_tint = 0.6
						if not mat.next_pass:
							mat.next_pass = outline_mat
			var active_mat = mesh.get_active_material(0)
			if active_mat is StandardMaterial3D:
				active_mat.rim_enabled = true
				active_mat.rim = 0.8
				active_mat.rim_tint = 0.6
				if not active_mat.next_pass:
					active_mat.next_pass = outline_mat

	if get_node_or_null("EyeGlow") == null:
		var eye_light = OmniLight3D.new()
		eye_light.name = "EyeGlow"
		eye_light.light_color = Color(1.0, 0.2, 0.1) if not is_boss else Color(1.0, 0.0, 0.3)
		eye_light.light_energy = 1.8 if not is_boss else 4.0
		eye_light.omni_range = 2.5 if not is_boss else 5.0
		eye_light.shadow_enabled = false
		eye_light.position = Vector3(0, 1.5, -0.2)
		add_child(eye_light)

func apply_boss_stats(multiplier: float = 5.0) -> void:
	if _boss_stats_applied and boss_multiplier == multiplier:
		return
		
	is_boss = true
	boss_multiplier = multiplier
	
	if not is_node_ready():
		_boss_stats_applied = true
		return

	_boss_stats_applied = true
	
	# 1. Scale physical 3D size
	scale = Vector3(multiplier, multiplier, multiplier)
	
	# 2. Inversely scale health bar sprite so it remains readable and proportional
	var bar_sprite = get_node_or_null("HealthBarSprite")
	if bar_sprite:
		bar_sprite.scale = Vector3(1.2 / multiplier, 1.2 / multiplier, 1.2 / multiplier)

	# 3. Scale Health
	if health_component:
		health_component.max_health *= multiplier
		health_component.current_health *= multiplier
		max_health = health_component.max_health
		health = health_component.current_health
	else:
		max_health *= multiplier
		health *= multiplier
		
	if health_bar:
		health_bar.max_value = max_health
		health_bar.value = health

	stagger_max *= multiplier
	if stagger_bar:
		stagger_bar.max_value = stagger_max
		
	# 3. Scale Damage
	var hitbox_comp = find_child("*Hitbox*", true, false)
	if hitbox_comp and "damage" in hitbox_comp:
		hitbox_comp.damage *= multiplier
		if "knockback_strength" in hitbox_comp:
			hitbox_comp.knockback_strength *= multiplier

func _on_health_changed(current: float, maximum: float) -> void:
	health = current
	max_health = maximum
	if health_bar:
		health_bar.max_value = maximum
		health_bar.value = current

func _on_died() -> void:
	die()

func _on_hit_received(damage_amount: float, knockback_vec: Vector3, attacker: Node = null, stagger_damage: float = 0.0) -> void:
	if knockback_vec != Vector3.ZERO:
		apply_knockback(knockback_vec)
	flash_hit()
	
	if player:
		var target_pos = Vector3(player.global_position.x, global_position.y, player.global_position.z)
		if global_position.distance_to(target_pos) > 0.1:
			look_at(target_pos, Vector3.UP)
	
	var actual_stagger = stagger_damage if stagger_damage > 0.0 else damage_amount
	take_stagger_damage(actual_stagger, attacker)

	print("Skeleton hit via component! Health: ", health, " | Stagger: ", stagger, "/", stagger_max)
	
	if health > 0 and not is_stunned and not is_staggered:
		is_attacking = true
		if anim_player:
			if anim_player.has_animation("Rig_Medium_General/Hit_A"):
				anim_player.play("Rig_Medium_General/Hit_A")
			elif anim_player.has_animation("Rig_Medium_General/Hit_B"):
				anim_player.play("Rig_Medium_General/Hit_B")
		if not is_inside_tree(): return
		await get_tree().create_timer(0.4).timeout
		if not is_stunned and not is_staggered:
			is_attacking = false

var _indicator_tween: Tween = null

func show_attack_indicator() -> void:
	if is_dead or is_stunned or not attack_indicator: return
	
	if _indicator_tween and _indicator_tween.is_valid():
		_indicator_tween.kill()

	var base_s = Vector3(1.5 / boss_multiplier, 1.5 / boss_multiplier, 1.5 / boss_multiplier) if is_boss else Vector3.ONE
	attack_indicator.visible = true
	attack_indicator.modulate = Color(1.0, 0.1, 0.1, 1.0)
	attack_indicator.scale = base_s * 0.2
	
	_indicator_tween = create_tween()
	if _indicator_tween:
		# Initial pop-in
		_indicator_tween.tween_property(attack_indicator, "scale", base_s * 1.5, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_indicator_tween.tween_property(attack_indicator, "scale", base_s, 0.08)
		# Continuous pulse loop during wind-up
		_indicator_tween.tween_property(attack_indicator, "scale", base_s * 1.25, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_indicator_tween.tween_property(attack_indicator, "scale", base_s * 0.95, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_indicator_tween.set_loops()

func hide_attack_indicator() -> void:
	if _indicator_tween and _indicator_tween.is_valid():
		_indicator_tween.kill()
	if attack_indicator:
		attack_indicator.visible = false

func take_stagger_damage(amount: float, attacker: Node = null) -> void:
	if is_dead:
		return
		
	if is_staggered:
		apply_stun(0.8) # Hitting an already staggered enemy applies stun extension!
		return

	# Cap per-hit stagger contribution to at most 34% of stagger_max (ensures exactly 3 max hits trigger a stagger break)
	var max_per_hit = min(amount, stagger_max * 0.34)
	var actual_amount = max_per_hit / stagger_resistance
	stagger = min(stagger_max, stagger + actual_amount)
	time_since_last_stagger_hit = 0.0
	_update_stagger_bar()
	
	# Apply micro-stun on stagger hits to guarantee attack interrupt!
	apply_stun(0.4)
	
	if stagger >= stagger_max:
		break_stagger(attacker)

func break_stagger(_attacker: Node = null) -> void:
	if is_dead: return
	is_staggered = true
	stagger = 0.0
	stagger_resistance *= 1.5 # Diminishing returns: 1.5x harder to break next time!
	_update_stagger_bar()
	
	# Spawn visual feedback
	var text_pos = global_position + Vector3(0, 2.2, 0)
	if AudioManager and AudioManager.has_method("spawn_damage_number"):
		AudioManager.spawn_damage_number(0, text_pos, "stagger_break")
	
	show_stagger_indicator()
	
	# Apply 3.0s stun duration & golden/amber break glow
	apply_stun(stagger_break_duration)
	
	if not is_inside_tree(): return
	await get_tree().create_timer(stagger_break_duration).timeout
	
	is_staggered = false
	is_stunned = false
	_set_stun_glow(false)
	hide_stagger_indicator()

func _update_stagger_bar() -> void:
	if stagger_bar:
		stagger_bar.max_value = stagger_max
		stagger_bar.value = stagger

func _setup_stagger_bar_style() -> void:
	if not stagger_bar: return
	var fill_sb = StyleBoxFlat.new()
	fill_sb.bg_color = Color(1.0, 0.65, 0.1) # Amber / Gold fill
	fill_sb.corner_radius_top_left = 3
	fill_sb.corner_radius_top_right = 3
	fill_sb.corner_radius_bottom_left = 3
	fill_sb.corner_radius_bottom_right = 3
	
	var bg_sb = StyleBoxFlat.new()
	bg_sb.bg_color = Color(0.12, 0.12, 0.15, 0.85) # Slate background
	bg_sb.corner_radius_top_left = 3
	bg_sb.corner_radius_top_right = 3
	bg_sb.corner_radius_bottom_left = 3
	bg_sb.corner_radius_bottom_right = 3

	stagger_bar.add_theme_stylebox_override("fill", fill_sb)
	stagger_bar.add_theme_stylebox_override("background", bg_sb)

var _stagger_indicator_tween: Tween = null

func show_stagger_indicator() -> void:
	if is_dead or not stagger_indicator: return
	if _stagger_indicator_tween and _stagger_indicator_tween.is_valid():
		_stagger_indicator_tween.kill()
		
	var base_s = Vector3(1.2 / boss_multiplier, 1.2 / boss_multiplier, 1.2 / boss_multiplier) if is_boss else Vector3.ONE
	stagger_indicator.visible = true
	stagger_indicator.scale = base_s * 0.2
	
	_stagger_indicator_tween = create_tween()
	if _stagger_indicator_tween:
		_stagger_indicator_tween.tween_property(stagger_indicator, "scale", base_s * 1.4, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_stagger_indicator_tween.tween_property(stagger_indicator, "scale", base_s, 0.08)
		_stagger_indicator_tween.tween_property(stagger_indicator, "scale", base_s * 1.15, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_stagger_indicator_tween.tween_property(stagger_indicator, "scale", base_s * 0.95, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_stagger_indicator_tween.set_loops()

func hide_stagger_indicator() -> void:
	if _stagger_indicator_tween and _stagger_indicator_tween.is_valid():
		_stagger_indicator_tween.kill()
	if stagger_indicator:
		stagger_indicator.visible = false

var _stun_timer_id: int = 0

func apply_stun(duration: float) -> void:
	if is_dead: return
	if is_boss and duration < 0.5: return # Bosses ignore short micro-stuns

	is_stunned = true
	is_attacking = false # Cancel any active attack
	hide_attack_indicator()
	
	# 1. Turn off danger hitbox immediately
	if hitbox_collision:
		hitbox_collision.disabled = true
		
	# 2. FORCE STOP current attack animation & play Hit reaction
	if anim_player:
		anim_player.stop() # Immediately cuts off attack swing
		if anim_player.has_animation("Rig_Medium_General/Hit_A"):
			anim_player.play("Rig_Medium_General/Hit_A")
			
	# 3. TURN ON GOLDEN STUN GLOW (Only during full Stagger Break / heavy stuns)
	if is_staggered or duration >= 1.0:
		_set_stun_glow(true)

	# 4. Track timer ID to prevent rapid hits from prematurely clearing stun state
	_stun_timer_id += 1
	var current_id = _stun_timer_id
	await get_tree().create_timer(duration).timeout
	
	# 5. Only clear stun if no newer stun timer started and not in full stagger break
	if _stun_timer_id == current_id and not is_staggered:
		_set_stun_glow(false)
		is_stunned = false

# Golden Emission Material Overlay
func _set_stun_glow(enabled: bool) -> void:
	var meshes = find_children("*", "MeshInstance3D")
	if enabled:
		var stun_mat = StandardMaterial3D.new()
		stun_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		stun_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
		stun_mat.albedo_color = Color(1.0, 0.75, 0.2, 0.35) # Soft golden overlay
		stun_mat.emission_enabled = true
		stun_mat.emission = Color(0.8, 0.5, 0.1)     # Warm amber glow
		stun_mat.emission_energy_multiplier = 0.4    # Soft, non-blinding highlight
		
		for mesh in meshes:
			if is_instance_valid(mesh):
				mesh.material_override = stun_mat
	else:
		for mesh in meshes:
			if is_instance_valid(mesh):
				mesh.material_override = null

func check_void_death() -> bool:
	if not is_dead and global_position.y < void_y:
		die()
		queue_free()
		return true
	return false

func _physics_process(delta):
	if is_dead or not is_inside_tree():
		return

	if check_void_death():
		return

	# --- STAGGER DECAY PROCESS ---
	time_since_last_stagger_hit += delta
	if time_since_last_stagger_hit > stagger_grace_period and not is_staggered and stagger > 0.0:
		stagger = max(0.0, stagger - (stagger_decay_rate * delta))
		_update_stagger_bar()

	if not is_on_floor():
		var grav_mult = 2.2 if velocity.y < 0 else 1.8
		velocity.y -= gravity * grav_mult * delta

	# --- HANDLE KNOCKBACK FIRST ---
	if knockback.length() > 0.1:
		knockback = knockback.lerp(Vector3.ZERO, 12.0 * delta)
		velocity.x = knockback.x
		velocity.z = knockback.z
		move_and_slide()
		return # Pause chasing while being knocked back!
	else:
		knockback = Vector3.ZERO

	if is_stunned:
		velocity.x = move_toward(velocity.x, 0.0, 15.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 15.0 * delta)
		move_and_slide()
		return

	if is_attacking:
		move_and_slide()
		return

	if not player:
		if is_inside_tree():
			player = get_tree().get_first_node_in_group("player")
		if not player:
			return

	# Always face player when in range/chasing
	var target_pos = Vector3(player.global_position.x, global_position.y, player.global_position.z)
	if global_position.distance_to(target_pos) > 0.1:
		look_at(target_pos, Vector3.UP)

	# 2D horizontal distance check for accurate melee range
	var distance_horizontal = global_position.distance_to(target_pos)

	if distance_horizontal <= ATTACK_RANGE:
		velocity.x = 0
		velocity.z = 0
		attack_player()
	elif distance_horizontal <= CHASE_RANGE:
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

	if player:
		var target_pos = Vector3(player.global_position.x, global_position.y, player.global_position.z)
		if global_position.distance_to(target_pos) > 0.1:
			look_at(target_pos, Vector3.UP)

	print("Skeleton is attacking you!")
	
	show_attack_indicator()

	# PHASE 1: WIND-UP (Start animation)
	if anim_player:
		if anim_player.has_animation("Rig_Medium_General/Throw"):
			anim_player.play("Rig_Medium_General/Throw")
		elif anim_player.has_animation("Rig_Medium_General/Use_Item"):
			anim_player.play("Rig_Medium_General/Use_Item")
		
	# PHASE 2: WAIT FOR STRIKE MOMENT (0.75s wind-up delay)
	if not is_inside_tree():
		hide_attack_indicator()
		return
	await get_tree().create_timer(0.75).timeout
	hide_attack_indicator()

	if not is_inside_tree() or is_dead or is_stunned: return
	
	# PHASE 3: IMPACT! (Activate HitboxComponent collision during active strike window)
	if hitbox_component and hitbox_component.has_method("reset_hit_targets"):
		hitbox_component.reset_hit_targets()
	if hitbox_collision:
		hitbox_collision.disabled = false
	if hitbox_component and hitbox_component.has_method("check_overlapping_hits"):
		hitbox_component.check_overlapping_hits()

	if not is_inside_tree(): return
	await get_tree().create_timer(0.25).timeout
	
	if hitbox_collision:
		hitbox_collision.disabled = true

	if is_dead or is_stunned: return

	# PHASE 4: RECOVERY (Wait 0.30s for rest of swing to finish)
	if not is_inside_tree(): return
	await get_tree().create_timer(0.30).timeout
	
	if not is_stunned:
		is_attacking = false

func take_damage(amount):
	if is_dead:
		return
	if health_component:
		health_component.take_damage(amount)

# RECEIVE KNOCKBACK
func apply_knockback(force: Vector3):
	var actual_force = force * 0.3 if is_boss else force
	# Store only horizontal velocity in knockback for lerp decay
	knockback = Vector3(actual_force.x, 0.0, actual_force.z)

	# Direct vertical impulse for launches
	if actual_force.y != 0.0:
		velocity.y = actual_force.y

func die():
	is_dead = true
	hide_attack_indicator()
	hide_stagger_indicator()
	print("Skeleton defeated!")
	var col = get_node_or_null("CollisionShape3D")
	if col:
		col.disabled = true
	var bar_sprite = get_node_or_null("HealthBarSprite")
	if bar_sprite:
		bar_sprite.visible = false
	
	if anim_player:
		if anim_player.has_animation("Rig_Medium_General/Death_A"):
			anim_player.play("Rig_Medium_General/Death_A")
		elif anim_player.has_animation("Rig_Medium_General/Death"):
			anim_player.play("Rig_Medium_General/Death")
			
		if is_inside_tree():
			await get_tree().create_timer(1.0).timeout
		
	queue_free()

func flash_hit():
	if is_stunned: return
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

	if is_stunned: return

	for mesh in meshes:
		if is_instance_valid(mesh):
			mesh.material_override = null
