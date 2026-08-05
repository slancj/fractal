class_name HurtboxComponent
extends Area3D

signal hit_received(damage: float, knockback_vector: Vector3, attacker: Node, stagger_damage: float)

# This creates a slot in the Inspector where we drag-and-drop the HealthComponent!
@export var health_component: HealthComponent
@export var team: String = "enemy"
var is_invincible: bool = false

func take_hit(damage: float, knockback_vector: Vector3 = Vector3.ZERO, attacker: Node = null, stagger_damage: float = -1.0) -> void:
	var owner_node = get_parent()
	if is_invincible or (owner_node and "is_invincible" in owner_node and owner_node.is_invincible):
		if owner_node and owner_node.has_method("on_dodge_success"):
			owner_node.on_dodge_success(attacker)
		return

	if health_component:
		health_component.take_damage(damage)
		
	var actual_stagger = stagger_damage if stagger_damage >= 0.0 else damage
	hit_received.emit(damage, knockback_vector, attacker, actual_stagger)
