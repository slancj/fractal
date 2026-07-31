extends Node3D

# Auto-loads your skeleton enemy scenes
@export var minion_scene: PackedScene = preload("res://enemy/skelaton_minion.tscn")
@export var warrior_scene: PackedScene = preload("res://enemy/skelaton_warrior.tscn")
@export var mage_scene: PackedScene = preload("res://enemy/skelaton_mage.tscn")
@export var spawn_interval: float = 4.0  # Spawns a skeleton every 4 seconds
@export var max_enemies: int = 6         # Maximum skeletons alive at once
@export var spawn_radius: float = 8.0     # Random spawn area size
@export var warrior_chance: float = 0.25 # 25% chance to spawn warrior
@export var mage_chance: float = 0.25    # 25% chance to spawn mage
@export var boss_chance: float = 0.1    # 10% chance to spawn a Mega Boss!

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

	# Randomly choose between minion, warrior, and mage
	var rand_val = randf()
	var enemy_scene_to_spawn = minion_scene
	if rand_val < mage_chance and mage_scene:
		enemy_scene_to_spawn = mage_scene
	elif rand_val < (mage_chance + warrior_chance) and warrior_scene:
		enemy_scene_to_spawn = warrior_scene

	if enemy_scene_to_spawn:
		var enemy = enemy_scene_to_spawn.instantiate()
		enemy.add_to_group("enemy") # Marks enemy for counting
		
		# Add to game world first so node & health_bar references initialize in _ready()
		get_tree().current_scene.add_child(enemy)

		# 5% chance to spawn as a Mega Boss!
		if randf() < boss_chance and enemy.has_method("apply_boss_stats"):
			enemy.apply_boss_stats(3.0)
		
		# Random position around the spawner
		var random_offset = Vector3(
			randf_range(-spawn_radius, spawn_radius),
			1.0,
			randf_range(-spawn_radius, spawn_radius)
		)
		enemy.global_position = global_position + random_offset
