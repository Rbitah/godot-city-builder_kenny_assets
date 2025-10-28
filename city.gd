extends Node3D

# Path to your saved city resource
const CITY_PATH = "res://samplemap/map.res"

func _ready():
	var city_res = ResourceLoader.load(CITY_PATH)
	if city_res:
		var city_node = city_res.instantiate()
		add_child(city_node)
		print("City instantiated successfully!")
	else:
		print("Failed to load city resource.")
