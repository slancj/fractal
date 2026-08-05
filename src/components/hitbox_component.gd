class_name HitboxComponent
extends Area3D

@export var damage: float = 25.0
@export var stagger_damage: float = 15.0
@export var knockback_strength: float = 15.0
@export var team: String = "enemy"

func _ready() -> void:
	area_entered.connect(_on_area_entered)

func _on_area_entered(area: Area3D) -> void:
	if area is HurtboxComponent:
		var hurtbox = area as HurtboxComponent
		# Ignore self-hit! (Don't damage parent or owner entity)
		if hurtbox.get_parent() == get_parent() or (owner != null and hurtbox.owner == owner):
			return
			
		# Ignore friendly fire (same team)!
		if team != "" and hurtbox.team != "" and hurtbox.team == team:
			return

		var knockback_dir = (hurtbox.global_position - global_position).normalized()
		hurtbox.take_hit(damage, knockback_dir * knockback_strength, get_parent(), stagger_damage)
