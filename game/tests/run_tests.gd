extends SceneTree
## Minimal test runner: godot --headless --path game -s res://tests/run_tests.gd
## Runs every `test_*` method of every `res://tests/test_*.gd`; exit code 1 on failure.


func _init() -> void:
	var tests := 0
	var failed := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			printerr("FAIL %s: script does not compile" % file)
			failed += 1
			continue
		var suite = script.new()
		for method in suite.get_method_list():
			if method.name.begins_with("test_"):
				tests += 1
				suite.call(method.name)
		for failure in suite.failures:
			printerr("FAIL %s: %s" % [file, failure])
		failed += suite.failures.size()
	print("%d test(s), %d failure(s)" % [tests, failed])
	quit(1 if failed > 0 else 0)
