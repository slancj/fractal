extends Node3D

# ==============================================================================
# KAYKIT GLTF ASSET PRELOADS (ALL LOWERCASE PATHS)
# ==============================================================================
@export_group("Floor Assets")
@export var floor_main: PackedScene = preload("res://assets/gltf/floor_tile_large.gltf")
@export var floor_rocks: PackedScene = preload("res://assets/gltf/floor_tile_large_rocks.gltf")
@export var floor_decorated: PackedScene = preload("res://assets/gltf/floor_tile_small_decorated.gltf")
@export var floor_grate: PackedScene = preload("res://assets/gltf/floor_tile_big_grate.gltf")

@export_group("Wall & Gate Assets")
@export var wall_std: PackedScene = preload("res://assets/gltf/wall.gltf")
@export var wall_corner: PackedScene = preload("res://assets/gltf/wall_corner.gltf")
@export var wall_arch: PackedScene = preload("res://assets/gltf/wall_arched.gltf")
@export var wall_window: PackedScene = preload("res://assets/gltf/wall_window_open.gltf")
@export var wall_cracked: PackedScene = preload("res://assets/gltf/wall_cracked.gltf")
@export var wall_gated: PackedScene = preload("res://assets/gltf/wall_gated.gltf")
@export var wall_broken: PackedScene = preload("res://assets/gltf/wall_broken.gltf")

@export_group("Pillars & Lights")
@export var pillar_fancy: PackedScene = preload("res://assets/gltf/pillar_decorated.gltf")
@export var column_std: PackedScene = preload("res://assets/gltf/column.gltf")
@export var torch_scene: PackedScene = preload("res://assets/gltf/torch_lit.gltf")
@export var candle_triple: PackedScene = preload("res://assets/gltf/candle_triple.gltf")

@export_group("Banners & Shields")
@export var banner_red: PackedScene = preload("res://assets/gltf/banner_patternA_red.gltf")
@export var banner_shield: PackedScene = preload("res://assets/gltf/banner_shield_red.gltf")
@export var sword_shield_gold: PackedScene = preload("res://assets/gltf/sword_shield_gold.gltf")

@export_group("Props & Clutter")
@export var barrel_large: PackedScene = preload("res://assets/gltf/barrel_large.gltf")
@export var barrel_stack: PackedScene = preload("res://assets/gltf/barrel_small_stack.gltf")
@export var crate_stack: PackedScene = preload("res://assets/gltf/crates_stacked.gltf")
@export var box_stacked: PackedScene = preload("res://assets/gltf/box_stacked.gltf")
@export var rubble_large: PackedScene = preload("res://assets/gltf/rubble_large.gltf")
@export var rubble_half: PackedScene = preload("res://assets/gltf/rubble_half.gltf")
@export var chest_gold: PackedScene = preload("res://assets/gltf/chest_gold.gltf")
@export var coin_stack: PackedScene = preload("res://assets/gltf/coin_stack_large.gltf")
@export var keg_scene: PackedScene = preload("res://assets/gltf/keg_decorated.gltf")
@export var table_decorated: PackedScene = preload("res://assets/gltf/table_medium_decorated_A.gltf")
@export var chair_scene: PackedScene = preload("res://assets/gltf/chair.gltf")

@export_group("Arena Settings")
@export var width: int = 48          
@export var depth: int = 48          
@export var tile_size: float = 2.0    

# ==============================================================================
# MAIN GENERATION LOGIC
# ==============================================================================
func _ready() -> void:
	generate_fancy_arena()

func generate_fancy_arena() -> void:
	# 1. Clear old procedural nodes
	for child in get_children():
		child.queue_free()

	var offset_x = (width * tile_size) / 2.0
	var offset_z = (depth * tile_size) / 2.0
	var cx = width / 2
	var cz = depth / 2

	# 2. GENERATE FLOOR GRID & PERIMETER WALLS
	for x in range(width):
		for z in range(depth):
			var pos = Vector3((x * tile_size) - offset_x, 0.0, (z * tile_size) - offset_z)

			var is_west = (x == 0)
			var is_east = (x == width - 1)
			var is_north = (z == 0)
			var is_south = (z == depth - 1)
			var is_perimeter = is_west or is_east or is_north or is_south
			var is_pathway = (x == cx or z == cz)

			# A. SPAWN FLOOR TILE
			_spawn_floor_tile(pos, is_pathway, is_perimeter)

			# B. SPAWN PERIMETER WALLS & TORCHES
			if is_perimeter:
				_spawn_perimeter_wall(x, z, pos, is_west, is_east, is_north, is_south)
			
			# C. SPAWN SCATTERED COMBAT COVER (Main Arena Floor)
			elif not is_pathway and abs(x - cx) > 4 and abs(z - cz) > 4:
				if randf() < 0.06: # 6% chance for cover obstacle
					_spawn_scattered_cover(pos)

	# 3. SPAWN THE 4 SPECIALIZED CORNER NOOKS
	_spawn_corner_nooks(offset_x, offset_z)

	# 4. SPAWN THE GRAND CENTRAL BOSS SHRINE
	_spawn_grand_centerpiece(offset_x, offset_z, cx, cz)

	print("🏰 Grand Citadel Arena Generated Successfully! Size: ", width * 2, "m x ", depth * 2, "m")

# ==============================================================================
# HELPER SPAWN FUNCTIONS
# ==============================================================================

func _spawn_floor_tile(pos: Vector3, is_pathway: bool, is_perimeter: bool) -> void:
	var selected_floor = floor_main

	if is_pathway and not is_perimeter and floor_decorated:
		selected_floor = floor_decorated # Pathway connecting gates to center
	elif randf() < 0.12 and floor_rocks:
		selected_floor = floor_rocks     # Random rocky floor variation

	if selected_floor:
		var f_inst = selected_floor.instantiate()
		add_child(f_inst)
		f_inst.position = pos
		f_inst.rotation_degrees.y = [0, 90, 180, 270].pick_random()

func _spawn_perimeter_wall(x: int, z: int, pos: Vector3, is_w: bool, is_e: bool, is_n: bool, is_s: bool) -> void:
	# 1. CORNER WALLS
	if is_w and is_n:
		_instantiate_node(wall_corner, pos, 0)
		_instantiate_node(column_std, pos + Vector3(1, 0, 1), 0)
	elif is_e and is_n:
		_instantiate_node(wall_corner, pos, 90)
		_instantiate_node(column_std, pos + Vector3(-1, 0, 1), 0)
	elif is_e and is_s:
		_instantiate_node(wall_corner, pos, 180)
		_instantiate_node(column_std, pos + Vector3(-1, 0, -1), 0)
	elif is_w and is_s:
		_instantiate_node(wall_corner, pos, 270)
		_instantiate_node(column_std, pos + Vector3(1, 0, -1), 0)

	# 2. MID-WALL ARCHWAY GATES
	elif (x == width / 2 or z == depth / 2) and wall_arch:
		var rot = 0 if (is_n or is_s) else 90
		_instantiate_node(wall_arch, pos, rot)
		_instantiate_node(pillar_fancy, pos + Vector3(-1.2 if is_n or is_s else 0, 0, -1.2 if is_w or is_e else 0), 0)
		_instantiate_node(pillar_fancy, pos + Vector3(1.2 if is_n or is_s else 0, 0, 1.2 if is_w or is_e else 0), 0)

	# 3. STANDARD & VARIATION WALLS
	else:
		var wall_type = wall_std
		var rand_val = randf()

		if rand_val < 0.20 and wall_window:
			wall_type = wall_window
		elif rand_val < 0.35 and wall_cracked:
			wall_type = wall_cracked
		elif rand_val < 0.45 and wall_gated:
			wall_type = wall_gated
		elif rand_val < 0.52 and wall_broken:
			wall_type = wall_broken
			_instantiate_node(rubble_large, pos + Vector3(0, 0, 0), randf_range(0, 360)) # Debris on ground!

		var rot = 0
		if is_w: rot = -90
		elif is_e: rot = 90
		elif is_n: rot = 0
		elif is_s: rot = 180

		_instantiate_node(wall_type, pos, rot)

		# 4. MOUNT WALL TORCHES & BANNERS
		if (x % 3 == 0 or z % 3 == 0) and torch_scene:
			var torch = _instantiate_node(torch_scene, pos + Vector3(0, 1.4, 0), rot)
			_add_fire_light(torch, Color(1.0, 0.6, 0.2), 1.2, 7.0, false)

		elif rand_val > 0.70 and banner_red:
			_instantiate_node(banner_red, pos + Vector3(0, 1.2, 0), rot)

func _spawn_grand_centerpiece(offset_x: float, offset_z: float, cx: int, cz: int) -> void:
	var center_pos = Vector3((cx * tile_size) - offset_x, 0.0, (cz * tile_size) - offset_z)

	# A. 8 DECORATED PILLARS IN OCTAGONAL RING
	var ring_radius = 3.5
	for i in range(8):
		var angle = i * (PI / 4.0)
		var px = center_pos.x + cos(angle) * (ring_radius * tile_size)
		var pz = center_pos.z + sin(angle) * (ring_radius * tile_size)
		_instantiate_node(pillar_fancy, Vector3(px, 0.0, pz), rad_to_deg(angle))

	# B. GOLDEN CHEST & COIN PILES IN CENTER
	_instantiate_node(chest_gold, center_pos, 0)
	_instantiate_node(coin_stack, center_pos + Vector3(0.8, 0, 0.6), randf_range(0, 360))
	_instantiate_node(coin_stack, center_pos + Vector3(-0.7, 0, -0.5), randf_range(0, 360))

	# C. 4 BURNING TRIPLE-CANDLE STANDS AROUND ALTAR
	var candle_offsets = [Vector3(-1.8, 0, -1.8), Vector3(1.8, 0, -1.8), Vector3(-1.8, 0, 1.8), Vector3(1.8, 0, 1.8)]
	for c_off in candle_offsets:
		var candle = _instantiate_node(candle_triple, center_pos + c_off, randf_range(0, 360))
		_add_fire_light(candle, Color(1.0, 0.7, 0.3), 0.8, 4.5, false)

func _spawn_corner_nooks(offset_x: float, offset_z: float) -> void:
	# NOOK 1: THE ARMORY (North-West)
	var pos_nw = Vector3((2 * tile_size) - offset_x, 0.0, (2 * tile_size) - offset_z)
	_instantiate_node(crate_stack, pos_nw, 0)
	_instantiate_node(sword_shield_gold, pos_nw + Vector3(0, 1.2, -1.0), 0)
	_instantiate_node(barrel_stack, pos_nw + Vector3(1.2, 0, 0), 45)

	# NOOK 2: THE TAVERN / MESS HALL (North-East)
	var pos_ne = Vector3(((width - 3) * tile_size) - offset_x, 0.0, (2 * tile_size) - offset_z)
	_instantiate_node(table_decorated, pos_ne, 90)
	_instantiate_node(chair_scene, pos_ne + Vector3(-1.0, 0, 0), 90)
	_instantiate_node(chair_scene, pos_ne + Vector3(1.0, 0, 0), -90)
	_instantiate_node(keg_scene, pos_ne + Vector3(0, 0, -1.2), 0)

	# NOOK 3: THE CRYPT / RUINS (South-West)
	var pos_sw = Vector3((2 * tile_size) - offset_x, 0.0, ((depth - 3) * tile_size) - offset_z)
	_instantiate_node(rubble_large, pos_sw, randf_range(0, 360))
	_instantiate_node(rubble_half, pos_sw + Vector3(1.0, 0, 0.5), randf_range(0, 360))
	_instantiate_node(column_std, pos_sw + Vector3(-0.5, 0, 1.0), 15)

	# NOOK 4: THE TREASURE VAULT (South-East)
	var pos_se = Vector3(((width - 3) * tile_size) - offset_x, 0.0, ((depth - 3) * tile_size) - offset_z)
	_instantiate_node(box_stacked, pos_se, 180)
	_instantiate_node(coin_stack, pos_se + Vector3(-0.8, 0, -0.6), randf_range(0, 360))
	_instantiate_node(barrel_large, pos_se + Vector3(1.0, 0, -0.8), 0)

func _spawn_scattered_cover(pos: Vector3) -> void:
	var choices = [barrel_large, crate_stack, rubble_large, column_std]
	var choice = choices.pick_random()
	if choice:
		_instantiate_node(choice, pos, randi_range(0, 3) * 90)

func _add_fire_light(parent: Node3D, color: Color, energy: float, light_range: float, shadows: bool = false) -> void:
	if not parent: return
	var light = OmniLight3D.new()
	light.set_script(preload("res://torch_flicker.gd"))
	light.set("base_energy", energy)
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	parent.add_child(light)

	# Ground scorch/soot decal below light sources
	var decal_pos = Vector3(parent.global_position.x, 0.05, parent.global_position.z)
	_spawn_scorch_decal(decal_pos, randf_range(1.2, 2.0), Color(0.08, 0.05, 0.03, 0.55))

func _instantiate_node(scene: PackedScene, pos: Vector3, rot_y: float, allow_variation: bool = true) -> Node3D:
	if not scene: return null
	var inst = scene.instantiate() as Node3D
	add_child(inst)
	inst.position = pos
	inst.rotation_degrees.y = rot_y
	
	if allow_variation:
		_apply_instance_variation(inst)
		
	return inst

func _apply_instance_variation(node: Node3D) -> void:
	if not node: return
	# Slight scale jitter for natural variation
	var s_xz = randf_range(0.92, 1.08)
	var s_y = randf_range(0.95, 1.05)
	node.scale *= Vector3(s_xz, s_y, s_xz)
	
	# Material color tint variation across repeated objects
	var meshes = node.find_children("*", "MeshInstance3D")
	if meshes.size() > 0 and randf() < 0.65:
		var tint = Color(randf_range(0.90, 1.05), randf_range(0.90, 1.05), randf_range(0.90, 1.05))
		for mesh in meshes:
			if is_instance_valid(mesh):
				var mat = mesh.get_active_material(0)
				if mat is StandardMaterial3D:
					var new_mat = mat.duplicate() as StandardMaterial3D
					new_mat.albedo_color *= tint
					mesh.material_override = new_mat

func _spawn_scorch_decal(pos: Vector3, size_xz: float = 1.6, modulate_color: Color = Color(0.06, 0.04, 0.04, 0.65)) -> void:
	var decal = Decal.new()
	add_child(decal)
	decal.position = pos
	decal.size = Vector3(size_xz, 1.2, size_xz)
	decal.modulate = modulate_color
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = 25.0
	decal.distance_fade_length = 10.0
