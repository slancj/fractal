extends Node3D

# Auto-loads your skeleton enemy scene
@export var enemy_scene: PackedScene = preload("res://skelaton_minion.tscn")
@export var spawn_interval: float = 4.0  # Spawns a skeleton every 4 seconds
@export var max_enemies: int = 6         # Maximum skeletons alive at once
@export var spawn_radius: float = 8.0     # Random spawn area size

func _ready():
	# Create automatic spawn timer
	var timer = Timer.new()
	timer.wait_time = spawn_interval
	timer.autostart = true
	timer.timeout.connect(spawn_enemy)
	add_child(timer)

func spawn_enemy():
	# Don't spawn if max enemy limit is reached
	var active_enemies = get_tree().get_nodes_in_group("enemy").size()
	if active_enemies >= max_enemies:
		return

	if enemy_scene:
		var enemy = enemy_scene.instantiate()
		enemy.add_to_group("enemy") # Marks enemy for counting
		
		# Add to game world
		get_tree().current_scene.add_child(enemy)
		
		# Random position around the spawner
		var random_offset = Vector3(
			randf_range(-spawn_radius, spawn_radius),
			1.0,
			randf_range(-spawn_radius, spawn_radius)
		)
		enemy.global_position = global_position + random_offset
