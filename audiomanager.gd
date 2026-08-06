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

# --- SPAWN DAMAGE NUMBERS ---
func spawn_damage_number(amount: int, hit_pos: Vector3, strike_type: String = "normal"):
	var label = Label3D.new()
	
	if strike_type == "stagger_break":
		label.text = "STAGGER BREAK!"
		label.font_size = 82
		label.modulate = Color(1.0, 0.75, 0.1) # Vibrant Amber Gold
	elif strike_type == "stagger_crit":
		label.text = "STAGGER CRIT! " + str(amount)
		label.font_size = 76
		label.modulate = Color(1.0, 0.5, 0.15) # Fiery Orange
	elif strike_type == "air_juggle":
		label.text = "AIR JUGGLE! " + str(amount)
		label.font_size = 72
		label.modulate = Color(0.2, 0.95, 1.0) # Electric Cyan Blue
	elif strike_type == "kinetic":
		label.text = "KINETIC! " + str(amount)
		label.font_size = 72
		label.modulate = Color(1.0, 0.4, 0.0)  # Fiery Orange / Magenta
	elif strike_type == "crit":
		label.text = "CRIT! " + str(amount)
		label.font_size = 68
		label.modulate = Color(1.0, 0.85, 0.1) # Golden Yellow
	elif strike_type == "fall_smash":
		label.text = "FALL SMASH! " + str(amount)
		label.font_size = 80
		label.modulate = Color(0.9, 0.2, 1.0) # Vibrant Purple / Magenta Shockwave
	else:
		label.text = "-" + str(amount)
		label.font_size = 48
		label.modulate = Color(1.0, 0.2, 0.2)  # Red

	label.outline_size = 14
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED

	get_tree().current_scene.add_child(label)
	label.global_position = hit_pos + Vector3(randf_range(-0.3, 0.3), 1.2, randf_range(-0.3, 0.3))

	var float_height = 1.8 if strike_type in ["stagger_break", "stagger_crit", "air_juggle", "kinetic", "fall_smash"] else 1.0
	var tween = label.create_tween().set_parallel(true)
	tween.tween_property(label, "global_position:y", label.global_position.y + float_height, 0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)

	await tween.finished
	label.queue_free()

