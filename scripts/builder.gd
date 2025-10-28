extends Node3D

@export var structures: Array[Structure] = []

var map: DataMap

var index: int = 0 # Index of structure being built

@export var selector: Node3D # The 'cursor'
@export var selector_container: Node3D # Node that holds a preview of the structure
@export var view_camera: Camera3D # Used for raycasting mouse
@export var city_container: Node3D # NEW: Container for all placed buildings as nodes
@export var cash_display: Label

var plane: Plane # Used for raycasting mouse

func _ready():
	# Always load all buildings from structures folder
	# This will override any structures set in the scene file
	load_all_structures("res://structures/")

	map = DataMap.new()
	plane = Plane(Vector3.UP, Vector3.ZERO)
	
	# Create city_container if not assigned
	if not city_container:
		city_container = Node3D.new()
		city_container.name = "CityBuildings"
		add_child(city_container)

	update_structure()
	update_cash()

func _process(delta):
	# Controls
	action_rotate() # Rotates selection 90 degrees
	action_structure_toggle() # Toggles between structures

	action_save() # Saving as scene
	action_load() # Loading scene

	# Map position based on mouse
	var world_position = plane.intersects_ray(
		view_camera.project_ray_origin(get_viewport().get_mouse_position()),
		view_camera.project_ray_normal(get_viewport().get_mouse_position())
	)

	var gridmap_position = Vector3(round(world_position.x), 0, round(world_position.z))
	selector.position = lerp(selector.position, gridmap_position, min(delta * 40, 1.0))

	action_build(gridmap_position)
	action_demolish(gridmap_position)

# Build (place) a structure as a NODE
func action_build(gridmap_position):
	if Input.is_action_just_pressed("build"):
		# Check if there's already a building at this position
		var existing = get_building_at_position(gridmap_position)
		
		if existing and existing.get_meta("structure_index") == index:
			return # Same building already there
		
		# Check cash
		if map.cash >= structures[index].price:
			# Remove existing building if present
			if existing:
				existing.queue_free()
			
			# Instantiate new building
			var building = structures[index].model.instantiate()
			building.position = gridmap_position
			building.rotation.y = selector.rotation.y
			
			# Store metadata for identification
			building.set_meta("structure_index", index)
			building.set_meta("grid_position", gridmap_position)
			
			# Add to city container
			city_container.add_child(building)
			building.owner = get_tree().edited_scene_root if Engine.is_editor_hint() else get_tree().current_scene
			
			# Deduct cash
			map.cash -= structures[index].price
			update_cash()
			Audio.play("sounds/placement-a.ogg, sounds/placement-b.ogg, sounds/placement-c.ogg, sounds/placement-d.ogg", -20)
		else:
			print("Not enough cash to place structure.")

# Demolish (remove) a structure NODE
func action_demolish(gridmap_position):
	if Input.is_action_just_pressed("demolish"):
		var building = get_building_at_position(gridmap_position)
		if building:
			building.queue_free()
			Audio.play("sounds/removal-a.ogg, sounds/removal-b.ogg, sounds/removal-c.ogg, sounds/removal-d.ogg", -20)

# Helper: Find building node at a grid position
func get_building_at_position(grid_pos: Vector3) -> Node3D:
	for child in city_container.get_children():
		if child is Node3D:
			var stored_pos = child.get_meta("grid_position", Vector3.INF)
			if stored_pos.distance_to(grid_pos) < 0.1:
				return child
	return null

# Rotates the 'cursor' 90 degrees
func action_rotate():
	if Input.is_action_just_pressed("rotate"):
		selector.rotate_y(deg_to_rad(90))
		Audio.play("sounds/rotate.ogg", -30)

# Toggle between structures to build
func action_structure_toggle():
	if Input.is_action_just_pressed("structure_next"):
		index = wrap(index + 1, 0, structures.size())
		Audio.play("sounds/toggle.ogg", -30)

	if Input.is_action_just_pressed("structure_previous"):
		index = wrap(index - 1, 0, structures.size())
		Audio.play("sounds/toggle.ogg", -30)

	update_structure()

# Update the structure visual in the 'cursor'
func update_structure():
	# Clear previous structure preview
	for n in selector_container.get_children():
		selector_container.remove_child(n)
		n.queue_free()

	# Check if we have structures available
	if structures.is_empty():
		print("ERROR: No structures available to display")
		return

	# Ensure index is within bounds
	if index >= structures.size():
		index = 0
		print("Index reset to 0 (was out of bounds)")

	print("Displaying structure ", index, " of ", structures.size())

	# Create new structure preview
	var _model = structures[index].model.instantiate()
	selector_container.add_child(_model)
	_model.position.y += 0.25

func update_cash():
	cash_display.text = "$" + str(map.cash)

# SAVE city as a scene file
func action_save():
	if Input.is_action_just_pressed("save"):
		print("Saving city as scene...")
		
		# Create a duplicate of city_container to save
		var city_copy = Node3D.new()
		city_copy.name = "City"
		
		# Copy all buildings with proper ownership
		for child in city_container.get_children():
			var child_copy = duplicate_as_nodes(child)
			city_copy.add_child(child_copy)
			set_owner_recursive(child_copy, city_copy)
		
		# Pack the duplicate
		var packed_scene = PackedScene.new()
		var err = packed_scene.pack(city_copy)
		
		if err != OK:
			print("Failed to pack scene. Error:", err)
			city_copy.queue_free()
			return
		
		# Save to user directory
		var save_path = "user://my_city.tscn"
		var save_err = ResourceSaver.save(packed_scene, save_path)
		
		city_copy.queue_free() # Clean up the temporary copy
		
		if save_err != OK:
			print("Failed to save scene. Error:", save_err)
			return
		
		print("City saved to:", ProjectSettings.globalize_path(save_path))
		
		# Also save cash data separately
		map.structures.clear() # Not needed but keeping for compatibility
		ResourceSaver.save(map, "user://city_data.res")

# LOAD city from scene file
func action_load():
	if Input.is_action_just_pressed("load"):
		print("Loading city from scene...")
		
		var load_path = "user://my_city.tscn"
		
		if not ResourceLoader.exists(load_path):
			print("No saved city found at:", load_path)
			return
		
		# Clear existing buildings
		for child in city_container.get_children():
			child.queue_free()
		
		# Load the scene
		var city_scene = ResourceLoader.load(load_path)
		if city_scene:
			var loaded_city = city_scene.instantiate()
			
			# Move all children from loaded city to our container
			for child in loaded_city.get_children():
				loaded_city.remove_child(child)
				city_container.add_child(child)
			
			loaded_city.queue_free()
			print("City loaded successfully!")
			
			# Load cash data
			if ResourceLoader.exists("user://city_data.res"):
				map = ResourceLoader.load("user://city_data.res")
				update_cash()
		else:
			print("Failed to load city scene")

# Helper: Duplicate a node and all its children as independent nodes (not scene instances)
func duplicate_as_nodes(node: Node) -> Node:
	var new_node
	
	# Create a fresh instance of the node type
	if node is MeshInstance3D:
		new_node = MeshInstance3D.new()
		new_node.mesh = node.mesh
		new_node.material_override = node.material_override
	elif node is Node3D:
		new_node = Node3D.new()
	else:
		new_node = Node.new()
	
	# Copy basic properties
	new_node.name = node.name
	if node is Node3D and new_node is Node3D:
		new_node.transform = node.transform
	
	# Copy metadata
	for meta_key in node.get_meta_list():
		new_node.set_meta(meta_key, node.get_meta(meta_key))
	
	# Recursively duplicate children
	for child in node.get_children():
		var child_copy = duplicate_as_nodes(child)
		new_node.add_child(child_copy)
	
	return new_node

# Helper: Set owner recursively for all children
func set_owner_recursive(node: Node, new_owner: Node):
	node.owner = new_owner
	for child in node.get_children():
		set_owner_recursive(child, new_owner)

# Auto-load all Structure resources from a folder
func load_all_structures(path: String):
	var dir = DirAccess.open(path)
	if not dir:
		print("Could not open structures directory: ", path)
		return

	# Clear any existing structures (important to override scene-defined structures)
	print("Clearing ", structures.size(), " existing structures...")
	structures.clear()

	dir.list_dir_begin()
	var file_name = dir.get_next()

	while file_name != "":
		if file_name.ends_with(".tres") or file_name.ends_with(".res"):
			var structure_path = path + file_name
			var structure = ResourceLoader.load(structure_path)
			if structure is Structure:
				structures.append(structure)
				print("Loaded structure: ", file_name)
		file_name = dir.get_next()

	dir.list_dir_end()
	print("Total structures loaded: ", structures.size())

	# Ensure we have at least one structure to prevent errors
	if structures.is_empty():
		print("WARNING: No structures found in ", path)
