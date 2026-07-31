extends Node

# Persistent stats across scene restarts
var total_kills: int = 0

# Called when the player dies
func on_player_died():
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().call_deferred("reload_current_scene")

# Called when pressing 'R' or restarting manually
func restart_game():
	total_kills = 0
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().call_deferred("reload_current_scene")
