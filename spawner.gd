extends Node3D

# Auto-loads your skeleton enemy scenes
@export var minion_scene: PackedScene = preload("res://enemy/skelaton_minion.tscn")
@export var warrior_scene: PackedScene = preload("res://enemy/skelaton_warrior.tscn")
@export var spawn_interval: float = 4.0  # Spawns a skeleton every 4 seconds
@export var max_enemies: int = 6         # Maximum skeletons alive at once
@export var spawn_radius: float = 8.0     # Random spawn area size
@export var warrior_chance: float = 0.25 # 25% chance to spawn warrior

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

	# Randomly choose between minion and warrior
	var enemy_scene_to_spawn = minion_scene
	if randf() < warrior_chance and warrior_scene:
		enemy_scene_to_spawn = warrior_scene

	if enemy_scene_to_spawn:
		var enemy = enemy_scene_to_spawn.instantiate()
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
