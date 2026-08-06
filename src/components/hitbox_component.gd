class_name HitboxComponent
extends Area3D

@export var damage: float = 25.0
@export var stagger_damage: float = 15.0
@export var knockback_strength: float = 12.0
@export var team: String = "enemy"

var hit_targets: Array = []

func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _on_area_entered(area: Area3D) -> void:
	_process_hit(area)

func check_overlapping_hits() -> void:
	for area in get_overlapping_areas():
		if area is HurtboxComponent:
			_process_hit(area)

func reset_hit_targets() -> void:
	hit_targets.clear()

func _process_hit(area: Area3D) -> void:
	if not area is HurtboxComponent:
		return
	var hurtbox = area as HurtboxComponent
	
	# Ignore self-hit!
	if hurtbox.get_parent() == get_parent() or (owner != null and hurtbox.owner == owner):
		return
		
	# Ignore friendly fire!
	if team != "" and hurtbox.team != "" and hurtbox.team == team:
		return

	if hurtbox in hit_targets or (hurtbox.get_parent() != null and hurtbox.get_parent() in hit_targets):
		return

	hit_targets.append(hurtbox)
	if hurtbox.get_parent() != null:
		hit_targets.append(hurtbox.get_parent())

	var origin_pos = get_parent().global_position if get_parent() != null else global_position
	var knockback_dir = (hurtbox.global_position - origin_pos)
	knockback_dir.y = 0.0
	if knockback_dir.length() < 0.1:
		knockback_dir = -global_transform.basis.z
		knockback_dir.y = 0.0
	knockback_dir = knockback_dir.normalized()

	var knock_vec = Vector3(knockback_dir.x * knockback_strength, 3.5, knockback_dir.z * knockback_strength)
	hurtbox.take_hit(damage, knock_vec, get_parent(), stagger_damage)
