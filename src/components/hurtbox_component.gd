class_name HurtboxComponent
extends Area3D

signal hit_received(damage: float, knockback_vector: Vector3, attacker: Node)

# This creates a slot in the Inspector where we drag-and-drop the HealthComponent!
@export var health_component: HealthComponent
@export var team: String = "enemy"

func take_hit(damage: float, knockback_vector: Vector3 = Vector3.ZERO, attacker: Node = null) -> void:
	if health_component:
		health_component.take_damage(damage)
		
	hit_received.emit(damage, knockback_vector, attacker)
