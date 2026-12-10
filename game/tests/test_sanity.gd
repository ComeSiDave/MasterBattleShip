extends "res://tests/base_test.gd"


func test_main_scene_loads() -> void:
	expect(load("res://view/main.tscn") is PackedScene, "main scene should load")
