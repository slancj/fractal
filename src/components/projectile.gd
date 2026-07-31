class_name Projectile
extends Area3D

@export var speed: float = 15.0
@export var damage: float = 10.0
@export var lifetime: float = 5.0

# Prevents enemies from accidentally shooting other enemies!
@export var caster_group: String = "enemy" 

var _time_alive: float = 0.0

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)

func _physics_process(delta: float) -> void:
	_time_alive += delta
	if _time_alive >= lifetime:
		queue_free()
		return

	# Always moves in the direction it is facing
	global_position += -global_transform.basis.z * speed * delta

func _on_area_entered(area: Area3D) -> void:
	if area is HurtboxComponent:
		# Ignore team hits (e.g. Enemy projectile hitting another Enemy)
		if (area.owner and area.owner.is_in_group(caster_group)) or area.team == caster_group:
			return
			
		area.take_hit(damage)
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	# Ignore caster and teammates
	if body.is_in_group(caster_group):
		return
		
	# If body has a hurtbox or is an entity, check for hurtbox damage
	if body.has_node("HurtboxComponent"):
		var hurtbox = body.get_node("HurtboxComponent") as HurtboxComponent
		if hurtbox and hurtbox.team != caster_group:
			hurtbox.take_hit(damage)
			queue_free()
			return
	elif body.has_method("take_damage"):
		body.take_damage(damage)
		queue_free()
		return

	# Collided with world environment (wall/floor)
	queue_free()