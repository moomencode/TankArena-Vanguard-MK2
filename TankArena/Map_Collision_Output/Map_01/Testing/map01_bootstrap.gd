extends Node

class_name Map01Bootstrap

func _ready() -> void:
	print("Bootstrap: Loading Map 01 test scene...")
	var test_scene := load("res://Map_Collision_Output/Map_01/Testing/Map_01_Test.tscn")
	if test_scene == null:
		print("FAIL: Could not load test scene")
		get_tree().quit(1)
		return
	var instance := test_scene.instantiate() as Node
	add_child(instance)
	print("Bootstrap: Test scene instanced, waiting for tests to complete...")
