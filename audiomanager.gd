extends Node


# Layer 1: Sharp Sword Cut (hit_s)
var pool_slash = [
	preload("res://audio/combat/hit_s01_a.wav"),
	preload("res://audio/combat/hit_s03_a.wav"),
	preload("res://audio/combat/hit_s07_a.wav"),
	preload("res://audio/combat/hit_s08_a.wav")
]

# Layer 2: Crunchy Flesh Slice (saku)
var pool_slice = [
	preload("res://audio/combat/saku00.wav"),
	preload("res://audio/combat/saku01.wav"),
	preload("res://audio/combat/saku03.wav"),
	preload("res://audio/combat/saku04.wav")
]

# Layer 3: Heavy Sub-Bass Impact (don)
var pool_thump = [
	preload("res://audio/combat/don00.wav"),
	preload("res://audio/combat/don01.wav"),
	preload("res://audio/combat/don02.wav"),
	preload("res://audio/combat/don03.wav")
]

# Swing Whooshes (Play when weapon starts swinging)
var pool_swings = [
	preload("res://audio/combat/swing00.wav"),
	preload("res://audio/combat/swing01.wav"),
	preload("res://audio/combat/swing02.wav"),
	preload("res://audio/combat/swing06.wav")
]

# --- PLAY WEAPON SWING (On Attack Start) ---
func play_swing(hit_position: Vector3):
	var sfx = AudioStreamPlayer3D.new()
	get_tree().current_scene.add_child(sfx)

	sfx.global_position = hit_position
	
	sfx.stream = pool_swings.pick_random()
	sfx.pitch_scale = randf_range(0.95, 1.05)
	sfx.play()
	
	await sfx.finished
	sfx.queue_free()

# --- PLAY LAYERED COMBAT HIT (On Enemy Contact) ---
func play_hit_sound(hit_position: Vector3):
	var container = Node3D.new()
	# MUST ADD TO SCENE TREE FIRST:
	get_tree().current_scene.add_child(container)
	container.global_position = hit_position

	var sfx_slash = AudioStreamPlayer3D.new()
	var sfx_slice = AudioStreamPlayer3D.new()
	var sfx_thump = AudioStreamPlayer3D.new()

	container.add_child(sfx_slash)
	container.add_child(sfx_slice)
	container.add_child(sfx_thump)

	# Pick 1 from each iconic Matchmaker category
	sfx_slash.stream = pool_slash.pick_random()
	sfx_slice.stream = pool_slice.pick_random()
	sfx_thump.stream = pool_thump.pick_random()

	# Tight 5% pitch jitter for game feel
	sfx_slash.pitch_scale = randf_range(0.95, 1.05)
	sfx_slice.pitch_scale = randf_range(0.95, 1.05)
	sfx_thump.pitch_scale = randf_range(0.90, 1.00)
		
		# Inside play_hit_sound():
	sfx_slash.volume_db = -22.0  # Extremely quiet high slash
	sfx_slice.volume_db = -20.0  # Soft flesh cut
	sfx_thump.volume_db = -24.0  # Subtle sub-thump

	sfx_slash.play()
	sfx_slice.play()
	sfx_thump.play()

	await sfx_slash.finished
	container.queue_free()
