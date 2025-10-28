@tool
extends EditorScript

func _run():
	var models_path = "res://models/"
	var output_path = "res://structures/"
	var default_price = 100
	
	DirAccess.make_dir_recursive_absolute(output_path)
	
	var dir = DirAccess.open(models_path)
	if not dir:
		print("Failed to open directory: ", models_path)
		return
	
	dir.list_dir_begin()
	var file_name = dir.get_next()
	var count = 0
	
	while file_name != "":
		if file_name.ends_with(".glb"):
			var glb_path = models_path + file_name
			var structure_name = file_name.replace(".glb", "")
			
			var structure = Structure.new()
			structure.model = load(glb_path)
			structure.price = default_price
			
			var save_path = output_path + structure_name + ".tres"
			var err = ResourceSaver.save(structure, save_path)
			
			if err == OK:
				print("Created: ", save_path)
				count += 1
			else:
				print("Failed to save: ", save_path)

		file_name = dir.get_next()
	
	dir.list_dir_end()
	

